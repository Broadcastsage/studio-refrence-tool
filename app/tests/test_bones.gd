extends SceneTree


func _init() -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file("D:/studio refrence tool/exports/Dragons Dogma 2/Models/character/_kit/body/body_000_m/body_000_m.glb", st)
	var scene := doc.generate_scene(st)
	var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var names := []
	for b in sk.get_bone_count():
		var p := sk.get_bone_parent(b)
		names.append("%s<%s" % [sk.get_bone_name(b), sk.get_bone_name(p) if p >= 0 else "-"])
	print(", ".join(names))
	# how many skin binds per bone (which helper bones actually carry skin)
	var mi: MeshInstance3D = null
	for m in scene.find_children("*", "MeshInstance3D", true, false):
		if String(m.name).contains("body_mat"):
			mi = m
	var arr := mi.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var acc := {}
	for i in bones.size():
		if w[i] > 0.0:
			var nm := sk.get_bone_name(mi.skin.get_bind_bone(bones[i])) if mi.skin.get_bind_bone(bones[i]) >= 0 else String(mi.skin.get_bind_name(bones[i]))
			acc[nm] = float(acc.get(nm, 0.0)) + w[i]
	var ks := acc.keys()
	ks.sort_custom(func(a, b) -> bool: return acc[a] > acc[b])
	var out := []
	for k in ks:
		out.append("%s=%.0f" % [k, acc[k]])
	print("WEIGHTS ", ", ".join(out))
	scene.free()
	quit()
