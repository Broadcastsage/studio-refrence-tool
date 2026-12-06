extends RefCounted
const PoseLibrary := preload("res://scripts/pose_library.gd")
## Rig-agnostic pose presets.
## Bones are found by name (pelvis/hips, spine, upper arm, forearm, thigh, calf...), then each
## limb segment is aimed along a target direction. Directions are in character space:
## +Y up, +Z the way the character faces, +X the character's LEFT.

const PARTS := ["hips", "spine", "chest", "neck", "head",
	"upper_arm_l", "lower_arm_l", "hand_l", "upper_arm_r", "lower_arm_r", "hand_r",
	"upper_leg_l", "lower_leg_l", "foot_l", "upper_leg_r", "lower_leg_r", "foot_r"]

const AIM_ORDER := ["spine", "chest", "neck",
	"upper_arm_l", "lower_arm_l", "upper_arm_r", "lower_arm_r",
	"upper_leg_l", "lower_leg_l", "upper_leg_r", "lower_leg_r"]

const PATTERNS := {
	"hips": "pelvis|hips?|hip_?root",
	"spine": "spine|abdomen|waist|torso|belly",
	"chest": "chest|ribcage|rib_?cage|thorax|upper_?body",
	"neck": "neck",
	"head": "head",
	"upper_arm": "upper_?arm|up_?arm|bicep|humerus|_arm_upper_",
	"lower_arm": "fore_?arm|lower_?arm|low_?arm|lo_?arm|elbow|radius|ulna|_arm_lower_",
	"hand": "hand|wrist|palm",
	"upper_leg": "thigh|upper_?leg|up_?leg|femur|_leg_upper_",
	"lower_leg": "calf|shin|lower_?leg|low_?leg|lo_?leg|knee|tibia|_leg_lower_",
	"foot": "foot|ankle",
}
const GENERIC := {"upper_arm": "_arm_", "lower_leg": "_leg_"}
const EXCLUDE := "_bind_[0-9]|fixup|fix_up|_fix_|jiggle|_jig|_grip|pedestal|_aim|_belt|_dyn|_phys|_sim|twist|roll|helper|_ik|ik_|pole|_end|end_|nub|_fk|ctrl|control|target|tip|finger|thumb|index|middle|ring|pinky|toe|_eye|_jaw|_brow|_lid|_lip|_tongue|_teeth|_ear|_nose|_cheek|_hair|attach|weapon|wep|handle|gun|prop|armor|pad|holster|clavicle|collar|shoulder|corrective|adjust|bend|scale|aux|mch|def_?twist|_dist|_prox"


static func _norm(name: String) -> String:
	var re := RegEx.new()
	re.compile("([a-z0-9])([A-Z])")
	var s := re.sub(name, "$1_$2", true).to_lower()
	var out := ""
	for ch in s:
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	return "_" + out + "_"


## Side/centre tokens with an index (mGear / Retro Studios naming: arm_L0_upper_jnt, spine_C0_0_jnt)
## read as plain _l_ / _r_ / _c_.
static func _side_tokens(n: String) -> String:
	var re := RegEx.new()
	re.compile("_([lrc])[0-9]+_")
	var out := n.replace("_lf_", "_l_").replace("_rt_", "_r_")   # Insomniac rigs: LF_uparm, RT_loleg
	for _i in 3:
		out = re.sub(out, "_$1_", true)
	return out


static func _side(n: String) -> String:
	n = _side_tokens(n)
	var toks := n.split("_", false)
	if n.contains("left") or toks.has("l"):
		return "l"
	if n.contains("right") or toks.has("r"):
		return "r"
	return ""


static func _strip_side(n: String) -> String:
	n = _side_tokens(n).replace("_leg_and_foot_", "_").replace("_c_", "_")
	return n.replace("left", "_").replace("right", "_").replace("_l_", "_").replace("_r_", "_")


static func _depth(skel: Skeleton3D, b: int) -> int:
	var d := 0
	var p := skel.get_bone_parent(b)
	while p >= 0:
		d += 1
		p = skel.get_bone_parent(p)
	return d


## Map semantic part -> bone index.
static func map_skeleton(skel: Skeleton3D) -> Dictionary:
	var ex := RegEx.new()
	ex.compile(EXCLUDE)
	var cand := {}  # key -> Array[[depth, bone]]
	var regs := {}
	for k in PATTERNS:
		var r := RegEx.new()
		r.compile(PATTERNS[k])
		regs[k] = r
	for b in skel.get_bone_count():
		var n := _norm(skel.get_bone_name(b))
		var side := _side(n)
		var core := _strip_side(n)
		if ex.search(core):
			continue
		var found := ""
		for k in ["hand", "foot", "lower_arm", "upper_arm", "upper_leg", "lower_leg", "hips", "chest", "spine", "head", "neck"]:
			if (regs[k] as RegEx).search(core):
				found = k
				break
		if found == "":
			for k in GENERIC:
				if core.contains(GENERIC[k]):
					found = k
					break
		for k in [found]:
			if k == "":
				break
			if true:
				var key: String = k
				if k in ["upper_arm", "lower_arm", "hand", "upper_leg", "lower_leg", "foot"]:
					if side == "":
						break
					key = k + "_" + side
				elif side != "":
					break
				if not cand.has(key):
					cand[key] = []
				cand[key].append([_depth(skel, b), b])
				break
	var m := {}
	for key in cand:
		var arr: Array = cand[key]
		arr.sort_custom(func(a, c) -> bool:
			if a[0] != c[0]:
				return a[0] < c[0]
			return skel.get_bone_name(a[1]).length() < skel.get_bone_name(c[1]).length())
		m[key] = arr[0][1]
	# Upper limbs are whatever the elbow/knee hangs from (skipping twist helpers). This copes with
	# rigs that call the upper arm "Shoulder" (BG3, Advanced Skeleton) or the thigh "Hip".
	for sd in ["l", "r"]:
		for pair in [["lower_arm_", "upper_arm_"], ["lower_leg_", "upper_leg_"]]:
			if m.has(pair[0] + sd):
				var par := skel.get_bone_parent(m[pair[0] + sd])
				while par >= 0 and _norm(skel.get_bone_name(par)).contains("twist"):
					par = skel.get_bone_parent(par)
				if par >= 0:
					m[pair[1] + sd] = par
	# Hips = the bone both thighs hang from.
	if m.has("upper_leg_l") and m.has("upper_leg_r"):
		var pl := skel.get_bone_parent(m["upper_leg_l"])
		if pl >= 0 and pl == skel.get_bone_parent(m["upper_leg_r"]):
			m["hips"] = pl
	# spine/chest: shallowest spine bone is "spine", deepest spine bone (or chest) is "chest"
	if cand.has("spine"):
		var arr: Array = cand["spine"]
		# Skip spine bones that sit nowhere near the torso: some exported game rigs leave a joint
		# whose bind position was never resolved at the origin (Metroid Prime 4's spine_01 sits on
		# the floor), and bending it would swing the whole upper body around the feet.
		var ok := arr.filter(func(e) -> bool: return _plausible_torso(skel, m, e[1]))
		if ok.is_empty():
			ok = arr
		m["spine"] = ok[0][1]
		if not m.has("chest") and ok.size() > 1:
			m["chest"] = ok[-1][1]
	if m.has("chest") and not _plausible_torso(skel, m, m["chest"]) and m.has("spine"):
		m["chest"] = m["spine"]
	_connect_roots(skel, m)
	var mir := _is_mirrored(skel, m)
	mirrored_rigs[skel.get_instance_id()] = mir
	if mir:
		# The rig's "_L" bones are on the character's RIGHT (mirrored export, e.g. Baldur's Gate 3 via
		# Divine): swap sides so left / right, the facing direction and retargeting match the body.
		var sw := {}
		for k in m:
			var ks := String(k)
			if ks.ends_with("_l"):
				sw[ks.substr(0, ks.length() - 2) + "_r"] = m[k]
			elif ks.ends_with("_r"):
				sw[ks.substr(0, ks.length() - 2) + "_l"] = m[k]
			else:
				sw[k] = m[k]
		m = sw
	return m


