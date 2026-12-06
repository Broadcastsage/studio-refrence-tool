extends SceneTree
# Numbers only: (1) AC lion head on a BG3 Beastren - chin height, fur-mane mask, cards hidden;
# (2) erase a bit of armour, save the scene, load it: is the bit still gone? (3) pose, save, load,
# turn the head: does the rest of the pose stay?
const Builder = preload("res://scripts/builder.gd")
const H := "D:/studio refrence tool/exports/AC Origins/Models/Heads/AC Origins Lion Head.glb"
var main: Node
var frames := 0
var m: Dictionary
var scene_path := ""
var hand_before := Vector3.ZERO
var tris_before := 0

func _init() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func char_of() -> Dictionary:
	for x in main.models:
		if x.get("bg3_built", false):
			return x
	return {}

func outfit_mesh(c: Dictionary) -> MeshInstance3D:
	for mi in (c.node as Node).find_children("*", "MeshInstance3D", true, false):
		if String(mi.get_meta("bg3_slot", "")) == "Outfit" and (mi as MeshInstance3D).mesh != null:
			return mi
	return null

func hand_pos(c: Dictionary) -> Vector3:
	var sk: Skeleton3D = main._main_skeleton(c)
	var mp: Dictionary = c.get("pose_map", {})
	return sk.global_transform * sk.get_bone_global_pose(int(mp.get("hand_l", 0))).origin

func _process(_d: float) -> bool:
	frames += 1
	if frames > 900:
		print("TIMEOUT")
		quit()
		return true
	if frames == 5:
		var g: String = main._bg3_game()
		var i: int = main._bg3_new_character("HUM_MS", g, {}, "t")
		m = main.models[i]
		var kits: Dictionary = main._game_kits_for(g)
		var outs: Array = Builder.pieces_for(kits, "HUM_MS", "Outfit")
		var pick := ""
		for p in outs:
			if String(p.path).contains("_ARM_") and String(p.path).ends_with("_Body.glb"):
				pick = String(p.path)
				break
		print("outfit ", pick.get_file())
		main._set_piece(m, "Outfit", pick, false)
		main._set_piece(m, "BeastHead", H, false)
		m["beast"] = {}
		main._bg3_beast_refresh(m)
		# (1) lion head
		var it: Dictionary = main._beast_head_item(m)
		var hsk: Skeleton3D = it.beast_drive.hsk
		var bsk: Skeleton3D = it.beast_drive.bsk
		var bh: int = bsk.find_bone("Head_M")
		var chin: Vector3 = hsk.global_transform * hsk.get_bone_global_pose(hsk.find_bone("Chin_M")).origin
		var bhead: Vector3 = bsk.global_transform * bsk.get_bone_global_pose(bh).origin
		print("lion chin y %.3f  bg3 head bone y %.3f" % [chin.y, bhead.y])
		for mi in (it.node as Node).find_children("*", "MeshInstance3D", true, false):
			var cols = (mi as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			var mane := 0
			var n := 0
			if cols != null:
				for c in cols:
					n += 1
					if (c as Color).g > 0.5:
						mane += 1
			print("  ", mi.name, " visible ", mi.visible, " vcols ", n, " mane share ", float(mane) / maxf(n, 1))
		# (2) erase one bit
		var om: MeshInstance3D = outfit_mesh(m)
		var before_idx: int = om.mesh.surface_get_array_index_len(0)
		var ot: int = main._erase_component(om, 0, 0)
		var lst: Array = []
		if not m.has("erased"):
			m["erased"] = {}
		lst.append([String(om.get_meta("orig_name", om.name)), 0, ot])
		m.erased["Outfit"] = lst
		m.erased["Outfit@"] = String(m.build.get("Outfit", ""))
		tris_before = om.mesh.surface_get_array_index_len(0)
		print("erase: index len ", before_idx, " -> ", tris_before, " mesh ", om.name)
		# (3) pose
		m["pose_dict"] = {"upper_arm_l": Vector3(0.3, -0.9, 0.3), "lower_arm_l": Vector3(0.0, 0.2, 1.0)}
		main._repose(m)
		hand_before = hand_pos(m)
		scene_path = OS.get_user_data_dir().path_join("test_scene_keep.json")
		main._save_scene(scene_path)
	elif frames == 8:
		main._load_scene(scene_path)
	elif frames == 14:
		var c: Dictionary = char_of()
		var om: MeshInstance3D = outfit_mesh(c)
		print("after load: index len ", om.mesh.surface_get_array_index_len(0) if om else -1, " (want ", tris_before, ") erased ", c.get("erased", {}))
		print("hand after load ", hand_pos(c), " before ", hand_before)
		c["head_add"] = Vector3(0, -25, 0)
		main._repose(c)
		print("hand after head turn ", hand_pos(c), " pose_dict keys ", (c.get("pose_dict", {}) as Dictionary).keys())
		# old scene without pose_state
		var txt: String = FileAccess.get_file_as_string(scene_path)
		var d = JSON.parse_string(txt)
		for md in d.models:
			md.erase("pose_state")
		var f := FileAccess.open(scene_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(d))
		f.close()
		main._load_scene(scene_path)
	elif frames == 20:
		var c: Dictionary = char_of()
		print("old scene hand after load ", hand_pos(c))
		c["head_add"] = Vector3(0, -25, 0)
		main._repose(c)
		print("old scene hand after head turn ", hand_pos(c))
		quit()
	return false
