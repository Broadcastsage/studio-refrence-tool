extends RefCounted
## Fit armour made for one game's skeleton (Dragon's Dogma 2) onto a character with a different
## skeleton (Baldur's Gate 3). Every armour vertex is carried from the source body's shape onto the
## target body's shape bone segment by bone segment (blended by its own skin weights, so joints stay
## joined), pushed out wherever it would sink into the target body, then re-skinned to the target
## skeleton: weights copied from the nearest body vertex, or (far from the body: capes, skirts) from
## its own bones' counterparts.
const Poses := preload("res://scripts/poses.gd")


## Skeleton-space rest positions / normals and skeleton bone indices of one surface of a skinned mesh.
## With into: bone indices are given in that skeleton instead (by name, else the nearest named parent) and
## positions moved into its space (lined up on a bone both share).
static func rest_surface(g: MeshInstance3D, sk: Skeleton3D, si: int, into: Skeleton3D = null) -> Dictionary:
	var a := g.mesh.surface_get_arrays(si)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nrm = a[Mesh.ARRAY_NORMAL]
	var bones = a[Mesh.ARRAY_BONES]
	var wts = a[Mesh.ARRAY_WEIGHTS]
	var out_p := PackedVector3Array()
	var out_n := PackedVector3Array()
	var out_b := PackedInt32Array()
	var out_w := PackedFloat32Array()
	out_p.resize(v.size())
	out_n.resize(v.size())
	var per := 0
	if bones != null and v.size() > 0:
		per = int((bones as PackedInt32Array).size() / v.size())
	out_b.resize(v.size() * per)
	out_w.resize(v.size() * per)
	# bind index -> [skeleton bone, bone global rest * bind pose]
	var bind_bone := []
	var bind_xf := []
	if g.skin:
		for i in g.skin.get_bind_count():
			var bn := String(g.skin.get_bind_name(i))
			var b := sk.find_bone(bn) if bn != "" else g.skin.get_bind_bone(i)
			bind_bone.append(b)
			bind_xf.append(sk.get_bone_global_rest(b) * g.skin.get_bind_pose(i) if b >= 0 else Transform3D.IDENTITY)
	var corr := Transform3D.IDENTITY
	if into != null and into != sk:
		var remap := {}
		var shared := -1
		for i in bind_bone.size():
			var b: int = bind_bone[i]
			if b < 0:
				remap[b] = -1
				continue
			var c := b
			var t := -1
			while c >= 0:
				t = into.find_bone(sk.get_bone_name(c))
				if t >= 0:
					break
				c = sk.get_bone_parent(c)
			remap[b] = t
			if t >= 0 and c == b and (shared < 0 or sk.get_bone_parent(b) < 0 or _depth(sk, b) < _depth(sk, shared)):
				shared = b
		if shared >= 0:
			corr = into.get_bone_global_rest(into.find_bone(sk.get_bone_name(shared))) * sk.get_bone_global_rest(shared).affine_inverse()
		var nb := []
		for b in bind_bone:
			nb.append(remap.get(b, -1))
		bind_bone = nb
		for i in bind_xf.size():
			bind_xf[i] = corr * (bind_xf[i] as Transform3D)
	for vi in v.size():
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		var ws := 0.0
		for k in per:
			var w: float = wts[vi * per + k]
			var bi: int = bones[vi * per + k]
			var sb: int = bind_bone[bi] if bi < bind_bone.size() else -1
			out_b[vi * per + k] = sb
			out_w[vi * per + k] = w
			if w <= 0.0 or sb < 0:
				continue
			var xf: Transform3D = bind_xf[bi]
			p += w * (xf * v[vi])
			if nrm != null:
				n += w * (xf.basis * (nrm as PackedVector3Array)[vi])
			ws += w
		if ws > 0.0:
			out_p[vi] = p / ws
			out_n[vi] = n.normalized()
		else:
			out_p[vi] = v[vi]
			out_n[vi] = (nrm as PackedVector3Array)[vi] if nrm != null else Vector3.UP
	return {"arrays": a, "p": out_p, "n": out_n, "b": out_b, "w": out_w, "per": per}