static var mirrored_rigs := {}   # skeleton instance id -> bool


## Feet point forward. If the toes point the opposite way to the facing implied by the left / right
## names (left × up), the names are mirrored relative to the mesh.
static func _is_mirrored(skel: Skeleton3D, m: Dictionary) -> bool:
	var lr := []
	for pair in [["upper_arm_l", "upper_arm_r"], ["upper_leg_l", "upper_leg_r"]]:
		if m.has(pair[0]) and m.has(pair[1]):
			lr = pair
			break
	if lr.is_empty():
		return false
	var left := skel.get_bone_global_rest(m[lr[0]]).origin - skel.get_bone_global_rest(m[lr[1]]).origin
	var up := Vector3.UP
	if m.has("head") and m.has("hips"):
		up = (skel.get_bone_global_rest(m["head"]).origin - skel.get_bone_global_rest(m["hips"]).origin).normalized()
	left = left - up * left.dot(up)
	if left.length() < 0.0001:
		return false
	var fwd := left.normalized().cross(up)
	var votes := 0.0
	for k in ["foot_l", "foot_r"]:
		if not m.has(k):
			continue
		var fb: int = m[k]
		var fp := skel.get_bone_global_rest(fb).origin
		var best := Vector3.ZERO
		var toe_named := false
		for c in skel.get_bone_children(fb):
			var cn := skel.get_bone_name(c).to_lower()
			if cn.contains("heel") or cn.contains("twist"):
				continue
			var is_toe := cn.contains("toe") or cn.contains("ball")
			var d := skel.get_bone_global_rest(c).origin - fp
			d = d - up * d.dot(up)
			if (is_toe and not toe_named) or (is_toe == toe_named and d.length() > best.length()):
				best = d
				toe_named = toe_named or is_toe
		if best.length() > 0.01:
			votes += best.normalized().dot(fwd)
	return votes < -0.6


## A torso bone must lie between the hips and the head (within 75% of that distance of the hips).
static func _plausible_torso(skel: Skeleton3D, m: Dictionary, b: int) -> bool:
	if not m.has("hips"):
		return true
	var top: int = m.get("head", m.get("neck", -1))
	if top < 0:
		return true
	var hp := skel.get_bone_global_rest(m["hips"]).origin
	var span := skel.get_bone_global_rest(top).origin.distance_to(hp)
	if span < 0.0001:
		return true
	return skel.get_bone_global_rest(b).origin.distance_to(hp) <= span * 0.75


static func _root_of(skel: Skeleton3D, b: int) -> int:
	var guard := 0
	while skel.get_bone_parent(b) >= 0 and guard < 512:
		b = skel.get_bone_parent(b)
		guard += 1
	return b


## Some exported rigs (Metroid Prime 4's) come in pieces: the legs hang from one root and the
## spine from another, so moving the hips would leave the torso behind. Hang the spine's root
## from the hips, keeping every bone's rest exactly where it was. Idempotent.
static func _connect_roots(skel: Skeleton3D, m: Dictionary) -> void:
	if not (m.has("hips") and m.has("spine")):
		return
	var hips: int = m["hips"]
	# hips must be an ancestor of the spine; otherwise hang the spine's branch (the ancestor of
	# the spine just below where it meets the hips' chain, or its root) from the hips.
	var hips_chain := {}
	var c := hips
	while c >= 0:
		hips_chain[c] = true
		c = skel.get_bone_parent(c)
	var rs: int = m["spine"]
	var guard := 0
	while skel.get_bone_parent(rs) >= 0 and not hips_chain.has(skel.get_bone_parent(rs)) and guard < 512:
		rs = skel.get_bone_parent(rs)
		guard += 1
	if hips_chain.has(rs) or rs == hips or skel.get_bone_parent(rs) == hips:
		return
	var g := skel.get_bone_global_rest(rs)
	var hg := skel.get_bone_global_rest(hips)
	skel.set_bone_parent(rs, hips)
	var local := hg.affine_inverse() * g
	skel.set_bone_rest(rs, local)
	skel.set_bone_pose_position(rs, local.origin)
	skel.set_bone_pose_rotation(rs, local.basis.get_rotation_quaternion())
	skel.set_bone_pose_scale(rs, local.basis.get_scale())


static func child_of(key: String, m: Dictionary) -> String:
	var chains := {
		"spine": ["chest", "neck", "head"], "chest": ["neck", "head"], "neck": ["head"],
		"upper_arm_l": ["lower_arm_l"], "lower_arm_l": ["hand_l"],
		"upper_arm_r": ["lower_arm_r"], "lower_arm_r": ["hand_r"],
		"upper_leg_l": ["lower_leg_l"], "lower_leg_l": ["foot_l"],
		"upper_leg_r": ["lower_leg_r"], "lower_leg_r": ["foot_r"],
	}
	for c in chains.get(key, []):
		if m.has(c) and m[c] != m[key]:
			return c
	return ""


## Character frame in holder space: columns = (left, up, forward).
static func char_frame(skel: Skeleton3D, m: Dictionary, holder: Node3D) -> Basis:
	var rel := holder.global_transform.affine_inverse() * skel.global_transform
	for pair in [["upper_arm_l", "upper_arm_r"], ["upper_leg_l", "upper_leg_r"], ["hand_l", "hand_r"], ["foot_l", "foot_r"]]:
		if m.has(pair[0]) and m.has(pair[1]):
			var lp: Vector3 = rel * skel.get_bone_global_rest(m[pair[0]]).origin
			var rp: Vector3 = rel * skel.get_bone_global_rest(m[pair[1]]).origin
			var left := (lp - rp)
			left.y = 0.0
			if left.length() > 0.0001:
				left = left.normalized()
				var fwd := left.cross(Vector3.UP).normalized()
				return Basis(left, Vector3.UP, fwd)
	return Basis.IDENTITY


## True when the rig faces -Z (its left side is on -X).
static func faces_back(skel: Skeleton3D, m: Dictionary, holder: Node3D) -> bool:
	var rel := holder.global_transform.affine_inverse() * skel.global_transform
	for pair in [["upper_arm_l", "upper_arm_r"], ["upper_leg_l", "upper_leg_r"], ["hand_l", "hand_r"]]:
		if m.has(pair[0]) and m.has(pair[1]):
			var lx: float = (rel * skel.get_bone_global_rest(m[pair[0]]).origin).x
			var rx: float = (rel * skel.get_bone_global_rest(m[pair[1]]).origin).x
			if absf(lx - rx) > 0.0001:
				return lx < rx
	return false


