extends RefCounted
## Facial expressions and eye direction for whatever a model supports.
## Works with ARKit-style blend shapes (mouthSmileLeft, browInnerUp…), VRM presets
## (happy, angry, sad, surprised, blink…), common generic names (smile, frown, blink)
## and, when there are no mouth shapes, a jaw bone. Models with none of these just
## report that expressions aren't available.

## channel -> alias list, most specific first. Names are compared after _norm().
const CHANNELS := {
	"smile_l": ["mouthsmileleft", "mouthsmilel", "smileleft", "smilel", "mthsmilel", "mouthsmile", "smile", "happy", "joy", "fcl_mth_fun", "fun"],
	"smile_r": ["mouthsmileright", "mouthsmiler", "smileright", "smiler", "mthsmiler", "mouthsmile", "smile", "happy", "joy", "fcl_mth_fun", "fun"],
	"frown_l": ["mouthfrownleft", "mouthfrownl", "frownleft", "frownl", "mouthfrown", "frown", "sad", "sorrow"],
	"frown_r": ["mouthfrownright", "mouthfrownr", "frownright", "frownr", "mouthfrown", "frown", "sad", "sorrow"],
	"brow_inner_up": ["browinnerup", "browsinnerup", "innerbrowraise", "browsup", "browup", "browraise", "worried"],
	"brow_down_l": ["browdownleft", "browdownl", "browsdownl", "browdown", "browsdown", "browlower", "angry"],
	"brow_down_r": ["browdownright", "browdownr", "browsdownr", "browdown", "browsdown", "browlower", "angry"],
	"brow_outer_up_l": ["browouterupleft", "browouterupl", "browsouterupl", "browouterup", "surprised", "surprise"],
	"brow_outer_up_r": ["browouterupright", "browouterupr", "browsouterupr", "browouterup", "surprised", "surprise"],
	"eye_wide_l": ["eyewideleft", "eyewidel", "eyeswide", "eyewide", "eyeswiden", "surprised", "surprise"],
	"eye_wide_r": ["eyewideright", "eyewider", "eyeswide", "eyewide", "eyeswiden", "surprised", "surprise"],
	"squint_l": ["eyesquintleft", "eyesquintl", "cheeksquintleft", "squintl", "eyesquint", "squint"],
	"squint_r": ["eyesquintright", "eyesquintr", "cheeksquintright", "squintr", "eyesquint", "squint"],
	"blink_l": ["eyeblinkleft", "eyeblinkl", "blinkleft", "blinkl", "eyecloseleft", "eyeclosel", "eyesclosed", "blink", "eyeclose"],
	"blink_r": ["eyeblinkright", "eyeblinkr", "blinkright", "blinkr", "eyecloseright", "eyecloser", "eyesclosed", "blink", "eyeclose"],
	"jaw_open": ["jawopen", "mouthopen", "openmouth", "jawdrop", "aa", "a", "mthaa"],
	"funnel": ["mouthfunnel", "mouthpucker", "oh", "ou", "o"],
	"press": ["mouthpressleft", "mouthpress", "mouthclose", "lipspress", "lipsclosed"],
	"stretch": ["mouthstretchleft", "mouthstretch", "mouthwide", "ee", "e"],
	"upper_up": ["mouthupperupleft", "mouthupperup", "upperlipraise", "lipupperup"],
	"sneer_l": ["nosesneerleft", "nosesneerl", "nosesneer", "sneer", "disgust"],
	"sneer_r": ["nosesneerright", "nosesneerr", "nosesneer", "sneer", "disgust"],
	"cheek_puff": ["cheekpuff", "puff"],
	"relaxed": ["relaxed", "calm", "neutral"],
}

