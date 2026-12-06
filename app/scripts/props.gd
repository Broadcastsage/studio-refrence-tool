extends RefCounted
## Procedural studio props: photo cyc backdrop and a posable artist's mannequin.


## Infinity-cove backdrop: flat floor that curves up into a back wall.
static func build_cyc_mesh(width := 24.0, front := 12.0, back := 4.0, radius := 3.0, height := 12.0) -> ArrayMesh:
	# Profile in (z, y) with normals, from front edge to top of wall.
	var prof: Array = []
	prof.append([Vector2(front, 0), Vector2(0, 1)])
	prof.append([Vector2(-back, 0), Vector2(0, 1)])
	var segs := 16
	for i in range(1, segs + 1):
		var a := (float(i) / segs) * PI * 0.5
		var p := Vector2(-back - radius * sin(a), radius - radius * cos(a))
		prof.append([p, Vector2(sin(a), cos(a))])
	prof.append([Vector2(-back - radius, height), Vector2(1, 0)])

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var vlen := 0.0
	for i in range(prof.size() - 1):
		var p0: Vector2 = prof[i][0]
		var p1: Vector2 = prof[i + 1][0]
		var n0: Vector2 = prof[i][1]
		var n1: Vector2 = prof[i + 1][1]
		var v0 := vlen
		vlen += p0.distance_to(p1)
		var v1 := vlen
		var a := [Vector3(-hw, p0.y, p0.x), Vector3(n0.y * 0, n0.y, n0.x), Vector2(0, v0)]
		var b := [Vector3(hw, p0.y, p0.x), Vector3(0, n0.y, n0.x), Vector2(width, v0)]
		var c := [Vector3(hw, p1.y, p1.x), Vector3(0, n1.y, n1.x), Vector2(width, v1)]
		var d := [Vector3(-hw, p1.y, p1.x), Vector3(0, n1.y, n1.x), Vector2(0, v1)]
		for vtx in [a, c, b, a, d, c]:
			st.set_normal(vtx[1])
			st.set_uv(vtx[2])
			st.add_vertex(vtx[0])
	return st.commit()


