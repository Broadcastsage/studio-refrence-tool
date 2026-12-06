extends SceneTree
# Numbers only: BG3 HUM_MS wearing Dragon's Dogma 2 armour (refitted). Prints each worn mesh's skinned
# bounds next to the body, at rest and in a pose, and how long each fit took.
var main: Node
var frames := 0

func _init() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func skinned_box(node: MeshInstance3D) -> AABB:
	var arr := node.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones = arr[Mesh.ARRAY_BONES]
	var wts = arr[Mesh.ARRAY_WEIGHTS]
	var sk := node.get_node_or_null(node.skeleton) as Skeleton3D
	var box := AABB()
	var first := true
	if sk == null or node.skin == null or bones == null:
		return node.global_transform * node.get_aabb()
	var bpv := int(bones.size() / max(1, verts.size()))
	var step := maxi(1, verts.size() / 300)
	for vi in range(0, verts.size(), step):
		var p := Vector3.ZERO
		var ws := 0.0
		for k in bpv:
			var w: float = wts[vi * bpv + k]
			if w <= 0.0:
				continue
			var bi: int = bones[vi * bpv + k]
			var bn := String(node.skin.get_bind_name(bi))
			var b := sk.find_bone(bn) if bn != "" else node.skin.get_bind_bone(bi)
			if b < 0:
				continue
			p += w * (sk.global_transform * sk.get_bone_global_pose(b) * node.skin.get_bind_pose(bi) * verts[vi])
			ws += w
		if ws <= 0.0:
			continue
		p /= ws
		if first:
			box = AABB(p, Vector3.ZERO)
			first = false
		else:
			box = box.expand(p)
	return box

func report(m: Dictionary, tag: String) -> void:
	print("== ", tag)
	var all := (m.node as Node).find_children("*", "MeshInstance3D", true, false)
	for other in main.models:
		if other.get("bg3_slot_of") == m:
			all.append_array((other.node as Node).find_children("*", "MeshInstance3D", true, false))
	for mi in all:
		var n := mi as MeshInstance3D
		if n.mesh == null or not n.is_visible_in_tree():
			continue
		var b := skinned_box(n)
		print("  %-14s %-60s x[%.2f..%.2f] y[%.2f..%.2f] z[%.2f..%.2f]" % [String(n.get_meta("bg3_slot", "-")), String(n.mesh.resource_name).right(60), b.position.x, b.end.x, b.position.y, b.end.y, b.position.z, b.end.z])


const EQ := "D:/studio refrence tool/exports/Dragons Dogma 2/Models/character/_kit/_equipment/"
func _process(_d: float) -> bool:
	frames += 1
	if frames > 900:   # never hang the job runner
		quit()
		return true
	if frames == 5:
		var g: String = main._bg3_game()
		var i: int = main._bg3_new_character("HUM_MS", g, {}, "t")
		var m: Dictionary = main.models[i]
		for sl in ["Outfit", "Pants", "Gloves", "Headwear", "Cape", "Skirt", "Belt"]:
			print("opts ", sl, " ", main._bg3_dd2_opts(m, sl).size())
		report(m, "naked")
		var tb := Time.get_ticks_msec()
		for pr in [["Outfit", "tops/005/tops_005_bd_m.glb"], ["Gloves", "tops/005/tops_005_am_m.glb"], ["Pants", "pants/005/pants_005_lg_m.glb"], ["Headwear", "helm/005/helm_005_m.glb"], ["Cape", "mantle/005/mantle_005_m.glb"]]:
			var t0 := Time.get_ticks_msec()
			main._set_piece(m, pr[0], "dd2://" + EQ + pr[1], false)
			print("fit ", pr[1], " ms ", Time.get_ticks_msec() - t0)
		report(m, "dd2 armour, rest")
		m["head_add"] = Vector3(30, 0, 0)
		m["pose_dict"] = {}
		main._repose(m)
		report(m, "head turned")
		quit()
	return false
