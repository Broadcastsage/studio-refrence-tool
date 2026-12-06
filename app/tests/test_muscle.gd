extends SceneTree


func _load_image_any(path: String) -> Image:
	if path.get_extension().to_lower() == "dds":
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes.size() < 128:
			return null
		# the converted game textures keep fewer mip levels than their header says: count the
		# levels the data really holds and fix the header, or Godot refuses the file
		var w := bytes.decode_u32(16)
		var h := bytes.decode_u32(12)
		var head := 128
		var bsize := 16
		if bytes.slice(84, 88).get_string_from_ascii() == "DX10":
			head = 148
			var fmt := bytes.decode_u32(128)
			if fmt in [70, 71, 72, 79, 80, 81]:
				bsize = 8   # BC1 / BC4
		else:
			var cc := bytes.slice(84, 88).get_string_from_ascii()
			if cc == "DXT1" or cc == "ATI1" or cc == "BC4U":
				bsize = 8
		var avail := bytes.size() - head
		var mips := 0
		var used := 0
		var mw := w
		var mh := h
		while mw >= 1 and mh >= 1:
			var sz := maxi(1, (mw + 3) / 4) * maxi(1, (mh + 3) / 4) * bsize
			if used + sz > avail:
				break
			used += sz
			mips += 1
			if mw == 1 and mh == 1:
				break
			mw = maxi(1, mw / 2)
			mh = maxi(1, mh / 2)
		if mips >= 1:
			# Godot only takes a complete mip chain or none: keep the full-size level only
			if mips > 1:
				used = maxi(1, (w + 3) / 4) * maxi(1, (h + 3) / 4) * bsize
				mips = 1
			bytes.encode_u32(28, mips)
			bytes.encode_u32(8, bytes.decode_u32(8) | 0x20000)
			bytes = bytes.slice(0, head + used)
		var img := Image.new()
		if img.load_dds_from_buffer(bytes) != OK:
			return null
		return img
	return Image.load_from_file(path)



func _init() -> void:
	var root := "D:/studio refrence tool/exports/Dragons Dogma 2/Models/character/_kit"
	for p in [root + "/body/body_201_m/body_201_m_low_nrm.dds", root + "/body/body_201_m/body_201_m_alb.dds", root + "/fur/groom/groom_000/groom_000_head_m.dds"]:
		var img := _load_image_any(p)
		var e := OK if img else FAILED
		if img == null:
			print(p.get_file(), " FAILED")
			continue
		print(p.get_file(), " err ", e, " ", img.get_size(), " fmt ", img.get_format(), " compressed ", img.is_compressed())
		if e == OK and img.is_compressed():
			print("  decompress ", img.decompress(), " -> fmt ", img.get_format())
			var c := img.get_pixel(img.get_width() / 2, img.get_height() / 2)
			print("  centre pixel ", c)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(root + "/body/body_000_m/body_000_m.glb", st)
	var scene := doc.generate_scene(st)
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m: ArrayMesh = mi.mesh
		for si in m.get_surface_count():
			var arr := m.surface_get_arrays(si)
			print(mi.name, " surf ", si, " mat ", m.surface_get_material(si).resource_name if m.surface_get_material(si) else "-", " tangents ", arr[Mesh.ARRAY_TANGENT] != null, " uv ", arr[Mesh.ARRAY_TEX_UV] != null)
			if arr[Mesh.ARRAY_TANGENT] == null:
				var stl := SurfaceTool.new()
				stl.create_from(m, si)
				stl.generate_tangents()
				var na := stl.commit_to_arrays()
				print("   generated tangents ", na[Mesh.ARRAY_TANGENT] != null, " bones kept ", na[Mesh.ARRAY_BONES] != null)
	scene.free()
	quit()