static func _ground_points(skel: Skeleton3D, m: Dictionary) -> Array:
	var pts := []
	for k in ["lower_leg_l", "lower_leg_r", "foot_l", "foot_r"]:
		if m.has(k):
			pts.append(m[k])
			if k.begins_with("foot"):
				for c in skel.get_bone_children(m[k]):
					pts.append(c)
	return pts


static func _min_y(skel: Skeleton3D, rel: Transform3D, bones: Array) -> float:
	var y := INF
	for b in bones:
		y = minf(y, (rel * skel.get_bone_global_pose(b).origin).y)
	return y


# =========================================================================
# Pose engine v2
#  Pose dictionary keys (character space: +Y up, +Z facing, +X the character's LEFT):
#   <segment>: Vector3          aim direction for spine, chest, neck, upper/lower arm/leg (_l/_r)
#   hips_turn / hips_tilt / hips_pitch, chest_turn / chest_tilt / chest_pitch,
#   head_turn / head_nod / head_tilt : degrees  (turn + = toward character's left, nod/pitch + = forward/down,
#                                                 tilt + = toward the left shoulder)
#   palm_l / palm_r: Vector3     direction the palm should face (needs finger bones)
#   hand_l / hand_r: String      hand preset name (see HANDS)
# =========================================================================

const FINGERS := ["thumb", "index", "middle", "ring", "pinky"]

## Finger curl per joint in degrees [joint1, joint2, joint3] and spread (degrees).
const HANDS := {
	"relaxed": {"thumb": [8, 10, 5], "index": [14, 18, 12], "middle": [18, 24, 14], "ring": [24, 28, 18], "pinky": [30, 30, 20], "spread": 2},
	"open": {"thumb": [0, 0, 0], "index": [2, 2, 2], "middle": [2, 2, 2], "ring": [3, 3, 2], "pinky": [3, 3, 2], "spread": 10},
	"flat": {"thumb": [0, 0, 0], "index": [0, 0, 0], "middle": [0, 0, 0], "ring": [0, 0, 0], "pinky": [0, 0, 0], "spread": 0},
	"fist": {"thumb": [35, 40, 35], "index": [85, 100, 70], "middle": [88, 100, 70], "ring": [90, 100, 70], "pinky": [92, 100, 70], "spread": -2},
	"grip": {"thumb": [30, 30, 20], "index": [55, 65, 35], "middle": [62, 70, 38], "ring": [68, 72, 40], "pinky": [72, 72, 40], "spread": -2},
	"point": {"thumb": [35, 35, 25], "index": [0, 0, 0], "middle": [85, 100, 70], "ring": [88, 100, 70], "pinky": [90, 100, 70], "spread": 0},
	"claw": {"thumb": [20, 35, 35], "index": [15, 70, 70], "middle": [15, 72, 72], "ring": [18, 72, 72], "pinky": [20, 72, 72], "spread": 14},
	"pinch": {"thumb": [30, 30, 25], "index": [40, 60, 40], "middle": [12, 15, 10], "ring": [18, 20, 12], "pinky": [22, 22, 14], "spread": 6},
	"blessing": {"thumb": [40, 40, 30], "index": [0, 0, 0], "middle": [0, 0, 0], "ring": [85, 100, 70], "pinky": [88, 100, 70], "spread": 0},
	"cupped": {"thumb": [10, 10, 5], "index": [22, 18, 10], "middle": [24, 20, 10], "ring": [26, 22, 12], "pinky": [30, 24, 12], "spread": -3},
	"tense": {"thumb": [15, 20, 15], "index": [30, 55, 45], "middle": [32, 58, 46], "ring": [34, 60, 48], "pinky": [36, 60, 48], "spread": 12},
}
const HAND_NAMES := ["relaxed", "open", "flat", "fist", "grip", "point", "claw", "pinch", "blessing", "cupped", "tense"]


## {"l": {"thumb": [b1,b2,b3], ...}, "r": {...}}
static func map_fingers(skel: Skeleton3D) -> Dictionary:
	var out := _map_fingers_raw(skel)
	if not mirrored_rigs.has(skel.get_instance_id()):
		map_skeleton(skel)
	if mirrored_rigs.get(skel.get_instance_id(), false):
		return {"l": out.r, "r": out.l}
	return out


static func _map_fingers_raw(skel: Skeleton3D) -> Dictionary:
	var out := {"l": {}, "r": {}}
	var cand := {}
	for b in skel.get_bone_count():
		var n := _norm(skel.get_bone_name(b))
		if n.contains("end") or n.contains("nub") or n.contains("tip") or n.contains("twist") or n.contains("meta") or n.contains("toe"):
			continue
		var side := _side(n)
		if side == "":
			continue
		var core := _strip_side(n)
		for f in FINGERS:
			if core.contains(f) or (f == "pinky" and core.contains("little")):
				var key: String = side + "/" + f
				if not cand.has(key):
					cand[key] = []
				cand[key].append(b)
				break
	# Numbered fingers (3ds Max / Unreal-biped style, e.g. Smite: l_finger0 = thumb ... l_finger4 = pinky;
	# a second digit is the joint: l_finger1, l_finger11, l_finger12).
	var numbered := {}
	for b in skel.get_bone_count():
		var raw := skel.get_bone_name(b).to_lower()
		var n := _norm(raw)
		var side := _side(n)
		if side == "" or n.contains("end") or n.contains("nub") or n.contains("tip"):
			continue
		var at := raw.find("finger")
		if at < 0:
			continue
		var digits := ""
		var k := at + 6
		while k < raw.length() and raw[k] >= "0" and raw[k] <= "9":
			digits += raw[k]
			k += 1
		if digits == "" or digits.length() > 2:
			continue
		var fi := int(digits[0])
		if fi > 4:
			continue
		var key: String = side + "/" + FINGERS[fi]
		if not numbered.has(key):
			numbered[key] = []
		numbered[key].append(b)
	# finger_<side><n>_<joint> (Metroid Prime 4 / mGear): n = 0 index ... 3 pinky; the thumb is named.
	var mg := RegEx.new()
	mg.compile("finger_([lr])([0-3])_[0-9]+")
	for b in skel.get_bone_count():
		var raw := skel.get_bone_name(b).to_lower()
		var hit := mg.search(raw)
		if hit == null:
			continue
		var key: String = hit.get_string(1) + "/" + FINGERS[int(hit.get_string(2)) + 1]
		if not numbered.has(key):
			numbered[key] = []
		if not (numbered[key] as Array).has(b):
			numbered[key].append(b)
	# Arc System Works (Marvel Tokon, Guilty Gear, DBFZ): GD_fng_<a..e><joint>_<L|R>, a = thumb ... e = pinky
	var asw := RegEx.new()
	asw.compile("fng_([a-e])([1-3])_([lr])$")
	for b in skel.get_bone_count():
		var hit := asw.search(skel.get_bone_name(b).to_lower())
		if hit == null:
			continue
		var key: String = hit.get_string(3) + "/" + FINGERS["abcde".find(hit.get_string(1))]
		if not numbered.has(key):
			numbered[key] = []
		numbered[key].append(b)
	for key in numbered:
		if not cand.has(key):
			cand[key] = numbered[key]
	for key in cand:
		var arr: Array = cand[key]
		arr.sort_custom(func(a, c) -> bool: return _depth(skel, a) < _depth(skel, c))
		# Drop palm (metacarpal "0") bones and keep a parent->child chain of up to 3.
		var chain := []
		var helpers := ["bulge", "half", "mcp", "pip", "dip", "palm", "side", "inn", "slide", "corrective", "_in_", "_out_"]
		var dig := RegEx.create_from_string("[0-9]+")
		for b in arr:
			var nm := skel.get_bone_name(b)
			var lnm := nm.to_lower() + "_"
			var helper := false
			for h in helpers:
				if lnm.contains(h):
					helper = true
			if helper:
				continue   # Unreal 5 rigs' deformation helpers (index_01_bulge_r, index_02_pip_r …)
			var dm := dig.search(nm)
			if dm != null and int(dm.get_string()) == 0 and arr.size() > 3 and chain.is_empty():
				continue
			if chain.is_empty() or skel.get_bone_parent(b) == chain[-1]:
				chain.append(b)
			if chain.size() == 3:
				break
		var parts: PackedStringArray = (key as String).split("/")
		out[parts[0]][parts[1]] = chain
	return out


