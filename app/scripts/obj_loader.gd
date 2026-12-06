extends RefCounted
## Minimal runtime OBJ (+ MTL) loader with automatic texture matching.

const IMAGE_EXTS := ["png", "jpg", "jpeg", "tga", "webp", "bmp", "dds", "ktx"]
const BAD_WORDS := ["normal", "nrm", "_n", "bump", "mask", "spec", "rough", "metal", "emiss", "_e", "ao",
	"occlusion", "height", "disp", "flow", "noise", "ramp", "lut", "matcap", "_m", "_s", "detail"]
const GOOD_WORDS := ["diffuse", "albedo", "basecolor", "base_color", "color", "col", "_d", "tex", "main"]

static var _tex_index := {}   # folder -> Array[String] of image paths


static func load_obj(path: String, extra_texture_dirs: Array = []) -> Node3D:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var dir := path.get_base_dir()
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var norms := PackedVector3Array()
	var mtl_lib := {}
	# groups: key -> {name, mat, idx: Array of [v, vt, vn]}
	var groups := []
	var cur := {"name": path.get_file().get_basename(), "mat": "", "idx": []}
	groups.append(cur)
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "" or line[0] == "#":
			continue
		var sp := line.find(" ")
		if sp < 0:
			continue
		var tag := line.substr(0, sp)
		var rest := line.substr(sp + 1).strip_edges()
		match tag:
			"v":
				var p := rest.split_floats(" ", false)
				if p.size() >= 3:
					verts.append(Vector3(p[0], p[1], p[2]))
			"vt":
				var t := rest.split_floats(" ", false)
				if t.size() >= 2:
					uvs.append(Vector2(t[0], 1.0 - t[1]))
			"vn":
				var n := rest.split_floats(" ", false)
				if n.size() >= 3:
					norms.append(Vector3(n[0], n[1], n[2]))
			"f":
				var corners := []
				for tok in rest.split(" ", false):
					var parts := tok.split("/")
					var vi := _idx(parts[0], verts.size())
					var ti := _idx(parts[1], uvs.size()) if parts.size() > 1 and parts[1] != "" else -1
					var ni := _idx(parts[2], norms.size()) if parts.size() > 2 and parts[2] != "" else -1
					corners.append([vi, ti, ni])
				for k in range(1, corners.size() - 1):
					cur.idx.append(corners[0])
					cur.idx.append(corners[k])
					cur.idx.append(corners[k + 1])
			"o", "g":
				if not cur.idx.is_empty() or groups.size() > 1:
					cur = {"name": rest, "mat": cur.mat, "idx": []}
					groups.append(cur)
				else:
					cur.name = rest
			"usemtl":
				if not cur.idx.is_empty():
					cur = {"name": cur.name, "mat": rest, "idx": []}
					groups.append(cur)
				else:
					cur.mat = rest
			"mtllib":
				mtl_lib.merge(_load_mtl(dir.path_join(rest)))
	f.close()

	var root := Node3D.new()
	root.name = path.get_file().get_basename().validate_node_name()
	var auto_tex: Texture2D = null
	var auto_tried := false
	for g in groups:
		if (g.idx as Array).is_empty():
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var has_n := false
		for c in g.idx:
			if c[2] >= 0:
				has_n = true
				break
		var tri: Array = g.idx
		# OBJ winding is counter-clockwise; Godot's front faces are clockwise.
		for t in range(0, tri.size(), 3):
			for c in [tri[t], tri[t + 2], tri[t + 1]]:
				if c[1] >= 0 and c[1] < uvs.size():
					st.set_uv(uvs[c[1]])
				if has_n and c[2] >= 0 and c[2] < norms.size():
					st.set_normal(norms[c[2]])
				st.add_vertex(verts[c[0]] if c[0] >= 0 and c[0] < verts.size() else Vector3.ZERO)
		if not has_n:
			st.generate_normals()
		var mat := StandardMaterial3D.new()
		mat.roughness = 0.75
		var md: Dictionary = mtl_lib.get(g.mat, {})
		if md.has("kd"):
			mat.albedo_color = md.kd
		var tex: Texture2D = null
		if md.has("map"):
			tex = _load_tex(md.map)
		if tex == null:
			if not auto_tried:
				auto_tried = true
				var p := find_texture(path, extra_texture_dirs)
				if p != "":
					auto_tex = _load_tex(p)
					root.set_meta("texture_path", p)
			tex = auto_tex
		if tex:
			mat.albedo_texture = tex
		if md.get("alpha", false) or (tex and _has_alpha(tex)):
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.4
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		st.set_material(mat)
		var mi := MeshInstance3D.new()
		mi.name = String(g.name).validate_node_name()
		mi.mesh = st.commit()
		root.add_child(mi)
	return root


