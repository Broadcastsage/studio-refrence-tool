extends SceneTree
# Numbers only: build a HUM_MS BG3 character in the real app, put on a normal armour and then mod items,
# and print where each worn mesh's skinned vertices end up compared with the body (x-extent, y range).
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

func _process(_d: float) -> bool:
	frames += 1
	if frames == 5:
		var g: String = main._bg3_game()
		var i: int = main._bg3_new_character("HUM_MS", g, {}, "t")
		var m: Dictionary = main.models[i]
		report(m, "naked")
		main._set_piece(m, "Outfit", "mod://Paladin Gear/CL_PalArmor_B1", false)
		report(m, "mod B1")
		main._set_piece(m, "Outfit2", "mod://Paladin Gear/CL_PalArmor_Custom", false)
		report(m, "mod Custom")
		quit()
	return false