static func has_fingers(fm: Dictionary, side: String) -> bool:
	var f: Dictionary = fm.get(side, {})
	return f.has("index") and f.has("pinky") and f.has("middle")


static func _rotate_global(skel: Skeleton3D, b: int, axis: Vector3, angle: float) -> void:
	if axis.length() < 0.000001 or absf(angle) < 0.000001:
		return
	var gb := skel.get_bone_global_pose(b)
	var new_g := Basis(axis.normalized(), angle) * gb.basis
	var par := skel.get_bone_parent(b)
	var pg := skel.get_bone_global_pose(par).basis if par >= 0 else Basis()
	skel.set_bone_pose_rotation(b, (pg.inverse() * new_g).get_rotation_quaternion())


static func _pos(skel: Skeleton3D, b: int) -> Vector3:
	return skel.get_bone_global_pose(b).origin


static func _aim(skel: Skeleton3D, b: int, c: int, tgt: Vector3) -> void:
	var cur := _pos(skel, c) - _pos(skel, b)
	if cur.length() < 0.000001 or tgt.length() < 0.000001:
		return
	var q := Quaternion(cur.normalized(), tgt.normalized())
	var gb := skel.get_bone_global_pose(b)
	var new_g := Basis(q) * gb.basis
	var par := skel.get_bone_parent(b)
	var pg := skel.get_bone_global_pose(par).basis if par >= 0 else Basis()
	skel.set_bone_pose_rotation(b, (pg.inverse() * new_g).get_rotation_quaternion())


## Palm normal (skeleton space) from finger knuckles; ZERO if unknown.
static func palm_normal(skel: Skeleton3D, m: Dictionary, fm: Dictionary, side: String) -> Vector3:
	if not has_fingers(fm, side) or not m.has("hand_" + side):
		return Vector3.ZERO
	var f: Dictionary = fm[side]
	for need in ["index", "pinky", "middle"]:
		if not f.has(need) or (f[need] as Array).is_empty():
			return Vector3.ZERO
	var hand := _pos(skel, m["hand_" + side])
	var idx := _pos(skel, f.index[0])
	var pnk := _pos(skel, f.pinky[0])
	var mid := _pos(skel, f.middle[0])
	var fwd := (mid - hand).normalized()
	var across := (pnk - idx).normalized()
	var n := fwd.cross(across) if side == "r" else across.cross(fwd)
	return n.normalized()


static func apply_hand(skel: Skeleton3D, m: Dictionary, fm: Dictionary, side: String, preset: String, amount := 1.0) -> bool:
	if not has_fingers(fm, side) or not HANDS.has(preset):
		return false
	var spec: Dictionary = HANDS[preset]
	var f: Dictionary = fm[side]
	# reset fingers first
	for fname in f:
		for b in f[fname]:
			skel.reset_bone_pose(b)
	var n := palm_normal(skel, m, fm, side)
	if n == Vector3.ZERO:
		return false
	var mid_k := _pos(skel, f.middle[0])
	for fname in FINGERS:
		if not f.has(fname):
			continue
		var chain: Array = f[fname]
		var angles: Array = spec.get(fname, [0, 0, 0])
		# spread (rotate the first joint about the palm normal, away from the middle finger)
		if fname != "middle" and fname != "thumb" and chain.size() >= 2:
			var d := (_pos(skel, chain[1]) - _pos(skel, chain[0])).normalized()
			var side_dir := _pos(skel, chain[0]) - mid_k
			var s := 1.0 if n.cross(d).dot(side_dir) >= 0 else -1.0
			var w: float = {"index": 0.6, "ring": 0.6, "pinky": 1.2}.get(fname, 0.0)
			_rotate_global(skel, chain[0], n, deg_to_rad(float(spec.get("spread", 0)) * w * s * amount))
		for j in chain.size():
			var b: int = chain[j]
			var nxt: int = chain[j + 1] if j + 1 < chain.size() else -1
			var d2: Vector3
			if nxt >= 0:
				d2 = _pos(skel, nxt) - _pos(skel, b)
			else:
				var par := skel.get_bone_parent(b)
				d2 = _pos(skel, b) - _pos(skel, par)
			var axis := d2.normalized().cross(n)
			_rotate_global(skel, b, axis, deg_to_rad(float(angles[mini(j, angles.size() - 1)]) * amount))
	return true


## Roll the forearm so the palm faces `target` (skeleton space).
static func _face_palm(skel: Skeleton3D, m: Dictionary, fm: Dictionary, side: String, target: Vector3) -> void:
	var la := "lower_arm_" + side
	var hk := "hand_" + side
	if not m.has(la) or not m.has(hk):
		return
	var n := palm_normal(skel, m, fm, side)
	if n == Vector3.ZERO:
		return
	var axis := (_pos(skel, m[hk]) - _pos(skel, m[la])).normalized()
	var np := n - axis * n.dot(axis)
	var tp := target.normalized() - axis * target.normalized().dot(axis)
	if np.length() < 0.01 or tp.length() < 0.01:
		return
	np = np.normalized()
	tp = tp.normalized()
	var ang := atan2(np.cross(tp).dot(axis), np.dot(tp))
	_rotate_global(skel, m[la], axis, ang)


# ---- body bulk & self-collision -------------------------------------------

const SEGS := [["torso_low", "hips", "spine"], ["torso_mid", "spine", "chest"], ["torso_high", "chest", "neck"],
	["upper_arm_l", "upper_arm_l", "lower_arm_l"], ["lower_arm_l", "lower_arm_l", "hand_l"],
	["upper_arm_r", "upper_arm_r", "lower_arm_r"], ["lower_arm_r", "lower_arm_r", "hand_r"],
	["upper_leg_l", "upper_leg_l", "lower_leg_l"], ["lower_leg_l", "lower_leg_l", "foot_l"],
	["upper_leg_r", "upper_leg_r", "lower_leg_r"], ["lower_leg_r", "lower_leg_r", "foot_r"]]