static func backdrop_material(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# --- Mannequin -------------------------------------------------------------

const BONES := [
	# name, parent, offset from parent (metres)
	["Hips", "", Vector3(0, 0.95, 0)],
	["Spine", "Hips", Vector3(0, 0.11, 0)],
	["Chest", "Spine", Vector3(0, 0.17, 0)],
	["Neck", "Chest", Vector3(0, 0.25, 0)],
	["Head", "Neck", Vector3(0, 0.09, 0)],
	["L_Shoulder", "Chest", Vector3(0.05, 0.19, 0)],
	["L_UpperArm", "L_Shoulder", Vector3(0.13, 0, 0)],
	["L_LowerArm", "L_UpperArm", Vector3(0, -0.28, 0)],
	["L_Hand", "L_LowerArm", Vector3(0, -0.25, 0)],
	["R_Shoulder", "Chest", Vector3(-0.05, 0.19, 0)],
	["R_UpperArm", "R_Shoulder", Vector3(-0.13, 0, 0)],
	["R_LowerArm", "R_UpperArm", Vector3(0, -0.28, 0)],
	["R_Hand", "R_LowerArm", Vector3(0, -0.25, 0)],
	["L_UpperLeg", "Hips", Vector3(0.095, -0.05, 0)],
	["L_LowerLeg", "L_UpperLeg", Vector3(0, -0.42, 0)],
	["L_Foot", "L_LowerLeg", Vector3(0, -0.42, 0)],
	["L_Thumb1", "L_Hand", Vector3(-0.012, -0.03, 0.04)],
	["L_Thumb2", "L_Thumb1", Vector3(0, -0.03, 0.012)],
	["L_Thumb3", "L_Thumb2", Vector3(0, -0.025, 0.006)],
	["L_Index1", "L_Hand", Vector3(0, -0.095, 0.032)],
	["L_Index2", "L_Index1", Vector3(0, -0.042, 0)],
	["L_Index3", "L_Index2", Vector3(0, -0.029, 0)],
	["L_Middle1", "L_Hand", Vector3(0, -0.095, 0.011)],
	["L_Middle2", "L_Middle1", Vector3(0, -0.046, 0)],
	["L_Middle3", "L_Middle2", Vector3(0, -0.032, 0)],
	["L_Ring1", "L_Hand", Vector3(0, -0.095, -0.011)],
	["L_Ring2", "L_Ring1", Vector3(0, -0.043, 0)],
	["L_Ring3", "L_Ring2", Vector3(0, -0.030, 0)],
	["L_Pinky1", "L_Hand", Vector3(0, -0.095, -0.031)],
	["L_Pinky2", "L_Pinky1", Vector3(0, -0.035, 0)],
	["L_Pinky3", "L_Pinky2", Vector3(0, -0.025, 0)],
	["R_Thumb1", "R_Hand", Vector3(0.012, -0.03, 0.04)],
	["R_Thumb2", "R_Thumb1", Vector3(0, -0.03, 0.012)],
	["R_Thumb3", "R_Thumb2", Vector3(0, -0.025, 0.006)],
	["R_Index1", "R_Hand", Vector3(0, -0.095, 0.032)],
	["R_Index2", "R_Index1", Vector3(0, -0.042, 0)],
	["R_Index3", "R_Index2", Vector3(0, -0.029, 0)],
	["R_Middle1", "R_Hand", Vector3(0, -0.095, 0.011)],
	["R_Middle2", "R_Middle1", Vector3(0, -0.046, 0)],
	["R_Middle3", "R_Middle2", Vector3(0, -0.032, 0)],
	["R_Ring1", "R_Hand", Vector3(0, -0.095, -0.011)],
	["R_Ring2", "R_Ring1", Vector3(0, -0.043, 0)],
	["R_Ring3", "R_Ring2", Vector3(0, -0.030, 0)],
	["R_Pinky1", "R_Hand", Vector3(0, -0.095, -0.031)],
	["R_Pinky2", "R_Pinky1", Vector3(0, -0.035, 0)],
	["R_Pinky3", "R_Pinky2", Vector3(0, -0.025, 0)],
	["R_UpperLeg", "Hips", Vector3(-0.095, -0.05, 0)],
	["R_LowerLeg", "R_UpperLeg", Vector3(0, -0.42, 0)],
	["R_Foot", "R_LowerLeg", Vector3(0, -0.42, 0)],
]


static func build_mannequin() -> Node3D:
	var root := Node3D.new()
	root.name = "Mannequin"
	var skel := Skeleton3D.new()
	skel.name = "Skeleton3D"
	root.add_child(skel)

	var idx := {}
	var offsets := {}
	for d in BONES:
		skel.add_bone(d[0])
		var i := skel.get_bone_count() - 1
		idx[d[0]] = i
		offsets[d[0]] = d[2]
		if d[1] != "":
			skel.set_bone_parent(i, idx[d[1]])
		skel.set_bone_rest(i, Transform3D(Basis(), d[2]))
	skel.reset_bone_poses()

	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.80, 0.64, 0.47)
	wood.roughness = 0.55
	var joint := StandardMaterial3D.new()
	joint.albedo_color = Color(0.50, 0.37, 0.25)
	joint.roughness = 0.5

	# Limb segments: bone -> [child bone, radius]
	var limbs := {
		"Spine": ["Chest", 0.105], "Neck": ["Head", 0.045],
		"L_UpperArm": ["L_LowerArm", 0.046], "L_LowerArm": ["L_Hand", 0.038],
		"R_UpperArm": ["R_LowerArm", 0.046], "R_LowerArm": ["R_Hand", 0.038],
		"L_UpperLeg": ["L_LowerLeg", 0.068], "L_LowerLeg": ["L_Foot", 0.052],
		"R_UpperLeg": ["R_LowerLeg", 0.068], "R_LowerLeg": ["R_Foot", 0.052],
		"L_Shoulder": ["L_UpperArm", 0.04], "R_Shoulder": ["R_UpperArm", 0.04],
	}
	for bone in limbs:
		var child: String = limbs[bone][0]
		var r: float = limbs[bone][1]
		var off: Vector3 = offsets[child]
		var cap := CapsuleMesh.new()
		cap.radius = r
		cap.height = off.length() + r * 1.2
		cap.material = wood
		var mi := MeshInstance3D.new()
		mi.mesh = cap
		mi.position = off * 0.5
		mi.basis = Basis(Quaternion(Vector3.UP, off.normalized()))
		_attach(skel, bone, mi)

	# Torso / pelvis / head / hands / feet
	_attach(skel, "Hips", _ellipsoid(Vector3(0.16, 0.10, 0.11), Vector3(0, 0.0, 0), wood))
	_attach(skel, "Chest", _ellipsoid(Vector3(0.17, 0.16, 0.11), Vector3(0, 0.11, 0), wood))
	_attach(skel, "Head", _ellipsoid(Vector3(0.095, 0.12, 0.105), Vector3(0, 0.09, 0.01), wood))
	for s in ["L", "R"]:
		_attach(skel, s + "_Hand", _box(Vector3(0.03, 0.1, 0.085), Vector3(0, -0.05, 0), wood))
		for f in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
			for j in [1, 2, 3]:
				var bn := "%s_%s%d" % [s, f, j]
				var nxt := "%s_%s%d" % [s, f, j + 1]
				var off: Vector3 = offsets[nxt] if offsets.has(nxt) else (offsets[bn] as Vector3).normalized() * 0.022 * (0.8 if f == "Pinky" else 1.0)
				if f == "Thumb" and j == 1:
					off = offsets[nxt]
				var cap := CapsuleMesh.new()
				cap.radius = 0.0095 if f != "Thumb" else 0.011
				cap.height = maxf(off.length() + cap.radius * 1.6, cap.radius * 2.1)
				cap.radial_segments = 8
				cap.rings = 2
				cap.material = wood
				var fm := MeshInstance3D.new()
				fm.mesh = cap
				fm.position = off * 0.5
				fm.basis = Basis(Quaternion(Vector3.UP, off.normalized()))
				_attach(skel, bn, fm)
		_attach(skel, s + "_Foot", _box(Vector3(0.09, 0.06, 0.24), Vector3(0, -0.03, 0.06), wood))

	# Joint balls
	for d in BONES:
		if d[0] in ["Hips", "Chest", "Head"] or d[0].contains("Thumb") or d[0].contains("Index") or d[0].contains("Middle") or d[0].contains("Ring") or d[0].contains("Pinky"):
			continue
		var sm := SphereMesh.new()
		sm.radius = 0.042 if d[0].contains("Leg") or d[0].contains("Foot") else 0.034
		sm.height = sm.radius * 2.0
		sm.material = joint
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		_attach(skel, d[0], mi)
	return root