## expression -> {channel: weight}
const EXPRESSIONS := {
	"Neutral": {},
	"Soft smile": {"smile_l": 0.45, "smile_r": 0.45, "squint_l": 0.15, "squint_r": 0.15},
	"Big grin": {"smile_l": 1.0, "smile_r": 1.0, "squint_l": 0.4, "squint_r": 0.4, "jaw_open": 0.15, "stretch": 0.3},
	"Laughing": {"smile_l": 1.0, "smile_r": 1.0, "squint_l": 0.7, "squint_r": 0.7, "jaw_open": 0.55, "brow_inner_up": 0.2},
	"Smirk": {"smile_l": 0.7, "smile_r": 0.05, "squint_l": 0.25, "brow_down_r": 0.2},
	"Sly / seductive": {"smile_l": 0.35, "smile_r": 0.35, "blink_l": 0.35, "blink_r": 0.35, "brow_outer_up_l": 0.2},
	"Determined": {"brow_down_l": 0.6, "brow_down_r": 0.6, "press": 0.6, "squint_l": 0.3, "squint_r": 0.3},
	"Angry": {"brow_down_l": 1.0, "brow_down_r": 1.0, "squint_l": 0.5, "squint_r": 0.5, "sneer_l": 0.4, "sneer_r": 0.4, "press": 0.4},
	"Shouting / war cry": {"brow_down_l": 0.9, "brow_down_r": 0.9, "jaw_open": 0.9, "stretch": 0.5, "upper_up": 0.5, "sneer_l": 0.3, "sneer_r": 0.3},
	"Snarl": {"brow_down_l": 0.8, "brow_down_r": 0.8, "upper_up": 0.8, "sneer_l": 0.8, "sneer_r": 0.8, "jaw_open": 0.2},
	"Sad": {"frown_l": 0.7, "frown_r": 0.7, "brow_inner_up": 0.8, "blink_l": 0.2, "blink_r": 0.2},
	"Pleading": {"brow_inner_up": 1.0, "frown_l": 0.35, "frown_r": 0.35, "eye_wide_l": 0.3, "eye_wide_r": 0.3, "jaw_open": 0.12},
	"Crying out / pain": {"brow_inner_up": 0.9, "squint_l": 0.8, "squint_r": 0.8, "jaw_open": 0.5, "stretch": 0.6, "frown_l": 0.4, "frown_r": 0.4},
	"Fear": {"brow_inner_up": 1.0, "brow_outer_up_l": 0.6, "brow_outer_up_r": 0.6, "eye_wide_l": 1.0, "eye_wide_r": 1.0, "jaw_open": 0.3, "stretch": 0.5},
	"Surprise": {"brow_outer_up_l": 1.0, "brow_outer_up_r": 1.0, "brow_inner_up": 0.7, "eye_wide_l": 0.9, "eye_wide_r": 0.9, "jaw_open": 0.5, "funnel": 0.2},
	"Disgust": {"sneer_l": 1.0, "sneer_r": 1.0, "upper_up": 0.6, "brow_down_l": 0.5, "brow_down_r": 0.5, "frown_l": 0.3, "frown_r": 0.3},
	"Serene, eyes closed": {"blink_l": 1.0, "blink_r": 1.0, "smile_l": 0.2, "smile_r": 0.2, "relaxed": 0.5},
	"Ecstatic / rapture": {"blink_l": 0.6, "blink_r": 0.6, "brow_inner_up": 0.8, "jaw_open": 0.3, "smile_l": 0.2, "smile_r": 0.2},
	"Wink": {"blink_l": 1.0, "smile_l": 0.5, "smile_r": 0.4, "squint_l": 0.3},
	"Puffed cheeks": {"cheek_puff": 1.0},
}

const EXPRESSION_NAMES := ["Neutral", "Soft smile", "Big grin", "Laughing", "Smirk", "Sly / seductive", "Determined", "Angry",
	"Shouting / war cry", "Snarl", "Sad", "Pleading", "Crying out / pain", "Fear", "Surprise", "Disgust",
	"Serene, eyes closed", "Ecstatic / rapture", "Wink", "Puffed cheeks"]

## Eye look shapes (ARKit). The bone path is used when present.
const LOOK := {
	"l_in": ["eyelookinleft"], "l_out": ["eyelookoutleft"], "l_up": ["eyelookupleft"], "l_down": ["eyelookdownleft"],
	"r_in": ["eyelookinright"], "r_out": ["eyelookoutright"], "r_up": ["eyelookupright"], "r_down": ["eyelookdownright"],
}


static func _norm(s: String) -> String:
	var n := s.to_lower()
	if n.contains("."):
		n = n.get_slice(".", n.get_slice_count(".") - 1)
	var out := ""
	for ch in n:
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
	# strip common prefixes like "blendshape1", "bs", "fcl", "vrc"
	for prefix in ["blendshape1", "blendshape", "shapekey", "bs", "fclall", "fcl", "vrc"]:
		if out.begins_with(prefix) and out.length() > prefix.length() + 1:
			out = out.substr(prefix.length())
			break
	return out