## Estimate how thick each body segment is from the model's meshes. Returns {segment name: radius}.
static func estimate_radii(skel: Skeleton3D, m: Dictionary, model_root: Node) -> Dictionary:
	var owner_seg := {}   # bone -> segment name (walking up through helper bones)
	var seg_bone := {}
	for s in SEGS:
		if m.has(s[1]):
			seg_bone[s[0]] = [m[s[1]], m.get(s[2], -1)]
			owner_seg[m[s[1]]] = s[0]
	if m.has("head"):
		owner_seg[m["head"]] = "head"
		seg_bone["head"] = [m["head"], -1]
	for sd in ["l", "r"]:
		if m.has("hand_" + sd):
			owner_seg[m["hand_" + sd]] = "_ignore"
		if m.has("foot_" + sd):
			owner_seg[m["foot_" + sd]] = "_ignore"
	var resolve := func(b: int) -> String:
		var x := b
		while x >= 0:
			if owner_seg.has(x):
				return owner_seg[x]
			x = skel.get_bone_parent(x)
		return ""
	var dists := {}
	var budget := 60000
	for mi in model_root.find_children("*", "MeshInstance3D", true, false):
		var node := mi as MeshInstance3D
		if node.mesh == null or not node.is_visible_in_tree():
			continue
		var skin := node.skin
		var att_bone := -1
		# skinned to some other skeleton (a head or hair with its own rig, carried on a bone): skip
		if skin != null and node.get_node_or_null(node.skeleton) != skel:
			continue
		if skin == null:
			var p := node.get_parent()
			if p is BoneAttachment3D and (p as BoneAttachment3D).get_parent() == skel:
				att_bone = (p as BoneAttachment3D).bone_idx
			else:
				continue
		for si in node.mesh.get_surface_count():
			var arrays := node.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if verts.is_empty():
				continue
			var stride := maxi(1, verts.size() / maxi(1, budget / 8))
			if att_bone >= 0:
				var seg: String = resolve.call(att_bone)
				if seg == "" or seg == "_ignore":
					continue
				for vi in range(0, verts.size(), stride):
					var v := node.transform * verts[vi]
					_push_dist(dists, seg, _seg_dist(skel, seg_bone[seg], skel.get_bone_global_pose(att_bone) * v))
				continue
			var bones = arrays[Mesh.ARRAY_BONES]
			var weights = arrays[Mesh.ARRAY_WEIGHTS]
			if bones == null or weights == null or (bones as PackedInt32Array).is_empty():
				continue
			var per := (bones as PackedInt32Array).size() / verts.size()
			for vi in range(0, verts.size(), stride):
				var best := 0
				var bw := -1.0
				for k in per:
					var w: float = weights[vi * per + k]
					if w > bw:
						bw = w
						best = bones[vi * per + k]
				var bind_bone := -1
				if best < skin.get_bind_count():
					var bn := skin.get_bind_name(best)
					bind_bone = skel.find_bone(bn) if bn != "" else skin.get_bind_bone(best)
				if bind_bone < 0 or bind_bone >= skel.get_bone_count():
					continue
				var seg: String = resolve.call(bind_bone)
				if seg == "" or seg == "_ignore":
					continue
				# mesh space -> skeleton rest space
				var rest_pos := skel.get_bone_global_rest(bind_bone) * (skin.get_bind_pose(best) * verts[vi])
				_push_dist(dists, seg, _seg_dist_rest(skel, seg_bone[seg], rest_pos))
	var out := {}
	for seg in dists:
		var arr: Array = dists[seg]
		arr.sort()
		out[seg] = arr[int(arr.size() * 0.7)]
	# Cap each radius by body proportions. Skirts, capes, wings and floating effects get skinned
	# to the hips/spine/arms, and without a cap they made "Fit to body" think the torso was huge
	# and shove the arms out sideways (a Smite Nox skirt read as a 68 cm-wide waist).
	if m.has("hips") and (m.has("head") or m.has("neck")):
		var t := skel.get_bone_global_rest(m["hips"]).origin.distance_to(skel.get_bone_global_rest(m.get("head", m.get("neck"))).origin)
		if t > 0.0:
			var caps := {"torso_low": 0.22, "torso_mid": 0.24, "torso_high": 0.26, "head": 0.25,
				"upper_arm_l": 0.13, "upper_arm_r": 0.13, "lower_arm_l": 0.11, "lower_arm_r": 0.11,
				"upper_leg_l": 0.19, "upper_leg_r": 0.19, "lower_leg_l": 0.15, "lower_leg_r": 0.15}
			for seg in out:
				if caps.has(seg):
					out[seg] = minf(float(out[seg]), t * float(caps[seg]))
	return out


static func _push_dist(d: Dictionary, seg: String, v: float) -> void:
	if not d.has(seg):
		d[seg] = []
	if (d[seg] as Array).size() < 4000:
		d[seg].append(v)


static func _seg_dist(skel: Skeleton3D, bb: Array, p: Vector3) -> float:
	var a := _pos(skel, bb[0])
	var b := _pos(skel, bb[1]) if bb[1] >= 0 else a
	return _point_seg(p, a, b).distance_to(p)


static func _seg_dist_rest(skel: Skeleton3D, bb: Array, p: Vector3) -> float:
	var a := skel.get_bone_global_rest(bb[0]).origin
	var b := skel.get_bone_global_rest(bb[1]).origin if bb[1] >= 0 else a
	return _point_seg(p, a, b).distance_to(p)


