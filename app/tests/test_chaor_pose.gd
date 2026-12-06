extends SceneTree
# Numbers only: load the user's "chaor vs maxxor" scene and compare each saved bone rotation with the
# loaded skeleton a few frames later (and after re-posing), to find what undoes the pose.
const SCN := "D:/studio refrence tool/app/chaor vs maxxor.json"
var main: Node
var frames := 0
var saved := {}

func _init() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func check(tag: String) -> void:
	for m in main.models:
		var nm := String(m.name)
		if not saved.has(nm):
			continue
		var sk: Skeleton3D = main._main_skeleton(m)
		var bad := []
		var maxd := 0.0
		for e in saved[nm]:
			var b := sk.find_bone(String(e[0]))
			if b < 0:
				bad.append(String(e[0]) + "(missing)")
				continue
			var q := Quaternion(e[1], e[2], e[3], e[4]).normalized()
			var d := rad_to_deg(q.angle_to(sk.get_bone_pose_rotation(b)))
			maxd = maxf(maxd, d)
			if d > 1.0:
				bad.append("%s %.0f" % [e[0], d])
		print(tag, " ", nm, " bones off by >1deg: ", bad.size(), " max ", maxd, " ", bad.slice(0, 8), " anim ", m.get("anim_name", ""), " pose_dict keys ", (m.get("pose_dict", {}) as Dictionary).size())

func _process(_d: float) -> bool:
	frames += 1
	if frames > 600:
		quit()
		return true
	if frames == 3:
		var d = JSON.parse_string(FileAccess.get_file_as_string(SCN))
		for md in d.models:
			saved[String(md.name)] = md.poses[0]
		main._load_scene(SCN)
	elif frames == 6:
		check("right after load")
	elif frames == 30:
		check("30 frames later")
		for m in main.models:
			if saved.has(String(m.name)):
				main._repose(m)
		check("after a re-pose (head slider etc.)")
		for m in main.models:
			if saved.has(String(m.name)):
				m["head_add"] = Vector3(0, -20, 0)
				main._repose(m)
		check("after looking down 20deg (only neck/head should differ)")
		quit()
	return false
