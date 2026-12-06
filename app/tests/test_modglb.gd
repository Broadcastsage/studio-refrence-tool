extends SceneTree
# Numbers only: for each Paladin Gear glb, list skins / mesh names / where a few bones rest,
# next to a base-game HUM_MS body, to see why some pieces don't sit on the body.
const MOD := "D:/studio refrence tool/models/bg3/Characters/_Mods/Paladin Gear"
const BASE := "D:/studio refrence tool/models/bg3/Characters/Humans/_Male/Resources/HUM_MS_ARM_Myrkul_A_Body.glb"

func info(path: String) -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		print("FAIL ", path.get_file())
		return
	var root := doc.generate_scene(st)
	var skels := root.find_children("*", "Skeleton3D", true, false)
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	var line := "%s skels=%d meshes=%d" % [path.get_file(), skels.size(), meshes.size()]
	for mi in meshes:
		var m := mi as MeshInstance3D
		line += " | %s skin=%s" % [String(m.mesh.resource_name) if m.mesh else "?", "y" if m.skin else "n"]
		var ab := m.get_aabb()
		line += " c=(%.2f,%.2f,%.2f)" % [ab.get_center().x, ab.get_center().y, ab.get_center().z]
	if not skels.is_empty():
		var sk := skels[0] as Skeleton3D
		line += " bones=%d" % sk.get_bone_count()
		for bn in ["L_Forearm", "Forearm_L", "L_UpperArm", "UpperArm_L", "Hand_L", "L_Hand"]:
			var b := sk.find_bone(bn)
			if b >= 0:
				var o := sk.get_bone_global_rest(b).origin
				line += " %s=(%.2f,%.2f,%.2f)" % [bn, o.x, o.y, o.z]
		line += " root_xf_scale=%.3f" % (root as Node3D).scale.x if root is Node3D else ""
	print(line)
	root.free()

func _init() -> void:
	info(BASE)
	for f in DirAccess.get_files_at(MOD):
		if f.ends_with(".glb"):
			info(MOD.path_join(f))
	quit()
