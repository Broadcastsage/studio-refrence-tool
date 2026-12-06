extends SceneTree
# Decode the AC lion normal map (DX10 format, BC5 or BC7) with Godot's own decoder: write both readings
# as PNG and print per-channel stats (alpha would carry the mane strands' opacity).
const SRC := "D:/studio refrence tool/exports/AC Origins/_raw/lion/CE_A_Lion_Body_NormalMap_TopMip_0__000_1D4B87A3_CE_A_Lion_Body_NormalMap_TopMip_0.bin"
const OUT := "D:/studio refrence tool/exports/AC Origins/_raw/lion/"

func dds(w: int, h: int, dxgi: int, data: PackedByteArray) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_data("DDS ".to_ascii_buffer())
	b.put_u32(124); b.put_u32(0x1 | 0x2 | 0x4 | 0x1000 | 0x80000); b.put_u32(h); b.put_u32(w)
	b.put_u32(data.size()); b.put_u32(0); b.put_u32(1)
	for i in 11: b.put_u32(0)
	b.put_u32(32); b.put_u32(0x4); b.put_data("DX10".to_ascii_buffer())
	for i in 5: b.put_u32(0)
	b.put_u32(0x1000); for i in 4: b.put_u32(0)
	b.put_u32(dxgi); b.put_u32(3); b.put_u32(0); b.put_u32(1); b.put_u32(0)
	b.put_data(data)
	return b.data_array

func _initialize() -> void:
	var raw := FileAccess.get_file_as_bytes(SRC)
	var nl := raw.decode_s32(8)
	var data := raw.slice(12 + nl + 18, 12 + nl + 18 + 1024 * 1024)
	print("data ", data.size())
	for pr in [["bc7", 98], ["bc5", 83], ["bc3", 77]]:
		var img := Image.new()
		var err := img.load_dds_from_buffer(dds(1024, 1024, pr[1], data))
		if err != OK:
			print(pr[0], " load err ", err)
			continue
		img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var acc := Vector4.ZERO
		var lo := 0
		for y in range(0, 1024, 8):
			for x in range(0, 1024, 8):
				var c := img.get_pixel(x, y)
				acc += Vector4(c.r, c.g, c.b, c.a)
				if c.a < 0.5:
					lo += 1
		print(pr[0], " mean rgba ", acc / (128 * 128), " alpha<0.5 share ", float(lo) / (128 * 128))
		img.save_png(OUT + "lion_normal_as_%s.png" % pr[0])
	quit()