static func _all_meshes(root: Node, out: Array) -> void:
	if root is MeshInstance3D and (root as MeshInstance3D).mesh != null:
		out.append(root)
	for c in root.get_children():
		_all_meshes(c, out)


static func _match(name: String, alias: String) -> bool:
	if alias.length() <= 2:
		return name == alias
	return name == alias or name.ends_with(alias)


## Scan a model. Returns {
##   "targets": {channel: [[MeshInstance3D, shape_index], ...]},
##   "look": {key: [[mesh, idx]...]}, "shapes": total_shape_count,
##   "jaw": bone index or -1, "eyes": [left_bone, right_bone] (-1 if missing), "skel": Skeleton3D }
static func scan(model_root: Node, skel: Skeleton3D) -> Dictionary:
	var meshes := []
	_all_meshes(model_root, meshes)
	var names := []   # [mesh, idx, normalized]
	var total := 0
	for mi in meshes:
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if not (mesh is ArrayMesh):
			continue
		var am := mesh as ArrayMesh
		for i in am.get_blend_shape_count():
			names.append([mi, i, _norm(String(am.get_blend_shape_name(i)))])
			total += 1
	var targets := {}
	for ch in CHANNELS:
		for alias in CHANNELS[ch]:
			var hits := []
			for e in names:
				if _match(e[2], alias):
					hits.append([e[0], e[1]])
			if not hits.is_empty():
				targets[ch] = hits
				break
	var look := {}
	for k in LOOK:
		for alias in LOOK[k]:
			var hits := []
			for e in names:
				if _match(e[2], alias):
					hits.append([e[0], e[1]])
			if not hits.is_empty():
				look[k] = hits
	var jaw := -1
	var eyes := [-1, -1]
	var bone_ch := {}
	if skel:
		var side_re := RegEx.new()
		side_re.compile("_([lrc])[0-9]+_")
		for b in skel.get_bone_count():
			var n := side_re.sub(skel.get_bone_name(b).to_lower() + "_", "_$1_", true).trim_suffix("_")
			if n.ends_with("_pt") or n.contains("slider") or n.contains("root") or n.contains("end") or n.contains("nub"):
				continue
			var side := ""
			if n.begins_with("l_") or n.contains("_l_") or n.contains("left") or n.ends_with("_l"):
				side = "l"
			elif n.begins_with("r_") or n.contains("_r_") or n.contains("right") or n.ends_with("_r"):
				side = "r"
			var ch := ""
			if n.contains("brow"):
				ch = "brow_" + (side if side != "" else "c")
			elif n.contains("mouthcorner") or n.contains("mouth_corner") or n.contains("lipcorner") or n.contains("lip_corner"):
				ch = "corner_" + side if side != "" else ""
			elif (n.contains("lid") or n.contains("blink")) and side != "":
				ch = "lid_" + side
			elif n.contains("upperlip") or n.contains("upper_lip") or n.contains("t_mouth") or n.contains("lipup") or n.contains("lip_up"):
				ch = "lip_up"
			elif n.contains("lowerlip") or n.contains("lower_lip") or n.contains("b_mouth") or n.contains("liplow") or n.contains("lip_low"):
				ch = "lip_lo"
			elif n.contains("cheek") and side != "":
				ch = "cheek_" + side
			if ch != "":
				if not bone_ch.has(ch):
					bone_ch[ch] = []
				bone_ch[ch].append(b)
		for b in skel.get_bone_count():
			var n := side_re.sub(skel.get_bone_name(b).to_lower() + "_", "_$1_", true).trim_suffix("_")
			if jaw < 0 and n.contains("jaw") and not n.contains("end") and not n.contains("nub"):
				jaw = b
			if n.contains("eye") and not (n.contains("lid") or n.contains("brow") or n.contains("lash") or n.contains("end") or n.contains("socket") or n.contains("target")):
				var side := ""
				if n.contains("left") or n.ends_with("_l") or n.ends_with(".l") or n.begins_with("l_") or n.contains("_l_"):
					side = "l"
				elif n.contains("right") or n.ends_with("_r") or n.ends_with(".r") or n.begins_with("r_") or n.contains("_r_"):
					side = "r"
				if side == "l" and eyes[0] < 0:
					eyes[0] = b
				elif side == "r" and eyes[1] < 0:
					eyes[1] = b
	var unit := 0.03
	if skel and eyes[0] >= 0 and eyes[1] >= 0:
		unit = maxf(skel.get_bone_global_rest(eyes[0]).origin.distance_to(skel.get_bone_global_rest(eyes[1]).origin), 0.001)
	elif skel and jaw >= 0:
		var hb := skel.get_bone_parent(jaw)
		if hb >= 0:
			unit = maxf(skel.get_bone_global_rest(jaw).origin.distance_to(skel.get_bone_global_rest(hb).origin) * 0.6, 0.001)
	return {"targets": targets, "look": look, "shapes": total, "jaw": jaw, "eyes": eyes, "skel": skel, "bone_ch": bone_ch, "unit": unit}


