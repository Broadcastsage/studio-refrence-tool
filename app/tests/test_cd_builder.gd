extends SceneTree
## Crimson Desert: creator pieces and the animation index.
const Builder := preload("res://scripts/builder.gd")
var frames := 0

func _walk(d: String, out: Array) -> void:
	for f in DirAccess.get_files_at(d):
		out.append(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_walk(d.path_join(s), out)

func _init() -> void:
	var root := "D:/studio refrence tool/exports/Crimson Desert/Models"
	var files := []
	for g in ["1_pc/1_phm", "1_pc/2_phw", "3_npc/1_nhm", "3_npc/2_nhw"]:
		_walk(root.path_join("character/model").path_join(g), files)
	var pieces := []
	for f in files:
		var p := Builder.cd_piece(String(f))
		if not p.is_empty():
			pieces.append(p)
	print("files ", files.size(), " pieces ", pieces.size())
	var kits := Builder.index_pieces(pieces)
	for k in kits:
		var sl := {}
		for s in kits[k].slots:
			sl[s] = (kits[k].slots[s] as Array).size()
		print(k, " ", kits[k].name, " ", sl)
	var idx := root.path_join("_animations/_models")
	var n := 0
	for f in DirAccess.get_files_at(idx):
		if not f.begins_with("_clips_"):
			n += 1
	print("model indexes ", n)
	var v = JSON.parse_string(FileAccess.get_file_as_string(idx.path_join("1_pc__1_phm.json")))
	if v is Dictionary:
		print("phm index: ", (v.files as Array).size(), " models, rig ", v.rig, ", clips from ", v.clips_from)
		var c = JSON.parse_string(FileAccess.get_file_as_string(idx.path_join(String(v.clips_from))))
		if c is Dictionary:
			var cl: Array = c.clips
			print("phm clips ", cl.size(), " first ", cl[0] if cl.size() > 0 else "-")
			var p0 := root.path_join("_animations").path_join(String(c.rig)).path_join(String(cl[0].file))
			print("first clip exists: ", FileAccess.file_exists(p0))
	quit()
