extends SceneTree
const Builder := preload("res://scripts/builder.gd")


func _walk(d: String, out: Array) -> void:
	var da := DirAccess.open(d)
	if da == null:
		return
	for sd in da.get_directories():
		_walk(d.path_join(sd), out)
	for f in da.get_files():
		if f.ends_with(".glb"):
			out.append(d.path_join(f))


func _skel(path: String) -> Array:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		return [null, null]
	var scene := doc.generate_scene(st)
	var sk: Skeleton3D = null
	for s in scene.find_children("*", "Skeleton3D", true, false):
		if sk == null or s.get_bone_count() > sk.get_bone_count():
			sk = s
	return [scene, sk]


func _init() -> void:
	var root := "D:/studio refrence tool/exports/Hogwarts Legacy/FModel/Phoenix/Content/RiggedObjects/Characters/Human"
	var files := []
	_walk(root, files)
	print("files ", files.size())
	var counts := {}
	var firsts := {}
	for f in files:
		var p := Builder.hl_piece(f)
		if p.is_empty():
			continue
		var k := "%s %s%s" % [p.sex if p.sex != "" else "both", p.slot, (" " + p.cat) if p.cat != "" else ""]
		counts[k] = int(counts.get(k, 0)) + 1
		if not firsts.has(k):
			firsts[k] = f
	var ks := counts.keys()
	ks.sort()
	for k in ks:
		print("  ", k, ": ", counts[k], "   e.g. ", String(firsts[k]).get_file())
	var body = _skel(firsts.get("M Body", ""))
	if body[1] == null:
		print("no body skeleton")
		quit()
		return
	var sb: Skeleton3D = body[1]
	print("body bones ", sb.get_bone_count())
	for k in ["M Head", "both Hair", "M Outfit", "M Pants", "M Footwear", "M Cape", "M Headwear", "M Outfit CMB"]:
		if not firsts.has(k):
			continue
		var r = _skel(firsts[k])
		if r[1] == null:
			print(k, ": no skeleton")
			continue
		var sh: Skeleton3D = r[1]
		var pairs := 0
		var named := 0
		for i in sh.get_bone_count():
			var j := sb.find_bone(sh.get_bone_name(i))
			if j < 0:
				continue
			named += 1
			if sh.get_bone_global_rest(i).origin.distance_to(sb.get_bone_global_rest(j).origin) <= 0.01:
				pairs += 1
		print(k, ": bones ", sh.get_bone_count(), " same-name ", named, " same-place ", pairs)
		r[0].free()
	body[0].free()
	quit()
