extends SceneTree
# Numbers only: Beastren body hair pattern - share of body vertices marked hairy, and the average
# mark on the chest front vs the upper back vs the forearms (from the vertex colours).
const H := "D:/studio refrence tool/exports/AC Origins/Models/Heads/AC Origins Lion Head.glb"
const CrossFit = preload("res://scripts/crossfit.gd")
const P = preload("res://scripts/poses.gd")
var main: Node
var frames := 0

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
		var m: Dictionary = main.models[i]
		main._set_piece(m, "BeastHead", H, false)
		m["beast"] = {"pattern": 0.8}
		main._bg3_beast_refresh(m)
		for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
			if not mi.has_meta("fur_regions"):
				continue
			var sk := (mi as MeshInstance3D).get_node((mi as MeshInstance3D).skeleton) as Skeleton3D
			var mp := P.map_skeleton(sk)
			var r: Dictionary = CrossFit.rest_surface(mi, sk, 0)
			var cols: PackedColorArray = (mi as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			var pv: PackedVector3Array = r.p
			var chest: Vector3 = sk.get_bone_global_rest(mp.chest).origin
			var upv: Vector3 = (sk.get_bone_global_rest(mp.neck).origin - sk.get_bone_global_rest(mp.hips).origin).normalized()
			var lf: Vector3 = sk.get_bone_global_rest(mp.upper_arm_l).origin - sk.get_bone_global_rest(mp.upper_arm_r).origin
			lf = (lf - upv * lf.dot(upv)).normalized()
			var fw: Vector3 = lf.cross(upv)
			var nose := Vector3.ZERO
			print("fwd (skeleton space) ", fw, " left ", lf)
			var fa: Vector3 = sk.get_bone_global_rest(mp.lower_arm_l).origin
			var acc := {"front_chest": [0.0, 0], "back_chest": [0.0, 0], "forearm": [0.0, 0], "all": [0.0, 0]}
			var hairy := 0
			var manez := 0
			for k in pv.size():
				var b := cols[k].b
				acc.all[0] += b
				acc.all[1] += 1
				if b > 0.5:
					hairy += 1
				if cols[k].g > 0.5:
					manez += 1
				var d := pv[k] - chest
				if d.length() < 0.2:
					var key := "front_chest" if d.dot(fw) > 0.05 else ("back_chest" if d.dot(fw) < -0.05 else "")
					if key != "":
						acc[key][0] += b
						acc[key][1] += 1
				if pv[k].distance_to(fa) < 0.12:
					acc.forearm[0] += b
					acc.forearm[1] += 1
			var line := "%s verts %d hairy share %.2f mane share %.2f" % [mi.name, pv.size(), float(hairy) / pv.size(), float(manez) / pv.size()]
			for k in acc:
				line += "  %s %.2f (n=%d)" % [k, acc[k][0] / maxf(acc[k][1], 1), acc[k][1]]
			print(line)
		for x in main.models:
			if x.get("bg3_slot_of") == m and String(x.get("bg3_slot", "")) == "Head":
				for hm in (x.node as Node).find_children("*", "MeshInstance3D", true, false):
					if String(hm.name).contains("Eyes"):
						var hsk := (hm as MeshInstance3D).get_node((hm as MeshInstance3D).skeleton) as Skeleton3D
						var er: Dictionary = CrossFit.rest_surface(hm, hsk, 0)
						var c := Vector3.ZERO
						for q in (er.p as PackedVector3Array):
							c += q
						c /= maxf((er.p as PackedVector3Array).size(), 1)
						var hb := hsk.find_bone("Head_M")
						print("eyes minus head bone (head skeleton space) ", c - hsk.get_bone_global_rest(hb).origin)
		quit()
	return false
