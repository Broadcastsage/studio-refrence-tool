extends SceneTree
## Converts every textures/*.dds under the Witcher 3 vegetation export to .png (Godot reads BC1-BC7).

const ROOT := "D:/Witcher 3 export/Models/environment/vegetation"

func _fix_and_load(b: PackedByteArray) -> Image:
	var img := Image.new()
	if img.load_dds_from_buffer(b) == OK:
		return img
	# keep only the top mip level (some files list more mips than they hold)
	var c := b.duplicate()
	c.encode_u32(28, 1)
	img = Image.new()
	if img.load_dds_from_buffer(c) == OK:
		return img
	return null

func _walk(d: String, out: Array) -> void:
	for f in DirAccess.get_files_at(d):
		if f.get_extension().to_lower() == "dds" and d.get_file() == "textures":
			out.append(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_walk(d.path_join(s), out)

func _init() -> void:
	var files := []
	_walk(ROOT, files)
	var ok := 0
	for f in files:
		var png := String(f).get_basename() + ".png"
		if FileAccess.file_exists(png):
			ok += 1
			continue
		var img := _fix_and_load(FileAccess.get_file_as_bytes(f))
		if img == null:
			print("FAILED ", f)
			continue
		if img.is_compressed():
			img.decompress()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		if img.get_width() > 2048:
			img.resize(img.get_width() / 2, img.get_height() / 2)
		img.save_png(png)
		ok += 1
	print("converted %d of %d" % [ok, files.size()])
	quit()
