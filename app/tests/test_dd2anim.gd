extends SceneTree

const K := "D:/studio refrence tool/exports/Dragons Dogma 2/Models/character/_kit/"

func _scene(p: String, flags := 0) -> Node:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(p, st, flags) != OK:
		return null
	return doc.generate_scene(st)

func _init() -> void:
	var body := _scene(K + "body/body_000_m/body_000_m.glb")
	var bsk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var files := DirAccess.get_files_at(K + "_anims")
	print("sets: ", files.size())
	for f in ["DD2 - Common moves (idle, walk, run).glb", "DD2 Warrior - Attacks.glb"]:
		var t0 := Time.get_ticks_msec()
		var src := _scene(K + "_anims/" + f, 32)
		if src == null:
			print(f, ": FAILED to load"); continue
		var sks := src.find_children("*", "Skeleton3D", true, false)
		var aps := src.find_children("*", "AnimationPlayer", true, false)
		print(f, ": load ms ", Time.get_ticks_msec() - t0, " skeletons ", sks.size(), " players ", aps.size())
		if sks.is_empty() or aps.is_empty():
			continue
		var sk: Skeleton3D = sks[0]
		var matched := 0
		var maxd := 0.0
		for i in sk.get_bone_count():
			var bi := bsk.find_bone(sk.get_bone_name(i))
			if bi >= 0:
				matched += 1
				var a := sk.get_bone_rest(i)
				var b := bsk.get_bone_rest(bi)
				maxd = maxf(maxd, a.origin.distance_to(b.origin) + (a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion())))
		print("  bones ", sk.get_bone_count(), " matched ", matched, " max rest diff ", maxd)
		var ap: AnimationPlayer = aps[0]
		var names := ap.get_animation_list()
		print("  animations ", names.size(), " first ", names[0])
		var pick := names[0]
		for nm in names:
			if String(nm).contains("walk_loop") or String(nm).ends_with("NA_normal_short1"):
				pick = nm
				break
		print("  posing with ", pick)
		var a: Animation = ap.get_animation(pick)
		var bone_tracks := 0
		for t in a.get_track_count():
			if a.track_get_path(t).get_subname_count() > 0:
				bone_tracks += 1
		print("  tracks ", a.get_track_count(), " bone tracks ", bone_tracks, " length ", a.length, " path0 ", a.track_get_path(0))
		# pose the body with frame 1s of the first clip and report hip height + hand position
		for t in a.get_track_count():
			var bn := a.track_get_path(t).get_concatenated_subnames()
			var bi := bsk.find_bone(bn)
			if bi < 0: continue
			match a.track_get_type(t):
				Animation.TYPE_ROTATION_3D: bsk.set_bone_pose_rotation(bi, a.rotation_track_interpolate(t, 1.0))
				Animation.TYPE_POSITION_3D: bsk.set_bone_pose_position(bi, a.position_track_interpolate(t, 1.0))
		bsk.force_update_all_bone_transforms()
		for bn in ["Hip", "Head_0", "L_Hand", "R_Hand", "L_Foot", "R_Foot", "L_Wrist", "R_Wrist", "L_Ankle", "R_Ankle"]:
			var bi := bsk.find_bone(bn)
			if bi >= 0:
				print("   ", bn, " ", bsk.get_bone_global_pose(bi).origin)
		bsk.reset_bone_poses()
		src.free()
	quit()
