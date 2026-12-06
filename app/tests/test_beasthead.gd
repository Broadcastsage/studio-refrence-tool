extends SceneTree
# Numbers only: BG3 Beastren with the AC lion head. Turn the head and pick an expression and print
# whether the lion's head / face bones follow.
var main: Node
var frames := 0
var m: Dictionary
var it: Dictionary
var hsk: Skeleton3D
var base := {}
const P = preload("res://scripts/poses.gd")
const F = preload("res://scripts/face.gd")
const H := "D:/studio refrence tool/exports/AC Origins/Models/Heads/AC Origins Lion Head.glb"

func _init() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func snap() -> Dictionary:
	var d := {}
	for nm in ["Head", "Neck2", "Neck", "Jaw", "UpperLip_L", "Ear_L", "Nose_L"]:
		var b := hsk.find_bone(nm)
		d[nm] = hsk.global_transform * hsk.get_bone_global_pose(b)
	return d

func diff(a: Dictionary, b: Dictionary) -> String:
	var s := ""
	for k in a:
		var x: Transform3D = a[k]
		var y: Transform3D = b[k]
		s += " %s(%.1fdeg %.3fm)" % [k, rad_to_deg(x.basis.get_rotation_quaternion().angle_to(y.basis.get_rotation_quaternion())), x.origin.distance_to(y.origin)]
	return s

func _process(_d: float) -> bool:
	frames += 1
	if frames > 900:   # never hang the job runner
		quit()
		return true
	if frames == 5:
		var g: String = main._bg3_game()
		var i: int = main._bg3_new_character("HUM_MS", g, {}, "t")
		m = main.models[i]
		main._set_piece(m, "BeastHead", H, false)
		it = main._beast_head_item(m)
		print("item ", not it.is_empty(), " face ", it.has("beast_face"), " drive ", it.has("beast_drive"))
		if it.is_empty():
			quit()
			return true
		var d: Dictionary = it.beast_drive
		var bsk: Skeleton3D = d.bsk
		hsk = d.hsk
		print("bsk ", bsk.name, " main ", main._main_skeleton(m) == bsk, " mount ", bsk.get_bone_name(d.mount), " pairs ", (d.pairs as Array).map(func(p): return [bsk.get_bone_name(p[0]), hsk.get_bone_name(p[1])]))
		print("pose_map head ", bsk.get_bone_name(int(P.map_skeleton(bsk).get("head", -1))))
		print("ui info expr ok ", F.supports_expressions(it.beast_face))
		m["beast"] = {}
		main._bg3_beast_refresh(m)
		for mi in (it.node as Node).find_children("*", "MeshInstance3D", true, false):
			var gm := mi as MeshInstance3D
			if gm.mesh:
				var om = gm.get_surface_override_material(0)
				print("  mesh ", gm.name, " tris ", gm.mesh.surface_get_array_index_len(0) / 3, " override ", om.get_class() if om else "none", " opacity tex ", (om as ShaderMaterial).get_shader_parameter("opacity_tex") != null if om is ShaderMaterial else "-")
		print("neck chain ", it.beast_drive.get("neck_chain"))
		var mane_mi: MeshInstance3D = null
		for mi in (it.node as Node).find_children("*", "MeshInstance3D", true, false):
			if String(mi.name).contains("Mane"):
				mane_mi = mi
		var aab0 := mane_mi.mesh.get_aabb()
		m.beast["hair_len"] = 2.0
		main._beast_part_lengths(m)
		main._bg3_beast_fur(m)
		var aab1 := mane_mi.mesh.get_aabb()
		print("dbg same mesh as orig ", mane_mi.mesh == mane_mi.get_meta("len_orig", null), " part ", mane_mi.get_meta("beast_part", "?"), " anchors ", (mane_mi.get_meta("aco_anchors", PackedVector3Array()) as PackedVector3Array).size(), " beast ", m.beast)
		m.beast["aco_cards"] = false
		main._bg3_beast_refresh(m)
		var off_null := mane_mi.mesh == null
		m.beast["aco_cards"] = true
		main._bg3_beast_refresh(m)
		var aab2 := mane_mi.mesh.get_aabb()
		print("mane aabb len1 ", aab0.size, " len2 ", aab1.size, " after off/on ", aab2.size, " off hid it ", off_null)
		var anc: PackedVector3Array = mane_mi.get_meta("aco_anchors", PackedVector3Array())
		var orig: ArrayMesh = mane_mi.get_meta("len_orig")
		var v0: PackedVector3Array = orig.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var v2: PackedVector3Array = mane_mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var root_move := 0.0
		var nroot := 0
		for vi in v0.size():
			if v0[vi].distance_to(anc[vi]) < 0.02:
				root_move += v2[vi].distance_to(v0[vi])
				nroot += 1
		print("roots (near skin) moved on average ", root_move / maxf(nroot, 1), " m over ", nroot, " verts")
		m.beast["hair_len"] = 1.0
		main._beast_part_lengths(m)
		var hs0: Skeleton3D = it.beast_drive.hsk
		var y0: Vector3 = hs0.global_transform * hs0.get_bone_global_pose(hs0.find_bone("Head")).origin
		m.beast["head_up"] = -5.0
		main._set_piece(m, "BeastHead", H, false)
		it = main._beast_head_item(m)
		var hs1: Skeleton3D = it.beast_drive.hsk
		var y1: Vector3 = hs1.global_transform * hs1.get_bone_global_pose(hs1.find_bone("Head")).origin
		print("head up/down -5 cm moved the lion head by ", y1 - y0)
		m.beast["head_up"] = 0.0
		main._set_piece(m, "BeastHead", H, false)
		it = main._beast_head_item(m)
		hsk = it.beast_drive.hsk
	elif frames == 8:
		base = snap()
		m["head_add"] = Vector3(40, -20, 15)
		main._repose(m)
		var bsk: Skeleton3D = it.beast_drive.bsk
		var hb: int = P.map_skeleton(bsk).get("head", -1)
		print("bg3 head pose vs rest deg ", rad_to_deg(bsk.get_bone_global_pose(hb).basis.get_rotation_quaternion().angle_to(bsk.get_bone_global_rest(hb).basis.get_rotation_quaternion())))
	elif frames == 11:
		print("after head turn:", diff(base, snap()))
		m["head_add"] = Vector3.ZERO
		main._repose(m)
	elif frames == 14:
		base = snap()
		m["expr"] = "Shouting / war cry"
		m["jaw"] = 0.5
		main._apply_face(m)
	elif frames == 40:
		print("after war cry:", diff(base, snap()))
		print("game data ", (it.beast_face.get("game", {}) as Dictionary).get("poses", {}).keys(), (it.beast_face.get("game", {}) as Dictionary).get("clips", {}).keys())
		m["expr"] = "Neutral"
		m["jaw"] = 0.0
		m["lion_game_expr"] = "Roar"
	elif frames == 50:
		print("game Roar:", diff(base, snap()))
		m["lion_game_expr"] = "Snarl"
	elif frames == 60:
		print("game Snarl:", diff(base, snap()))
		m["lion_game_expr"] = "Roaring"
	elif frames == 70:
		print("game Roaring clip:", diff(base, snap()))
		quit()
	return false
