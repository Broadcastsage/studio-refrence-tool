extends RefCounted
## Pose library, grouped into categories. Every pose starts from a relaxed standing base and
## overrides what matters, so no pose leaves limbs in the rig's rest (T/A) pose.
## Character space: +Y up, +Z the way the character faces, +X the character's LEFT.
## See poses.gd for the meaning of the keys.


static func V(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func base() -> Dictionary:
	return {
		"spine": V(0, 1, 0.02), "chest": V(0, 1, -0.01), "neck": V(0, 1, 0.08),
		"upper_arm_l": V(0.13, -1, 0.0), "lower_arm_l": V(0.06, -1, 0.12),
		"upper_arm_r": V(-0.13, -1, 0.0), "lower_arm_r": V(-0.06, -1, 0.12),
		"upper_leg_l": V(0.05, -1, 0), "lower_leg_l": V(0.02, -1, -0.02),
		"upper_leg_r": V(-0.05, -1, 0), "lower_leg_r": V(-0.02, -1, -0.02),
		"palm_l": V(-1, 0, 0), "palm_r": V(1, 0, 0),
		"hand_l": "relaxed", "hand_r": "relaxed",
	}


## Merge onto the base. If mirror_left is true, left-side keys are mirrored to the right first.
static func P(d: Dictionary, mirror_left := false) -> Dictionary:
	var out := base()
	if mirror_left:
		for k in d:
			if (k as String).ends_with("_l"):
				var rk: String = (k as String).substr(0, (k as String).length() - 2) + "_r"
				if not d.has(rk):
					var v = d[k]
					out[rk] = Vector3(-v.x, v.y, v.z) if v is Vector3 else v
	for k in d:
		out[k] = d[k]
	return out


# Reusable limb setups --------------------------------------------------------
static func _hip_hand_l() -> Dictionary:
	return {"upper_arm_l": V(0.75, -0.62, -0.22), "lower_arm_l": V(-0.5, -0.5, 0.35), "palm_l": V(-0.3, 0, -1)}


static func _hip_hand_r() -> Dictionary:
	return {"upper_arm_r": V(-0.75, -0.62, -0.22), "lower_arm_r": V(0.5, -0.5, 0.35), "palm_r": V(0.3, 0, -1)}


static func _behind_head_l() -> Dictionary:
	return {"upper_arm_l": V(0.55, 0.82, -0.12), "lower_arm_l": V(-0.62, 0.3, -0.55), "palm_l": V(0, 0, -1)}


static func _behind_head_r() -> Dictionary:
	return {"upper_arm_r": V(-0.55, 0.82, -0.12), "lower_arm_r": V(0.62, 0.3, -0.55), "palm_r": V(0, 0, -1)}


static func _weight_right() -> Dictionary:
	# contrapposto legs: weight on the right leg, left knee relaxed forward
	return {"upper_leg_r": V(-0.03, -1, 0), "lower_leg_r": V(0, -1, 0),
		"upper_leg_l": V(0.1, -1, 0.18), "lower_leg_l": V(0.05, -1, -0.1), "hips_tilt": -6, "chest_tilt": 5}


static func _kneel_both() -> Dictionary:
	return {"upper_leg_l": V(0.1, -1, 0.18), "lower_leg_l": V(0.02, -0.1, -1),
		"upper_leg_r": V(-0.1, -1, 0.18), "lower_leg_r": V(-0.02, -0.1, -1)}


static func _kneel_right() -> Dictionary:
	return {"upper_leg_l": V(0.1, -0.15, 1), "lower_leg_l": V(0.02, -1, 0.05),
		"upper_leg_r": V(-0.06, -1, 0.1), "lower_leg_r": V(0, -0.12, -1)}


static func _stagger() -> Dictionary:
	return {"upper_leg_l": V(0.14, -1, 0.22), "lower_leg_l": V(0.05, -1, 0.0),
		"upper_leg_r": V(-0.15, -1, -0.2), "lower_leg_r": V(-0.05, -1, -0.12)}


static func _ready_stance() -> Dictionary:
	# athletic stance: feet apart front/back, both knees bent
	return {"upper_leg_l": V(0.26, -0.88, 0.36), "lower_leg_l": V(0.08, -1, -0.12),
		"upper_leg_r": V(-0.24, -0.9, -0.3), "lower_leg_r": V(-0.08, -0.8, -0.55), "spine": V(0, 1, 0.1)}


static func _wide() -> Dictionary:
	return {"upper_leg_l": V(0.28, -1, 0), "lower_leg_l": V(0.12, -1, 0), "upper_leg_r": V(-0.28, -1, 0), "lower_leg_r": V(-0.12, -1, 0)}


static func _lunge() -> Dictionary:
	return {"upper_leg_l": V(0.12, -0.55, 0.85), "lower_leg_l": V(0.03, -1, 0.0),
		"upper_leg_r": V(-0.06, -0.72, -0.7), "lower_leg_r": V(-0.03, -0.7, -0.72)}


static func _prayer() -> Dictionary:
	return {"upper_arm_l": V(0.28, -0.88, 0.32), "lower_arm_l": V(-0.6, 0.62, 0.5),
		"upper_arm_r": V(-0.28, -0.88, 0.32), "lower_arm_r": V(0.6, 0.62, 0.5),
		"palm_l": V(-1, 0, 0.1), "palm_r": V(1, 0, 0.1), "hand_l": "flat", "hand_r": "flat"}


static func _guard() -> Dictionary:
	return {"upper_arm_l": V(0.25, -0.75, 0.6), "lower_arm_l": V(-0.25, 0.85, 0.45),
		"upper_arm_r": V(-0.3, -0.85, 0.42), "lower_arm_r": V(0.22, 0.85, 0.48),
		"hand_l": "fist", "hand_r": "fist", "palm_l": V(-0.6, 0, 0.8), "palm_r": V(0.6, 0, 0.8)}


static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var o := a.duplicate()
	for k in b:
		o[k] = b[k]
	return o


static func _base_categories() -> Array:
	return [
		["Standing", [
			["Relaxed stand", P({})],
			["Contrapposto", P(merge(_weight_right(), {"upper_arm_l": V(0.16, -1, 0.06), "lower_arm_l": V(0.1, -1, 0.22), "head_turn": 12, "head_tilt": 4}))],
			["Hands on hips", P(merge(merge(_hip_hand_l(), _hip_hand_r()), {"upper_leg_l": V(0.2, -1, 0), "upper_leg_r": V(-0.2, -1, 0), "chest_pitch": -4}))],
			["Arms crossed", P({"upper_arm_l": V(0.22, -1, 0.32), "lower_arm_l": V(-0.95, 0.18, 0.3),
				"upper_arm_r": V(-0.22, -1, 0.28), "lower_arm_r": V(0.95, 0.24, 0.42), "palm_l": V(0, 0, -1), "palm_r": V(0, 0, -1)})],
			["Hands behind back", P({"upper_arm_l": V(0.12, -1, -0.32), "lower_arm_l": V(-0.6, -0.5, -0.45),
				"upper_arm_r": V(-0.12, -1, -0.32), "lower_arm_r": V(0.6, -0.5, -0.45), "chest_pitch": -5})],
			["Thinking", P(merge(_weight_right(), {"upper_arm_r": V(-0.2, -1, 0.35), "lower_arm_r": V(0.35, 0.9, 0.3), "hand_r": "relaxed", "palm_r": V(0, 0, -1),
				"upper_arm_l": V(0.2, -1, 0.3), "lower_arm_l": V(-0.95, 0.15, 0.3), "palm_l": V(0, 1, 0), "head_nod": 12, "head_tilt": -6}))],
			["Looking back", P(merge(_weight_right(), {"hips_turn": -10, "chest_turn": -25, "head_turn": -55}))],
			["Book, one moment", P(merge(_weight_right(), {
				"upper_arm_l": V(0.22, -1, 0.22), "lower_arm_l": V(-0.3, 0.12, 1), "palm_l": V(0, 1, 0), "hand_l": "open",
				"upper_arm_r": V(-0.3, -1, 0.15), "lower_arm_r": V(-0.12, 1, 0.3), "palm_r": V(0, 0, 1), "hand_r": "point",
				"head_nod": 16, "head_tilt": -4, "prop_l": "book"}))],
			["T-pose", P({"upper_arm_l": V(1, 0, 0), "lower_arm_l": V(1, 0, 0), "palm_l": V(0, -1, 0), "hand_l": "flat", "hand_r": "flat"}, true)],
		]],
		["Power", [
			["Wide stance, fists", P(merge(_wide(), {"upper_arm_l": V(0.35, -1, 0.05), "lower_arm_l": V(0.15, -1, 0.15), "hand_l": "fist", "chest_pitch": -8, "head_nod": -6}), true)],
			["Commanding point", P(merge(_stagger(), {"upper_arm_r": V(-0.25, 0.15, 1), "lower_arm_r": V(-0.2, 0.15, 1), "hand_r": "point", "palm_r": V(0, -1, 0),
				"chest_turn": 15, "head_turn": -8, "chest_pitch": -6}))],
			["Victory V", P({"upper_arm_l": V(0.55, 0.85, 0.05), "lower_arm_l": V(0.35, 1, 0.05), "hand_l": "fist", "head_nod": -15, "chest_pitch": -10,
				"upper_leg_l": V(0.2, -1, 0), "upper_leg_r": V(-0.2, -1, 0)}, true)],
			["Thumbs in belt", P(merge(_wide(), {"upper_arm_l": V(0.3, -1, 0.15), "lower_arm_l": V(-0.4, -0.75, 0.55), "hand_l": "grip", "chest_pitch": -8}), true)],
			["Looming", P(merge(_wide(), {"spine": V(0, 1, 0.12), "chest": V(0, 1, 0.15), "head_nod": 20, "upper_arm_l": V(0.3, -1, 0.1), "lower_arm_l": V(0.1, -1, 0.2), "hand_l": "fist"}), true)],
			["Arms folded, chin up", P({"upper_arm_l": V(0.25, -1, 0.3), "lower_arm_l": V(-0.95, 0.2, 0.32), "upper_arm_r": V(-0.25, -1, 0.26), "lower_arm_r": V(0.95, 0.26, 0.42),
				"upper_leg_l": V(0.2, -1, 0), "upper_leg_r": V(-0.2, -1, 0), "head_nod": -14, "chest_pitch": -6})],
		]],
		["Superhero", [
			["Hero stance", P(merge(merge(_hip_hand_l(), _hip_hand_r()), merge(_wide(), {"chest_pitch": -10, "head_turn": 18, "head_nod": -8, "hand_l": "fist", "hand_r": "fist"})))],
			["Hero landing", P(merge(_kneel_right(), {"spine": V(0, 1, 0.65), "chest": V(0, 1, 0.5), "neck": V(0, 1, 0.1), "head_nod": -25,
				"upper_arm_r": V(-0.2, -1, 0.4), "lower_arm_r": V(-0.05, -1, 0.15), "hand_r": "fist",
				"upper_arm_l": V(0.55, 0.1, -0.8), "lower_arm_l": V(0.45, 0.25, -0.85), "hand_l": "open", "palm_l": V(0, -1, 0)}))],
			["Flying", P({"spine": V(0, 1, 0.35), "upper_arm_r": V(-0.12, 0.7, 0.75), "lower_arm_r": V(-0.08, 0.7, 0.7), "hand_r": "fist",
				"upper_arm_l": V(0.25, -0.8, -0.5), "lower_arm_l": V(0.15, -0.8, -0.55), "hand_l": "flat",
				"upper_leg_l": V(0.02, -1, -0.15), "lower_leg_l": V(0, -1, -0.3), "upper_leg_r": V(-0.02, -1, -0.05), "lower_leg_r": V(0, -1, -0.15), "lift": 0.25})],
			["Energy blast", P(merge(_lunge(), {"upper_arm_l": V(0.12, 0.08, 1), "lower_arm_l": V(-0.25, 0.12, 1), "upper_arm_r": V(-0.12, 0.08, 1), "lower_arm_r": V(0.25, 0.12, 1),
				"hand_l": "open", "hand_r": "open", "palm_l": V(0, 0, 1), "palm_r": V(0, 0, 1), "spine": V(0, 1, 0.2)}))],
			["Shield block", P(merge(_stagger(), {"upper_arm_l": V(0.45, 0.05, 0.9), "lower_arm_l": V(-0.95, 0.2, 0.25), "hand_l": "fist",
				"upper_arm_r": V(-0.35, -0.9, -0.3), "lower_arm_r": V(-0.2, -0.3, 0.9), "hand_r": "fist", "chest_turn": 15}))],
			["Power up", P(merge(_wide(), {"upper_leg_l": V(0.35, -0.85, 0.2), "lower_leg_l": V(0.1, -1, -0.1), "upper_leg_r": V(-0.35, -0.85, 0.2), "lower_leg_r": V(-0.1, -1, -0.1),
				"upper_arm_l": V(0.6, -0.8, -0.1), "lower_arm_l": V(-0.2, 0.3, 0.9), "hand_l": "fist", "spine": V(0, 1, 0.15), "head_nod": -15}), true)],
			["Gazing at horizon", P(merge(_weight_right(), {"upper_arm_r": V(-0.45, 0.45, 0.65), "lower_arm_r": V(0.55, 0.65, 0.4), "hand_r": "flat", "palm_r": V(0, -1, 0),
				"head_turn": 20, "head_nod": -5}))],
		]],
		["Supervillain", [
			["Steepled fingers", P(merge(_weight_right(), {"upper_arm_l": V(0.35, -0.85, 0.35), "lower_arm_l": V(-0.55, 0.45, 0.7), "upper_arm_r": V(-0.35, -0.85, 0.35), "lower_arm_r": V(0.55, 0.45, 0.7),
				"hand_l": "open", "hand_r": "open", "palm_l": V(-1, 0, 0.2), "palm_r": V(1, 0, 0.2), "head_nod": 14, "chest_pitch": -4}))],
			["Evil laugh", P(merge(_wide(), {"chest_pitch": -18, "head_nod": -35, "spine": V(0, 1, -0.15), "upper_arm_l": V(0.6, -0.6, 0.3), "lower_arm_l": V(0.5, 0.1, 0.85),
				"hand_l": "claw", "palm_l": V(0, 1, 0)}), true)],
			["Gloating, arms wide", P(merge(_weight_right(), {"upper_arm_l": V(0.8, -0.55, 0.2), "lower_arm_l": V(0.75, -0.2, 0.6), "hand_l": "open", "palm_l": V(0, 1, 0),
				"upper_arm_r": V(-0.8, -0.55, 0.2), "lower_arm_r": V(-0.75, -0.2, 0.6), "hand_r": "open", "palm_r": V(0, 1, 0), "head_nod": -10, "head_tilt": 8, "chest_pitch": -8}))],
			["Cape spread", P(merge(_wide(), {"upper_arm_l": V(0.9, 0.15, -0.1), "lower_arm_l": V(0.9, 0.35, 0.1), "hand_l": "open", "palm_l": V(0, 0, 1),
				"spine": V(0, 1, 0.15), "head_nod": 15}), true)],
			["Crushing grip", P(merge(_stagger(), {"upper_arm_r": V(-0.25, -0.05, 1), "lower_arm_r": V(-0.1, 0.3, 0.95), "hand_r": "claw", "palm_r": V(0, 0, -1),
				"chest_turn": 15, "head_tilt": -8, "head_nod": 6}))],
			["Accusing point", P(merge(merge(_hip_hand_l(), _weight_right()), {"upper_arm_r": V(-0.2, 0.1, 1), "lower_arm_r": V(-0.05, -0.2, 1), "hand_r": "point", "palm_r": V(0, -1, 0),
				"head_nod": -8, "chest_turn": 10}))],
			["Floating overlord", P({"upper_arm_l": V(0.25, -1, 0.3), "lower_arm_l": V(-0.95, 0.2, 0.32), "upper_arm_r": V(-0.25, -1, 0.26), "lower_arm_r": V(0.95, 0.26, 0.42),
				"upper_leg_l": V(0.04, -1, 0.1), "lower_leg_l": V(0, -1, -0.25), "upper_leg_r": V(-0.04, -1, 0.05), "lower_leg_r": V(0, -1, -0.15), "lift": 0.3, "head_nod": -10})],
			["Dark energy charge", P(merge(_ready_stance(), {"upper_arm_l": V(0.45, -0.75, 0.3), "lower_arm_l": V(0.3, -0.2, 0.95), "hand_l": "claw", "palm_l": V(0, 1, 0),
				"upper_arm_r": V(-0.45, -0.75, 0.3), "lower_arm_r": V(-0.3, -0.2, 0.95), "hand_r": "claw", "palm_r": V(0, 1, 0), "spine": V(0, 1, 0.2), "head_nod": 18}))],
			["Scheming, hand to chin", P(merge(_weight_right(), {"upper_arm_r": V(-0.2, -1, 0.35), "lower_arm_r": V(0.35, 0.9, 0.3), "hand_r": "claw", "palm_r": V(0, 0, -1),
				"upper_arm_l": V(0.2, -1, 0.3), "lower_arm_l": V(-0.95, 0.15, 0.3), "palm_l": V(0, 1, 0), "head_nod": 10, "head_turn": -15, "chest_pitch": 5}))],
			["Over-the-shoulder glare", P(merge(_weight_right(), {"hips_turn": 160, "chest_turn": -35, "head_turn": -65, "head_nod": 8,
				"upper_arm_l": V(0.12, -1, -0.32), "lower_arm_l": V(-0.6, -0.5, -0.45), "upper_arm_r": V(-0.12, -1, -0.32), "lower_arm_r": V(0.6, -0.5, -0.45)}))],
			["Lifting a foe", P(merge(_stagger(), {"upper_arm_r": V(-0.2, 0.55, 0.8), "lower_arm_r": V(-0.1, 0.6, 0.8), "hand_r": "grip", "palm_r": V(0, 0, 1),
				"chest_pitch": -5, "head_nod": -10, "upper_arm_l": V(0.2, -1, 0.1), "lower_arm_l": V(0.1, -1, 0.15), "hand_l": "fist"}))],
		]],
		["Fantasy", [
			["Spellcasting", P(merge(_ready_stance(), {"upper_arm_l": V(0.2, 0.15, 1), "lower_arm_l": V(0.1, 0.2, 1), "hand_l": "open", "palm_l": V(0, 0, 1),
				"upper_arm_r": V(-0.55, -0.5, -0.55), "lower_arm_r": V(-0.3, -0.2, -0.9), "hand_r": "claw", "chest_turn": -15}))],
			["Staff raised", P(merge(_stagger(), {"upper_arm_r": V(-0.25, 1, 0.12), "lower_arm_r": V(-0.05, 1, 0.08), "hand_r": "grip",
				"upper_arm_l": V(0.35, 0.1, 0.9), "lower_arm_l": V(0.1, 0.4, 0.9), "hand_l": "open", "palm_l": V(0, 0, 1), "head_nod": -15}))],
			["Sword overhead", P(merge(_ready_stance(), {"upper_arm_l": V(0.3, 0.92, 0.25), "lower_arm_l": V(-0.45, 0.85, 0.1), "upper_arm_r": V(-0.3, 0.92, 0.25),
				"lower_arm_r": V(0.45, 0.85, 0.1), "hand_l": "grip", "hand_r": "grip", "chest_pitch": -8, "head_nod": -5}))],
			["Drawing a bow", P(merge(_ready_stance(), {"upper_arm_l": V(0.15, 0.08, 1), "lower_arm_l": V(0.1, 0.08, 1), "hand_l": "grip", "palm_l": V(-1, 0, 0),
				"upper_arm_r": V(-0.8, 0.12, -0.45), "lower_arm_r": V(0.7, 0.12, 0.7), "hand_r": "pinch", "chest_turn": 20, "head_turn": -15}))],
			["Leaning on sword", P(merge(_weight_right(), {"upper_arm_l": V(0.15, -0.9, 0.45), "lower_arm_l": V(-0.35, -0.65, 0.7),
				"upper_arm_r": V(-0.15, -0.9, 0.45), "lower_arm_r": V(0.35, -0.65, 0.7), "hand_l": "grip", "hand_r": "grip", "head_nod": 12}))],
			["Summoning", P({"upper_arm_l": V(0.65, 0.6, 0.35), "lower_arm_l": V(0.35, 0.9, 0.3), "hand_l": "claw", "palm_l": V(0, 1, 0.3),
				"head_nod": -25, "chest_pitch": -12, "upper_leg_l": V(0.22, -1, 0), "upper_leg_r": V(-0.22, -1, 0)}, true)],
			["Sword & shield ready", P(merge(_ready_stance(), {"upper_arm_l": V(0.3, -0.4, 0.85), "lower_arm_l": V(-0.6, 0.1, 0.8), "hand_l": "grip",
				"upper_arm_r": V(-0.6, 0.25, -0.5), "lower_arm_r": V(-0.1, 0.95, 0.2), "hand_r": "grip", "chest_turn": 10}))],
		]],
		["Seated & riding", [
			["Seated upright", P({"upper_leg_l": V(0.08, -0.05, 1), "lower_leg_l": V(0.03, -1, 0.05), "upper_arm_l": V(0.15, -1, 0.2), "lower_arm_l": V(0.05, -0.35, 1),
				"palm_l": V(0, -1, 0)}, true)],
			["Riding a motorcycle", P({"spine": V(0, 1, 0.6), "chest": V(0, 1, 0.4), "head_nod": -25, "upper_arm_l": V(0.2, -0.6, 0.8), "lower_arm_l": V(-0.05, -0.3, 1),
				"hand_l": "grip", "palm_l": V(0, -1, 0), "upper_leg_l": V(0.22, -0.2, 1), "lower_leg_l": V(0.05, -1, -0.3)}, true)],
			["Sport bike tuck", P({"spine": V(0, 0.7, 0.9), "chest": V(0, 0.6, 0.85), "head_nod": -45, "upper_arm_l": V(0.18, -0.75, 0.65), "lower_arm_l": V(-0.05, -0.45, 0.9),
				"hand_l": "grip", "palm_l": V(0, -1, 0), "upper_leg_l": V(0.2, -0.05, 1), "lower_leg_l": V(0.05, -1, -0.55)}, true)],
			["Riding a mount", P({"upper_leg_l": V(0.45, -0.6, 0.6), "lower_leg_l": V(0.2, -1, -0.1), "upper_arm_l": V(0.15, -0.9, 0.4), "lower_arm_l": V(-0.1, -0.2, 1),
				"hand_l": "grip", "palm_l": V(-0.3, -1, 0), "chest_pitch": -4}, true)],
			["Lounging on a throne", P({"upper_leg_l": V(0.2, -0.05, 1), "lower_leg_l": V(0.1, -1, 0.15), "upper_leg_r": V(-0.05, 0.1, 1), "lower_leg_r": V(0.3, -0.8, 0.4),
				"spine": V(0, 1, -0.2), "chest": V(0.05, 1, -0.1), "upper_arm_l": V(0.35, -0.9, 0.25), "lower_arm_l": V(0.1, -0.2, 1), "palm_l": V(0, -1, 0),
				"upper_arm_r": V(-0.35, -0.85, 0.3), "lower_arm_r": V(0.3, 0.85, 0.35), "hand_r": "relaxed", "head_tilt": 10, "head_nod": -5})],
			["Sitting, knees up", P({"upper_leg_l": V(0.12, 0.35, 1), "lower_leg_l": V(0.05, -1, 0.3), "spine": V(0, 1, 0.25), "upper_arm_l": V(0.25, -0.75, 0.6),
				"lower_arm_l": V(-0.45, -0.3, 0.85), "hand_l": "relaxed"}, true)],
			["Cross-legged", P({"upper_leg_l": V(0.75, -0.1, 0.65), "lower_leg_l": V(-0.8, -0.05, 0.6), "upper_leg_r": V(-0.75, -0.1, 0.65), "lower_leg_r": V(0.8, -0.05, 0.55),
				"upper_arm_l": V(0.3, -1, 0.15), "lower_arm_l": V(0.1, -0.5, 0.85), "upper_arm_r": V(-0.3, -1, 0.15), "lower_arm_r": V(-0.1, -0.5, 0.85), "palm_l": V(0, 1, 0), "palm_r": V(0, 1, 0)})],
			["Perched crouch", P({"upper_leg_l": V(0.3, 0.15, 1), "lower_leg_l": V(0.05, -1, -0.35), "upper_leg_r": V(-0.3, 0.15, 1), "lower_leg_r": V(-0.05, -1, -0.35),
				"spine": V(0, 1, 0.55), "chest": V(0, 1, 0.3), "upper_arm_l": V(0.25, -0.9, 0.4), "lower_arm_l": V(0.05, -1, 0.2), "upper_arm_r": V(-0.25, -0.9, 0.4), "lower_arm_r": V(-0.05, -1, 0.2),
				"head_nod": -15})],
		]],
		["Fighting", [
			["Boxing guard", P(merge(_stagger(), merge(_guard(), {"chest_turn": 20, "head_nod": 8})))],
			["Jab", P(merge(_stagger(), merge(_guard(), {"upper_arm_l": V(0.05, 0.05, 1), "lower_arm_l": V(0.0, 0.05, 1), "chest_turn": 30})))],
			["Uppercut", P(merge(_stagger(), merge(_guard(), {"upper_arm_r": V(-0.25, -0.4, 0.9), "lower_arm_r": V(0.1, 0.95, 0.3), "chest_turn": 25, "spine": V(0, 1, 0.15)})))],
			["Front kick", P(merge(_guard(), {"upper_leg_r": V(-0.05, 0.15, 1), "lower_leg_r": V(0, 0.25, 1), "upper_leg_l": V(0.05, -1, 0), "lower_leg_l": V(0.02, -1, 0), "spine": V(0, 1, -0.2)}))],
			["Side kick", P(merge(_guard(), {"upper_leg_r": V(-1, 0.25, 0.1), "lower_leg_r": V(-1, 0.3, 0.05), "upper_leg_l": V(0.1, -1, 0), "lower_leg_l": V(0.05, -1, 0),
				"spine": V(0.35, 1, 0), "chest": V(0.2, 1, 0), "head_turn": -40}))],
			["Martial arts stance", P(merge(_lunge(), {"upper_arm_l": V(0.15, 0.0, 1), "lower_arm_l": V(0.0, 0.35, 0.95), "hand_l": "flat", "palm_l": V(-0.3, 0, 1),
				"upper_arm_r": V(-0.3, -0.85, 0.3), "lower_arm_r": V(0.2, 0.3, 0.9), "hand_r": "fist", "chest_turn": 15}))],
			["Two-handed guard", P(merge(_ready_stance(), {"upper_arm_l": V(0.2, -0.8, 0.55), "lower_arm_l": V(-0.4, 0.2, 0.9), "upper_arm_r": V(-0.2, -0.8, 0.55),
				"lower_arm_r": V(0.4, 0.2, 0.9), "hand_l": "grip", "hand_r": "grip", "chest_turn": 10}))],
			["Dodge", P(merge(_wide(), merge(_guard(), {"spine": V(-0.35, 1, 0.1), "chest": V(-0.3, 1, 0.1), "upper_leg_r": V(-0.4, -0.85, 0.1), "lower_leg_r": V(-0.05, -1, -0.1)})))],
		]],
		["Action", [
			["Walk", P({"spine": V(0, 1, 0.05), "upper_leg_l": V(0, -1, 0.42), "lower_leg_l": V(0, -1, 0.05), "upper_leg_r": V(0, -1, -0.35), "lower_leg_r": V(0, -0.8, -0.6),
				"upper_arm_l": V(0.1, -1, -0.35), "lower_arm_l": V(0.05, -1, -0.05), "upper_arm_r": V(-0.1, -1, 0.35), "lower_arm_r": V(-0.05, -0.8, 0.6)})],
			["Run", P({"spine": V(0, 1, 0.25), "chest": V(0, 1, 0.2), "neck": V(0, 1, 0.25), "upper_leg_l": V(0, -0.5, 0.85), "lower_leg_l": V(0, -1, -0.1),
				"upper_leg_r": V(0, -0.9, -0.45), "lower_leg_r": V(0, -0.25, -1), "upper_arm_l": V(0.12, -0.85, -0.5), "lower_arm_l": V(0.05, -0.2, 1),
				"upper_arm_r": V(-0.1, -0.6, 0.75), "lower_arm_r": V(0.05, 0.75, 0.6), "hand_l": "fist", "hand_r": "fist"})],
			["Jump", P({"upper_leg_l": V(0.15, -0.3, 0.95), "lower_leg_l": V(0.05, -1, -0.4), "upper_leg_r": V(-0.15, -0.3, 0.95), "lower_leg_r": V(-0.05, -1, -0.4),
				"upper_arm_l": V(0.35, 0.9, 0.2), "lower_arm_l": V(0.2, 1, 0.1), "upper_arm_r": V(-0.35, 0.9, 0.2), "lower_arm_r": V(-0.2, 1, 0.1),
				"hand_l": "open", "hand_r": "open", "lift": 0.35, "head_nod": -10})],
			["Falling", P({"spine": V(0, 1, -0.3), "upper_arm_l": V(0.8, 0.5, 0.1), "lower_arm_l": V(0.6, 0.8, 0.0), "upper_arm_r": V(-0.85, 0.3, 0.2), "lower_arm_r": V(-0.5, 0.85, 0.2),
				"upper_leg_l": V(0.1, -0.6, 0.8), "lower_leg_l": V(0, -1, 0.1), "upper_leg_r": V(-0.15, -1, 0.2), "lower_leg_r": V(0, -0.7, -0.7),
				"hand_l": "tense", "hand_r": "tense", "lift": 0.4, "head_nod": 15})],
			["Throwing", P(merge(_stagger(), {"upper_arm_r": V(-0.7, 0.55, -0.45), "lower_arm_r": V(-0.15, 0.95, -0.25), "hand_r": "grip",
				"upper_arm_l": V(0.35, 0.05, 0.95), "lower_arm_l": V(0.15, 0.1, 1), "hand_l": "open", "chest_turn": -35, "hips_turn": -15}))],
			["Lunge", P(merge(_lunge(), {"spine": V(0, 1, 0.25), "upper_arm_l": V(0.1, -0.3, 0.95), "lower_arm_l": V(0.05, -0.1, 1), "upper_arm_r": V(-0.3, -0.7, -0.6), "lower_arm_r": V(-0.15, -0.6, -0.8)}))],
			["Climbing reach", P({"upper_arm_r": V(-0.12, 1, 0.2), "lower_arm_r": V(-0.05, 1, 0.1), "hand_r": "grip", "upper_arm_l": V(0.35, 0.35, 0.7), "lower_arm_l": V(0.05, 1, 0.2), "hand_l": "grip",
				"upper_leg_l": V(0.12, -0.35, 0.95), "lower_leg_l": V(0.05, -1, -0.1), "head_nod": -25})],
			["Pushing", P(merge(_lunge(), {"spine": V(0, 1, 0.5), "chest": V(0, 1, 0.4), "upper_arm_l": V(0.2, 0.0, 1), "lower_arm_l": V(0.05, 0.1, 1), "upper_arm_r": V(-0.2, 0.0, 1), "lower_arm_r": V(-0.05, 0.1, 1),
				"hand_l": "open", "hand_r": "open", "palm_l": V(0, 0, 1), "palm_r": V(0, 0, 1)}))],
		]],
		["Soldier", [
			["Attention", P({"upper_arm_l": V(0.05, -1, 0.0), "lower_arm_l": V(0.02, -1, 0.0), "hand_l": "fist", "upper_leg_l": V(0.02, -1, 0), "lower_leg_l": V(0.0, -1, 0), "chest_pitch": -6, "head_nod": -3}, true)],
			["At ease", P({"upper_arm_l": V(0.12, -1, -0.32), "lower_arm_l": V(-0.6, -0.5, -0.45), "upper_leg_l": V(0.2, -1, 0), "hand_l": "relaxed"}, true)],
			["Salute", P({"upper_arm_l": V(0.05, -1, 0.0), "lower_arm_l": V(0.02, -1, 0.0), "upper_leg_l": V(0.02, -1, 0), "upper_leg_r": V(-0.02, -1, 0),
				"upper_arm_r": V(-0.85, 0.12, 0.35), "lower_arm_r": V(0.55, 0.8, 0.1), "hand_r": "flat", "palm_r": V(-0.2, -0.4, 0.9), "chest_pitch": -5})],
			["Weapon ready", P(merge(_ready_stance(), {"chest": V(0.05, 1, 0.08), "neck": V(0, 1, 0.15), "upper_arm_r": V(-0.35, -0.8, 0.35), "lower_arm_r": V(0.45, 0.05, 0.9),
				"upper_arm_l": V(0.25, -0.55, 0.75), "lower_arm_l": V(-0.35, 0.15, 0.92), "hand_l": "grip", "hand_r": "grip"}))],
			["Aiming", P(merge(_stagger(), {"chest": V(0.03, 1, 0.05), "neck": V(0, 1, 0.12), "upper_arm_r": V(-0.3, -0.3, 0.9), "lower_arm_r": V(0.2, 0.08, 1),
				"upper_arm_l": V(0.15, -0.15, 1), "lower_arm_l": V(-0.25, 0.1, 1), "hand_l": "grip", "hand_r": "grip", "head_tilt": 6}))],
			["Kneeling aim", P(merge(_kneel_right(), {"spine": V(0, 1, 0.12), "upper_arm_r": V(-0.3, -0.3, 0.9), "lower_arm_r": V(0.2, 0.08, 1), "upper_arm_l": V(0.15, -0.3, 0.95),
				"lower_arm_l": V(-0.25, 0.1, 1), "hand_l": "grip", "hand_r": "grip", "head_tilt": 6}))],
			["March", P({"upper_leg_l": V(0.02, -0.45, 0.9), "lower_leg_l": V(0, -1, 0.0), "upper_arm_l": V(0.08, -1, -0.35), "lower_arm_l": V(0.03, -1, -0.1),
				"upper_arm_r": V(-0.08, -0.8, 0.6), "lower_arm_r": V(-0.03, -0.6, 0.8), "hand_l": "fist", "hand_r": "fist", "chest_pitch": -5})],
			["Taking cover", P({"upper_leg_l": V(0.25, -0.45, 0.85), "lower_leg_l": V(0.05, -1, -0.35), "upper_leg_r": V(-0.2, -0.55, 0.8), "lower_leg_r": V(-0.05, -1, -0.4),
				"spine": V(0, 1, 0.45), "chest": V(0, 1, 0.3), "upper_arm_r": V(-0.3, -0.8, 0.4), "lower_arm_r": V(0.4, 0.3, 0.85), "upper_arm_l": V(0.25, -0.6, 0.7), "lower_arm_l": V(-0.3, 0.2, 0.9),
				"hand_l": "grip", "hand_r": "grip", "head_turn": 30})],
		]],
		["Pleading", [
			["Kneeling plea", P(merge(_kneel_both(), merge(_prayer(), {"upper_arm_l": V(0.25, -0.5, 0.8), "lower_arm_l": V(-0.45, 0.65, 0.6),
				"upper_arm_r": V(-0.25, -0.5, 0.8), "lower_arm_r": V(0.45, 0.65, 0.6), "head_nod": -20, "spine": V(0, 1, 0.1)})))],
			["Begging, palms up", P(merge(_stagger(), {"spine": V(0, 1, 0.25), "upper_arm_l": V(0.25, -0.6, 0.75), "lower_arm_l": V(0.1, -0.1, 1), "hand_l": "cupped", "palm_l": V(0, 1, 0),
				"head_nod": -12}), true)],
			["Hands to heart", P(merge(_weight_right(), {"upper_arm_l": V(0.3, -0.9, 0.25), "lower_arm_l": V(-0.55, 0.75, 0.35), "hand_l": "flat", "palm_l": V(0, 0, -1),
				"upper_arm_r": V(-0.3, -0.9, 0.3), "lower_arm_r": V(0.7, 0.6, 0.4), "hand_r": "flat", "palm_r": V(0, 0, -1), "head_tilt": 12, "head_nod": -5}))],
			["Despair", P(merge(_kneel_both(), {"spine": V(0, 1, 0.45), "chest": V(0, 1, 0.35), "neck": V(0, 0.7, 0.7), "head_nod": 30,
				"upper_arm_l": V(0.1, -1, 0.3), "lower_arm_l": V(0.02, -1, 0.3), "upper_arm_r": V(-0.1, -1, 0.3), "lower_arm_r": V(-0.02, -1, 0.3)}))],
			["Offering", P(merge(_stagger(), {"upper_arm_l": V(0.15, -0.55, 0.85), "lower_arm_l": V(-0.15, 0.1, 1), "hand_l": "cupped", "palm_l": V(0, 1, 0),
				"upper_arm_r": V(-0.15, -0.55, 0.85), "lower_arm_r": V(0.15, 0.1, 1), "hand_r": "cupped", "palm_r": V(0, 1, 0), "head_nod": 15}))],
			["Cowering", P({"upper_leg_l": V(0.25, -0.5, 0.8), "lower_leg_l": V(0.05, -1, -0.3), "upper_leg_r": V(-0.25, -0.5, 0.8), "lower_leg_r": V(-0.05, -1, -0.3),
				"spine": V(0, 1, 0.4), "upper_arm_l": V(0.35, 0.3, 0.85), "lower_arm_l": V(-0.6, 0.7, 0.3), "upper_arm_r": V(-0.35, 0.3, 0.85), "lower_arm_r": V(0.6, 0.7, 0.3),
				"hand_l": "tense", "hand_r": "tense", "palm_l": V(0, 0, 1), "palm_r": V(0, 0, 1), "head_nod": 25, "head_turn": 25})],
			["Reaching out", P(merge(_lunge(), {"spine": V(0, 1, 0.3), "upper_arm_r": V(-0.1, 0.15, 1), "lower_arm_r": V(-0.05, 0.12, 1), "hand_r": "open", "palm_r": V(0, -0.5, 0.8),
				"head_nod": -10}))],
		]],
		["Pin-up", [
			["Hip pop, hand behind head", P(merge(merge(_behind_head_l(), _hip_hand_r()), {"upper_leg_r": V(-0.04, -1, 0), "lower_leg_r": V(0, -1, 0),
				"upper_leg_l": V(-0.08, -1, 0.25), "lower_leg_l": V(0.06, -1, -0.15), "hips_tilt": -10, "chest_tilt": 8, "head_tilt": 10, "head_turn": 12}))],
			["Over the shoulder", P(merge(_weight_right(), {"hips_turn": -25, "chest_turn": -30, "head_turn": 75, "upper_arm_r": V(-0.3, -0.9, -0.3), "lower_arm_r": V(0.3, -0.6, 0.7)}))],
			["Hands on knees", P({"spine": V(0, 1, 0.6), "chest": V(0, 1, 0.5), "head_nod": -20, "upper_leg_l": V(0.1, -1, 0.25), "lower_leg_l": V(0.03, -1, -0.15),
				"upper_arm_l": V(0.2, -0.8, 0.6), "lower_arm_l": V(0.0, -1, 0.3), "hand_l": "flat", "palm_l": V(0, -1, 0)}, true)],
			["Stretch", P({"upper_arm_l": V(0.25, 1, 0.0), "lower_arm_l": V(-0.12, 1, 0.0), "hand_l": "open", "palm_l": V(0, 1, 0), "chest_pitch": -10, "head_nod": -15,
				"upper_leg_l": V(0.05, -1, 0)}, true)],
			["Hands behind head", P(merge(merge(_behind_head_l(), _behind_head_r()), merge(_weight_right(), {"chest_pitch": -8, "spine": V(0, 1, -0.1)})))],
			["Knee pop", P({"upper_leg_l": V(-0.12, -1, 0.3), "lower_leg_l": V(0.15, -1, -0.25), "upper_leg_r": V(-0.03, -1, 0), "lower_leg_r": V(0, -1, 0),
				"upper_arm_l": V(0.25, -0.95, 0.2), "lower_arm_l": V(-0.3, 0.7, 0.6), "upper_arm_r": V(-0.25, -0.95, 0.2), "lower_arm_r": V(0.3, 0.7, 0.6),
				"hand_l": "relaxed", "hand_r": "relaxed", "head_tilt": 12})],
		]],
		["Nonchalant", [
			["Hands in pockets", P(merge(_weight_right(), {"upper_arm_l": V(0.2, -1, -0.12), "lower_arm_l": V(-0.25, -0.95, 0.35), "upper_arm_r": V(-0.2, -1, -0.12), "lower_arm_r": V(0.25, -0.95, 0.35),
				"spine": V(0, 1, -0.05), "head_tilt": 6}))],
			["Shrug", P({"upper_arm_l": V(0.22, -1, 0.0), "lower_arm_l": V(0.45, 0.12, 0.9), "hand_l": "open", "palm_l": V(0, 1, 0), "head_tilt": 12, "chest_pitch": -4}, true)],
			["Checking a watch", P(merge(_weight_right(), {"upper_arm_l": V(0.2, -0.75, 0.6), "lower_arm_l": V(-0.6, 0.3, 0.6), "palm_l": V(0, -1, 0), "head_nod": 25, "head_turn": 15}))],
			["Arms crossed, ankles crossed", P({"upper_arm_l": V(0.22, -1, 0.32), "lower_arm_l": V(-0.95, 0.18, 0.3), "upper_arm_r": V(-0.22, -1, 0.28), "lower_arm_r": V(0.95, 0.24, 0.42),
				"upper_leg_l": V(-0.1, -1, 0.08), "lower_leg_l": V(-0.12, -1, 0.0), "upper_leg_r": V(-0.02, -1, 0), "lower_leg_r": V(0.02, -1, 0), "head_turn": -20})],
			["Bored, looking away", P(merge(_weight_right(), {"head_turn": 55, "head_nod": 5, "upper_arm_l": V(0.22, -1, 0.3), "lower_arm_l": V(-0.9, 0.0, 0.35)}))],
			["Slouch", P({"spine": V(0, 1, 0.2), "chest": V(0, 1, 0.3), "neck": V(0, 1, 0.4), "head_nod": 5, "upper_arm_l": V(0.15, -1, 0.15), "lower_arm_l": V(0.05, -1, 0.2),
				"upper_leg_l": V(0.12, -1, 0.1)}, true)],
		]],
		["Religious", [
			["Praying hands", P(merge(_prayer(), {"head_nod": 15}))],
			["Arms raised (orans)", P({"upper_arm_l": V(0.65, 0.55, 0.2), "lower_arm_l": V(0.3, 0.95, 0.1), "hand_l": "open", "palm_l": V(0, 0, 1), "head_nod": -20}, true)],
			["Kneeling prayer", P(merge(_kneel_both(), merge(_prayer(), {"head_nod": 22})))],
			["Blessing", P(merge(_weight_right(), {"upper_arm_r": V(-0.3, -0.3, 0.9), "lower_arm_r": V(0.0, 1, 0.15), "hand_r": "blessing", "palm_r": V(0, 0, 1),
				"upper_arm_l": V(0.25, -1, 0.25), "lower_arm_l": V(-0.6, 0.3, 0.75), "palm_l": V(0, 1, 0), "head_nod": 5}))],
			["Arms outstretched", P({"upper_arm_l": V(1, 0.05, 0.1), "lower_arm_l": V(1, 0.08, 0.1), "hand_l": "open", "palm_l": V(0, 0, 1), "head_nod": 25, "head_tilt": 10}, true)],
			["Bowed in mourning", P({"spine": V(0, 1, 0.12), "neck": V(0, 0.8, 0.6), "head_nod": 25, "upper_arm_l": V(0.15, -1, 0.2), "lower_arm_l": V(-0.5, -0.8, 0.45),
				"upper_arm_r": V(-0.15, -1, 0.2), "lower_arm_r": V(0.5, -0.8, 0.45), "hand_l": "relaxed", "hand_r": "relaxed"})],
			["Lifting an offering", P({"upper_arm_l": V(0.25, 0.75, 0.6), "lower_arm_l": V(-0.25, 0.9, 0.2), "hand_l": "cupped", "palm_l": V(0, 1, 0), "head_nod": -25, "chest_pitch": -8}, true)],
		]],
		["Artist-inspired", [
			["Frazetta-inspired: barbarian triumph", P({"upper_leg_l": V(0.2, -0.25, 0.95), "lower_leg_l": V(0.05, -1, 0.05), "upper_leg_r": V(-0.15, -1, -0.15), "lower_leg_r": V(-0.05, -1, -0.1),
				"upper_arm_r": V(-0.4, 0.9, 0.05), "lower_arm_r": V(-0.1, 1, -0.1), "hand_r": "grip", "upper_arm_l": V(0.55, -0.7, 0.3), "lower_arm_l": V(0.2, -0.3, 0.9), "hand_l": "fist",
				"chest_turn": -20, "chest_pitch": -10, "head_turn": 25, "head_nod": -10})],
			["Frazetta-inspired: axe swing", P(merge(_lunge(), {"chest_turn": -45, "hips_turn": -15, "spine": V(0, 1, 0.2), "upper_arm_r": V(-0.6, 0.7, -0.4), "lower_arm_r": V(-0.3, 0.9, -0.4),
				"upper_arm_l": V(-0.1, 0.6, -0.5), "lower_arm_l": V(-0.5, 0.8, -0.2), "hand_l": "grip", "hand_r": "grip", "head_turn": 35}))],
			["Frazetta-inspired: brooding warrior", P(merge(_weight_right(), {"upper_arm_l": V(0.15, -0.9, 0.45), "lower_arm_l": V(-0.35, -0.65, 0.7), "upper_arm_r": V(-0.15, -0.9, 0.45),
				"lower_arm_r": V(0.35, -0.65, 0.7), "hand_l": "grip", "hand_r": "grip", "spine": V(0, 1, 0.12), "head_nod": 18, "head_turn": -15}))],
			["Classical: David-style contrapposto", P(merge(_weight_right(), {"upper_arm_l": V(0.35, -0.1, 0.25), "lower_arm_l": V(-0.4, 0.85, 0.1), "hand_l": "relaxed",
				"upper_arm_r": V(-0.12, -1, 0.0), "lower_arm_r": V(-0.05, -1, 0.05), "head_turn": 35, "chest_turn": 5}))],
			["Classical: discus thrower", P({"upper_leg_r": V(-0.1, -0.6, 0.8), "lower_leg_r": V(-0.02, -1, 0.0), "upper_leg_l": V(0.15, -0.8, -0.55), "lower_leg_l": V(0.05, -0.6, -0.8),
				"spine": V(0, 1, 0.55), "chest": V(0, 1, 0.45), "chest_turn": -55, "upper_arm_r": V(-0.6, 0.45, -0.6), "lower_arm_r": V(-0.5, 0.5, -0.7), "hand_r": "grip",
				"upper_arm_l": V(0.35, -0.85, 0.4), "lower_arm_l": V(-0.6, -0.4, 0.6), "head_turn": -40})],
			["Classical: the thinker", P({"upper_leg_l": V(0.15, -0.08, 1), "lower_leg_l": V(0.05, -1, 0.05), "upper_leg_r": V(-0.15, -0.08, 1), "lower_leg_r": V(-0.05, -1, 0.05),
				"spine": V(0, 1, 0.55), "chest": V(0, 1, 0.45), "head_nod": 20, "upper_arm_r": V(-0.05, -0.85, 0.55), "lower_arm_r": V(0.15, 0.9, 0.35), "hand_r": "relaxed",
				"upper_arm_l": V(0.2, -0.85, 0.5), "lower_arm_l": V(-0.3, -0.5, 0.8)})],
			["Art nouveau-inspired: framing the face", P(merge(_weight_right(), {"upper_arm_l": V(0.45, 0.85, 0.15), "lower_arm_l": V(-0.6, 0.35, 0.2), "hand_l": "relaxed",
				"upper_arm_r": V(-0.45, 0.85, 0.15), "lower_arm_r": V(0.6, 0.35, 0.2), "hand_r": "relaxed", "head_tilt": 15, "head_turn": 10, "chest_tilt": 8}))],
			["Art nouveau-inspired: holding flowers", P(merge(_weight_right(), {"upper_arm_l": V(0.25, -0.9, 0.3), "lower_arm_l": V(-0.6, 0.7, 0.35), "hand_l": "grip",
				"upper_arm_r": V(-0.25, -0.9, 0.3), "lower_arm_r": V(0.6, 0.55, 0.45), "hand_r": "cupped", "head_tilt": 18, "head_nod": 10}))],
			["Illustration-inspired: confident stride", P({"upper_leg_l": V(0, -1, 0.35), "lower_leg_l": V(0, -1, 0.05), "upper_leg_r": V(0, -1, -0.25), "lower_leg_r": V(0, -0.85, -0.5),
				"upper_arm_r": V(-0.2, -1, -0.12), "lower_arm_r": V(0.25, -0.95, 0.35), "upper_arm_l": V(0.12, -1, 0.3), "lower_arm_l": V(0.05, -0.9, 0.45),
				"chest_pitch": -6, "head_nod": -8, "head_turn": 15})],
		]],
	]


# ---- Class archetypes ---------------------------------------------------------------

static func _crouch() -> Dictionary:
	return {"upper_leg_l": V(0.3, 0.15, 1), "lower_leg_l": V(0.05, -1, -0.35), "upper_leg_r": V(-0.3, 0.15, 1), "lower_leg_r": V(-0.05, -1, -0.35),
		"spine": V(0, 1, 0.5), "chest": V(0, 1, 0.3)}


static func _sneak() -> Dictionary:
	return {"upper_leg_l": V(0.12, -0.75, 0.6), "lower_leg_l": V(0.05, -1, -0.2), "upper_leg_r": V(-0.12, -0.95, -0.25), "lower_leg_r": V(-0.02, -0.8, -0.6),
		"spine": V(0, 1, 0.35), "chest": V(0, 1, 0.15)}


static func _run() -> Dictionary:
	return {"upper_leg_l": V(0.05, -0.4, 0.9), "lower_leg_l": V(0, -1, -0.3), "upper_leg_r": V(-0.05, -0.9, -0.45), "lower_leg_r": V(0, -0.6, -0.8),
		"spine": V(0, 1, 0.45), "chest": V(0, 1, 0.2)}


static func _seated() -> Dictionary:
	return {"upper_leg_l": V(0.1, -0.05, 1), "lower_leg_l": V(0.03, -1, 0.05), "upper_leg_r": V(-0.1, -0.05, 1), "lower_leg_r": V(-0.03, -1, 0.05)}


static func _staff_side_r() -> Dictionary:
	# staff held upright at the right side, hand at chest height
	return {"upper_arm_r": V(-0.35, -0.75, 0.4), "lower_arm_r": V(-0.05, 0.6, 0.8), "hand_r": "grip", "palm_r": V(1, 0, 0)}


static func _shoulder_weapon_r() -> Dictionary:
	return {"upper_arm_r": V(-0.55, -0.45, 0.6), "lower_arm_r": V(0.35, 0.9, -0.2), "hand_r": "grip", "palm_r": V(1, 0, 0)}


static func _overhead_2h() -> Dictionary:
	return {"upper_arm_l": V(0.3, 0.92, 0.25), "lower_arm_l": V(-0.45, 0.85, 0.1), "upper_arm_r": V(-0.3, 0.92, 0.25), "lower_arm_r": V(0.45, 0.85, 0.1),
		"hand_l": "grip", "hand_r": "grip"}


static func _daggers_low() -> Dictionary:
	return {"upper_arm_l": V(0.35, -0.7, 0.5), "lower_arm_l": V(-0.1, -0.2, 1), "hand_l": "fist", "palm_l": V(0, -1, 0),
		"upper_arm_r": V(-0.35, -0.7, 0.5), "lower_arm_r": V(0.1, -0.2, 1), "hand_r": "fist", "palm_r": V(0, -1, 0)}


static func _bow_draw() -> Dictionary:
	return {"upper_arm_l": V(0.15, 0.08, 1), "lower_arm_l": V(0.1, 0.08, 1), "hand_l": "grip", "palm_l": V(-1, 0, 0),
		"upper_arm_r": V(-0.8, 0.12, -0.45), "lower_arm_r": V(0.7, 0.12, 0.7), "hand_r": "pinch", "chest_turn": 20, "head_turn": -15}


static func class_categories() -> Array:
	return [
		["Class: Barbarian", [
			["War cry, axe raised", P(merge(_wide(), {"upper_arm_r": V(-0.3, 0.95, 0.1), "lower_arm_r": V(-0.1, 1, 0.05), "hand_r": "grip",
				"upper_arm_l": V(0.6, -0.6, 0.3), "lower_arm_l": V(0.5, -0.4, 0.6), "hand_l": "fist", "chest_pitch": -12, "head_nod": -25}))],
			["Greatsword on the shoulder", P(merge(merge(_weight_right(), _shoulder_weapon_r()), merge(_hip_hand_l(), {"head_tilt": 5, "head_nod": -5})))],
			["Two-handed overhead chop", P(merge(_lunge(), merge(_overhead_2h(), {"chest_pitch": -12, "head_nod": 5})))],
			["Berserker charge", P(merge(_run(), {"upper_arm_r": V(-0.35, 0.3, -0.85), "lower_arm_r": V(-0.2, 0.7, -0.6), "hand_r": "grip",
				"upper_arm_l": V(0.2, -0.3, 0.9), "lower_arm_l": V(0.1, 0.1, 1), "hand_l": "fist", "head_nod": -10}))],
			["Foot on the fallen", P({"upper_leg_l": V(0.12, 0.05, 1), "lower_leg_l": V(0.02, -1, 0.05), "upper_leg_r": V(-0.12, -1, -0.05), "lower_leg_r": V(-0.03, -1, 0),
				"upper_arm_r": V(-0.35, 0.9, 0.2), "lower_arm_r": V(-0.1, 1, 0.1), "hand_r": "fist", "upper_arm_l": V(0.3, -0.85, 0.4), "lower_arm_l": V(0.05, -1, 0.3),
				"hand_l": "grip", "head_nod": -15})],
			["Brooding on a throne", P(merge(_seated(), {"upper_leg_l": V(0.45, -0.05, 0.9), "lower_leg_l": V(0.1, -1, 0.1), "spine": V(0, 1, 0.15),
				"upper_arm_r": V(-0.3, -0.9, 0.35), "lower_arm_r": V(0.3, 0.85, 0.4), "hand_r": "fist", "upper_arm_l": V(0.35, -0.85, 0.3), "lower_arm_l": V(0.05, -0.3, 1),
				"hand_l": "grip", "head_nod": 12, "head_tilt": -8}))],
		]],
		["Class: Knight & paladin", [
			["Shield wall", P(merge(_ready_stance(), {"upper_arm_l": V(0.25, -0.3, 0.9), "lower_arm_l": V(-0.5, 0.2, 0.85), "hand_l": "grip", "palm_l": V(-1, 0, 0),
				"upper_arm_r": V(-0.5, 0.4, 0.3), "lower_arm_r": V(0.2, 0.6, 0.8), "hand_r": "grip", "head_nod": 8}))],
			["Hands on the pommel", P({"upper_arm_l": V(0.15, -0.9, 0.45), "lower_arm_l": V(-0.35, -0.65, 0.7), "upper_arm_r": V(-0.15, -0.9, 0.45),
				"lower_arm_r": V(0.35, -0.65, 0.7), "hand_l": "grip", "hand_r": "grip", "upper_leg_l": V(0.12, -1, 0), "upper_leg_r": V(-0.12, -1, 0), "head_nod": -5})],
			["Blade salute", P({"upper_arm_r": V(-0.25, -0.6, 0.75), "lower_arm_r": V(0.5, 0.85, 0.2), "hand_r": "grip", "palm_r": V(1, 0, 0), "chest_pitch": -4})],
			["Oath on one knee", P(merge(_kneel_right(), {"upper_arm_l": V(0.15, -0.8, 0.55), "lower_arm_l": V(-0.35, -0.55, 0.75), "upper_arm_r": V(-0.15, -0.8, 0.55),
				"lower_arm_r": V(0.35, -0.55, 0.75), "hand_l": "grip", "hand_r": "grip", "head_nod": 20}))],
			["Holy smite, sword to the sky", P(merge(_stagger(), {"upper_arm_r": V(-0.15, 1, 0.05), "lower_arm_r": V(-0.05, 1, 0.02), "hand_r": "grip",
				"upper_arm_l": V(0.3, 0.1, 0.95), "lower_arm_l": V(0.1, 0.3, 0.95), "hand_l": "open", "palm_l": V(0, 0, 1), "head_nod": -30}))],
			["Charging, lance couched", P(merge(_run(), {"upper_arm_r": V(-0.2, -0.6, 0.25), "lower_arm_r": V(0.15, -0.1, 1), "hand_r": "grip",
				"upper_arm_l": V(0.3, -0.4, 0.85), "lower_arm_l": V(-0.4, 0.15, 0.9), "hand_l": "grip", "head_nod": -5}))],
		]],
		["Class: Rogue & assassin", [
			["Crouched on a ledge", P(merge(_crouch(), merge(_daggers_low(), {"head_nod": -20, "head_turn": 15})))],
			["Sneaking", P(merge(_sneak(), merge(_daggers_low(), {"head_nod": -5, "head_turn": -20})))],
			["Backstab", P(merge(_lunge(), {"upper_arm_r": V(-0.1, -0.1, 1), "lower_arm_r": V(0, -0.2, 1), "hand_r": "grip", "palm_r": V(1, 0, 0),
				"upper_arm_l": V(0.1, 0.1, 1), "lower_arm_l": V(-0.35, 0.25, 0.9), "hand_l": "claw", "spine": V(0, 1, 0.3), "head_nod": 10}))],
			["Shh — finger to the lips", P(merge(_weight_right(), {"upper_arm_r": V(-0.2, -0.9, 0.4), "lower_arm_r": V(0.45, 0.85, 0.3), "hand_r": "point",
				"upper_arm_l": V(0.3, -0.85, 0.3), "lower_arm_l": V(0.05, -0.5, 0.85), "hand_l": "grip", "head_tilt": -8, "head_nod": 5}))],
			["Twin daggers ready", P(merge(_ready_stance(), merge(_daggers_low(), {"spine": V(0, 1, 0.25), "head_nod": 8})))],
			["Leaping strike", P({"upper_leg_l": V(0.15, 0.2, 1), "lower_leg_l": V(0, -1, -0.6), "upper_leg_r": V(-0.15, -0.4, 0.9), "lower_leg_r": V(0, -1, -0.7),
				"upper_arm_r": V(-0.2, 0.9, 0.3), "lower_arm_r": V(0, 0.4, 0.9), "hand_r": "fist", "upper_arm_l": V(0.7, 0.3, -0.3), "lower_arm_l": V(0.8, 0.1, -0.2),
				"hand_l": "open", "spine": V(0, 1, 0.3), "lift": 0.45, "head_nod": 10})],
			["Hooded, leaning on a wall", P(merge(_weight_right(), {"upper_leg_l": V(-0.05, -1, 0.1), "lower_leg_l": V(-0.25, -0.95, -0.2), "spine": V(0.15, 1, -0.1),
				"upper_arm_l": V(0.22, -1, 0.32), "lower_arm_l": V(-0.95, 0.18, 0.3), "upper_arm_r": V(-0.22, -1, 0.28), "lower_arm_r": V(0.95, 0.24, 0.42), "head_nod": 15}))],
		]],
		["Class: Hunter & ranger", [
			["Full draw, aiming", P(merge(_ready_stance(), _bow_draw()))],
			["Kneeling shot", P(merge(_kneel_right(), _bow_draw()))],
			["Tracking, hand to the ground", P(merge(_crouch(), {"upper_arm_l": V(0.25, -1, 0.4), "lower_arm_l": V(0.05, -1, 0.4), "hand_l": "open", "palm_l": V(0, -1, 0),
				"upper_arm_r": V(-0.25, -0.85, 0.45), "lower_arm_r": V(0.1, -0.3, 1), "head_nod": -10, "head_turn": 20}))],
			["Spear throw wind-up", P(merge(_stagger(), {"upper_arm_r": V(-0.45, 0.45, -0.75), "lower_arm_r": V(-0.1, 0.75, 0.6), "hand_r": "grip",
				"upper_arm_l": V(0.25, 0.25, 0.95), "lower_arm_l": V(0.1, 0.3, 1), "hand_l": "open", "chest_turn": 25, "chest_pitch": -8}))],
			["Scanning the horizon", P(merge(_weight_right(), {"upper_arm_r": V(-0.45, 0.2, 0.85), "lower_arm_r": V(0.65, 0.5, 0.15), "hand_r": "flat", "palm_r": V(0, -1, 0),
				"upper_arm_l": V(0.15, -1, 0.1), "lower_arm_l": V(0.05, -1, 0.2), "hand_l": "grip", "head_turn": 15, "head_nod": -5}))],
			["Trap set, waiting", P(merge(_kneel_both(), {"spine": V(0, 1, 0.3), "upper_arm_l": V(0.2, -0.85, 0.5), "lower_arm_l": V(0, -0.4, 0.9),
				"upper_arm_r": V(-0.2, -0.85, 0.5), "lower_arm_r": V(0, -0.4, 0.9), "head_nod": -15}))],
		]],
		["Class: Wizard", [
			["Pondering, staff planted", P(merge(merge(_weight_right(), _staff_side_r()), {"upper_arm_l": V(0.2, -1, 0.35), "lower_arm_l": V(-0.35, 0.9, 0.3),
				"hand_l": "claw", "palm_l": V(0, 0, -1), "head_nod": 15, "head_turn": 10}))],
			["Casting, staff forward", P(merge(_ready_stance(), {"upper_arm_r": V(-0.3, 0, 1), "lower_arm_r": V(-0.1, 0.4, 0.9), "hand_r": "grip",
				"upper_arm_l": V(0.35, 0.35, 0.85), "lower_arm_l": V(0.15, 0.45, 0.9), "hand_l": "open", "palm_l": V(0, 0, 1), "head_nod": -8}))],
			["Fireball between the hands", P(merge(_stagger(), {"upper_arm_l": V(0.2, -0.6, 0.6), "lower_arm_l": V(-0.7, -0.1, 0.6), "hand_l": "cupped", "palm_l": V(-1, 0, 0),
				"upper_arm_r": V(-0.45, -0.65, 0.35), "lower_arm_r": V(-0.15, -0.05, 1), "hand_r": "cupped", "palm_r": V(1, 0, 0), "chest_turn": 20, "head_nod": 15}))],
			["Reading a spellbook", P({"upper_arm_l": V(0.15, -0.9, 0.35), "lower_arm_l": V(-0.25, 0.3, 0.92), "palm_l": V(0, 1, 0), "hand_l": "open",
				"head_nod": 32, "chest_pitch": 6}, true)],
			["Arcane barrier", P(merge(merge(_stagger(), _staff_side_r()), {"upper_arm_l": V(0.15, 0.1, 1), "lower_arm_l": V(0.1, 0.15, 1), "hand_l": "open",
				"palm_l": V(0, 0, 1), "head_nod": 5}))],
			["Levitating in meditation", P({"upper_leg_l": V(0.75, -0.1, 0.65), "lower_leg_l": V(-0.8, -0.05, 0.6), "upper_arm_l": V(0.35, -0.9, 0.2),
				"lower_arm_l": V(0.2, -0.4, 0.9), "hand_l": "pinch", "palm_l": V(0, 1, 0), "lift": 0.5, "head_nod": 10}, true)],
		]],
		["Class: Sorcerer & warlock", [
			["Channeling, floating", P({"upper_arm_l": V(0.8, -0.55, 0.2), "lower_arm_l": V(0.75, -0.2, 0.6), "hand_l": "open", "palm_l": V(0, 1, 0),
				"upper_leg_l": V(0.08, -1, 0.15), "lower_leg_l": V(0.02, -1, -0.3), "lift": 0.35, "head_nod": -20}, true)],
			["Clawing at dark power", P(merge(_ready_stance(), {"upper_arm_r": V(-0.2, 0.1, 1), "lower_arm_r": V(-0.1, 0.2, 1), "hand_r": "claw", "palm_r": V(0, 0, 1),
				"upper_arm_l": V(0.5, -0.6, -0.5), "lower_arm_l": V(0.3, -0.3, -0.85), "hand_l": "claw", "chest_pitch": -5, "head_nod": 12}))],
			["Summoning, arms raised", P(merge(_wide(), {"upper_arm_l": V(0.65, 0.65, 0.2), "lower_arm_l": V(0.35, 0.95, 0.1), "hand_l": "open", "palm_l": V(0, 1, 0),
				"head_nod": -30, "chest_pitch": -10}), true)],
			["Eldritch blast", P(merge(_stagger(), {"upper_arm_r": V(-0.15, 0.05, 1), "lower_arm_r": V(-0.05, 0.05, 1), "hand_r": "point", "palm_r": V(0, -1, 0),
				"upper_arm_l": V(0.35, -0.8, 0.2), "lower_arm_l": V(0.15, -0.6, 0.7), "hand_l": "claw", "chest_turn": -12, "head_nod": 5}))],
			["Pact, hand over the heart", P(merge(_weight_right(), {"upper_arm_r": V(-0.25, -0.95, 0.3), "lower_arm_r": V(0.85, 0.4, 0.35), "hand_r": "flat",
				"palm_r": V(0, 0, -1), "upper_arm_l": V(0.6, -0.65, 0.3), "lower_arm_l": V(0.5, -0.2, 0.8), "hand_l": "open", "palm_l": V(0, 1, 0), "head_nod": -10}))],
		]],
		["Class: Lich & necromancer", [
			["Lich lord ascendant", P({"upper_arm_l": V(0.5, 0.45, 0.7), "lower_arm_l": V(0.3, 0.6, 0.75), "hand_l": "claw", "palm_l": V(0, 0, 1),
				"upper_leg_l": V(0.06, -1, 0.1), "lower_leg_l": V(0.02, -1, -0.2), "spine": V(0, 1, -0.1), "lift": 0.25, "head_nod": -10}, true)],
			["Raising the dead", P(merge(_wide(), {"upper_arm_l": V(0.3, -0.5, 0.8), "lower_arm_l": V(0.2, 0.2, 1), "hand_l": "claw", "palm_l": V(0, 1, 0),
				"spine": V(0, 1, 0.15), "head_nod": 20}), true)],
			["Hunched over the phylactery", P(merge(_stagger(), {"spine": V(0, 1, 0.4), "chest": V(0, 1, 0.3), "upper_arm_l": V(0.2, -0.85, 0.45),
				"lower_arm_l": V(-0.55, 0.3, 0.75), "hand_l": "cupped", "palm_l": V(-0.5, 1, 0), "upper_arm_r": V(-0.2, -0.85, 0.45), "lower_arm_r": V(0.55, 0.3, 0.75),
				"hand_r": "cupped", "palm_r": V(0.5, 1, 0), "head_nod": 25}))],
			["Throne of bones", P(merge(merge(_seated(), _staff_side_r()), {"upper_arm_l": V(0.35, -0.85, 0.3), "lower_arm_l": V(0.05, -0.3, 1), "hand_l": "claw",
				"palm_l": V(0, -1, 0), "spine": V(0, 1, -0.1), "head_nod": 10, "head_tilt": 8}))],
			["Death grip, reaching out", P(merge(_stagger(), {"upper_arm_r": V(-0.15, 0.2, 1), "lower_arm_r": V(-0.05, 0.25, 1), "hand_r": "claw", "palm_r": V(0, 0, 1),
				"upper_arm_l": V(0.3, -0.9, 0.1), "lower_arm_l": V(0.2, -0.8, 0.4), "hand_l": "claw", "spine": V(0, 1, 0.2), "head_nod": 10}))],
			["Commanding the horde", P(merge(_weight_right(), merge(_staff_side_r(), {"upper_arm_l": V(0.75, 0.05, 0.6), "lower_arm_l": V(0.7, 0.1, 0.7), "hand_l": "point",
				"chest_turn": 15, "head_turn": 20, "head_nod": -8})))],
		]],
		["Class: Cleric", [
			["Healing hands", P(merge(_stagger(), {"upper_arm_l": V(0.25, -0.5, 0.85), "lower_arm_l": V(0.05, -0.1, 1), "hand_l": "open", "palm_l": V(0, 0, 1),
				"head_nod": 12}), true)],
			["Holy symbol raised", P(merge(_stagger(), {"upper_arm_r": V(-0.25, 0.6, 0.75), "lower_arm_r": V(-0.05, 0.75, 0.65), "hand_r": "fist",
				"upper_arm_l": V(0.3, -0.85, 0.3), "lower_arm_l": V(0.1, -0.5, 0.85), "hand_l": "grip", "head_nod": -15}))],
			["Mace and shield, steadfast", P(merge(_ready_stance(), {"upper_arm_l": V(0.25, -0.4, 0.85), "lower_arm_l": V(-0.5, 0.15, 0.85), "hand_l": "grip",
				"upper_arm_r": V(-0.45, -0.3, -0.4), "lower_arm_r": V(-0.2, 0.7, 0.3), "hand_r": "grip"}))],
			["Kneeling vigil", P(merge(_kneel_right(), merge(_prayer(), {"head_nod": 25})))],
		]],
		["Class: Druid", [
			["Communing with the earth", P(merge(_kneel_right(), {"upper_arm_l": V(0.2, -1, 0.35), "lower_arm_l": V(0.05, -1, 0.3), "hand_l": "open", "palm_l": V(0, -1, 0),
				"spine": V(0, 1, 0.35), "head_nod": 20}))],
			["Calling the beasts", P(merge(merge(_weight_right(), _staff_side_r()), {"upper_arm_l": V(0.5, 0.75, 0.3), "lower_arm_l": V(0.2, 0.95, 0.2), "hand_l": "open",
				"palm_l": V(0, 0, 1), "head_nod": -25}))],
			["Mid-shapeshift, hunched", P(merge(_crouch(), {"upper_arm_l": V(0.4, -0.6, 0.7), "lower_arm_l": V(0.1, -0.8, 0.6), "hand_l": "claw",
				"upper_arm_r": V(-0.4, -0.6, 0.7), "lower_arm_r": V(-0.1, -0.8, 0.6), "hand_r": "claw", "head_nod": -25}))],
			["Vine-weaving", P(merge(_stagger(), {"upper_arm_l": V(0.6, -0.2, 0.75), "lower_arm_l": V(0.2, 0.3, 0.95), "hand_l": "open", "palm_l": V(0, 1, 0),
				"upper_arm_r": V(-0.5, -0.5, 0.65), "lower_arm_r": V(-0.3, -0.1, 0.95), "hand_r": "relaxed", "palm_r": V(0, -1, 0), "head_nod": 10, "head_turn": 15}))],
		]],
		["Class: Monk", [
			["Horse stance, fist chambered", P(merge({"upper_leg_l": V(0.5, -0.55, 0.3), "lower_leg_l": V(0.1, -1, 0), "upper_leg_r": V(-0.5, -0.55, 0.3), "lower_leg_r": V(-0.1, -1, 0)},
				{"upper_arm_r": V(-0.2, -0.75, -0.6), "lower_arm_r": V(0.05, 0.2, 1), "hand_r": "fist", "palm_r": V(0, 1, 0),
				"upper_arm_l": V(0.1, -0.1, 1), "lower_arm_l": V(0.05, -0.05, 1), "hand_l": "fist", "palm_l": V(0, -1, 0)}))],
			["Crane stance", P({"upper_leg_l": V(0.05, 0.1, 1), "lower_leg_l": V(0.02, -1, -0.2), "upper_arm_l": V(0.85, 0.35, -0.1), "lower_arm_l": V(0.7, 0.6, 0.2),
				"hand_l": "pinch", "upper_arm_r": V(-0.2, 0.2, 0.95), "lower_arm_r": V(-0.05, 0.6, 0.8), "hand_r": "flat", "palm_r": V(1, 0, 0)})],
			["Palm strike", P(merge(_lunge(), {"upper_arm_r": V(-0.1, 0.05, 1), "lower_arm_r": V(-0.05, 0.05, 1), "hand_r": "flat", "palm_r": V(0, 0, 1),
				"upper_arm_l": V(0.2, -0.75, -0.6), "lower_arm_l": V(-0.05, 0.2, 1), "hand_l": "fist", "chest_turn": -15}))],
			["Meditating", P({"upper_leg_l": V(0.75, -0.1, 0.65), "lower_leg_l": V(-0.8, -0.05, 0.6), "upper_arm_l": V(0.3, -1, 0.15), "lower_arm_l": V(0.1, -0.5, 0.85),
				"hand_l": "pinch", "palm_l": V(0, 1, 0), "head_nod": 12}, true)],
			["Flying kick", P({"upper_leg_r": V(-0.05, 0.05, 1), "lower_leg_r": V(-0.02, 0.05, 1), "upper_leg_l": V(0.1, -0.5, -0.8), "lower_leg_l": V(0, -1, 0.5),
				"spine": V(0, 1, -0.3), "upper_arm_l": V(0.6, 0.3, -0.7), "lower_arm_l": V(0.5, 0.4, -0.75), "hand_l": "flat", "upper_arm_r": V(-0.3, -0.7, 0.5),
				"lower_arm_r": V(0.3, 0.8, 0.4), "hand_r": "fist", "lift": 0.5})],
		]],
		["Class: Bard", [
			["Playing a lute", P(merge(_weight_right(), {"upper_arm_l": V(0.55, -0.45, 0.6), "lower_arm_l": V(0.5, 0.35, 0.8), "hand_l": "claw", "palm_l": V(-1, 0, 0),
				"upper_arm_r": V(-0.25, -0.95, 0.2), "lower_arm_r": V(0.85, -0.2, 0.45), "hand_r": "pinch", "head_tilt": 10, "head_nod": 15}))],
			["Grand bow to the audience", P({"spine": V(0, 0.7, 0.75), "chest": V(0, 0.8, 0.5), "upper_arm_r": V(-0.25, -0.95, 0.3), "lower_arm_r": V(0.85, 0.3, 0.4),
				"hand_r": "flat", "upper_arm_l": V(0.75, -0.3, -0.5), "lower_arm_l": V(0.8, 0.05, -0.5), "hand_l": "open",
				"upper_leg_r": V(-0.05, -0.95, -0.3), "lower_leg_r": V(0, -1, 0.0), "head_nod": 10})],
			["Raising a toast", P(merge(_weight_right(), merge(_hip_hand_l(), {"upper_arm_r": V(-0.35, 0.6, 0.7), "lower_arm_r": V(-0.1, 0.9, 0.4), "hand_r": "grip",
				"head_nod": -12, "head_tilt": 6})))],
			["Storytelling, arms wide", P(merge(_stagger(), {"upper_arm_l": V(0.75, -0.3, 0.55), "lower_arm_l": V(0.6, 0.2, 0.75), "hand_l": "open", "palm_l": V(0, 1, 0.3),
				"head_tilt": 8}), true)],
		]],
		["Class: Gunslinger & pirate", [
			["Quick draw", P(merge(_ready_stance(), {"upper_arm_r": V(-0.25, -0.95, 0.15), "lower_arm_r": V(-0.05, -0.2, 1), "hand_r": "grip", "palm_r": V(1, 0, 0),
				"upper_arm_l": V(0.35, -0.85, 0.3), "lower_arm_l": V(0.2, -0.5, 0.8), "hand_l": "open", "spine": V(0, 1, 0.15), "head_nod": 8}))],
			["Dual pistols, arms crossed out", P(merge(_wide(), {"upper_arm_r": V(0.2, 0.05, 1), "lower_arm_r": V(0.3, 0.05, 1), "hand_r": "grip", "palm_r": V(1, 0, 0),
				"upper_arm_l": V(-0.2, 0.05, 1), "lower_arm_l": V(-0.3, 0.05, 1), "hand_l": "grip", "palm_l": V(-1, 0, 0), "head_nod": 5}))],
			["Cutlass pointed, boot on a crate", P({"upper_leg_l": V(0.12, 0.05, 1), "lower_leg_l": V(0.02, -1, 0.05), "upper_arm_r": V(-0.2, 0.05, 1),
				"lower_arm_r": V(-0.1, 0.1, 1), "hand_r": "grip", "upper_arm_l": V(0.2, -0.95, 0.3), "lower_arm_l": V(0.35, -0.6, 0.7), "hand_l": "relaxed",
				"spine": V(0, 1, 0.15), "head_nod": -5})],
			["Spyglass to the eye", P(merge(_weight_right(), {"upper_arm_r": V(-0.4, 0.1, 0.9), "lower_arm_r": V(0.55, 0.55, 0.6), "hand_r": "grip",
				"upper_arm_l": V(0.2, -0.3, 0.95), "lower_arm_l": V(-0.3, 0.6, 0.75), "hand_l": "grip", "head_turn": 10}))],
		]],
	]


static func categories() -> Array:
	var c := _base_categories()
	c.append_array(class_categories())
	c.append_array(frazetta_categories())
	c.append_array(tarot_categories())
	c.append_array(painting_categories())
	c.append_array(template_categories())
	c.append_array(statue_categories())
	return c


# ---- Frazetta-inspired: the recurring archetypes of 1960s–70s heroic fantasy paintings --------
# (triumph on a mound, the brooding warrior, the clinging figure, the sorceress, the coiled
# swing). Named for the pose, not for any particular painting.

static func frazetta_categories() -> Array:
	return [
		["Frazetta-inspired", [
			["Summit triumph, weapon held high", P({"upper_leg_l": V(0.14, -0.45, 0.88), "lower_leg_l": V(0.05, -1, -0.08),
				"upper_leg_r": V(-0.14, -1, -0.18), "lower_leg_r": V(-0.05, -1, -0.12),
				"upper_arm_r": V(-0.35, 0.93, 0.05), "lower_arm_r": V(-0.15, 1, -0.05), "hand_r": "grip", "palm_r": V(1, 0, 0),
				"upper_arm_l": V(0.45, -0.85, 0.1), "lower_arm_l": V(0.3, -0.9, 0.25), "hand_l": "fist",
				"chest_pitch": -12, "head_nod": -20, "head_turn": 15, "hips_tilt": 4})],
			["Brooding, sword point-down, hands on the pommel", P(merge(_wide(), {"upper_arm_l": V(0.15, -0.8, 0.55), "lower_arm_l": V(-0.45, -0.3, 0.85),
				"upper_arm_r": V(-0.15, -0.8, 0.55), "lower_arm_r": V(0.45, -0.3, 0.85), "hand_l": "grip", "hand_r": "grip",
				"palm_l": V(-0.3, 0, 1), "palm_r": V(0.3, 0, 1), "head_nod": 18, "head_turn": -8, "chest_pitch": 4}))],
			["Clinging at the hero's leg", P(merge(_kneel_both(), {"upper_arm_l": V(0.25, 0.0, 0.95), "lower_arm_l": V(-0.75, 0.15, 0.6), "hand_l": "claw",
				"upper_arm_r": V(-0.25, 0.05, 0.95), "lower_arm_r": V(0.75, 0.2, 0.6), "hand_r": "claw",
				"spine": V(0, 1, 0.25), "head_nod": -25, "head_tilt": 12, "head_turn": -10}))],
			["Axe wind-up, torso coiled", P(merge(_ready_stance(), {"upper_arm_r": V(-0.55, 0.55, -0.6), "lower_arm_r": V(-0.1, 0.9, -0.4), "hand_r": "grip",
				"upper_arm_l": V(-0.3, 0.5, 0.6), "lower_arm_l": V(-0.5, 0.7, -0.3), "hand_l": "grip",
				"chest_turn": -35, "hips_turn": -15, "head_turn": 30, "head_nod": -5}))],
			["Rearing back, blade overhead, roaring", P(merge(_stagger(), merge(_overhead_2h(), {"chest_pitch": -18, "head_nod": -25, "spine": V(0, 1, -0.12)})))],
			["Mounted, weapon raised (sit on a horse)", P({"upper_leg_l": V(0.45, -0.35, 0.8), "lower_leg_l": V(0.15, -1, -0.05),
				"upper_leg_r": V(-0.45, -0.35, 0.8), "lower_leg_r": V(-0.15, -1, -0.05),
				"upper_arm_r": V(-0.3, 0.95, 0.1), "lower_arm_r": V(-0.1, 1, 0.05), "hand_r": "grip", "palm_r": V(1, 0, 0),
				"upper_arm_l": V(0.2, -0.6, 0.75), "lower_arm_l": V(-0.1, -0.2, 1), "hand_l": "fist", "palm_l": V(0, -1, 0),
				"chest_pitch": -8, "head_nod": -10, "head_turn": 10})],
			["Panther crouch, ready to spring", P(merge(_crouch(), {"upper_arm_l": V(0.3, -0.5, 0.8), "lower_arm_l": V(0.1, -0.6, 0.8), "hand_l": "claw",
				"upper_arm_r": V(-0.45, -0.3, -0.8), "lower_arm_r": V(-0.2, -0.6, -0.75), "hand_r": "grip", "head_nod": -20, "head_turn": 5}))],
			["Sorceress invoking, arms raised", P(merge(_weight_right(), {"upper_arm_l": V(0.55, 0.8, 0.15), "lower_arm_l": V(0.45, 0.85, 0.2), "hand_l": "open", "palm_l": V(0, 0.4, 1),
				"upper_arm_r": V(-0.55, 0.8, 0.15), "lower_arm_r": V(-0.45, 0.85, 0.2), "hand_r": "open", "palm_r": V(0, 0.4, 1),
				"head_nod": -20, "chest_pitch": -12}))],
			["Reclining on the rock, arm behind the head", P(merge(merge(_seated(), _behind_head_r()), {"upper_leg_l": V(0.15, 0.25, 0.95), "lower_leg_l": V(0.05, -1, 0.1),
				"spine": V(0, 1, -0.35), "upper_arm_l": V(0.35, -0.85, -0.4), "lower_arm_l": V(0.15, -1, -0.1), "hand_l": "flat", "palm_l": V(0, -1, 0),
				"head_tilt": 10, "head_turn": 15, "chest_turn": 10}))],
			["Standing over the fallen, arm thrown out", P(merge(_ready_stance(), {"upper_arm_l": V(0.45, 0.0, 0.9), "lower_arm_l": V(0.2, 0.3, 0.95), "hand_l": "fist",
				"upper_arm_r": V(-0.4, -0.7, -0.5), "lower_arm_r": V(-0.2, -0.6, -0.75), "hand_r": "grip", "chest_pitch": -6, "head_nod": 5}))],
			["Recoiling from the beast", P(merge(_stagger(), {"spine": V(0, 1, -0.25), "chest_pitch": -10,
				"upper_arm_r": V(-0.25, 0.5, 0.8), "lower_arm_r": V(0.6, 0.6, 0.4), "hand_r": "open", "palm_r": V(0, 0, 1),
				"upper_arm_l": V(0.4, -0.75, -0.45), "lower_arm_l": V(0.2, -0.9, -0.3), "hand_l": "open", "head_nod": 8, "head_turn": 25}))],
			["Hurling a spear", P(merge(_lunge(), {"upper_arm_r": V(-0.5, 0.35, -0.8), "lower_arm_r": V(-0.1, 0.9, -0.3), "hand_r": "grip",
				"upper_arm_l": V(0.3, 0.1, 0.95), "lower_arm_l": V(0.2, 0.2, 0.95), "hand_l": "open", "palm_l": V(0, -0.5, 1),
				"chest_turn": -25, "head_turn": 20, "chest_pitch": -6}))],
			["Lone warrior, gazing out, hand on the hilt", P(merge(merge(_weight_right(), _hip_hand_l()), {"head_turn": -40, "head_nod": -5, "chest_turn": -10}))],
		]],
	]


# ---- Tarot: the 22 major arcana as figure poses (the traditional card iconography) ------------

static func tarot_categories() -> Array:
	return [
		["Tarot: Major Arcana", [
			["0 The Fool — stepping off, face to the sky", P(merge(_lunge(), {"upper_arm_r": V(-0.45, 0.55, 0.65), "lower_arm_r": V(-0.3, 0.8, 0.5), "hand_r": "grip",
				"upper_arm_l": V(0.55, -0.4, 0.6), "lower_arm_l": V(0.4, 0.1, 0.9), "hand_l": "pinch", "head_nod": -30, "head_turn": 15, "chest_pitch": -8}))],
			["I The Magician — one hand up, one pointing down", P({"upper_arm_r": V(-0.15, 0.95, 0.2), "lower_arm_r": V(-0.05, 1, 0.1), "hand_r": "grip", "palm_r": V(1, 0, 0),
				"upper_arm_l": V(0.3, -0.9, 0.3), "lower_arm_l": V(0.15, -0.95, 0.2), "hand_l": "point", "head_nod": 5, "head_turn": -5})],
			["II The High Priestess — seated, scroll in the lap", P(merge(_seated(), {"upper_arm_l": V(0.2, -0.85, 0.45), "lower_arm_l": V(-0.4, -0.1, 0.9), "hand_l": "cupped",
				"upper_arm_r": V(-0.2, -0.85, 0.45), "lower_arm_r": V(0.3, -0.15, 0.95), "hand_r": "flat", "palm_r": V(0, -1, 0), "head_nod": 5}))],
			["III The Empress — enthroned, sceptre raised, at ease", P(merge(_seated(), {"upper_arm_r": V(-0.35, 0.3, 0.85), "lower_arm_r": V(-0.15, 0.85, 0.5), "hand_r": "grip",
				"upper_arm_l": V(0.35, -0.8, 0.45), "lower_arm_l": V(0.2, -0.3, 0.95), "hand_l": "relaxed", "spine": V(0, 1, -0.1), "head_tilt": 8, "head_turn": 10}))],
			["IV The Emperor — enthroned, orb and sceptre", P(merge(_seated(), merge(_wide(), {"upper_arm_r": V(-0.3, -0.3, 0.9), "lower_arm_r": V(-0.1, 0.8, 0.6), "hand_r": "grip",
				"upper_arm_l": V(0.3, -0.35, 0.9), "lower_arm_l": V(0.15, 0.2, 0.97), "hand_l": "cupped", "chest_pitch": -4, "head_nod": -3})))],
			["V The Hierophant — blessing hand raised", P(merge(_seated(), {"upper_arm_r": V(-0.3, 0.45, 0.85), "lower_arm_r": V(-0.05, 0.95, 0.3), "hand_r": "blessing", "palm_r": V(0, 0, 1),
				"upper_arm_l": V(0.25, -0.6, 0.75), "lower_arm_l": V(0.1, 0.7, 0.7), "hand_l": "grip", "head_nod": 5}))],
			["VI The Lovers — reaching across, open palm", P(merge(_weight_right(), {"upper_arm_l": V(0.35, -0.2, 0.9), "lower_arm_l": V(0.2, 0.1, 0.97), "hand_l": "open", "palm_l": V(0, 0.3, 1),
				"head_turn": 30, "head_tilt": 10, "head_nod": -8}))],
			["VII The Chariot — standing tall, commanding", P(merge(_wide(), {"upper_arm_r": V(-0.2, 0.75, 0.6), "lower_arm_r": V(-0.05, 0.95, 0.25), "hand_r": "grip",
				"upper_arm_l": V(0.3, -0.8, 0.45), "lower_arm_l": V(0.1, -0.4, 0.9), "hand_l": "fist", "chest_pitch": -8, "head_nod": -8}))],
			["VIII Strength — calmly closing the lion's jaws", P(merge(_stagger(), {"spine": V(0, 1, 0.3), "upper_arm_l": V(0.2, -0.55, 0.8), "lower_arm_l": V(-0.2, -0.75, 0.6), "hand_l": "open", "palm_l": V(0, -1, 0.2),
				"upper_arm_r": V(-0.2, -0.45, 0.85), "lower_arm_r": V(0.15, -0.55, 0.8), "hand_r": "open", "palm_r": V(0, 1, 0.2), "head_nod": 25, "head_tilt": 10}))],
			["IX The Hermit — lantern held out, head bowed", P(merge(_stagger(), {"upper_arm_r": V(-0.25, 0.35, 0.9), "lower_arm_r": V(-0.1, 0.6, 0.8), "hand_r": "pinch",
				"upper_arm_l": V(0.2, -0.75, 0.6), "lower_arm_l": V(0.05, -0.3, 0.95), "hand_l": "grip", "spine": V(0, 1, 0.25), "head_nod": 30, "chest_pitch": 8}))],
			["X Wheel of Fortune — arms wide, turning", P({"upper_arm_l": V(0.95, 0.25, 0.1), "lower_arm_l": V(0.9, 0.4, 0.15), "hand_l": "open",
				"upper_arm_r": V(-0.95, -0.25, 0.1), "lower_arm_r": V(-0.9, -0.4, 0.15), "hand_r": "open", "chest_turn": 15, "head_tilt": 15, "hips_tilt": -5})],
			["XI Justice — scales up, sword upright", P(merge(_seated(), {"upper_arm_l": V(0.35, 0.25, 0.9), "lower_arm_l": V(0.2, 0.65, 0.75), "hand_l": "pinch",
				"upper_arm_r": V(-0.3, -0.5, 0.8), "lower_arm_r": V(-0.05, 0.95, 0.3), "hand_r": "grip"}))],
			["XII The Hanged Man — legs crossed, hands behind (turn the model upside down)", P({"upper_leg_r": V(-0.05, -1, 0.0), "lower_leg_r": V(0.0, -1, 0.0),
				"upper_leg_l": V(0.1, -0.85, 0.5), "lower_leg_l": V(-0.4, -0.6, -0.7),
				"upper_arm_l": V(0.3, -0.85, -0.45), "lower_arm_l": V(-0.6, -0.3, -0.75), "hand_l": "relaxed",
				"upper_arm_r": V(-0.3, -0.85, -0.45), "lower_arm_r": V(0.6, -0.3, -0.75), "hand_r": "relaxed", "head_tilt": 10})],
			["XIII Death — mounted, banner raised", P({"upper_leg_l": V(0.45, -0.35, 0.8), "lower_leg_l": V(0.15, -1, -0.05), "upper_leg_r": V(-0.45, -0.35, 0.8), "lower_leg_r": V(-0.15, -1, -0.05),
				"upper_arm_l": V(0.2, 0.9, 0.35), "lower_arm_l": V(0.05, 1, 0.1), "hand_l": "grip", "upper_arm_r": V(-0.2, -0.6, 0.75), "lower_arm_r": V(0.1, -0.2, 1), "hand_r": "fist",
				"chest_pitch": 5, "head_nod": 10})],
			["XIV Temperance — pouring between two cups", P(merge(_weight_right(), {"upper_arm_l": V(0.4, 0.05, 0.9), "lower_arm_l": V(0.15, 0.35, 0.92), "hand_l": "cupped", "palm_l": V(0.4, -0.6, 0.5),
				"upper_arm_r": V(-0.4, -0.55, 0.7), "lower_arm_r": V(-0.15, -0.1, 0.98), "hand_r": "cupped", "palm_r": V(0, 1, 0), "head_nod": 20, "head_turn": 10}))],
			["XV The Devil — crouched on the pedestal, hand raised", P(merge(_crouch(), {"upper_arm_r": V(-0.4, 0.75, 0.5), "lower_arm_r": V(-0.15, 0.95, 0.25), "hand_r": "open", "palm_r": V(0, 0, 1),
				"upper_arm_l": V(0.45, -0.7, 0.55), "lower_arm_l": V(0.2, -0.85, 0.45), "hand_l": "grip", "head_nod": -5}))],
			["XVI The Tower — falling, arms flung up", P({"spine": V(0, 1, -0.3), "chest_pitch": -18, "head_nod": -30,
				"upper_arm_l": V(0.65, 0.75, -0.1), "lower_arm_l": V(0.5, 0.85, -0.15), "hand_l": "open",
				"upper_arm_r": V(-0.55, 0.8, 0.2), "lower_arm_r": V(-0.4, 0.9, 0.1), "hand_r": "claw",
				"upper_leg_l": V(0.2, -0.75, 0.6), "lower_leg_l": V(0.1, -0.9, -0.4), "upper_leg_r": V(-0.15, -0.9, -0.4), "lower_leg_r": V(-0.05, -0.8, -0.6)})],
			["XVII The Star — kneeling, pouring water", P(merge(_kneel_right(), {"upper_arm_l": V(0.45, -0.4, 0.8), "lower_arm_l": V(0.25, -0.2, 0.95), "hand_l": "cupped", "palm_l": V(0.3, -0.8, 0.2),
				"upper_arm_r": V(-0.5, -0.45, 0.75), "lower_arm_r": V(-0.3, -0.3, 0.9), "hand_r": "cupped", "palm_r": V(-0.3, -0.8, 0.2), "head_nod": 25, "spine": V(0, 1, 0.2)}))],
			["XVIII The Moon — gazing up, arms low and open", P(merge(_weight_right(), {"upper_arm_l": V(0.35, -0.85, 0.35), "lower_arm_l": V(0.3, -0.7, 0.6), "hand_l": "open",
				"upper_arm_r": V(-0.35, -0.85, 0.35), "lower_arm_r": V(-0.3, -0.7, 0.6), "hand_r": "open", "head_nod": -45, "chest_pitch": -10}))],
			["XIX The Sun — arms flung wide, joyful", P(merge(_wide(), {"upper_arm_l": V(0.8, 0.55, 0.2), "lower_arm_l": V(0.65, 0.75, 0.15), "hand_l": "open",
				"upper_arm_r": V(-0.8, 0.55, 0.2), "lower_arm_r": V(-0.65, 0.75, 0.15), "hand_r": "open", "head_nod": -20, "chest_pitch": -10}))],
			["XX Judgement — rising up, arms raised to the call", P(merge(_kneel_both(), {"upper_arm_l": V(0.45, 0.85, 0.25), "lower_arm_l": V(0.35, 0.9, 0.2), "hand_l": "open", "palm_l": V(0, 0.3, 1),
				"upper_arm_r": V(-0.45, 0.85, 0.25), "lower_arm_r": V(-0.35, 0.9, 0.2), "hand_r": "open", "palm_r": V(0, 0.3, 1), "head_nod": -40, "spine": V(0, 1, -0.15)}))],
			["XXI The World — dancing, one leg crossed, wands held", P({"upper_leg_l": V(0.05, -1, 0.05), "lower_leg_l": V(0.02, -1, -0.02),
				"upper_leg_r": V(-0.25, -0.75, 0.55), "lower_leg_r": V(0.35, -0.75, -0.55),
				"upper_arm_l": V(0.75, 0.3, 0.55), "lower_arm_l": V(0.55, 0.55, 0.6), "hand_l": "grip",
				"upper_arm_r": V(-0.7, -0.55, 0.45), "lower_arm_r": V(-0.5, -0.4, 0.75), "hand_r": "grip", "head_turn": 25, "head_tilt": 10, "hips_tilt": 6, "chest_turn": -10})],
		]],
	]


# ---- Painting study: "Souls on the Banks of the Acheron" (Hirémy-Hirschl, 1898) ------------

static func painting_categories() -> Array:
	return [
		["Scene: Souls at the Acheron", [
			["Psychopomp — staff out, looking down", P({"upper_arm_r": V(-0.55, -0.45, 0.55), "lower_arm_r": V(-0.2, 0.4, 0.9), "hand_r": "grip", "palm_r": V(1, 0, 0),
				"upper_arm_l": V(0.12, -1, -0.1), "lower_arm_l": V(0.05, -1, 0.1), "upper_leg_r": V(-0.1, -0.85, 0.45), "lower_leg_r": V(0, -1, 0.05),
				"upper_leg_l": V(0.06, -1, -0.05), "head_nod": 30, "head_turn": -15, "head_tilt": -5, "chest_pitch": 4})],
			["Head thrown back in anguish", P({"chest_pitch": -16, "neck": V(0, 1, -0.4), "head_nod": -45, "upper_arm_l": V(0.2, -1, -0.25), "lower_arm_l": V(0.1, -1, -0.15),
				"spine": V(0, 1, -0.12), "upper_leg_l": V(0.1, -1, 0.05)}, true)],
			["Clinging embrace", P(merge(_stagger(), {"upper_arm_l": V(0.3, 0.1, 0.9), "lower_arm_l": V(-0.6, 0.25, 0.75), "hand_l": "claw",
				"upper_arm_r": V(-0.3, 0.25, 0.9), "lower_arm_r": V(0.55, 0.35, 0.75), "hand_r": "claw", "spine": V(0, 1, 0.2), "head_nod": 10, "head_tilt": 15}))],
			["Seated, reaching up to the guide", P({"upper_leg_l": V(0.35, -0.05, 0.95), "lower_leg_l": V(-0.6, -0.2, -0.75), "upper_leg_r": V(-0.2, -0.1, 0.95), "lower_leg_r": V(-0.1, -1, -0.3),
				"upper_arm_r": V(-0.15, 0.8, 0.55), "lower_arm_r": V(-0.05, 0.85, 0.5), "hand_r": "open", "palm_r": V(0, 0, 1),
				"upper_arm_l": V(0.35, -0.9, 0.1), "lower_arm_l": V(0.15, -1, 0.05), "hand_l": "flat", "palm_l": V(0, -1, 0),
				"spine": V(0, 1, 0.1), "head_nod": -40, "head_tilt": 8})],
			["Kneeling, both hands reaching up", P(merge(_kneel_both(), {"upper_arm_l": V(0.3, 0.75, 0.6), "lower_arm_l": V(0.15, 0.85, 0.5), "hand_l": "open", "palm_l": V(0, 0.3, 1),
				"spine": V(0, 1, 0.15), "chest_pitch": -10, "head_nod": -35}), true)],
			["Swooning back, hand to the brow", P(merge(_stagger(), {"spine": V(0, 1, -0.3), "chest_pitch": -12, "head_nod": -30, "head_tilt": 15,
				"upper_arm_r": V(-0.45, 0.6, 0.6), "lower_arm_r": V(0.6, 0.35, -0.7), "hand_r": "relaxed", "palm_r": V(0, 0, -1),
				"upper_arm_l": V(0.35, -0.85, -0.3), "lower_arm_l": V(0.2, -0.95, -0.1), "hand_l": "open"}))],
			["Crouched, face in the hands", P(merge(_kneel_both(), {"spine": V(0, 0.8, 0.6), "chest": V(0, 0.7, 0.7), "head_nod": 35,
				"upper_arm_l": V(0.15, -0.4, 0.9), "lower_arm_l": V(-0.2, 0.95, 0.2), "hand_l": "cupped", "palm_l": V(0, 0, -1)}), true)],
			["Pleading, open-handed", P(merge(_kneel_right(), {"upper_arm_l": V(0.35, 0.2, 0.9), "lower_arm_l": V(0.2, 0.45, 0.85), "hand_l": "open", "palm_l": V(0, 1, 0.4),
				"spine": V(0, 1, 0.2), "head_nod": -22, "head_tilt": -6}), true)],
			["Veiled, head bowed", P({"upper_arm_l": V(0.15, -1, 0.3), "lower_arm_l": V(-0.6, -0.4, 0.65), "upper_arm_r": V(-0.15, -1, 0.3), "lower_arm_r": V(0.6, -0.4, 0.65),
				"hand_l": "relaxed", "hand_r": "relaxed", "head_nod": 38, "head_tilt": -6, "chest_pitch": 6})],
			["Slumped asleep (child)", P({"upper_leg_l": V(0.2, -0.05, 1), "lower_leg_l": V(0.1, -0.2, 1), "upper_leg_r": V(-0.15, -0.05, 1), "lower_leg_r": V(-0.05, -0.2, 1),
				"spine": V(0.1, 1, -0.25), "head_nod": -15, "head_tilt": 28, "upper_arm_l": V(0.25, -1, 0.2), "lower_arm_l": V(0.1, -0.4, 0.9),
				"upper_arm_r": V(-0.3, -1, 0.0), "lower_arm_r": V(-0.15, -1, 0.15), "hand_l": "relaxed", "hand_r": "relaxed"})],
			["Ghost reaching out of the mist", P(merge(_sneak(), {"upper_arm_l": V(0.25, 0.25, 0.95), "lower_arm_l": V(0.1, 0.3, 1), "hand_l": "claw", "palm_l": V(0, -0.3, 1),
				"upper_arm_r": V(-0.2, 0.45, 0.85), "lower_arm_r": V(-0.1, 0.55, 0.85), "hand_r": "open", "palm_r": V(0, -0.3, 1), "head_nod": -15, "lift": 0.15}))],
			["Grasping at the cloak", P(merge(_lunge(), {"upper_arm_r": V(-0.1, 0.85, 0.5), "lower_arm_r": V(-0.05, 0.9, 0.45), "hand_r": "claw",
				"upper_arm_l": V(0.3, 0.3, 0.9), "lower_arm_l": V(0.1, 0.45, 0.9), "hand_l": "claw", "spine": V(0, 1, 0.2), "head_nod": -30}))],
		]],
	]


# ---- Figures for the one-click composition templates ---------------------------------

static func _lying() -> Dictionary:
	# for figures laid on the ground by the template (the figure itself is tipped over)
	return {"upper_arm_l": V(0.75, -0.45, 0.2), "lower_arm_l": V(0.6, -0.2, 0.4), "upper_arm_r": V(-0.3, -0.95, 0.1), "lower_arm_r": V(-0.1, -0.9, 0.3),
		"upper_leg_l": V(0.12, -1, 0.1), "lower_leg_l": V(0.05, -1, -0.2), "upper_leg_r": V(-0.06, -1, 0.3), "lower_leg_r": V(-0.02, -1, -0.1),
		"head_turn": 30, "head_tilt": 10, "hand_l": "relaxed", "hand_r": "relaxed"}


static func template_categories() -> Array:
	return [
		["Scene: Fine-art figures", [
			["Flag raised, striding forward", P(merge(_lunge(), {"upper_arm_r": V(-0.25, 0.95, 0.15), "lower_arm_r": V(-0.1, 1, 0.1), "hand_r": "grip",
				"upper_arm_l": V(0.25, -0.6, 0.7), "lower_arm_l": V(0.1, -0.2, 1), "hand_l": "grip", "head_turn": 35, "chest_turn": 10, "spine": V(0, 1, 0.15)}))],
			["Boy with pistols raised", P(merge(_run(), {"upper_arm_r": V(-0.35, 0.85, 0.35), "lower_arm_r": V(-0.2, 0.9, 0.3), "hand_r": "grip",
				"upper_arm_l": V(0.5, 0.4, 0.75), "lower_arm_l": V(0.4, 0.5, 0.75), "hand_l": "grip", "head_nod": -10}))],
			["Wounded, kneeling and looking up", P(merge(_kneel_both(), {"spine": V(0, 1, -0.15), "head_nod": -35, "upper_arm_l": V(0.3, -0.95, -0.1),
				"lower_arm_l": V(0.15, -1, 0.1), "hand_l": "flat", "upper_arm_r": V(-0.35, -0.6, 0.7), "lower_arm_r": V(-0.1, -0.3, 0.95)}))],
			["Fallen, lying", P(_lying())],
			["Lying face-down", P(merge(_lying(), {"head_turn": -60, "upper_arm_l": V(0.6, 0.6, 0.2), "lower_arm_l": V(0.4, 0.8, 0.1)}))],
			["Waving a cloth from on high", P(merge(_stagger(), {"upper_arm_r": V(-0.3, 0.95, 0.0), "lower_arm_r": V(-0.45, 0.9, -0.1), "hand_r": "grip",
				"upper_arm_l": V(0.5, 0.45, 0.25), "lower_arm_l": V(0.3, 0.8, 0.2), "hand_l": "open", "spine": V(0, 1, -0.1), "head_nod": -15}))],
			["Pointing toward the horizon", P(merge(_kneel_right(), {"upper_arm_r": V(-0.3, 0.6, 0.75), "lower_arm_r": V(-0.2, 0.65, 0.75), "hand_r": "point",
				"upper_arm_l": V(0.2, -0.7, 0.6), "lower_arm_l": V(0.1, -0.5, 0.85), "hand_l": "grip", "head_nod": -20}))],
			["Grieving, chin on hand, holding the dead", P(merge(_seated(), {"upper_arm_l": V(0.2, -0.95, 0.35), "lower_arm_l": V(-0.25, 0.95, 0.2), "hand_l": "relaxed",
				"upper_arm_r": V(-0.25, -0.9, 0.35), "lower_arm_r": V(0.5, -0.3, 0.8), "hand_r": "relaxed", "spine": V(0, 1, 0.3), "head_nod": 15, "head_tilt": 8}))],
			["Oath salute, arm thrust out", P(merge(_stagger(), {"upper_leg_l": V(0.12, -0.8, 0.6), "lower_leg_l": V(0.03, -1, 0.0), "upper_leg_r": V(-0.06, -0.9, -0.45), "lower_leg_r": V(-0.03, -1, -0.2), "upper_arm_r": V(-0.1, 0.35, 0.95), "lower_arm_r": V(-0.05, 0.35, 0.95), "hand_r": "flat", "palm_r": V(0, -1, 0),
				"upper_arm_l": V(0.45, -0.85, -0.1), "lower_arm_l": V(-0.7, -0.35, 0.2), "hand_l": "grip", "head_nod": -8, "chest_pitch": -5}))],
			["Holding up the swords", P({"upper_arm_l": V(0.25, 0.6, 0.75), "lower_arm_l": V(0.15, 0.8, 0.6), "hand_l": "grip", "upper_leg_l": V(0.12, -1, 0.05),
				"upper_leg_r": V(-0.12, -1, -0.05), "head_nod": -15}, true)],
			["Grieving, slumped seated", P(merge(_seated(), {"spine": V(-0.25, 1, 0.25), "chest": V(-0.2, 1, 0.2), "head_nod": 30, "head_tilt": -25,
				"upper_arm_l": V(0.15, -1, 0.15), "lower_arm_l": V(0.05, -0.6, 0.8), "upper_arm_r": V(-0.15, -1, 0.2), "lower_arm_r": V(0.2, -0.6, 0.75)}))],
			["Arms flung up before the guns", P(merge(_kneel_both(), {"upper_arm_l": V(0.75, 0.6, 0.2), "lower_arm_l": V(0.6, 0.8, 0.2), "hand_l": "open", "palm_l": V(0, 0, 1),
				"head_nod": -5, "head_tilt": 8, "chest_pitch": -6}), true)],
			["Rifle aimed, leaning in", P(merge(_lunge(), {"upper_arm_r": V(-0.3, -0.3, 0.9), "lower_arm_r": V(0.2, 0.08, 1), "upper_arm_l": V(0.15, -0.3, 0.95),
				"lower_arm_l": V(-0.25, 0.1, 1), "hand_l": "grip", "hand_r": "grip", "spine": V(0, 1, 0.3), "head_nod": 12, "head_tilt": 10}))],
			["Hiding the face in terror", P(merge(_stagger(), {"upper_arm_l": V(0.15, -0.4, 0.9), "lower_arm_l": V(-0.2, 0.95, 0.2), "hand_l": "cupped", "palm_l": V(0, 0, -1),
				"spine": V(0, 1, 0.2), "head_nod": 25}), true)],
			["Seated, pointing at himself", P(merge(_seated(), {"upper_arm_l": V(0.25, -0.9, 0.35), "lower_arm_l": V(-0.7, 0.4, 0.6), "hand_l": "point",
				"upper_arm_r": V(-0.25, -0.8, 0.5), "lower_arm_r": V(0.1, -0.2, 1), "head_turn": -40}))],
			["Seated, counting coins", P(merge(_seated(), {"upper_arm_l": V(0.2, -0.8, 0.55), "lower_arm_l": V(-0.1, -0.3, 0.95), "upper_arm_r": V(-0.2, -0.8, 0.55),
				"lower_arm_r": V(0.1, -0.3, 0.95), "hand_l": "pinch", "hand_r": "relaxed", "spine": V(0, 1, 0.35), "head_nod": 35}))],
			["Calling, arm extended", P(merge(_weight_right(), {"upper_arm_r": V(-0.15, 0.05, 1), "lower_arm_r": V(-0.05, 0.0, 1), "hand_r": "relaxed", "palm_r": V(0, -1, 0),
				"chest_turn": -15, "head_turn": -10}))],
			["Seated, turning around", P(merge(_seated(), {"chest_turn": 40, "head_turn": 30, "upper_arm_l": V(0.3, -0.85, -0.2), "lower_arm_l": V(0.1, -0.4, 0.9)}))],
			["Wanderer, back turned, cane", P({"upper_leg_l": V(0.1, -0.35, 0.95), "lower_leg_l": V(0.02, -1, 0.05), "upper_arm_r": V(-0.2, -0.95, 0.15),
				"lower_arm_r": V(-0.05, -1, 0.25), "hand_r": "grip", "upper_arm_l": V(0.12, -1, 0.05), "spine": V(0, 1, 0.05), "head_nod": 5, "head_turn": 10})],
			["Reclining, arm reaching out limply", P({"upper_arm_l": V(0.3, 0.25, 0.9), "lower_arm_l": V(0.25, 0.1, 1), "hand_l": "relaxed", "palm_l": V(0, -1, 0),
				"upper_arm_r": V(-0.4, -0.6, -0.6), "lower_arm_r": V(-0.1, 0.7, -0.3), "upper_leg_l": V(0.1, 0.3, 1), "lower_leg_l": V(0, -1, 0.3),
				"upper_leg_r": V(-0.05, -1, 0.15), "head_nod": -10, "head_turn": 20, "head_tilt": 15})],
			["Flying, reaching a finger out", P({"upper_arm_r": V(-0.1, 0.1, 1), "lower_arm_r": V(-0.05, 0.05, 1), "hand_r": "point", "upper_arm_l": V(0.8, 0.1, 0.4),
				"lower_arm_l": V(0.7, 0.3, 0.4), "hand_l": "open", "upper_leg_l": V(0.1, -0.8, -0.5), "lower_leg_l": V(0.05, -1, -0.4), "head_nod": 5, "lift": 0.3})],
		]],
		["Scene: Comic & manga figures", [
			["Cradling the fallen", P(merge(_kneel_both(), {"upper_arm_l": V(0.3, -0.7, 0.6), "lower_arm_l": V(-0.4, -0.1, 0.9), "upper_arm_r": V(-0.3, -0.7, 0.6),
				"lower_arm_r": V(0.4, -0.1, 0.9), "hand_l": "open", "hand_r": "open", "spine": V(0, 1, 0.35), "head_nod": 40}))],
			["Limp in someone's arms", P(merge(_lying(), {"head_nod": -35, "upper_arm_r": V(-0.2, -1, 0.0), "lower_arm_r": V(-0.05, -1, 0.0)}))],
			["Screaming power-up", P(merge(_wide(), {"upper_arm_l": V(0.4, -0.9, 0.0), "lower_arm_l": V(0.3, -0.95, 0.05), "hand_l": "fist", "chest_pitch": -18,
				"head_nod": -30, "spine": V(0, 1, -0.1)}), true)],
			["Face-off, fist cocked", P(merge(_ready_stance(), {"upper_arm_r": V(-0.3, -0.5, -0.8), "lower_arm_r": V(0.1, 0.75, 0.6), "hand_r": "fist",
				"upper_arm_l": V(0.2, -0.2, 0.95), "lower_arm_l": V(-0.2, 0.3, 0.95), "hand_l": "open", "spine": V(0, 1, 0.2), "head_nod": 15}))],
		]],
	]


# ---- Famous sculpture, narrative painting and battle-story figures ----------------------

static func statue_categories() -> Array:
	return [
		["Statues (famous sculpture)", [
			["Perseus: Medusa's head raised, foot on the body", P({"upper_leg_r": V(-0.12, -0.45, 0.85), "lower_leg_r": V(-0.04, -1, 0.1), "upper_leg_l": V(0.08, -1, -0.1),
				"upper_arm_l": V(0.3, 0.5, 0.8), "lower_arm_l": V(0.25, 0.6, 0.75), "hand_l": "grip", "palm_l": V(0, -1, 0),
				"upper_arm_r": V(-0.25, -0.9, 0.3), "lower_arm_r": V(-0.1, -0.7, 0.7), "hand_r": "grip", "head_nod": 32, "head_turn": 12, "chest_turn": -8})],
			["David (Bernini): winding up the sling", P({"upper_leg_l": V(0.3, -0.7, 0.65), "lower_leg_l": V(0.05, -1, 0.0), "upper_leg_r": V(-0.15, -0.85, -0.5), "lower_leg_r": V(-0.05, -0.8, -0.6),
				"spine": V(0, 1, 0.3), "chest_turn": -45, "head_turn": 45, "head_nod": 10, "upper_arm_r": V(-0.6, -0.2, -0.75), "lower_arm_r": V(-0.5, 0.1, -0.85), "hand_r": "grip",
				"upper_arm_l": V(-0.1, -0.4, 0.9), "lower_arm_l": V(-0.6, 0.0, 0.8), "hand_l": "grip"})],
			["Apollo in pursuit", P(merge(_run(), {"upper_arm_l": V(0.2, 0.0, 1), "lower_arm_l": V(0.1, 0.1, 1), "hand_l": "open", "upper_arm_r": V(-0.4, -0.7, -0.5),
				"lower_arm_r": V(-0.3, -0.5, -0.8), "hand_r": "relaxed", "spine": V(0, 1, 0.2), "head_nod": 5}))],
			["Daphne transforming, arms to the sky", P({"spine": V(0, 1, -0.2), "chest_pitch": -18, "head_nod": -35, "head_turn": -20,
				"upper_arm_l": V(0.35, 0.9, -0.1), "lower_arm_l": V(0.2, 1, -0.1), "hand_l": "open", "upper_arm_r": V(-0.3, 0.95, 0.0), "lower_arm_r": V(-0.1, 1, 0.05), "hand_r": "open",
				"upper_leg_r": V(-0.1, -0.85, -0.5), "lower_leg_r": V(-0.05, -0.7, -0.7)})],
			["Laocoön struggling with the serpents", P({"upper_leg_l": V(0.35, -0.6, 0.7), "lower_leg_l": V(0.1, -1, 0.1), "upper_leg_r": V(-0.3, -0.9, -0.2), "lower_leg_r": V(-0.1, -1, 0.1),
				"spine": V(-0.1, 1, -0.25), "chest_pitch": -15, "head_nod": -30, "head_tilt": 20,
				"upper_arm_r": V(-0.5, 0.85, 0.0), "lower_arm_r": V(0.6, 0.5, -0.4), "hand_r": "claw", "upper_arm_l": V(0.75, -0.3, 0.45), "lower_arm_l": V(0.5, -0.5, 0.65), "hand_l": "grip"})],
			["The Dying Gaul", P(merge(_seated(), {"upper_leg_l": V(0.3, -0.2, 0.9), "lower_leg_l": V(0.05, -1, 0.3), "upper_leg_r": V(-0.6, -0.2, 0.7), "lower_leg_r": V(0.3, -0.1, 0.9),
				"upper_arm_r": V(-0.35, -0.95, 0.15), "lower_arm_r": V(-0.1, -1, 0.15), "hand_r": "flat", "palm_r": V(0, -1, 0),
				"upper_arm_l": V(0.2, -0.9, 0.4), "lower_arm_l": V(-0.1, -0.6, 0.8), "spine": V(-0.25, 1, 0.3), "head_nod": 40, "head_tilt": -10}))],
			["Atlas bearing the heavens", P(merge(_kneel_right(), {"upper_arm_l": V(0.75, 0.6, 0.1), "lower_arm_l": V(-0.3, 0.9, -0.2), "hand_l": "open", "palm_l": V(0, 1, 0),
				"upper_arm_r": V(-0.75, 0.6, 0.1), "lower_arm_r": V(0.3, 0.9, -0.2), "hand_r": "open", "palm_r": V(0, 1, 0), "spine": V(0, 1, 0.35), "chest": V(0, 1, 0.3), "head_nod": 25}))],
			["Augustus: the orator's salute", P(merge(_weight_right(), {"upper_arm_r": V(-0.3, 0.45, 0.85), "lower_arm_r": V(-0.1, 0.75, 0.65), "hand_r": "open", "palm_r": V(0, 0, 1),
				"upper_arm_l": V(0.2, -0.95, 0.25), "lower_arm_l": V(0.05, -0.2, 1), "hand_l": "grip", "head_turn": -10}))],
			["Apollo Belvedere stride", P({"upper_leg_l": V(0.1, -0.85, 0.45), "lower_leg_l": V(0.03, -1, 0.0), "upper_leg_r": V(-0.08, -0.95, -0.3), "lower_leg_r": V(-0.03, -0.9, -0.4),
				"upper_arm_l": V(0.9, 0.1, 0.4), "lower_arm_l": V(0.85, 0.15, 0.45), "hand_l": "relaxed", "upper_arm_r": V(-0.3, -0.9, -0.2), "lower_arm_r": V(-0.25, -0.8, 0.3),
				"head_turn": 40, "head_nod": -5})],
			["Winged Victory striding into the wind", P({"upper_leg_l": V(0.1, -0.75, 0.6), "lower_leg_l": V(0.03, -1, -0.05), "upper_leg_r": V(-0.08, -0.95, -0.3),
				"lower_leg_r": V(-0.03, -0.85, -0.5), "chest_pitch": -12, "spine": V(0, 1, -0.05), "upper_arm_l": V(0.65, 0.35, -0.65), "lower_arm_l": V(0.6, 0.5, -0.6),
				"hand_l": "open", "head_nod": -15}, true)],
			["Burgher of Calais, hands to the head", P(merge(_stagger(), {"upper_arm_l": V(0.55, 0.6, 0.4), "lower_arm_l": V(-0.45, 0.6, -0.6), "hand_l": "claw",
				"spine": V(0, 1, 0.25), "head_nod": 30}), true)],
			["Hercules lifting a foe", P(merge(_wide(), {"upper_arm_l": V(0.3, -0.2, 0.9), "lower_arm_l": V(-0.6, 0.4, 0.7), "upper_arm_r": V(-0.3, -0.2, 0.9),
				"lower_arm_r": V(0.6, 0.4, 0.7), "hand_l": "grip", "hand_r": "grip", "chest_pitch": -12, "head_nod": -10}))],
			["Lifted, struggling free", P({"spine": V(0, 1, -0.35), "chest_pitch": -20, "head_nod": -35, "upper_arm_l": V(0.5, 0.3, 0.8), "lower_arm_l": V(-0.3, 0.6, 0.7), "hand_l": "flat",
				"upper_arm_r": V(-0.7, 0.6, 0.2), "lower_arm_r": V(-0.6, 0.8, 0.0), "upper_leg_l": V(0.2, -0.9, 0.3), "lower_leg_l": V(0.1, -0.8, -0.5), "lift": 0.35})],
			["Psyche reclining, arms up to embrace", P({"upper_arm_l": V(0.35, 0.85, 0.3), "lower_arm_l": V(-0.6, 0.6, 0.4), "upper_arm_r": V(-0.35, 0.85, 0.3), "lower_arm_r": V(0.6, 0.6, 0.4),
				"hand_l": "relaxed", "hand_r": "relaxed", "head_nod": -35, "upper_leg_l": V(0.1, -0.9, 0.4), "lower_leg_l": V(0, -1, -0.1)})],
			["Cupid leaning down to embrace", P(merge(_kneel_right(), {"spine": V(0, 0.8, 0.6), "upper_arm_l": V(0.3, -0.3, 0.9), "lower_arm_l": V(-0.4, -0.3, 0.85),
				"upper_arm_r": V(-0.4, 0.2, 0.9), "lower_arm_r": V(0.3, 0.1, 0.95), "hand_l": "open", "hand_r": "open", "head_nod": 30}))],
			["Theseus seated on the beast, club raised", P(merge(_seated(), {"upper_leg_l": V(0.4, -0.6, 0.7), "lower_leg_l": V(0.1, -1, 0.1), "upper_arm_r": V(-0.3, 0.85, -0.3),
				"lower_arm_r": V(-0.2, 0.6, 0.75), "hand_r": "grip", "upper_arm_l": V(0.3, -0.85, 0.4), "lower_arm_l": V(0.1, -0.9, 0.3), "hand_l": "grip", "head_nod": 25}))],
		]],
		["Scene: Narrative & Pre-Raphaelite figures", [
			["Ophelia floating, palms open", P(merge(_lying(), {"upper_arm_l": V(0.8, -0.2, 0.4), "lower_arm_l": V(0.7, 0.1, 0.6), "hand_l": "open", "palm_l": V(0, 0, 1),
				"upper_arm_r": V(-0.8, -0.2, 0.4), "lower_arm_r": V(-0.7, 0.1, 0.6), "hand_r": "open", "palm_r": V(0, 0, 1), "head_nod": -15, "head_turn": 0, "head_tilt": 0}))],
			["Lady of Shalott in the boat", P(merge(_seated(), {"spine": V(0, 1, -0.2), "head_nod": -15, "upper_arm_r": V(-0.2, -0.6, 0.75), "lower_arm_r": V(-0.05, -0.6, 0.8),
				"hand_r": "grip", "upper_arm_l": V(0.35, -0.9, 0.0), "lower_arm_l": V(0.2, -0.95, 0.2), "hand_l": "relaxed"}))],
			["Curled asleep in the heat", P({"upper_leg_l": V(0.15, 0.4, 0.9), "lower_leg_l": V(0.05, -1, 0.15), "upper_leg_r": V(-0.05, 0.2, 1), "lower_leg_r": V(0.1, -0.9, 0.4),
				"spine": V(0.2, 1, 0.45), "chest": V(0.2, 0.8, 0.6), "upper_arm_l": V(0.4, -0.2, 0.9), "lower_arm_l": V(-0.6, 0.5, 0.6), "upper_arm_r": V(-0.2, -0.6, 0.75),
				"lower_arm_r": V(0.5, 0.6, 0.6), "head_nod": 30, "head_tilt": 30, "hand_l": "relaxed", "hand_r": "relaxed"})],
			["Lantern bearer, knocking at the door", P(merge(_weight_right(), {"upper_arm_l": V(0.25, -0.85, 0.4), "lower_arm_l": V(0.1, -0.5, 0.85), "hand_l": "grip",
				"upper_arm_r": V(-0.2, -0.2, 0.95), "lower_arm_r": V(-0.05, 0.6, 0.8), "hand_r": "fist", "head_turn": 15, "head_nod": -3}))],
			["Knight kneeling for the accolade", P(merge(_kneel_right(), merge(_prayer(), {"head_nod": 35})))],
			["Touching the sword to his shoulder", P(merge(_weight_right(), {"upper_arm_r": V(-0.25, -0.25, 0.95), "lower_arm_r": V(-0.1, -0.35, 0.95), "hand_r": "grip",
				"upper_arm_l": V(0.2, -1, 0.2), "lower_arm_l": V(-0.4, -0.2, 0.9), "hand_l": "relaxed", "head_nod": 25, "chest_pitch": 5}))],
			["Old sailor pointing out to sea (seated)", P(merge(_seated(), {"upper_arm_r": V(-0.3, 0.1, 0.95), "lower_arm_r": V(-0.2, 0.15, 1), "hand_r": "point",
				"upper_arm_l": V(0.3, -0.9, 0.3), "lower_arm_l": V(0.05, -0.4, 0.9), "spine": V(0, 1, 0.2), "head_turn": -20}))],
			["Boy listening, chin on the hands", P(merge(_seated(), {"upper_leg_l": V(0.1, 0.4, 0.9), "lower_leg_l": V(0.02, -1, 0.2), "upper_leg_r": V(-0.1, 0.4, 0.9), "lower_leg_r": V(-0.02, -1, 0.2),
				"upper_arm_l": V(0.15, -0.5, 0.85), "lower_arm_l": V(-0.25, 0.95, 0.15), "upper_arm_r": V(-0.15, -0.5, 0.85), "lower_arm_r": V(0.25, 0.95, 0.15),
				"spine": V(0, 1, 0.4), "head_nod": -10}))],
			["Standing in the bow, foot on the gunwale", P({"upper_leg_l": V(0.12, -0.3, 0.95), "lower_leg_l": V(0.02, -1, 0.05), "upper_arm_l": V(0.2, -0.85, 0.5), "lower_arm_l": V(-0.2, -0.6, 0.75),
				"hand_l": "relaxed", "upper_arm_r": V(-0.15, -1, 0.05), "lower_arm_r": V(-0.05, -1, 0.15), "chest_pitch": -4, "head_nod": -5, "head_turn": -10})],
			["Rowing", P(merge(_seated(), {"upper_arm_l": V(0.2, -0.4, 0.9), "lower_arm_l": V(0.05, -0.2, 1), "upper_arm_r": V(-0.2, -0.4, 0.9), "lower_arm_r": V(-0.05, -0.2, 1),
				"hand_l": "grip", "hand_r": "grip", "spine": V(0, 1, 0.45), "head_nod": -10}))],
			["Swooning back over the edge", P(merge(_lying(), {"head_nod": -40, "upper_arm_r": V(-0.4, -1, -0.3), "lower_arm_r": V(-0.2, -1, -0.2), "upper_arm_l": V(0.6, 0.5, 0.3),
				"lower_arm_l": V(0.2, 0.9, 0.2), "upper_leg_l": V(0.05, -0.9, 0.4), "lower_leg_l": V(0, -1, -0.2)}))],
			["Hunched demon crouching", P(merge(_crouch(), {"spine": V(0, 0.7, 0.75), "upper_arm_l": V(0.3, -0.9, 0.3), "lower_arm_l": V(0.05, -1, 0.2), "hand_l": "claw",
				"upper_arm_r": V(-0.3, -0.9, 0.3), "lower_arm_r": V(-0.05, -1, 0.2), "hand_r": "claw", "head_nod": -30}))],
			["Knight leaning down from the saddle", P(merge(_seated(), {"upper_leg_l": V(0.45, -0.6, 0.6), "lower_leg_l": V(0.2, -1, -0.1), "upper_leg_r": V(-0.45, -0.6, 0.6), "lower_leg_r": V(-0.2, -1, -0.1),
				"spine": V(-0.35, 1, 0.2), "head_nod": 25, "head_turn": -30, "upper_arm_r": V(-0.4, -0.7, 0.5), "lower_arm_r": V(-0.2, -0.3, 0.9), "hand_r": "open"}))],
		]],
		["Scene: Battle & D&D figures", [
			["Rising on the sword, wounded", P(merge(_kneel_right(), {"upper_arm_r": V(-0.25, -0.75, 0.6), "lower_arm_r": V(0.0, -0.95, 0.3), "hand_r": "grip",
				"upper_arm_l": V(0.3, -0.85, 0.3), "lower_arm_l": V(-0.6, 0.2, 0.75), "hand_l": "claw", "palm_l": V(0, 0, -1), "spine": V(0, 1, 0.35), "head_nod": -20}))],
			["Spinning slash", P(merge(_ready_stance(), {"chest_turn": -60, "upper_arm_r": V(-0.95, 0.1, 0.2), "lower_arm_r": V(-1, 0.1, 0.1), "hand_r": "grip",
				"upper_arm_l": V(0.6, 0.2, 0.75), "lower_arm_l": V(0.4, 0.3, 0.85), "hand_l": "open", "head_turn": 40, "spine": V(0, 1, 0.2)}))],
			["Bracing, looking up", P(merge(_ready_stance(), {"upper_arm_l": V(0.25, -0.3, 0.9), "lower_arm_l": V(-0.4, 0.3, 0.85), "hand_l": "grip", "upper_arm_r": V(-0.4, -0.6, 0.6),
				"lower_arm_r": V(-0.1, 0.3, 0.95), "hand_r": "grip", "head_nod": -40, "chest_pitch": -8}))],
			["Recoiling in shock", P(merge(_stagger(), {"upper_leg_r": V(-0.12, -0.9, -0.4), "lower_leg_r": V(-0.03, -1, -0.1), "spine": V(0, 1, -0.25), "chest_pitch": -10,
				"upper_arm_l": V(0.35, -0.3, 0.9), "lower_arm_l": V(0.1, 0.4, 0.9), "hand_l": "open", "palm_l": V(0, 0, 1), "upper_arm_r": V(-0.3, -0.8, 0.4),
				"lower_arm_r": V(-0.1, -0.2, 1), "hand_r": "open", "head_nod": -5}))],
			["Hand on a friend's shoulder", P(merge(_weight_right(), {"upper_arm_l": V(0.45, -0.1, 0.9), "lower_arm_l": V(0.2, -0.2, 1), "hand_l": "relaxed", "palm_l": V(0, -1, 0),
				"upper_arm_r": V(-0.15, -1, 0.1), "lower_arm_r": V(-0.05, -1, 0.2), "head_nod": 10, "head_turn": 15}))],
			["Gripping the hilt, resolved", P({"upper_arm_l": V(0.15, -0.9, 0.45), "lower_arm_l": V(-0.35, -0.6, 0.7), "upper_arm_r": V(-0.15, -0.9, 0.45), "lower_arm_r": V(0.35, -0.6, 0.7),
				"hand_l": "grip", "hand_r": "grip", "head_nod": 25, "upper_leg_l": V(0.1, -1, 0.05)})],
			["Keeping watch with a spear", P(merge(_weight_right(), {"upper_arm_r": V(-0.3, -0.7, 0.4), "lower_arm_r": V(-0.05, 0.7, 0.7), "hand_r": "grip",
				"upper_arm_l": V(0.2, -1, 0.1), "lower_arm_l": V(0.05, -1, 0.2), "head_turn": 35, "head_nod": -5}))],
			["Torch held high", P(merge(_stagger(), {"upper_arm_l": V(0.3, 0.75, 0.6), "lower_arm_l": V(0.1, 0.85, 0.5), "hand_l": "grip", "upper_arm_r": V(-0.25, -0.85, 0.4),
				"lower_arm_r": V(-0.05, -0.4, 0.9), "hand_r": "grip", "head_nod": -5}))],
			["Asleep on the ground", P(merge(_lying(), {"upper_leg_l": V(0.1, -0.6, 0.8), "lower_leg_l": V(0.05, -1, -0.4), "upper_arm_r": V(-0.2, 0.6, 0.6),
				"lower_arm_r": V(0.6, 0.5, 0.4), "head_turn": -40}))],
			["Charging into the line", P(merge(_run(), {"upper_arm_r": V(-0.3, 0.5, -0.8), "lower_arm_r": V(-0.1, 0.9, -0.3), "hand_r": "grip", "upper_arm_l": V(0.3, -0.1, 0.95),
				"lower_arm_l": V(-0.3, 0.2, 0.9), "hand_l": "grip", "head_nod": -5}))],
		]],
	]