static func _attach(skel: Skeleton3D, bone: String, node: Node3D) -> void:
	var att := BoneAttachment3D.new()
	att.name = bone + "_att"
	skel.add_child(att)
	att.bone_name = bone
	att.add_child(node)


static func _ellipsoid(radii: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.position = pos
	mi.scale = radii
	return mi


static func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	return mi


# --- Scene blocks ------------------------------------------------------------

const BLOCKS := {
	"Crate": ["box", Vector3(1, 1, 1)],
	"Low cover": ["box", Vector3(2, 1, 0.5)],
	"Wall": ["box", Vector3(4, 3, 0.3)],
	"Step": ["box", Vector3(2, 0.4, 1)],
	"Platform": ["box", Vector3(3, 0.8, 3)],
	"Pillar": ["cyl", Vector3(0.6, 3, 0.6)],
	"Barrel": ["cyl", Vector3(0.6, 0.9, 0.6)],
	"Boulder": ["rock", Vector3(1.6, 1.0, 1.3)],
	"Ramp": ["ramp", Vector3(2, 1, 3)],
}


static func build_block(kind: String) -> Node3D:
	var spec: Array = BLOCKS.get(kind, BLOCKS["Crate"])
	var size: Vector3 = spec[1]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.58, 0.58, 0.6)
	mat.roughness = 0.9
	var mesh: Mesh
	match spec[0]:
		"box":
			var bm := BoxMesh.new()
			bm.size = size
			mesh = bm
		"cyl":
			var cm := CylinderMesh.new()
			cm.top_radius = size.x * 0.5
			cm.bottom_radius = size.x * 0.5
			cm.height = size.y
			mesh = cm
		"rock":
			var sm := SphereMesh.new()
			sm.radius = 0.5
			sm.height = 1.0
			sm.radial_segments = 9
			sm.rings = 5
			mesh = sm
		"ramp":
			var pm := PrismMesh.new()
			pm.left_to_right = 0.0
			pm.size = Vector3(size.z, size.y, size.x)
			mesh = pm
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "Block"
	mi.mesh = mesh
	if spec[0] == "rock":
		mi.scale = size
		mi.rotation_degrees = Vector3(8, 23, -5)
	elif spec[0] == "ramp":
		mi.rotation_degrees.y = 90
	mi.position.y = size.y * 0.5 if spec[0] != "rock" else size.y * 0.35
	var root := Node3D.new()
	root.name = kind
	root.add_child(mi)
	return root


