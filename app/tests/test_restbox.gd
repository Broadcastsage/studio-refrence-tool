extends SceneTree
# Numbers only: skinned bounds (own skeleton at rest) of each mesh in two conversions of the same model.
const FILES := ["D:/studio refrence tool/models/bg3/Characters/_Mods/Paladin Gear/HUM_MS_ARM_PALADIN_ARMOR1_pal.glb",
	"D:/BG3 mods/CL_BDH_PaladinGear/_try/HUM_MS_ARM_PALADIN_ARMOR1_pal.glb"]

func box(node: MeshInstance3D) -> String:
	var arr := node.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones = arr[Mesh.ARRAY_BONES]
	var wts = arr[Mesh.ARRAY_WEIGHTS]
	var sk := node.get_node_or_null(node.skeleton) as Skeleton3D
	var raw := AABB(verts[0], Vector3.ZERO)
	var b := AABB()
	var first := true
	var bpv := int(bones.size() / max(1, verts.size()))
	for vi in range(0, verts.size(), maxi(1, verts.size() / 300)):
		raw = raw.expand(verts[vi])
		var p := Vector3.ZERO
		var ws := 0.0
		for k in bpv:
			var w: float = wts[vi * bpv + k]
			if w <= 0.0:
				continue
			var bi: int = bones[vi * bpv + k]
			var bn := String(node.skin.get_bind_name(bi))
			var bb := sk.find_bone(bn) if bn != "" else node.skin.get_bind_bone(bi)
			p += w * (sk.get_bone_global_rest(bb) * node.skin.get_bind_pose(bi) * verts[vi])
			ws += w
		if ws > 0.0:
			p /= ws
			if first:
				b = AABB(p, Vector3.ZERO)
				first = false
			else:
				b = b.expand(p)
	return "raw x[%.2f..%.2f] z[%.2f..%.2f] | skinned x[%.2f..%.2f] y[%.2f..%.2f] z[%.2f..%.2f]" % [raw.position.x, raw.end.x, raw.position.z, raw.end.z, b.position.x, b.end.x, b.position.y, b.end.y, b.position.z, b.end.z]

func _init() -> void:
	for f in FILES:
		print("== ", f)
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(f, st) != OK:
			print("  FAIL")
			continue
		var sc := doc.generate_scene(st)
		for mi in sc.find_children("*", "MeshInstance3D", true, false):
			var n := mi as MeshInstance3D
			if n.skin:
				print("  %-50s %s" % [String(n.mesh.resource_name).right(50), box(n)])
	quit()
