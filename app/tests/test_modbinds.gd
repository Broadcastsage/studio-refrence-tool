extends SceneTree
# Numbers only: the bind names of the Paladin kitbash meshes and whether the HUM_MS body has each bone,
# and per bind how far body_rest*bind differs from own_rest*bind (where a vertex would move).
const F := "D:/studio refrence tool/models/bg3/Characters/_Mods/Paladin Gear/HUM_MS_ARM_PALADIN_ARMOR1_pal.glb"
const BODY := "D:/studio refrence tool/models/bg3/Characters/Humans/_MaleStrong/Resources/HUM_MS_NKD_Body_A.glb"

func scene(p: String) -> Node:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(p, st)
	return doc.generate_scene(st)

func _init() -> void:
	var body := scene(BODY)
	var bsk := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var sc := scene(F)
	print("skeletons in file: ", sc.find_children("*", "Skeleton3D", true, false).size())
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var n := mi as MeshInstance3D
		if not String(n.mesh.resource_name).contains("Pants") and not String(n.mesh.resource_name).contains("FS_ARM_ChainMail"):
			continue
		var sk := n.get_node_or_null(n.skeleton) as Skeleton3D
		print("== ", n.mesh.resource_name, " binds=", n.skin.get_bind_count(), " skel=", sk.name, " bones=", sk.get_bone_count())
		for i in n.skin.get_bind_count():
			var bn := String(n.skin.get_bind_name(i))
			var bb := n.skin.get_bind_bone(i)
			if bn == "":
				bn = sk.get_bone_name(bb)
			var si := sk.find_bone(bn)
			var di := bsk.find_bone(bn)
			var own := sk.get_bone_global_rest(si) * n.skin.get_bind_pose(i) if si >= 0 else Transform3D()
			var on_body := bsk.get_bone_global_rest(di) * n.skin.get_bind_pose(i) if di >= 0 else Transform3D()
			var d := own.origin.distance_to(on_body.origin) if di >= 0 else -1.0
			var rot := rad_to_deg(own.basis.get_rotation_quaternion().angle_to(on_body.basis.get_rotation_quaternion())) if di >= 0 else -1.0
			if d < 0 or d > 0.01 or rot > 2.0 or i < 3:
				print("  %-28s bindbone=%d body=%s move=%.3f rot=%.1f" % [bn, bb, "y" if di >= 0 else "NO", d, rot])
	quit()