static func _idx(s: String, count: int) -> int:
	if s == "":
		return -1
	var i := s.to_int()
	return i - 1 if i > 0 else count + i


static func _load_mtl(path: String) -> Dictionary:
	var out := {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	var cur := ""
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		var sp := line.find(" ")
		if sp < 0:
			continue
		var tag := line.substr(0, sp).to_lower()
		var rest := line.substr(sp + 1).strip_edges()
		match tag:
			"newmtl":
				cur = rest
				out[cur] = {}
			"kd":
				var c := rest.split_floats(" ", false)
				if cur != "" and c.size() >= 3:
					out[cur]["kd"] = Color(c[0], c[1], c[2])
			"map_kd":
				if cur != "":
					var p := rest.split(" ", false)[-1].replace("\\", "/")
					out[cur]["map"] = p if p.is_absolute_path() else path.get_base_dir().path_join(p)
			"d":
				if cur != "" and rest.to_float() < 0.99:
					out[cur]["alpha"] = true
	return out


static func _load_tex(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _has_alpha(tex: Texture2D) -> bool:
	var img := tex.get_image()
	if img == null or not img.detect_alpha():
		return false
	return img.detect_alpha() == Image.ALPHA_BIT or img.detect_alpha() == Image.ALPHA_BLEND


static func _images_in(dir: String) -> Array:
	if _tex_index.has(dir):
		return _tex_index[dir]
	var out := []
	_scan(dir, out, 0)
	_tex_index[dir] = out
	return out


static func _scan(dir: String, out: Array, depth: int) -> void:
	if depth > 4:
		return
	var da := DirAccess.open(dir)
	if da == null:
		return
	for f in da.get_files():
		if f.get_extension().to_lower() in IMAGE_EXTS:
			out.append(dir.path_join(f))
	for d in da.get_directories():
		_scan(dir.path_join(d), out, depth + 1)


static func _words(s: String) -> PackedStringArray:
	var t := ""
	for ch in s.to_lower():
		t += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	return t.split("_", false)


## Best-guess colour texture for a model: same folder, a sibling "Texture2D"/"textures" folder, or extra dirs.
static func find_texture(model_path: String, extra_dirs: Array = []) -> String:
	var name := model_path.get_file().get_basename().to_lower()
	var mwords := _words(name)
	# drop generic prefixes like "p", "c", "t", "g", "sm" so "p_chandra" matches "chandra_diffuse"
	var key := []
	for w in mwords:
		if w.length() > 2 and not (w in ["mesh", "model", "obj", "geo", "lod0", "lod"]):
			key.append(w)
	if key.is_empty():
		key = Array(mwords)
	var dirs := [model_path.get_base_dir()]
	var parent := model_path.get_base_dir().get_base_dir()
	for d in ["Texture2D", "textures", "Textures", "texture", "tex"]:
		dirs.append(model_path.get_base_dir().path_join(d))
		dirs.append(parent.path_join(d))
	dirs.append_array(extra_dirs)
	var best := ""
	var best_score := 0.0
	for d in dirs:
		if not DirAccess.dir_exists_absolute(d):
			continue
		for p in _images_in(d):
			var b := (p as String).get_file().get_basename().to_lower()
			var tw := _words(b)
			var hit := 0
			for k in key:
				if tw.has(k):
					hit += 1
			if hit == 0:
				continue
			var score := float(hit) / key.size()
			if b == name:
				score += 2.0
			elif b.begins_with(name):
				score += 1.0
			for w in GOOD_WORDS:
				if b.contains(w):
					score += 0.15
					break
			for w in BAD_WORDS:
				if b.ends_with(w) or b.contains(w + "_") or tw.has(w.trim_prefix("_")):
					score -= 0.6
					break
			score -= 0.01 * (tw.size() - hit)   # prefer tighter names
			if score > best_score:
				best_score = score
				best = p
	return best if best_score >= 0.5 else ""