static func _depth(sk: Skeleton3D, b: int) -> int:
	var d := 0
	while b >= 0:
		b = sk.get_bone_parent(b)
		d += 1
	return d


static func _pos(sk: Skeleton3D, b: int) -> Vector3:
	return sk.get_bone_global_rest(b).origin


## Per body part: a frame (origin at the joint, Y along the bone, Z forward) and the bone's length.
static func _frames(sk: Skeleton3D, m: Dictionary, keys: Array) -> Dictionary:
	var up := (_pos(sk, m.head) - _pos(sk, m.hips)).normalized()
	var left := Vector3.RIGHT
	for pair in [["upper_arm_l", "upper_arm_r"], ["upper_leg_l", "upper_leg_r"], ["hand_l", "hand_r"]]:
		if m.has(pair[0]) and m.has(pair[1]):
			left = _pos(sk, m[pair[0]]) - _pos(sk, m[pair[1]])
			break
	left = (left - up * left.dot(up)).normalized()
	var fwd := left.cross(up).normalized()
	var parent_of := {"lower_arm_l": "upper_arm_l", "hand_l": "lower_arm_l", "lower_arm_r": "upper_arm_r", "hand_r": "lower_arm_r",
		"lower_leg_l": "upper_leg_l", "foot_l": "lower_leg_l", "lower_leg_r": "upper_leg_r", "foot_r": "lower_leg_r",
		"head": "neck", "neck": "chest", "chest": "spine", "spine": "hips"}
	var out := {}
	for k in keys:
		var o := _pos(sk, m[k])
		var dir := Vector3.ZERO
		var length := 0.0
		var ck := Poses.child_of(k, m)
		if ck != "" and keys.has(ck):
			dir = _pos(sk, m[ck]) - o
			length = dir.length()
		elif k == "hips":
			dir = up
		elif k == "foot_l" or k == "foot_r":
			dir = fwd   # the foot points forward
		elif parent_of.has(k) and m.has(parent_of[k]):
			dir = o - _pos(sk, m[parent_of[k]])
		if dir.length() < 0.00001:
			dir = up
		var y := dir.normalized()
		var z := fwd - y * fwd.dot(y)
		if z.length() < 0.05:
			z = up - y * up.dot(y)
		z = z.normalized()
		var x := y.cross(z).normalized()
		out[k] = {"xf": Transform3D(Basis(x, y, z), o), "len": length}
	var height := _pos(sk, m.head).distance_to(_pos(sk, m.hips))
	for f in ["foot_l", "foot_r"]:
		if m.has(f):
			height += _pos(sk, m.hips).distance_to(_pos(sk, m[f]))
			break
	out["_height"] = height
	return out


## Nearest mapped body part of every bone (walking up the parents; above the hips = hips).
static func _bone_keys(sk: Skeleton3D, m: Dictionary, keys: Array) -> PackedStringArray:
	var by_bone := {}
	for k in keys:
		if not by_bone.has(m[k]):
			by_bone[m[k]] = k
	var out := PackedStringArray()
	out.resize(sk.get_bone_count())
	for b in sk.get_bone_count():
		var c := b
		var key := "hips"
		while c >= 0:
			if by_bone.has(c):
				key = by_bone[c]
				break
			c = sk.get_bone_parent(c)
		out[b] = key
	return out


