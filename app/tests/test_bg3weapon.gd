extends SceneTree
# Numbers only: a BG3 sword in a BG3 hand - which bone holds it, where its handle is against the palm,
# whether the hand closed, and the weapon size setting.
var main: Node
var frames := 0
var m: Dictionary

func _init() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func _process(_d: float) -> bool:
	frames += 1
	if frames > 900:
		quit()
		return true
	if frames == 5:
		var g: String = main._bg3_game()
		var i: int = main._bg3_new_character("HUM_MS", g, {}, "t")
		m = main.models[i]
		var opts: Array = main._bg3_weapon_opts(g)
		var pick := ""
		for o in opts:
			if String(o.label).to_lower().contains("longsword"):
				pick = String(o.path)
				break
		if pick == "":
			pick = String(opts[0].path)
		print("weapon ", pick.get_file(), " of ", opts.size())
		var sk: Skeleton3D = main._main_skeleton(m)
		print("has Dummy_R_Hand ", sk.find_bone("Dummy_R_Hand"))
		main._set_piece(m, "Weapon", pick, false)
	elif frames == 8:
		var sk: Skeleton3D = main._main_skeleton(m)
		for o in main.models:
			if o.get("bg3_slot_of") == m and String(o.get("bg3_slot", "")) == "Weapon":
				print("attach ", o.get("attach", {}).get("socket", "(palm guess)"), " hand_r pose ", m.get("hand_r", ""))
				var n: Node3D = o.node
				var box := AABB()
				var first := true
				for mi in n.find_children("*", "MeshInstance3D", true, false):
					var b: AABB = (n.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
					box = b if first else box.merge(b)
					first = false
				print("weapon box in its own space ", box, " (the grip should be near 0,0,0)")
				var att = n.get_parent()
				print("mount bone ", (att as BoneAttachment3D).bone_name if att is BoneAttachment3D else "-", " local ", n.transform.origin)
				var db := sk.find_bone("Dummy_R_Hand")
				if db >= 0:
					var wr := sk.get_bone_global_pose(sk.find_bone("Wrist_R"))
					var dg := sk.get_bone_global_pose(db)
					print("dummy is ", wr.origin.distance_to(dg.origin), " m from the wrist; blade (weapon -Z) points along ", (dg.basis * Vector3(0, 0, -1)).normalized(), " forearm dir ", (wr.origin - sk.get_bone_global_pose(sk.find_bone("Elbow_R")).origin).normalized())
				m["wep_scale"] = 1.6
				main._bg3_apply_wep_scale(m)
				print("scale now ", n.scale)
		quit()
	return false
