extends SceneTree
# Numbers only: for every Paladin Gear part a HUM_MS character would wear, compare the part's skeleton
# rest with the HUM_MS body's (max bone distance) and how far its bind poses are from its own rest.
const ROOT := "D:/studio refrence tool/models/bg3"
const BODY := ROOT + "/Characters/Humans/_MaleStrong/Resources/HUM_MS_NKD_Body_A.glb"

func load_scene(path: String) -> Node:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		return null
	return doc.generate_scene(st)

func _init() -> void:
	var body := load_scene(BODY)
	var bsk := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var lib := {}
	var stack := [ROOT + "/Characters"]
	while not stack.is_empty():
		var d: String = stack.pop_back()
		for sd in DirAccess.get_directories_at(d):
			stack.append(d.path_join(sd))
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".glb"):
				lib[f.get_basename()] = d.path_join(f)
	var items = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "/_bg3_mod_items.json"))
	var seen := {}
	for it in items.mods["Paladin Gear"]:
		for p in it.bodies.get("HUM_MS", []):
			var path: String = (ROOT + "/" + String(p.rel)) if String(p.rel) != "" else String(lib.get(String(p.name), ""))
			if path == "" or seen.has(path):
				continue
			seen[path] = true
			var sc := load_scene(path)
			if sc == null:
				print("FAIL ", path.get_file())
				continue
			var worst := 0.0
			var worst_bn := ""
			var bindoff := 0.0
			var fixed := 0
			for mi in sc.find_children("*", "MeshInstance3D", true, false):
				var node := mi as MeshInstance3D
				if node.skin == null:
					continue
				var sk := node.get_node_or_null(node.skeleton) as Skeleton3D
				if sk == null:
					continue
				for i in node.skin.get_bind_count():
					var bn := String(node.skin.get_bind_name(i))
					if bn == "":
						bn = sk.get_bone_name(node.skin.get_bind_bone(i))
					var si := sk.find_bone(bn)
					var di := bsk.find_bone(bn)
					if si < 0:
						continue
					var sg := sk.get_bone_global_rest(si)
					bindoff = maxf(bindoff, (sg * node.skin.get_bind_pose(i)).origin.length())
					if di >= 0:
						var dd := bsk.get_bone_global_rest(di).origin.distance_to(sg.origin)
						if dd >= 0.05:
							fixed += 1
						if dd > worst:
							worst = dd
							worst_bn = bn
			print("%-55s restdiff=%.3f (%s) fixedbones=%d bind_vs_rest=%.3f" % [path.get_file(), worst, worst_bn, fixed, bindoff])
			sc.free()
	quit()