static func _point_seg(p: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-10:
		return a
	return a + ab * clampf((p - a).dot(ab) / l2, 0.0, 1.0)


## Closest points between segments p1-q1 and p2-q2 -> [c1, c2, s, t]
static func _seg_seg(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3) -> Array:
	var d1 := q1 - p1
	var d2 := q2 - p2
	var r := p1 - p2
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(r)
	var s := 0.0
	var t := 0.0
	if a <= 1e-9 and e <= 1e-9:
		return [p1, p2, 0.0, 0.0]
	if a <= 1e-9:
		t = clampf(f / e, 0.0, 1.0)
	else:
		var c := d1.dot(r)
		if e <= 1e-9:
			s = clampf(-c / a, 0.0, 1.0)
		else:
			var b := d1.dot(d2)
			var denom := a * e - b * b
			s = clampf((b * f - c * e) / denom, 0.0, 1.0) if denom != 0.0 else 0.0
			t = (b * s + f) / e
			if t < 0.0:
				t = 0.0
				s = clampf(-c / a, 0.0, 1.0)
			elif t > 1.0:
				t = 1.0
				s = clampf((b - c) / a, 0.0, 1.0)
	return [p1 + d1 * s, p2 + d2 * t, s, t]


static func _seg_pts(skel: Skeleton3D, m: Dictionary, s: Array) -> Array:
	if not m.has(s[1]):
		return []
	var a := _pos(skel, m[s[1]])
	var b := _pos(skel, m[s[2]]) if m.has(s[2]) else a
	return [a, b]


## Push limbs out of the body (and apart) using capsule tests. radii: {segment: radius}
static func resolve_collisions(skel: Skeleton3D, m: Dictionary, radii: Dictionary, frame_skel: Basis) -> int:
	if radii.is_empty():
		return 0
	var segs := {}
	for s in SEGS:
		segs[s[0]] = s
	var torso := ["torso_low", "torso_mid", "torso_high"]
	# [moving segment, obstacle segment, share]  share 1 = moving segment moves fully, 0.5 = both move
	var pairs := []
	for sd in ["l", "r"]:
		for t in torso:
			pairs.append(["upper_arm_" + sd, t, 1.0])
			pairs.append(["lower_arm_" + sd, t, 1.0])
		pairs.append(["lower_arm_" + sd, "upper_leg_l", 1.0])
		pairs.append(["lower_arm_" + sd, "upper_leg_r", 1.0])
	pairs.append(["lower_arm_l", "lower_arm_r", 0.5])
	pairs.append(["upper_leg_l", "upper_leg_r", 0.5])
	pairs.append(["lower_leg_l", "lower_leg_r", 0.5])
	pairs.append(["lower_leg_l", "upper_leg_r", 1.0])
	pairs.append(["lower_leg_r", "upper_leg_l", 1.0])
	var moved := 0
	for it in 10:
		var any := false
		for pr in pairs:
			var a: String = pr[0]
			var o: String = pr[1]
			if not radii.has(a) or not radii.has(o) or not segs.has(a) or not segs.has(o):
				continue
			var pa := _seg_pts(skel, m, segs[a])
			var po := _seg_pts(skel, m, segs[o])
			if pa.is_empty() or po.is_empty():
				continue
			var cl := _seg_seg(pa[0], pa[1], po[0], po[1])
			# Contact right at a limb's root (shoulder against the chest, hip against hip) is how
			# joints are built; rotating can't clear it and only flung arms up (Smite rigs put the
			# shoulder joint well inside the torso capsule).
			if float(cl[2]) < 0.3 and (a.begins_with("upper_") or float(cl[3]) < 0.3):
				continue
			var gap: Vector3 = cl[0] - cl[1]
			var dist := gap.length()
			var need: float = (radii[a] + radii[o]) * 0.92 - dist
			if need <= 0.002:
				continue
			var n: Vector3 = gap / dist if dist > 1e-5 else frame_skel.x * (1.0 if a.ends_with("_l") else -1.0)
			var jobs := [[a, pa, cl[2], n, need * float(pr[2])]]
			if float(pr[2]) < 1.0:
				jobs.append([o, po, cl[3], -n, need * (1.0 - float(pr[2]))])
			for jb in jobs:
				var sname: String = jb[0]
				var pts: Array = jb[1]
				var seg_len: float = (pts[1] - pts[0]).length()
				if seg_len < 1e-4:
					continue
				var lever: float = maxf(float(jb[2]) * seg_len, 0.35 * seg_len)
				var dir: Vector3 = (pts[1] - pts[0]) / seg_len
				var axis: Vector3 = dir.cross(jb[3])
				var ang := minf(atan2(float(jb[4]) + 0.003, lever), deg_to_rad(12))
				_rotate_global(skel, m[segs[sname][1]], axis, ang)
				moved += 1
			any = true
		if not any:
			break
	return moved


## Main entry. opts: {mirror: bool, radii: Dictionary, fit: bool, fingers: Dictionary}
static func apply(skel: Skeleton3D, m: Dictionary, pose: Dictionary, holder: Node3D, mirror = false, opts := {}) -> int:
	if mirror is Dictionary:
		opts = mirror
		mirror = opts.get("mirror", false)
	if not opts.get("keep", false):   # "keep": build on the pose the skeleton already has
		skel.reset_bone_poses()
	var rel := holder.global_transform.affine_inverse() * skel.global_transform
	var rel_basis := rel.basis.orthonormalized()
	var frame := char_frame(skel, m, holder)
	var fs := rel_basis.inverse() * frame   # character frame in skeleton space
	var left := fs.x.normalized()
	var up := fs.y.normalized()
	var fwd := fs.z.normalized()
	var ground := _ground_points(skel, m)
	var rest_min := _min_y(skel, rel, ground) if ground.size() > 0 else 0.0
	var p := mirror_pose(pose) if mirror else pose
	var done := 0
	# 1. pelvis
	if m.has("hips"):
		_rotate_global(skel, m["hips"], up, deg_to_rad(float(p.get("hips_turn", 0))))
		_rotate_global(skel, m["hips"], fwd, -deg_to_rad(float(p.get("hips_tilt", 0))))
		_rotate_global(skel, m["hips"], left, deg_to_rad(float(p.get("hips_pitch", 0))))
	# 2. aims
	for key in AIM_ORDER:
		if not p.has(key) or not m.has(key):
			continue
		var ck := child_of(key, m)
		if ck == "":
			continue
		var d: Vector3 = p[key]
		_aim(skel, m[key], m[ck], fs * d)
		done += 1
	# 3. torso & head turns
	var chest_bone: int = m.get("chest", m.get("spine", -1))
	if chest_bone >= 0:
		_rotate_global(skel, chest_bone, up, deg_to_rad(float(p.get("chest_turn", 0))))
		_rotate_global(skel, chest_bone, fwd, -deg_to_rad(float(p.get("chest_tilt", 0))))
		_rotate_global(skel, chest_bone, left, deg_to_rad(float(p.get("chest_pitch", 0))))
	# head: the pose's own turn, or aimed at a point (e.g. the camera), plus user offsets
	var head_add: Vector3 = opts.get("head_add", Vector3.ZERO)
	if opts.has("look_target"):
		look_at(skel, m, holder, opts["look_target"], float(opts.get("look_strength", 1.0)))
		_turn_head(skel, m, up, left, fwd, head_add.x, head_add.y, head_add.z)
	else:
		_turn_head(skel, m, up, left, fwd, float(p.get("head_turn", 0)) + head_add.x,
			float(p.get("head_nod", 0)) + head_add.y, float(p.get("head_tilt", 0)) + head_add.z)
	# 4. hands (opts "hand_l"/"hand_r" override the pose's hand shapes)
	var fm: Dictionary = opts.get("fingers", {})
	if fm.is_empty():
		fm = map_fingers(skel)
	var hand_amt := float(opts.get("hand_amount", 1.0))
	for sd in ["l", "r"]:
		if p.has("palm_" + sd):
			_face_palm(skel, m, fm, sd, fs * (p["palm_" + sd] as Vector3))
		var hp := String(opts.get("hand_" + sd, ""))
		if hp == "":
			hp = String(p.get("hand_" + sd, "relaxed"))
		apply_hand(skel, m, fm, sd, hp, hand_amt)
	# 5. keep limbs out of the body
	if opts.get("fit", true):
		resolve_collisions(skel, m, opts.get("radii", {}), fs)
	# 6. keep the lowest foot/knee on the floor
	if m.has("hips") and ground.size() > 0:
		var shift := rest_min - _min_y(skel, rel, ground)
		if absf(shift) > 0.0001:
			var hb: int = m["hips"]
			var par := skel.get_bone_parent(hb)
			var v := rel_basis.inverse() * Vector3(0, shift, 0)
			if par >= 0:
				v = skel.get_bone_global_pose(par).basis.inverse() * v
			skel.set_bone_pose_position(hb, skel.get_bone_pose_position(hb) + v)
	# 7. airborne poses
	var lift := float(p.get("lift", 0.0))
	if lift > 0.0 and m.has("hips"):
		var hb2: int = m["hips"]
		var hip_h := (rel * skel.get_bone_global_rest(hb2).origin).y - rest_min
		var par2 := skel.get_bone_parent(hb2)
		var v2 := rel_basis.inverse() * Vector3(0, hip_h * lift, 0)
		if par2 >= 0:
			v2 = skel.get_bone_global_pose(par2).basis.inverse() * v2
		skel.set_bone_pose_position(hb2, skel.get_bone_pose_position(hb2) + v2)
	return done


static func _turn_head(skel: Skeleton3D, m: Dictionary, up: Vector3, left: Vector3, fwd: Vector3, turn: float, nod: float, tilt: float) -> void:
	var parts := []
	if m.has("neck"):
		parts.append([m["neck"], 0.4])
	if m.has("head"):
		parts.append([m["head"], 0.6 if m.has("neck") else 1.0])
	for pr in parts:
		_rotate_global(skel, pr[0], up, deg_to_rad(turn) * pr[1])
		_rotate_global(skel, pr[0], left, deg_to_rad(nod) * pr[1])
		_rotate_global(skel, pr[0], fwd, -deg_to_rad(tilt) * pr[1])


## Turn the head (and eyes, if any) toward a point in skeleton space.
static func look_at(skel: Skeleton3D, m: Dictionary, holder: Node3D, target_world: Vector3, strength := 1.0) -> void:
	if not m.has("head"):
		return
	var rel_basis := (holder.global_transform.affine_inverse() * skel.global_transform).basis.orthonormalized()
	var fs := rel_basis.inverse() * char_frame(skel, m, holder)
	var head_p := skel.global_transform * _pos(skel, m["head"])
	var to := skel.global_transform.basis.inverse() * (target_world - head_p)
	var lx := to.dot(fs.x.normalized())
	var ly := to.dot(fs.y.normalized())
	var lz := to.dot(fs.z.normalized())
	# current facing of the head is close to the body frame after posing; aim relative to it
	var yaw := rad_to_deg(atan2(lx, lz))
	var pitch := -rad_to_deg(atan2(ly, Vector2(lx, lz).length()))
	yaw = clampf(yaw, -75, 75) * strength
	pitch = clampf(pitch, -40, 50) * strength
	_turn_head(skel, m, fs.y.normalized(), fs.x.normalized(), fs.z.normalized(), yaw, pitch, 0.0)


static func mirror_pose(p: Dictionary) -> Dictionary:
	var out := {}
	for k in p:
		var v = p[k]
		var nk: String = k
		if k.ends_with("_l"):
			nk = k.substr(0, k.length() - 2) + "_r"
		elif k.ends_with("_r"):
			nk = k.substr(0, k.length() - 2) + "_l"
		if v is Vector3:
			out[nk] = Vector3(-v.x, v.y, v.z)
		elif k.ends_with("_turn") or k.ends_with("_tilt"):
			out[nk] = -float(v)
		else:
			out[nk] = v
	return out


## Fill in the right side by mirroring the left where it isn't given.
static func sym(p: Dictionary) -> Dictionary:
	var out := p.duplicate()
	for k in p:
		if k.ends_with("_l"):
			var rk: String = k.substr(0, k.length() - 2) + "_r"
			if not out.has(rk):
				var v = p[k]
				out[rk] = Vector3(-v.x, v.y, v.z) if v is Vector3 else v
	return out


static func presets() -> Array:
	var out := []
	for cat in PoseLibrary.categories():
		out.append_array(cat[1])
	return out


# ---- turning a frame of an animation (or any hand-posed state) into a pose -----

static func _finger_bend(skel: Skeleton3D, chain: Array, hand: int) -> float:
	if chain.size() < 2:
		return 0.0
	var pts := [_pos(skel, hand)]
	for b in chain:
		pts.append(_pos(skel, b))
	var total := 0.0
	for i in range(1, pts.size() - 1):
		var a: Vector3 = pts[i] - pts[i - 1]
		var c: Vector3 = pts[i + 1] - pts[i]
		if a.length() > 0.00001 and c.length() > 0.00001:
			total += rad_to_deg(a.angle_to(c))
	return total


static func _guess_hand(curls: Dictionary) -> String:
	var others := 0.0
	var n := 0
	for f in ["middle", "ring", "pinky"]:
		if curls.has(f):
			others += curls[f]
			n += 1
	if n == 0:
		return "relaxed"
	others /= n
	var idx: float = curls.get("index", others)
	if idx < 30.0 and others > 100.0:
		return "point"
	if others > 150.0:
		return "fist"
	if others > 85.0:
		return "grip"
	if others < 12.0:
		return "open"
	return "relaxed"


## Read the skeleton's CURRENT state (e.g. a paused animation frame) as a pose dictionary
## that works on any rig, can be mixed, mirrored and saved.
static func extract(skel: Skeleton3D, m: Dictionary, holder: Node3D, fm: Dictionary = {}) -> Dictionary:
	var count := skel.get_bone_count()
	var saved := []
	var posed := []
	for b in count:
		saved.append([skel.get_bone_pose_position(b), skel.get_bone_pose_rotation(b), skel.get_bone_pose_scale(b)])
		posed.append(skel.get_bone_global_pose(b))
	if fm.is_empty():
		fm = map_fingers(skel)
	var rel := holder.global_transform.affine_inverse() * skel.global_transform
	var ground := _ground_points(skel, m)
	var posed_min := _min_y(skel, rel, ground) if ground.size() > 0 else 0.0
	var palms := {}
	var curls := {"l": {}, "r": {}}
	for sd in ["l", "r"]:
		palms[sd] = palm_normal(skel, m, fm, sd)
		if has_fingers(fm, sd) and m.has("hand_" + sd):
			for f in FINGERS:
				if (fm[sd] as Dictionary).has(f):
					curls[sd][f] = _finger_bend(skel, fm[sd][f], m["hand_" + sd])
	# rest-state frame
	skel.reset_bone_poses()
	var rest := []
	for b in count:
		rest.append(skel.get_bone_global_pose(b))
	var rest_min := _min_y(skel, rel, ground) if ground.size() > 0 else 0.0
	var rest_curls := {"l": {}, "r": {}}
	for sd in ["l", "r"]:
		if has_fingers(fm, sd) and m.has("hand_" + sd):
			for f in FINGERS:
				if (fm[sd] as Dictionary).has(f):
					rest_curls[sd][f] = _finger_bend(skel, fm[sd][f], m["hand_" + sd])
	var rel_basis := rel.basis.orthonormalized()
	var fs := (rel_basis.inverse() * char_frame(skel, m, holder)).orthonormalized()
	var inv := fs.inverse()
	# restore the frame
	for b in count:
		skel.set_bone_pose_position(b, saved[b][0])
		skel.set_bone_pose_rotation(b, saved[b][1])
		skel.set_bone_pose_scale(b, saved[b][2])
	var out := {}
	for key in AIM_ORDER:
		if not m.has(key):
			continue
		var ck := child_of(key, m)
		if ck == "":
			continue
		var d: Vector3 = (posed[m[ck]] as Transform3D).origin - (posed[m[key]] as Transform3D).origin
		if d.length() > 0.00001:
			out[key] = (inv * d).normalized()
	var to_euler := func(b: int) -> Vector3:
		var q: Basis = (posed[b] as Transform3D).basis.orthonormalized() * (rest[b] as Transform3D).basis.orthonormalized().inverse()
		return (inv * q * fs).get_euler(EULER_ORDER_YXZ)
	if m.has("hips"):
		out["hips_turn"] = rad_to_deg(to_euler.call(m["hips"]).y)
	if m.has("head"):
		var parent_b: int = m.get("neck", m.get("chest", -1))
		var eh: Vector3 = to_euler.call(m["head"])
		var ep: Vector3 = to_euler.call(parent_b) if parent_b >= 0 else Vector3.ZERO
		out["head_turn"] = rad_to_deg(eh.y - ep.y)
		out["head_nod"] = rad_to_deg(eh.x - ep.x)
		out["head_tilt"] = -rad_to_deg(eh.z - ep.z)
	for sd in ["l", "r"]:
		if (palms[sd] as Vector3) != Vector3.ZERO:
			out["palm_" + sd] = (inv * (palms[sd] as Vector3)).normalized()
		var c: Dictionary = {}
		for f in curls[sd]:
			c[f] = float(curls[sd][f]) - float(rest_curls[sd].get(f, 0.0))
		out["hand_" + sd] = _guess_hand(c) if not c.is_empty() else "relaxed"
	if m.has("hips") and ground.size() > 0:
		var hip_h: float = (rel * (rest[m["hips"]] as Transform3D).origin).y - rest_min
		var up := posed_min - rest_min
		if hip_h > 0.0 and up > hip_h * 0.08:
			out["lift"] = up / hip_h
	return out


## Two-bone IK in skeleton space: bends a (upper) and b (lower) so the end bone c reaches `target`,
## with the middle joint (elbow / knee) pushed toward `pole`. Out-of-reach targets get a straight
## limb pointing at them. Returns the distance left between the end and the target.
static func two_bone_ik(skel: Skeleton3D, a: int, b: int, c: int, target: Vector3, pole: Vector3) -> float:
	var pa := _pos(skel, a)
	var l1 := _pos(skel, b).distance_to(pa)
	var l2 := _pos(skel, c).distance_to(_pos(skel, b))
	var to := target - pa
	if l1 < 0.000001 or l2 < 0.000001 or to.length() < 0.000001:
		return INF
	var d := clampf(to.length(), absf(l1 - l2) + 0.0001, l1 + l2 - 0.0001)
	var dir := to.normalized()
	var pn := pole - dir * pole.dot(dir)
	if pn.length() < 0.0001:
		pn = dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT)
	pn = pn.normalized()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var ang := acos(ca)
	var elbow := pa + dir * cos(ang) * l1 + pn * sin(ang) * l1
	_aim(skel, a, b, elbow - pa)
	_aim(skel, b, c, target - _pos(skel, b))
	return _pos(skel, c).distance_to(target)