# --- Nature stand-ins ----------------------------------------------------------
# Simple procedural scenery so a scene can have trees, rocks and ground cover
# before (or instead of) loading scenery models.

const NATURE := ["Broadleaf tree", "Pine tree", "Dead tree", "Bush", "Rock", "Rock pile", "Grass patch",
	"Tall grass", "Flowers", "Log", "Stump", "Hill", "Cliff face", "Puddle"]


static func _mat(col: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


static func _mesh_node(mesh: Mesh, mat: Material, pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scl
	mi.rotation_degrees = rot
	return mi


static func _cyl(r_top: float, r_bot: float, h: float, segs := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c


static func _sphere(r: float, segs := 10, rings := 6) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = rings
	return s


static func build_nature(kind: String, seed_value := 0) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind) + seed_value
	var root := Node3D.new()
	root.name = kind
	var bark := _mat(Color(0.32, 0.24, 0.17))
	var leaf := _mat(Color(0.25, 0.42, 0.18))
	var dark_leaf := _mat(Color(0.14, 0.3, 0.16))
	var stone := _mat(Color(0.47, 0.46, 0.44))
	var grass := _mat(Color(0.33, 0.5, 0.2))
	match kind:
		"Broadleaf tree":
			root.add_child(_mesh_node(_cyl(0.12, 0.2, 2.6), bark, Vector3(0, 1.3, 0)))
			for i in 7:
				var a := rng.randf() * TAU
				var r := rng.randf_range(0.2, 0.9)
				root.add_child(_mesh_node(_sphere(rng.randf_range(0.7, 1.1)), leaf,
					Vector3(cos(a) * r, rng.randf_range(2.6, 3.6), sin(a) * r), Vector3(1, 0.8, 1)))
		"Pine tree":
			root.add_child(_mesh_node(_cyl(0.08, 0.16, 1.2), bark, Vector3(0, 0.6, 0)))
			for i in 4:
				var h := 1.0 + i * 0.85
				var r := 1.3 - i * 0.28
				root.add_child(_mesh_node(_cyl(0.0, r, 1.5, 12), dark_leaf, Vector3(0, h + 0.6, 0)))
		"Dead tree":
			root.add_child(_mesh_node(_cyl(0.07, 0.18, 3.0), bark, Vector3(0, 1.5, 0), Vector3.ONE, Vector3(0, 0, 4)))
			for i in 5:
				var y := rng.randf_range(1.4, 2.8)
				var a := rng.randf_range(0, 360)
				var br := _mesh_node(_cyl(0.015, 0.05, rng.randf_range(0.8, 1.4), 6), bark, Vector3(0, y, 0), Vector3.ONE, Vector3(rng.randf_range(35, 60), a, 0))
				br.position += br.basis.y * 0.4
				root.add_child(br)
		"Bush":
			for i in 5:
				var a := rng.randf() * TAU
				root.add_child(_mesh_node(_sphere(rng.randf_range(0.35, 0.55)), leaf,
					Vector3(cos(a) * 0.35, rng.randf_range(0.35, 0.6), sin(a) * 0.35)))
		"Rock":
			root.add_child(_mesh_node(_sphere(0.5, 8, 5), stone, Vector3(0, 0.25, 0), Vector3(1.0, 0.65, 0.8), Vector3(6, 25, -4)))
		"Rock pile":
			for i in 6:
				var s := rng.randf_range(0.3, 0.8)
				root.add_child(_mesh_node(_sphere(0.5, 7, 5), stone,
					Vector3(rng.randf_range(-0.9, 0.9), s * 0.25, rng.randf_range(-0.7, 0.7)),
					Vector3(s, s * 0.7, s * 0.85), Vector3(rng.randf_range(-15, 15), rng.randf_range(0, 360), rng.randf_range(-15, 15))))
		"Grass patch", "Tall grass", "Flowers":
			var tall := kind == "Tall grass"
			var n := 140 if kind != "Flowers" else 90
			for i in n:
				var h := rng.randf_range(0.12, 0.3) * (3.0 if tall else 1.0)
				var p := Vector3(rng.randf_range(-1, 1), h * 0.5, rng.randf_range(-1, 1))
				var g := _mesh_node(_cyl(0.0, 0.012 * (1.6 if tall else 1.0), h, 3), grass, p, Vector3.ONE,
					Vector3(rng.randf_range(-15, 15), rng.randf_range(0, 360), rng.randf_range(-15, 15)))
				root.add_child(g)
			if kind == "Flowers":
				var cols := [Color(0.9, 0.85, 0.3), Color(0.85, 0.3, 0.35), Color(0.6, 0.45, 0.85), Color(0.95, 0.95, 0.95)]
				for i in 35:
					root.add_child(_mesh_node(_sphere(0.035, 6, 3), _mat(cols[i % cols.size()], 0.7),
						Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 0.32), rng.randf_range(-1, 1))))
		"Log":
			root.add_child(_mesh_node(_cyl(0.2, 0.24, 2.4), bark, Vector3(0, 0.22, 0), Vector3.ONE, Vector3(0, 20, 90)))
		"Stump":
			root.add_child(_mesh_node(_cyl(0.3, 0.38, 0.5), bark, Vector3(0, 0.25, 0)))
			root.add_child(_mesh_node(_cyl(0.29, 0.29, 0.02), _mat(Color(0.6, 0.48, 0.32)), Vector3(0, 0.51, 0)))
		"Hill":
			root.add_child(_mesh_node(_sphere(1.0, 24, 10), grass, Vector3(0, -1.2, 0), Vector3(5.0, 2.0, 4.0)))
		"Cliff face":
			for i in 5:
				root.add_child(_mesh_node(BoxMesh.new(), stone, Vector3(i * 1.1 - 2.2, rng.randf_range(1.2, 2.2), rng.randf_range(-0.2, 0.2)),
					Vector3(1.2, rng.randf_range(2.6, 4.4), rng.randf_range(0.8, 1.4)), Vector3(rng.randf_range(-4, 4), rng.randf_range(-8, 8), rng.randf_range(-4, 4))))
		"Puddle":
			var w := _mat(Color(0.12, 0.14, 0.16), 0.02)
			w.metallic = 0.2
			root.add_child(_mesh_node(_cyl(1.0, 1.0, 0.01, 24), w, Vector3(0, 0.006, 0), Vector3(1.0, 1.0, 0.7)))
		_:
			root.add_child(_mesh_node(BoxMesh.new(), stone, Vector3(0, 0.5, 0)))
	for c in root.get_children():
		(c as MeshInstance3D).name = "Part"
	return root
