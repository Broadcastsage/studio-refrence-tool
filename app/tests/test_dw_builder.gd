extends SceneTree
## Dawnwalker builder: pieces and whole characters from the exported file list.
const Builder := preload("res://scripts/builder.gd")

func _init() -> void:
	var root := "D:/The Blood of Dawnwalker export/Models/Characters/"
	var txt := FileAccess.get_file_as_string("D:/studio refrence tool/cache/dw_char_files.txt")
	var pieces := []
	for l in txt.split("\n", false):
		var p := Builder.dw_piece(root + l.strip_edges())
		if not p.is_empty():
			pieces.append(p)
	print("pieces ", pieces.size())
	var kits := Builder.index_pieces(pieces)
	for k in kits:
		var sl := {}
		for s in kits[k].slots:
			sl[s] = (kits[k].slots[s] as Array).size()
		print(k, " ", kits[k].name, " ", sl)
	for k in ["DW_M", "DW_F", "DW_CHD"]:
		var ch := Builder.dw_characters(kits, k)
		print(k, " characters ", ch.size(), ": ", ", ".join(PackedStringArray(ch.keys())))
	var cm := Builder.dw_characters(kits, "DW_M")
	if cm.has("Coen"):
		for s in cm.Coen:
			print("  Coen ", s, " = ", String(cm.Coen[s]).get_file())
	var cf := Builder.dw_characters(kits, "DW_F")
	if cf.has("Anca"):
		for s in cf.Anca:
			print("  Anca ", s, " = ", String(cf.Anca[s]).get_file())
	quit()