## The target body (thinned to one point per ~1.2 cm, in a grid of 5 cm cells) for the fitting below.
## Build once per character and pass it to fit().
static func body_points(dst: Skeleton3D, body: Array) -> Dictionary:
	var md := Poses.map_skeleton(dst)
	var keys := []
	for k in Poses.PARTS:
		if md.has(k):
			keys.append(k)
	if not (keys.has("hips") and keys.has("head")):
		return {}
	var fd := _frames(dst, md, keys)
	var s := float(fd["_height"]) / 1.8   # target units per "metre of a 1.8 m person"
	var cell := 0.05 * s
	var bp := PackedVector3Array()
	var bn := PackedVector3Array()
	var bw := []   # per point: [[bone, weight] x up to 4]
	var vox := {}
	for g in body:
		var gm := g as MeshInstance3D
		if gm.mesh == null or gm.skin == null:
			continue
		var own := gm.get_node_or_null(gm.skeleton) as Skeleton3D
		if own == null:
			continue
		for si in gm.mesh.get_surface_count():
			var r := rest_surface(gm, own, si, dst)
			var pv: PackedVector3Array = r.p
			var per: int = r.per
			for vi in pv.size():
				var key := Vector3i((pv[vi] / (0.012 * s)).floor())
				if vox.has(key):
					continue
				vox[key] = true
				var inf := []
				for k in per:
					var w: float = r.w[vi * per + k]
					if w > 0.0 and int(r.b[vi * per + k]) >= 0:
						inf.append([int(r.b[vi * per + k]), w])
				if inf.is_empty():
					continue
				inf.sort_custom(func(x, y) -> bool: return float(x[1]) > float(y[1]))
				bp.append(pv[vi])
				bn.append((r.n as PackedVector3Array)[vi])
				bw.append(inf)
	var grid := {}
	for i in bp.size():
		var c := Vector3i((bp[i] / cell).floor())
		if not grid.has(c):
			grid[c] = PackedInt32Array()
		(grid[c] as PackedInt32Array).append(i)
	return {"bp": bp, "bn": bn, "bw": bw, "grid": grid, "cell": cell, "s": s, "md": md, "pkeys": keys, "fd": fd}


