extends SceneTree
const Builder := preload("res://scripts/builder.gd")
const Poses := preload("res://scripts/poses.gd")

const SHAPE_PRESETS := [["Skinny", -0.85, -0.35], ["Lean", -0.45, 0.15], ["Average", 0.0, 0.0],
	["Athletic", -0.15, 0.55], ["Beefy", 0.3, 1.0], ["Heavy", 0.75, 0.25], ["Fat", 1.0, -0.15]]
## [weight (fat) influence, muscle influence] per body region
const SHAPE_W := {"hips": [0.30, 0.08], "neck": [0.15, 0.12], "upper_arm": [0.26, 0.30], "lower_arm": [0.12, 0.18],
	"upper_leg": [0.28, 0.18], "lower_leg": [0.12, 0.14]}
const SHAPE_NEXT := {"upper_arm": "lower_arm", "lower_arm": "hand", "upper_leg": "lower_leg", "lower_leg": "foot"}


## {bone name: Vector3 scale in the bone's own axes} for a shape {fat, muscle} on this skeleton.
func _shape_scales(skel: Skeleton3D, shape: Dictionary) -> Dictionary:
	var fat := float(shape.get("fat", 0.0))
	var mus := float(shape.get("muscle", 0.0))
	var out := {}
	if absf(fat) < 0.001 and absf(mus) < 0.001:
		return out
	var bmap := Poses.map_skeleton(skel)
	var gpos := func(b: int) -> Vector3: return skel.get_bone_global_rest(b).origin
	var torso_dir := Vector3.UP
	if bmap.has("neck") and bmap.has("hips"):
		var d: Vector3 = gpos.call(bmap["neck"]) - gpos.call(bmap["hips"])
		if d.length() > 0.0001:
			torso_dir = d.normalized()
	var region := {}   # bone -> [fat w, muscle w, length direction in skeleton space]
	var stop := {}
	for k in bmap:
		var ks := String(k)
		var side := ""
		var base := ks
		if ks.ends_with("_l") or ks.ends_with("_r"):
			side = ks.substr(ks.length() - 2)
			base = ks.substr(0, ks.length() - 2)
		if base in ["hand", "foot", "head"]:
			stop[bmap[k]] = true
		elif SHAPE_W.has(base):
			var dir := torso_dir
			var nxt: String = SHAPE_NEXT.get(base, "")
			if nxt != "" and bmap.has(nxt + side):
				var d2: Vector3 = gpos.call(bmap[nxt + side]) - gpos.call(bmap[k])
				if d2.length() > 0.0001:
					dir = d2.normalized()
			region[bmap[k]] = [SHAPE_W[base][0], SHAPE_W[base][1], dir]
	if bmap.has("neck") and bmap.has("hips"):
		var chain := []
		var b := skel.get_bone_parent(bmap["neck"])
		while b >= 0 and b != bmap["hips"] and chain.size() < 12:
			chain.push_front(b)
			b = skel.get_bone_parent(b)
		for i in chain.size():
			var t := float(i + 1) / float(chain.size() + 1)
			region[chain[i]] = [0.32 * (1.0 - 0.45 * t), 0.06 + 0.18 * t, torso_dir]
	for b in skel.get_bone_count():
		# a bone takes the region of its nearest shaped ancestor (twist / muscle helpers included)
		var a := b
		var r = null
		while a >= 0:
			if stop.has(a):
				break
			if region.has(a):
				r = region[a]
				break
			a = skel.get_bone_parent(a)
		if r == null:
			continue
		var g := clampf(1.0 + fat * float(r[0]) + mus * float(r[1]), 0.55, 1.9)
		var local: Vector3 = skel.get_bone_global_rest(b).basis.inverse() * (r[2] as Vector3)
		var ax := local.abs().max_axis_index()
		var sc := Vector3(g, g, g)
		sc[ax] = 1.0
		out[skel.get_bone_name(b)] = sc
	return out




func _walk(d: String, out: Array) -> void:
	var da := DirAccess.open(d)
	if da == null:
		return
	for sd in da.get_directories():
		_walk(d.path_join(sd), out)
	for f in da.get_files():
		if f.ends_with(".glb"):
			out.append(d.path_join(f))


func _init() -> void:
	var root := "D:/studio refrence tool/exports/Dragons Dogma 2/Models/character/_kit"
	var files := []
	_walk(root, files)
	print("files ", files.size())
	var kits := {}
	var sets := {}
	for f in files:
		var p := Builder.dd2_piece(f)
		if p.is_empty():
			continue
		var sx: String = p.sex if p.sex != "" else "both"
		var k := sx + " " + String(p.slot)
		kits[k] = int(kits.get(k, 0)) + 1
		if p.set != "":
			sets[p.set] = true
	var ks := kits.keys()
	ks.sort()
	for k in ks:
		print("  ", k, ": ", kits[k])
	print("sets ", sets.size())
	for body in ["body/body_000_m/body_000_m.glb", "body/body_000_f/body_000_f.glb"]:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(root.path_join(body), st) != OK:
			print("load fail ", body)
			continue
		var scene := doc.generate_scene(st)
		var skel: Skeleton3D = null
		for s in scene.find_children("*", "Skeleton3D", true, false):
			if skel == null or s.get_bone_count() > skel.get_bone_count():
				skel = s
		print(body, " bones ", skel.get_bone_count())
		var bmap := Poses.map_skeleton(skel)
		var names := {}
		for k in bmap:
			names[k] = skel.get_bone_name(bmap[k])
		print("  map ", names)
		for pr in [["Fat", 1.0, 0.0], ["Muscle", 0.0, 1.0], ["Skinny", -0.85, -0.35]]:
			var sc := _shape_scales(skel, {"fat": pr[1], "muscle": pr[2]})
			var smp := []
			for nm in ["Spine_0", "Spine_1", "Spine_2", "L_UpperArm", "L_Forearm", "L_Thigh", "L_Shin", "Neck_0", "Hip"]:
				if sc.has(nm):
					smp.append("%s=%s" % [nm, sc[nm]])
			print("  ", pr[0], ": shaped bones ", sc.size(), " ", smp)
		# which mesh vertices are covered: count skin binds that get a scale
		var tot := 0
		var hit := 0
		var sc2 := _shape_scales(skel, {"fat": 1.0})
		for mi in scene.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			if g.skin:
				for i in g.skin.get_bind_count():
					tot += 1
					var nm := String(g.skin.get_bind_name(i))
					if nm == "":
						nm = skel.get_bone_name(g.skin.get_bind_bone(i))
					if sc2.has(nm):
						hit += 1
		print("  skin binds shaped ", hit, "/", tot)
		scene.free()
	quit()
