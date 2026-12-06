extends SceneTree
# Numbers only: (1) a Beastren's head nudge survives save + load; (2) with a "map" loaded, loading a
# scene keeps the map and places the scene's models at the look point, and the group can be moved.
const H := "D:/studio refrence tool/exports/AC Origins/Models/Heads/AC Origins Lion Head.glb"
var main: Node
var frames := 0
var path := ""
var y_before := 0.0

func _init() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func head_y() -> float:
	for x in main.models:
		if x.get("bg3_built", false):
			var it: Dictionary = main._beast_head_item(x)
			if it.is_empty():
				return -99.0
			var hs: Skeleton3D = it.beast_drive.hsk
			return (hs.global_transform * hs.get_bone_global_pose(hs.find_bone("Head")).origin).y
	return -99.0

func _process(_d: float) -> bool:
	frames += 1
	if frames > 1200:
		print("TIMEOUT")
		quit()
		return true
	if frames == 5:
		var g: String = main._bg3_game()
		var i: int = main._bg3_new_character("HUM_MS", g, {}, "t")
		var m: Dictionary = main.models[i]
		main._set_piece(m, "BeastHead", H, false)
		print("head y default ", head_y())
		m["beast"] = {"head_up": -6.0}
		main._set_piece(m, "BeastHead", H, false)
		y_before = head_y()
		print("head y lowered ", y_before)
		path = OS.get_user_data_dir().path_join("test_place.json")
		main._save_scene(path)
	elif frames == 8:
		main._load_scene(path)
	elif frames == 14:
		print("head y after reload ", head_y(), " (want ", y_before, ")")
		# pretend a map is loaded: a box flagged as a map
		var bi: int = main._add_builtin("builtin:block:box")
		print("builtin ", bi)
		if bi >= 0:
			main.models[bi]["map"] = true
		main.cam.target = Vector3(30, 0, -12)
		main._load_scene(path)
	elif frames == 20:
		var maps := 0
		var chars := 0
		for x in main.models:
			if x.get("map", false):
				maps += 1
			if x.get("bg3_built", false):
				chars += 1
				print("character at ", (x.node as Node3D).global_position)
		print("maps kept ", maps, " characters ", chars, " groups ", main.placed_groups.size())
		if main.placed_groups.size() > 0:
			var grp: Dictionary = main.placed_groups[0]
			grp.off = Vector3(2, 0, 0)
			grp.yaw = 90.0
			main._apply_scene_group(grp)
			print("after move: ", (grp.members[0].node as Node3D).global_position)
		quit()
	return false
