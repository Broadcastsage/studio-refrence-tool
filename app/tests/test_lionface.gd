extends SceneTree
# Numbers only: load the AC Origins lion head, scan its face rig and apply expressions; print which
# face channels were found and how far the face bones move (lion head units). No rendering.
const F := "D:/studio refrence tool/exports/AC Origins/Models/Heads/AC Origins Lion Head.glb"
const Face = preload("res://scripts/face.gd")
var sc: Node
var done := false

func _initialize() -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	print("load ", doc.append_from_file(F, st))
	sc = doc.generate_scene(st)
	root.add_child(sc)

func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	var sk := sc.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var info := Face.scan(sc, sk)
	info["eyes"] = [-1, -1]
	var el := sk.find_bone("Ear_L")
	var er := sk.find_bone("Ear_R")
	var left := sk.get_bone_global_rest(el).origin - sk.get_bone_global_rest(er).origin
	info["unit"] = left.length() * 0.3
	var nose := sk.get_bone_global_rest(sk.find_bone("Nose_L")).origin - sk.get_bone_global_rest(sk.find_bone("Head")).origin
	var up := nose.cross(left).normalized()
	left = left.normalized()
	print("unit ", info.unit, " jaw ", sk.get_bone_name(info.jaw) if info.jaw >= 0 else "none", " up ", up, " left ", left)
	for k in info.bone_ch:
		var nm := []
		for b in info.bone_ch[k]:
			nm.append(sk.get_bone_name(b))
		print("  ", k, " ", nm)
	var meshes := sc.find_children("*", "MeshInstance3D", true, false)
	print("meshes ", meshes.map(func(x): return String(x.name)), " skins ok ", meshes.all(func(x): return (x as MeshInstance3D).skin != null))
	for mi in meshes:
		var mat := (mi as MeshInstance3D).mesh.surface_get_material(0) as BaseMaterial3D
		print("  mat ", mat.resource_name, " tex ", mat.albedo_texture != null, " transp ", mat.transparency, " cull ", mat.cull_mode)
	var fr := Basis(left, up, left.cross(up).normalized())
	var watch := ["Jaw", "Brow_L", "Lid_Upper_L", "Lip_Corner_L", "UpperLip_L", "LowerLip_L", "Cheek_L"]
	var rest := {}
	for nm in watch:
		rest[nm] = sk.get_bone_global_pose(sk.find_bone(nm)).origin
	var chin := sk.find_bone("Chin_M")
	var chin0 := sk.get_bone_global_pose(chin).origin
	for ex in ["Neutral", "Big grin", "Angry", "Snarl", "Shouting / war cry", "Surprise"]:
		Face.apply(info, ex, 1.0, 0.0, 0.0, 0.0, fr)
		sk.force_update_all_bone_transforms()
		var line: String = String(ex) + ":"
		for nm in watch:
			line += " %s %.4f" % [nm, sk.get_bone_global_pose(sk.find_bone(nm)).origin.distance_to(rest[nm])]
		line += " chin_drop %.4f" % [(chin0 - sk.get_bone_global_pose(chin).origin).dot(up)]
		print(line)
	quit()
	return true
