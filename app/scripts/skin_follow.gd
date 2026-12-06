extends SkeletonModifier3D
## Skin-specific bone chains (SMITE's Nicol Bolas wings: l_wingshoulder_skin6_bn, l_wingforearm_bn,
## l_wingwrist_skin6_bn) are never keyed by the god's shared animations, which only move the base
## chain (l_wingshoulder_bn, l_wingelbow_bn, l_wingwrist_bn). In game they copy the base chain's
## motion, so each frame copy the base bone's turn (relative to its rest) onto the skin bone.
## A skin bone that something else has posed (its own override animation, hand posing) is left alone.

const ALIASES := {"wingforearm": "wingelbow"}

var pairs: Array = []   # [skin bone, base bone]


static func find_pairs(sk: Skeleton3D) -> Array:
	var out := []
	var rx := RegEx.create_from_string("_skin\\d+")
	for b in sk.get_bone_count():
		var n := String(sk.get_bone_name(b))
		var base := rx.sub(n, "", true)
		for k in ALIASES:
			if base.contains(k):
				base = base.replace(k, ALIASES[k])
		if base == n:
			continue
		var bb := sk.find_bone(base)
		if bb < 0 or bb == b:
			continue
		# the base bone must not be one of the skin bone's own ancestors or children
		var p := sk.get_bone_parent(b)
		var related := false
		while p >= 0:
			if p == bb:
				related = true
				break
			p = sk.get_bone_parent(p)
		p = sk.get_bone_parent(bb)
		while p >= 0 and not related:
			if p == b:
				related = true
			p = sk.get_bone_parent(p)
		if not related:
			out.append([b, bb])
	return out


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for pr in pairs:
		var b: int = pr[0]
		var bb: int = pr[1]
		var rest_s := sk.get_bone_rest(b).basis.get_rotation_quaternion()
		if not sk.get_bone_pose_rotation(b).is_equal_approx(rest_s):
			continue
		var rest_b := sk.get_bone_rest(bb).basis.get_rotation_quaternion()
		var d := rest_b.inverse() * sk.get_bone_pose_rotation(bb)
		if d.is_equal_approx(Quaternion.IDENTITY):
			continue
		var rb := sk.get_bone_global_rest(bb).basis.get_rotation_quaternion()
		var rs := sk.get_bone_global_rest(b).basis.get_rotation_quaternion()
		var dw := rb * d * rb.inverse()
		sk.set_bone_pose_rotation(b, rest_s * (rs.inverse() * dw * rs))