## The bone a limb ends in: the hand / foot if mapped, else the lower bone's first real child
## (Samus's arm cannon has no hand).
static func limb_end(skel: Skeleton3D, m: Dictionary, lower_key: String, end_key: String) -> int:
	if m.has(end_key):
		return m[end_key]
	if not m.has(lower_key):
		return -1
	# farthest real descendant (e.g. the tip of an arm cannon)
	var best := -1
	var best_d := 0.0
	var lb: int = m[lower_key]
	var stack: Array = Array(skel.get_bone_children(lb))
	while not stack.is_empty():
		var ch: int = stack.pop_back()
		var nm := _norm(skel.get_bone_name(ch))
		if nm.contains("twist") or nm.contains("roll") or nm.contains("pad") or nm.contains("guard"):
			continue
		var dd := _pos(skel, ch).distance_to(_pos(skel, lb))
		if dd > best_d:
			best_d = dd
			best = ch
		stack.append_array(Array(skel.get_bone_children(ch)))
	return best


# ---------------------------------------------------------------------------------------------
# Cloth chains (capes, cloaks, coat tails, skirts): bone chains the game drives with physics. After a
# preset pose, push them out of the arms and legs so a raised arm lifts the cape instead of cutting
# through it. Each chain is walked root -> tip; a joint inside a limb capsule swings its parent so the
# joint lands on the capsule surface (bone lengths are kept).
const CLOTH_WORDS := ["cloak", "cape", "mantle", "mant", "coat", "robe", "skirt", "apron", "tail_cloth", "cloth", "scarf", "tabard"]


