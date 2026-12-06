extends SceneTree
# Numbers only: load the AC Origins lion, play each animation at a few times and print the skinned
# bounds of the body (should stay lion-sized and on the ground) - no rendering.
const F := "D:/studio refrence tool/exports/AC Origins/Models/Animals/AC Origins - Lion.glb"

func box(mi: MeshInstance3D) -> AABB:
	var arr := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones = arr[Mesh.ARRAY_BONES]
	var w = arr[Mesh.ARRAY_WEIGHTS]
	var sk := mi.get_node(mi.skeleton) as Skeleton3D
	var per := (bones as Array).size() / v.size()
	var bx := AABB()
	var first := true
	for k in range(0, v.size(), 7):
		var p := Vector3.ZERO
		for j in per:
			var ww: float = w[k * per + j]
			if ww > 0.0:
				var bi: int = bones[k * per + j]
				p += ww * (sk.global_transform * sk.get_bone_global_pose(mi.skin.get_bind_bone(bi) if mi.skin.get_bind_bone(bi) >= 0 else sk.find_bone(mi.skin.get_bind_name(bi))) * mi.skin.get_bind_pose(bi) * v[k])
		if first:
			bx = AABB(p, Vector3.ZERO)
			first = false
		else:
			bx = bx.expand(p)
	return bx

func _init() -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	print("load ", doc.append_from_file(F, st))
	var sc := doc.generate_scene(st)
	root.add_child(sc)
	var ap := sc.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var body: MeshInstance3D = null
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).contains("Body"):
			body = mi
	print("rest ", box(body))
	for a in ap.get_animation_list():
		var an := ap.get_animation(a)
		ap.play(a)
		for t in [0.0, an.length * 0.5, an.length]:
			ap.seek(t, true)
			(body.get_node(body.skeleton) as Skeleton3D).force_update_all_bone_transforms()
			print("%s t=%.2f len=%.2f %s" % [a, t, an.length, box(body)])
	quit()