static func supports_expressions(info: Dictionary) -> bool:
	var bc: Dictionary = info.get("bone_ch", {})
	var face_bones := 0
	for k in ["brow_l", "brow_r", "brow_c", "corner_l", "corner_r", "lid_l", "lid_r"]:
		if bc.has(k):
			face_bones += 1
	if face_bones >= 2:
		return true
	var t: Dictionary = info.get("targets", {})
	# need something beyond a lone jaw/blink to count as "expressions"
	return t.size() >= 3 or (t.size() >= 1 and int(info.get("jaw", -1)) >= 0)


static func supports_jaw(info: Dictionary) -> bool:
	return info.get("targets", {}).has("jaw_open") or int(info.get("jaw", -1)) >= 0


static func supports_eyes(info: Dictionary) -> bool:
	var e: Array = info.get("eyes", [-1, -1])
	return e[0] >= 0 or e[1] >= 0 or not (info.get("look", {}) as Dictionary).is_empty()


static func _put(hits: Array, w: float, acc: Dictionary) -> void:
	for h in hits:
		var key: String = str((h[0] as Node).get_instance_id()) + ":" + str(h[1])
		acc[key] = [h[0], h[1], maxf(float(acc.get(key, [null, 0, 0.0])[2]), w)]


## Apply an expression (0..1 amount), extra jaw opening and eye look (degrees; +yaw = character's
## left, +pitch = up). Call after posing (the pose resets bones, including jaw and eyes).
## Weights for the "From photo" expression (set by the studio before apply()).
static var custom_spec := {}