static func cloth_chains(skel: Skeleton3D) -> Array:
	var is_cloth := func(b: int) -> bool:
		var n := skel.get_bone_name(b).to_lower()
		if n.contains("base") or n.contains("wep"):
			return false
		for w in CLOTH_WORDS:
			if n.contains(w):
				return true
		return false
	var chains := []
	for b in skel.get_bone_count():
		if not is_cloth.call(b):
			continue
		var p := skel.get_bone_parent(b)
		if p >= 0 and is_cloth.call(p):
			continue   # not a chain root
		var chain := [b]
		var cur := b
		while true:
			var next := -1
			for c in skel.get_bone_children(cur):
				if is_cloth.call(c):
					next = c
					break
			if next < 0:
				break
			chain.append(next)
			cur = next
		if chain.size() >= 2:
			chains.append(chain)
	return chains


static func drape_cloth(skel: Skeleton3D, m: Dictionary, chains: Array, radii: Dictionary, scale_hint: float) -> int:
	var caps := []
	for s in SEGS:
		var nm: String = s[0]
		if not (nm.begins_with("upper_arm") or nm.begins_with("lower_arm") or nm.begins_with("upper_leg") or nm.begins_with("lower_leg")):
			continue
		if not (m.has(s[1]) and m.has(s[2])):
			continue
		var r: float = radii.get(nm, 0.06 * scale_hint)
		caps.append([m[s[1]], m[s[2]], r * 1.25 + 0.03 * scale_hint])
	if m.has("hand_l"):
		caps.append([m["hand_l"], m["hand_l"], 0.07 * scale_hint])
	if m.has("hand_r"):
		caps.append([m["hand_r"], m["hand_r"], 0.07 * scale_hint])
	var moved := 0
	for _pass in 3:
		for chain in chains:
			for i in range(1, chain.size()):
				var b: int = chain[i]
				var p: int = chain[i - 1]
				var pp := _pos(skel, p)
				var c := _pos(skel, b)
				var push := Vector3.ZERO
				for cap in caps:
					var a := _pos(skel, cap[0])
					var e := _pos(skel, cap[1])
					# closest points between this cloth segment and the limb segment
					var pts: Array = Array(Geometry3D.get_closest_points_between_segments(pp, c, a, e)) if not a.is_equal_approx(e) else [Geometry3D.get_closest_point_to_segment(a, pp, c), a]
					var on_cloth: Vector3 = pts[0]
					var on_limb: Vector3 = pts[1]
					var d := on_cloth.distance_to(on_limb)
					var r: float = cap[2]
					if d < r:
						var dir := (on_cloth - on_limb).normalized() if d > 0.0001 else (c - pp).cross(e - a).normalized()
						# move the joint so the closest cloth point clears the limb (leverage along the segment)
						var t := clampf(pp.distance_to(on_cloth) / maxf(pp.distance_to(c), 0.0001), 0.25, 1.0)
						push += dir * (r - d) / t
				if push.length() < 0.0005:
					continue
				var from := c - pp
				var to := (c + push) - pp
				if from.length() < 0.0001 or to.length() < 0.0001:
					continue
				var axis := from.cross(to)
				if axis.length() < 0.000001:
					continue
				_rotate_global(skel, p, axis.normalized(), minf(from.angle_to(to), deg_to_rad(80)))
				moved += 1
	return moved