## Fit every skinned mesh under item_root (skinned to src, a piece's partial copy of the rig) to the
## target described by bd (body_points). ref: the source game's full body skeleton (src's bones are
## looked up there by name). Returns [{"mesh": ArrayMesh, "skin": Skin, "name": String}], or [].
static func fit(item_root: Node, src: Skeleton3D, ref: Skeleton3D, dst: Skeleton3D, bd: Dictionary) -> Array:
	if bd.is_empty():
		return []
	var ms := Poses.map_skeleton(ref)
	var md: Dictionary = bd.md
	var keys := []
	for k in bd["pkeys"]:
		if ms.has(k):
			keys.append(k)
	if not (keys.has("hips") and keys.has("head")):
		return []
	var fs := _frames(ref, ms, keys)
	var fd: Dictionary = bd.fd
	var kh: float = float(fd["_height"]) / maxf(float(fs["_height"]), 0.0001)
	var T := {}
	var TN := {}
	for k in keys:
		var kl := kh
		if float(fs[k].len) > 0.0001 and float(fd[k].len) > 0.0001:
			kl = float(fd[k].len) / float(fs[k].len)
		var t: Transform3D = (fd[k].xf as Transform3D) * Transform3D(Basis.from_scale(Vector3(kh, kl, kh)), Vector3.ZERO) * (fs[k].xf as Transform3D).affine_inverse()
		T[k] = t
		TN[k] = t.basis.inverse().transposed()
	var skeys := _bone_keys(ref, ms, keys)
	var s: float = bd.s
	var cell: float = bd.cell
	var bp: PackedVector3Array = bd.bp
	var bn: PackedVector3Array = bd.bn
	var bw: Array = bd.bw
	var grid: Dictionary = bd.grid
	var near_max := 0.05 * s
	var margin := 0.004 * s
	var out := []
	for mi in item_root.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null or g.skin == null or not g.visible:
			continue
		var sk := g.get_node_or_null(g.skeleton) as Skeleton3D
		if sk == null:
			continue
		var nm := ArrayMesh.new()
		var skin := Skin.new()
		var bind_of := {}   # dst bone -> bind index
		for si in g.mesh.get_surface_count():
			var r := rest_surface(g, sk, si, ref)
			var a: Array = r.arrays
			var pv: PackedVector3Array = r.p
			var nv: PackedVector3Array = r.n
			var per: int = r.per
			var tan = a[Mesh.ARRAY_TANGENT]
			var newp := PackedVector3Array()
			var newn := PackedVector3Array()
			var newt := PackedFloat32Array()
			var nb := PackedInt32Array()
			var nw := PackedFloat32Array()
			newp.resize(pv.size())
			newn.resize(pv.size())
			nb.resize(pv.size() * 4)
			nw.resize(pv.size() * 4)
			if tan != null:
				newt = (tan as PackedFloat32Array).duplicate()
			for vi in pv.size():
				# carry the vertex onto the target body, blended by its own weights
				var p := Vector3.ZERO
				var n := Vector3.ZERO
				var ws := 0.0
				var best_k := "hips"
				var best_w := -1.0
				var src_inf := {}
				for k in per:
					var w: float = r.w[vi * per + k]
					var b: int = r.b[vi * per + k]
					if w <= 0.0 or b < 0:
						continue
					var key: String = skeys[b]
					p += w * ((T[key] as Transform3D) * pv[vi])
					n += w * ((TN[key] as Basis) * nv[vi])
					ws += w
					src_inf[key] = float(src_inf.get(key, 0.0)) + w
					if w > best_w:
						best_w = w
						best_k = key
				if ws > 0.0:
					p /= ws
				else:
					p = (T["hips"] as Transform3D) * pv[vi]
					src_inf["hips"] = 1.0
				n = n.normalized() if n.length() > 0.0 else nv[vi]
				# nearest body point
				var c := Vector3i((p / cell).floor())
				var bi := -1
				var bdist := near_max * near_max
				for dx in [-1, 0, 1]:
					for dy in [-1, 0, 1]:
						for dz in [-1, 0, 1]:
							var cc := c + Vector3i(dx, dy, dz)
							if not grid.has(cc):
								continue
							for j in grid[cc]:
								var d2 := bp[j].distance_squared_to(p)
								if d2 < bdist:
									bdist = d2
									bi = j
				var inf := []
				if bi >= 0:
					var depth := (p - bp[bi]).dot(bn[bi])
					if depth < margin:
						p += bn[bi] * (margin - depth)   # don't sink into the body
					inf = bw[bi]
				else:
					for key in src_inf:
						inf.append([int(md[key]), float(src_inf[key])])
				newp[vi] = p
				newn[vi] = n
				if tan != null:
					var tv := (T[best_k] as Transform3D).basis * Vector3(newt[vi * 4], newt[vi * 4 + 1], newt[vi * 4 + 2])
					tv = tv.normalized()
					newt[vi * 4] = tv.x
					newt[vi * 4 + 1] = tv.y
					newt[vi * 4 + 2] = tv.z
				if bi < 0:
					inf.sort_custom(func(x, y) -> bool: return float(x[1]) > float(y[1]))
				var tot := 0.0
				for k in mini(4, inf.size()):
					tot += float(inf[k][1])
				for k in 4:
					if k < inf.size() and tot > 0.0:
						var db: int = inf[k][0]
						if not bind_of.has(db):
							bind_of[db] = skin.get_bind_count()
							skin.add_named_bind(dst.get_bone_name(db), dst.get_bone_global_rest(db).affine_inverse())
						nb[vi * 4 + k] = bind_of[db]
						nw[vi * 4 + k] = float(inf[k][1]) / tot
					else:
						nb[vi * 4 + k] = 0
						nw[vi * 4 + k] = 0.0
			var na := []
			na.resize(Mesh.ARRAY_MAX)
			na[Mesh.ARRAY_VERTEX] = newp
			na[Mesh.ARRAY_NORMAL] = newn
			if tan != null:
				na[Mesh.ARRAY_TANGENT] = newt
			for ai in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_INDEX]:
				na[ai] = a[ai]
			na[Mesh.ARRAY_BONES] = nb
			na[Mesh.ARRAY_WEIGHTS] = nw
			nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na)
			var mat := g.get_surface_override_material(si)
			if mat == null:
				mat = g.mesh.surface_get_material(si)
			nm.surface_set_material(si, mat)
			nm.surface_set_name(si, g.mesh.surface_get_name(si))
		if skin.get_bind_count() == 0:
			skin.add_named_bind(dst.get_bone_name(md.hips), dst.get_bone_global_rest(md.hips).affine_inverse())
		nm.resource_name = g.mesh.resource_name
		out.append({"mesh": nm, "skin": skin, "name": String(g.name)})
	return out