static func apply(info: Dictionary, expr: String, amount: float, jaw_extra := 0.0, eye_yaw := 0.0, eye_pitch := 0.0, frame_skel := Basis()) -> void:
	var targets: Dictionary = info.get("targets", {})
	var acc := {}
	# clear everything we know about
	for ch in targets:
		_put(targets[ch], 0.0, acc)
	for k in info.get("look", {}):
		_put(info.look[k], 0.0, acc)
	var spec: Dictionary = custom_spec if expr == "From photo" else EXPRESSIONS.get(expr, {})
	for ch in spec:
		if targets.has(ch):
			_put(targets[ch], clampf(float(spec[ch]) * amount, 0.0, 1.0), acc)
	var jaw_w := clampf(float(spec.get("jaw_open", 0.0)) * amount + jaw_extra, 0.0, 1.0)
	if targets.has("jaw_open"):
		_put(targets["jaw_open"], jaw_w, acc)
	# eye look via shapes
	var lk: Dictionary = info.get("look", {})
	if not lk.is_empty():
		var yaw := clampf(eye_yaw / 30.0, -1, 1)
		var pit := clampf(eye_pitch / 25.0, -1, 1)
		# looking to the character's left: left eye looks out, right eye looks in
		if yaw > 0:
			if lk.has("l_out"): _put(lk.l_out, yaw, acc)
			if lk.has("r_in"): _put(lk.r_in, yaw, acc)
		elif yaw < 0:
			if lk.has("l_in"): _put(lk.l_in, -yaw, acc)
			if lk.has("r_out"): _put(lk.r_out, -yaw, acc)
		if pit > 0:
			if lk.has("l_up"): _put(lk.l_up, pit, acc)
			if lk.has("r_up"): _put(lk.r_up, pit, acc)
		elif pit < 0:
			if lk.has("l_down"): _put(lk.l_down, -pit, acc)
			if lk.has("r_down"): _put(lk.r_down, -pit, acc)
	for key in acc:
		var e: Array = acc[key]
		if is_instance_valid(e[0]):
			(e[0] as MeshInstance3D).set_blend_shape_value(e[1], e[2])
	# bones
	var skel: Skeleton3D = info.get("skel")
	if skel == null or not is_instance_valid(skel):
		return
	var left := frame_skel.x.normalized()
	var up := frame_skel.y.normalized()
	if left.length() < 0.5:
		left = Vector3.RIGHT
		up = Vector3.UP
	var bc: Dictionary = info.get("bone_ch", {})
	var jb: int = info.get("jaw", -1)
	# start face bones from rest so repeated calls don't add up
	var used := []
	if jb >= 0:
		used.append(jb)
	for eb in info.get("eyes", []):
		if int(eb) >= 0:
			used.append(int(eb))
	for k in bc:
		used.append_array(bc[k])
	for b in used:
		skel.set_bone_pose_rotation(b, skel.get_bone_rest(b).basis.get_rotation_quaternion())
		skel.set_bone_pose_position(b, skel.get_bone_rest(b).origin)
	if jb >= 0 and not targets.has("jaw_open") and jaw_w > 0.0:
		_rot(skel, jb, left, deg_to_rad(22.0 * jaw_w))
	if not bc.is_empty() and targets.size() < 3:
		var u: float = info.get("unit", 0.03)
		var w := func(ch: String) -> float: return clampf(float(spec.get(ch, 0.0)) * amount, 0.0, 1.5)
		var brow: float = (w.call("brow_inner_up") * 0.6 + (w.call("brow_outer_up_l") + w.call("brow_outer_up_r")) * 0.2) - (w.call("brow_down_l") + w.call("brow_down_r")) * 0.5
		for k in ["brow_l", "brow_r", "brow_c"]:
			for b in bc.get(k, []):
				var extra := 0.0
				if k == "brow_c":
					extra = float(w.call("brow_inner_up")) * 0.2 - (w.call("brow_down_l") + w.call("brow_down_r")) * 0.15
				_move(skel, b, up * u * 0.18 * (brow + extra))
		for sd in ["l", "r"]:
			var out := left * (1.0 if sd == "l" else -1.0)
			var sm: float = w.call("smile_" + sd)
			var fr: float = w.call("frown_" + sd)
			var st: float = float(w.call("stretch")) * 0.5
			for b in bc.get("corner_" + sd, []):
				_move(skel, b, (up * (sm - fr) * 0.12 + out * (sm * 0.08 + st * 0.08)) * u)
			for b in bc.get("lid_" + sd, []):
				_move(skel, b, -up * u * 0.1 * clampf(w.call("blink_" + sd) - w.call("eye_wide_" + sd) * 0.4, -0.5, 1.0))
			for b in bc.get("cheek_" + sd, []):
				_move(skel, b, up * u * 0.06 * (sm + w.call("squint_" + sd)))
		for b in bc.get("lip_up", []):
			_move(skel, b, up * u * 0.08 * (w.call("upper_up") + (w.call("sneer_l") + w.call("sneer_r")) * 0.5))
		for b in bc.get("lip_lo", []):
			_move(skel, b, -up * u * 0.05 * w.call("frown_l"))
	if lk.is_empty():
		for eb in info.get("eyes", []):
			if int(eb) >= 0:
				_rot(skel, eb, up, deg_to_rad(eye_yaw))
				_rot(skel, eb, left, deg_to_rad(-eye_pitch))


static func _rot(skel: Skeleton3D, b: int, axis: Vector3, angle: float) -> void:
	if absf(angle) < 0.00001:
		return
	var gb := skel.get_bone_global_pose(b)
	var new_g := Basis(axis.normalized(), angle) * gb.basis
	var par := skel.get_bone_parent(b)
	var pg := skel.get_bone_global_pose(par).basis if par >= 0 else Basis()
	skel.set_bone_pose_rotation(b, (pg.inverse() * new_g).get_rotation_quaternion())


static func _move(skel: Skeleton3D, b: int, delta_skel: Vector3) -> void:
	if delta_skel.length() < 0.0000001:
		return
	var par := skel.get_bone_parent(b)
	var pb := skel.get_bone_global_pose(par).basis if par >= 0 else Basis()
	skel.set_bone_pose_position(b, skel.get_bone_pose_position(b) + pb.inverse() * delta_skel)
