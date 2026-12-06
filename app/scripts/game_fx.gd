extends Node3D
## Plays a game's own effect (converted by tools\FrostyModExport\build_swbf2_fx.py: emitters with their
## spawn / size / colour / transparency curves, effect meshes such as lightsaber blades, and lights).
## Everything is worked out from the effect clock `t`, so any moment can be scrubbed to and frozen.
## Effect space: +Y runs out of the muzzle / along the blade (as in Frostbite effects).

var fx := {}
var base_dir := ""          # folder of _effects (textures in _textures, meshes in _meshes)
var t := 0.0                # seconds since the shot started (loops add up)
var speed := 1.0            # 0 = frozen
var period := 0.0           # > 0: fire again every period seconds
var scale_k := 1.0          # effect size multiplier (character scale)
var bright := 1.0
var travel := 0.0           # metres per second the whole effect moves along +Y (blaster bolts)
var cam: Camera3D
var mesh_loader: Callable   # path -> Node (the studio's glTF / FBX loader)

var _emitters := []         # [{spec, mm: MultiMeshInstance3D, mat, seed}]
var _graphs := []
var _lights := []
var _models := []         # effect models (Chaotic CFXG): [{spec, node}]
var _holder: Node3D

static var _tex_cache := {}
static var _shader_add: Shader
static var _shader_mix: Shader
static var _glow_shader: Shader


func setup(spec: Dictionary, dir: String, camera: Camera3D, loader: Callable) -> void:
	fx = spec
	base_dir = dir
	cam = camera
	mesh_loader = loader
	for c in get_children():
		c.queue_free()
	_emitters.clear()
	_graphs.clear()
	_lights.clear()
	_models.clear()
	_holder = Node3D.new()
	_holder.name = "FX"
	add_child(_holder)
	var i := 0
	for c in fx.get("components", []):
		i += 1
		match String(c.get("kind", "")):
			"emitter":
				_add_emitter(c, i)
			"graph":
				_add_graph(c)
			"light":
				_add_light(c)
			"model":
				_add_model(c)


func shot_length() -> float:
	return float(fx.get("duration", 1.0))


func _process(delta: float) -> void:
	t += delta * speed
	_update()


# ---- helpers ---------------------------------------------------------------------------------------

static func _xf(a: Array) -> Transform3D:
	if a.size() < 12:
		return Transform3D.IDENTITY
	return Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8])), Vector3(a[9], a[10], a[11]))


static func _hash(a: int, b: int, c: int) -> float:
	var h := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / float(0xFFFFFF)


static func _curve(s: Array, x: float) -> float:
	if s.is_empty():
		return 1.0
	var f := clampf(x, 0.0, 1.0) * float(s.size() - 1)
	var i := mini(int(f), s.size() - 2) if s.size() > 1 else 0
	if s.size() == 1:
		return float(s[0])
	return lerpf(float(s[i]), float(s[i + 1]), f - float(i))


static func _curve3(s: Array, x: float) -> Vector3:
	if s.is_empty():
		return Vector3.ONE
	var f := clampf(x, 0.0, 1.0) * float(s.size() - 1)
	var i := mini(int(f), s.size() - 2) if s.size() > 1 else 0
	var a: Array = s[i]
	var b: Array = s[mini(i + 1, s.size() - 1)]
	var w := f - float(i)
	return Vector3(lerpf(a[0], b[0], w), lerpf(a[1], b[1], w), lerpf(a[2], b[2], w))


## Value of a processor modifier {in, ev}: per-particle randoms at spawn, curves over normalised age.
static func _mod(m, norm_age: float, emit_norm: float, r: float) -> float:
	if not (m is Dictionary) or m.is_empty():
		return 1.0
	var ev: Dictionary = m.get("ev", {}) if m.get("ev") is Dictionary else {}
	var inp := String(m.get("in", "EfOne"))
	match String(ev.get("t", "")):
		"rand":
			return lerpf(float(ev.min), float(ev.max), r)
		"curve":
			var x := norm_age if inp == "EfNormTime" else (emit_norm if inp == "EfEmitterNormTime" else r)
			return _curve(ev.s, x)
		"const":
			var v: Array = ev.get("v", [1.0])
			return float(v[0]) if not v.is_empty() and not (v[0] is Array) else 1.0
	return 1.0


func _texture(file: String) -> Texture2D:
	if file == "":
		return null
	var p := base_dir.path_join("_textures").path_join(file)
	if _tex_cache.has(p):
		return _tex_cache[p]
	var img := Image.load_from_file(p)
	var tx: Texture2D = null
	if img and not img.is_empty():
		img.generate_mipmaps()
		tx = ImageTexture.create_from_image(img)
	_tex_cache[p] = tx
	return tx


static func _particle_shader(additive: bool) -> Shader:
	if additive and _shader_add:
		return _shader_add
	if not additive and _shader_mix:
		return _shader_mix
	var s := Shader.new()
	s.code = """shader_type spatial;
render_mode unshaded, %s, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_tex = false;
uniform vec2 sheet = vec2(1.0, 1.0);
uniform bool soft = false;   // tiling noise used as a particle: the game masks it with a shape, here a round fade
varying float frame;
varying vec4 tint;
void vertex() {
	frame = INSTANCE_CUSTOM.x;
	tint = COLOR;
}
void fragment() {
	vec4 c = vec4(1.0);
	if (has_tex) {
		float f = floor(frame + 0.5);
		vec2 cell = vec2(mod(f, sheet.x), floor(f / sheet.x));
		vec2 uv = (cell + UV) / sheet;
		c = texture(tex, uv);
	} else {
		float r = length(UV * 2.0 - 1.0);
		c = vec4(1.0, 1.0, 1.0, clamp(1.0 - r, 0.0, 1.0));
	}
	vec3 col = c.rgb * tint.rgb;
	float a = c.a * tint.a;
	if (soft) {
		a *= smoothstep(1.0, 0.3, length(UV * 2.0 - 1.0));
	}
	%s
}
""" % (["blend_add", "ALBEDO = col * a;"] if additive else ["blend_mix", "ALBEDO = col; ALPHA = a;"])
	if additive:
		_shader_add = s
	else:
		_shader_mix = s
	return s


# ---- building ----------------------------------------------------------------------------------------

func _add_emitter(c: Dictionary, i: int) -> void:
	var cap := clampi(int(c.get("max", 16)), 1, 400)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = cap
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 16.384
	var mat := ShaderMaterial.new()
	mat.shader = _particle_shader(bool(c.get("additive", false)))
	var tx := _texture(String(c.get("tex", "")))
	mat.set_shader_parameter("has_tex", tx != null)
	if tx:
		mat.set_shader_parameter("tex", tx)
	mat.set_shader_parameter("sheet", Vector2(maxi(int(c.get("cols", 1)), 1), maxi(int(c.get("rows", 1)), 1)))
	var tname := String(c.get("tex", "")).to_lower()
	mat.set_shader_parameter("soft", tx != null and (tname.contains("tileable") or tname.contains("noise") or tname.contains("_tile")))
	mmi.material_override = mat
	mmi.top_level = true
	_holder.add_child(mmi)
	_emitters.append({"spec": c, "mm": mmi, "seed": i * 7919 + String(c.get("name", "")).hash(), "cap": cap, "xf": _xf(c.get("xf", []))})


## GPU effects (lightsaber blades, blaster bolts) are drawn by the game's compute shaders from a template
## mesh, so they're rebuilt here from the effect's own numbers: blade radius / length and core / glow colours
## (sabers), bolt width / length (bolts), in the colour of the effect's light.
const SABER_DIMS := "-701177667"
const SABER_CORE := "710204017"
const SABER_GLOW := "-1706964841"
const BOLT_DIMS := "1104997984"


func _add_graph(c: Dictionary) -> void:
	var p: Dictionary = c.get("params", {})
	var meshes := " ".join(c.get("meshes", [])).to_lower()
	var saber := meshes.contains("saber") or String(fx.get("category", "")) == "Lightsabers"
	var light_col := _effect_light_color()
	var radius := 0.03
	var length := 0.9
	var core := Color(1, 1, 1)
	var glow := light_col
	if saber:
		var d: Array = p.get(SABER_DIMS, [0.03, 0.9, 0, 0])
		radius = clampf(float(d[0]), 0.01, 0.1)
		length = clampf(float(d[1]), 0.2, 3.0)
		var cc: Array = p.get(SABER_CORE, [])
		if cc.size() >= 3:
			var m := maxf(maxf(cc[0], cc[1]), maxf(cc[2], 0.0001))
			glow = Color(cc[0] / m, cc[1] / m, cc[2] / m)
	else:
		var d: Array = p.get(BOLT_DIMS, [0.08, 2.0, 0, 0])
		radius = clampf(float(d[0]) * 0.5, 0.01, 0.15)
		length = clampf(float(d[1]) * 0.35, 0.2, 3.0)
	var root := Node3D.new()
	root.transform = _xf(c.get("xf", []))
	_holder.add_child(root)
	for layer in [[1.0, 1.0, 3.2], [2.6, 1.03, 0.9]]:
		var cap := CapsuleMesh.new()
		cap.radius = radius * float(layer[0])
		cap.height = maxf(length * float(layer[1]), cap.radius * 2.0)
		cap.radial_segments = 16
		cap.rings = 6
		var mi := MeshInstance3D.new()
		mi.mesh = cap
		mi.position = Vector3(0, length * 0.5, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mt := ShaderMaterial.new()
		mt.shader = _glow()
		mt.set_shader_parameter("color", glow)
		mt.set_shader_parameter("intensity", float(layer[2]))
		mt.set_shader_parameter("core_amt", 1.0 if layer[0] == 1.0 else 0.0)
		mi.material_override = mt
		root.add_child(mi)
	_graphs.append({"spec": c, "node": root, "saber": saber, "length": length})


func _effect_light_color() -> Color:
	for c in fx.get("components", []):
		if String(c.get("kind", "")) == "light":
			var v: Array = c.get("color", [1, 1, 1])
			var mx := maxf(maxf(v[0], v[1]), maxf(v[2], 0.0001))
			return Color(v[0] / mx, v[1] / mx, v[2] / mx)
	return Color(0.6, 0.8, 1.0)


static func _glow() -> Shader:
	if _glow_shader:
		return _glow_shader
	_glow_shader = Shader.new()
	_glow_shader.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(0.3, 0.6, 1.0, 1.0);
uniform float intensity = 3.0;
uniform float core_amt = 1.0;
void fragment() {
	float f = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float core = smoothstep(0.55, 0.95, f) * core_amt;
	ALBEDO = mix(color.rgb, vec3(1.0), core) * intensity * (0.3 + 0.7 * f);
}
"""
	return _glow_shader


## An effect model (a mesh that is part of the effect, e.g. Chaotic's glowing rings and domes): `file` is
## relative to the _effects folder; it grows / shrinks along `size_curve` over the shot and spins by
## `rot_speed` (degrees per second, x y z).
func _add_model(c: Dictionary) -> void:
	if not mesh_loader.is_valid():
		return
	var p := base_dir.path_join(String(c.get("file", ""))).simplify_path()
	if not FileAccess.file_exists(p):
		return
	var n = mesh_loader.call(p)
	if not (n is Node3D):
		return
	var root := Node3D.new()
	root.transform = _xf(c.get("xf", []))
	root.add_child(n)
	var col: Array = c.get("color", [1, 1, 1, 1])
	for mi in (n as Node).find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if m.mesh == null:
			continue
		for si in m.mesh.get_surface_count():
			var sm = m.get_active_material(si)
			if sm is StandardMaterial3D:
				var mt := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
				mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				mt.cull_mode = BaseMaterial3D.CULL_DISABLED
				mt.albedo_color = Color(float(col[0]), float(col[1]), float(col[2]), float(col[3]) if col.size() > 3 else 1.0)
				m.set_surface_override_material(si, mt)
	_holder.add_child(root)
	_models.append({"spec": c, "node": root})


func _update_model(md: Dictionary, st: float, slen: float) -> void:
	var c: Dictionary = md.spec
	var root: Node3D = md.node
	var x := clampf(st / maxf(slen, 0.001), 0.0, 1.0)
	var s := _curve(c.get("size_curve", []), x)
	var r: Array = c.get("rot_speed", [0, 0, 0])
	var b := Basis.from_euler(Vector3(deg_to_rad(float(r[0]) * st), deg_to_rad(float(r[1]) * st), deg_to_rad(float(r[2]) * st)))
	root.transform = Transform3D(b.scaled(Vector3.ONE * maxf(s, 0.0001)), root.transform.origin)
	root.visible = s > 0.0001


func _add_light(c: Dictionary) -> void:
	var l := OmniLight3D.new()
	var v: Array = c.get("color", [1, 1, 1])
	var mx := maxf(maxf(v[0], v[1]), maxf(v[2], 0.0001))
	l.light_color = Color(v[0] / mx, v[1] / mx, v[2] / mx)
	l.omni_range = clampf(float(c.get("radius", 3.0)), 0.5, 8.0)
	l.shadow_enabled = false
	var xf := _xf(c.get("xf", [])) * _xf(c.get("lxf", []))
	l.position = xf.origin
	_holder.add_child(l)
	_lights.append({"spec": c, "node": l})


# ---- per frame ---------------------------------------------------------------------------------------

func _update() -> void:
	if fx.is_empty():
		return
	var slen := shot_length()
	var shot := 0
	var st := t
	if period > 0.0:
		shot = int(floor(t / period))
		st = t - float(shot) * period
	elif not bool(fx.get("loop", false)):
		st = fposmod(t, maxf(slen + 0.25, 0.1))
		shot = int(floor(t / maxf(slen + 0.25, 0.1)))
	_holder.position = Vector3(0, travel * st, 0)
	_holder.scale = Vector3.ONE * scale_k
	var world: Transform3D = _holder.global_transform
	var cb := cam.global_transform.basis if cam else Basis.IDENTITY
	for e in _emitters:
		_draw_emitter(e, st, shot, world, cb)
	for md in _models:
		_update_model(md, st, slen)
	for l in _lights:
		var c: Dictionary = l.spec
		var life := float(c.get("life", 0.0))
		var k := 1.0
		if life > 0.0:
			var x := (st - float(c.get("delay", 0.0))) / life
			if x < 0.0 or x > 1.0:
				k = 0.0 if not bool(c.get("looping", false)) else 1.0
			else:
				var co: Array = c.get("curve", [])
				if co.size() >= 4:
					k = clampf(((float(co[0]) * x + float(co[1])) * x + float(co[2])) * x + float(co[3]), 0.0, 1.0)
		var fl: Array = c.get("flicker", [1, 1])
		k *= lerpf(float(fl[0]), float(fl[1]), _hash(int(t * 30.0), 3, 5))
		(l.node as OmniLight3D).light_energy = 2.5 * k * bright
		(l.node as OmniLight3D).omni_range = clampf(float(c.get("radius", 3.0)), 0.5, 8.0) * scale_k


func _draw_emitter(e: Dictionary, st: float, shot: int, world: Transform3D, cb: Basis) -> void:
	var c: Dictionary = e.spec
	var mm: MultiMesh = (e.mm as MultiMeshInstance3D).multimesh
	var cap: int = e.cap
	var elife := float(c.get("life", 0.0))
	var delay := float(c.get("delay", 0.0))
	var pl: Array = c.get("plife", [1.0, 0.0])
	var plife := maxf(float(pl[0]), 0.005)
	var prand := float(pl[1])
	var rate_d: Dictionary = c.get("rate", {"v": 10.0})
	var rate := maxf(float(rate_d.get("v", 10.0)), 0.01)
	var exf: Transform3D = world * (e.xf as Transform3D)
	var local_t := st - delay
	var n := 0
	var seed: int = int(e.seed) + shot * 101
	# spawn times: one shot spawns over the emitter's life (capped at its max count); continuous emitters
	# spawn at their rate with at most `cap` particles alive
	var times := []
	if elife > 0.0:
		var dt := 1.0 / rate
		var k := 0
		var tt := 0.0
		while tt <= elife and k < cap:
			var m := _mod(rate_d.get("mod"), 0.0, tt / elife, 0.5)
			if m > 0.01:
				times.append(tt)
				k += 1
				tt += dt / m
			else:
				tt += dt * 4.0
	else:
		var spacing := maxf(1.0 / rate, plife / float(cap))
		var last: float = floorf(maxf(local_t, 0.0) / spacing)
		var first := maxi(0, int(last) - cap + 1)
		for k in range(first, int(last) + 1):
			times.append(float(k) * spacing)
	var to_cam := (cam.global_position if cam else exf.origin + Vector3(0, 0, 5))
	for pi in times.size():
		if n >= cap:
			break
		var t0: float = times[pi]
		var pid := pi if elife > 0.0 else int(round(t0 * rate))
		var life := plife * (1.0 - prand * _hash(seed, pid, 1))
		var age := local_t - t0
		if age < 0.0 or age > life:
			continue
		var na := age / life
		# spawn position
		var p0 := Vector3.ZERO
		var pos_m = c.get("pos")
		if pos_m is Dictionary and pos_m.get("ev") is Dictionary:
			p0 = _spawn_pos(pos_m.ev, seed, pid)
		# direction and speed
		var dir := Vector3.UP
		var dir_d = c.get("dir")
		if dir_d is Dictionary:
			var dm = dir_d.get("mod")
			if dm is Dictionary and dm.get("ev") is Dictionary and String(dm.ev.get("t", "")) == "rand3":
				var mn: Array = dm.ev.min
				var mx: Array = dm.ev.max
				dir = Vector3(lerpf(mn[0], mx[0], _hash(seed, pid, 11)), lerpf(mn[1], mx[1], _hash(seed, pid, 12)), lerpf(mn[2], mx[2], _hash(seed, pid, 13)))
				if dir.length() < 0.0001:
					dir = Vector3.UP
			var fo := float(dir_d.get("from_origin", 0.0))
			if fo > 0.0 and p0.length() > 0.00001:
				dir = dir.normalized().lerp(p0.normalized(), fo)
		dir = dir.normalized()
		var sp_d: Dictionary = c.get("speed", {"v": 0.0})
		var spd := float(sp_d.get("v", 0.0)) * _mod(sp_d.get("mod"), na, 0.0, _hash(seed, pid, 2))
		var v0 := dir * spd
		var g := Vector3.ZERO
		var gv = c.get("gravity")
		if gv is Array and gv.size() >= 3:
			g = Vector3(gv[0], gv[1], gv[2])
		var fv = c.get("force")
		if fv is Array and fv.size() >= 3:
			g += Vector3(fv[0], fv[1], fv[2])
		var drag := float(c.get("drag", 0.0))
		var p := p0
		if drag > 0.001:
			var ek := exp(-drag * age)
			p += v0 * (1.0 - ek) / drag + g * (age / drag - (1.0 - ek) / (drag * drag))
		else:
			p += v0 * age + 0.5 * g * age * age
		# size
		var sz_d: Dictionary = c.get("size", {"v": 0.1})
		var size := float(sz_d.get("v", 0.1)) * _mod(sz_d.get("mod"), na, 0.0, _hash(seed, pid, 3))
		size *= _mod(c.get("size_curve"), na, 0.0, 0.5)
		var sx := size * _mod(c.get("sizex_curve"), na, 0.0, 0.5)
		var sy := size * _mod(c.get("sizey_curve"), na, 0.0, 0.5)
		# colour and transparency
		var col := Vector3.ONE
		var cd = c.get("color")
		if cd is Dictionary:
			var cv: Array = cd.get("v", [1, 1, 1])
			col = Vector3(cv[0], cv[1], cv[2])
			var cm = cd.get("mod")
			if cm is Dictionary and cm.get("ev") is Dictionary:
				if String(cm.ev.get("t", "")) == "color":
					col *= _curve3(cm.ev.s, na)
				else:
					col *= _mod(cm, na, 0.0, 0.5)
		var cr = c.get("color_rand")
		if cr is Array and cr.size() == 2:
			var r := _hash(seed, pid, 4)
			col *= Vector3(lerpf(cr[0][0], cr[1][0], r), lerpf(cr[0][1], cr[1][1], r), lerpf(cr[0][2], cr[1][2], r))
		var alpha := _mod(c.get("alpha"), na, 0.0, 0.5) if c.get("alpha") is Dictionary else 1.0
		var peak := maxf(col.x, maxf(col.y, col.z))
		var energy := 1.0 + log(maxf(peak, 1.0)) / log(2.0) * 0.55
		var shown := col / maxf(peak, 1.0) * energy * bright
		# rotation and frame
		var rot := 0.0
		var rd = c.get("rot")
		if rd is Dictionary:
			rot = float(rd.get("v", 0.0)) * _mod(rd.get("mod"), na, 0.0, _hash(seed, pid, 5)) * PI
		var rsd = c.get("rot_speed")
		if rsd is Dictionary:
			rot += deg_to_rad(float(rsd.get("v", 0.0)) * _mod(rsd.get("mod"), na, 0.0, _hash(seed, pid, 6))) * age
		var frames := maxi(int(c.get("frames", 1)), 1)
		var frame := 0.0
		var fd = c.get("frame")
		if fd is Dictionary:
			frame = floor(float(fd.get("v", 0.0)) * _mod(fd.get("mod"), na, 0.0, _hash(seed, pid, 7)))
		var ad = c.get("anim")
		if ad is Dictionary and frames > 1:
			var sp := float(ad.get("speed", 1.0))
			if bool(ad.get("lifetime", true)):
				frame += na * sp * float(frames - 1)
			else:
				frame += age * sp * 30.0
		frame = clampf(frame, 0.0, float(frames - 1))
		# place the quad
		var wp: Vector3 = exf * p
		var axis_y: Vector3
		var axis_x: Vector3
		var align := String(c.get("align", "screen"))
		if align == "screen" or align == "":
			var view_r := cb.x
			var view_u := cb.y
			axis_x = (view_r * cos(rot) + view_u * sin(rot)) * sx * scale_k
			axis_y = (-view_r * sin(rot) + view_u * cos(rot)) * sy * scale_k
		else:
			var ay := (exf.basis * (v0 if align == "velocity" and v0.length() > 0.0001 else Vector3.UP)).normalized()
			var side := ay.cross((to_cam - wp).normalized())
			if side.length() < 0.0001:
				side = exf.basis.x
			axis_x = side.normalized() * sx * scale_k
			axis_y = ay * sy * scale_k
		var axis_z := axis_x.cross(axis_y).normalized() * maxf(size * scale_k, 0.0001)
		mm.set_instance_transform(n, Transform3D(Basis(axis_x, axis_y, axis_z), wp))
		mm.set_instance_color(n, Color(shown.x, shown.y, shown.z, clampf(alpha, 0.0, 1.0)))
		mm.set_instance_custom_data(n, Color(frame, 0, 0, 0))
		n += 1
	mm.visible_instance_count = n


func _spawn_pos(ev: Dictionary, seed: int, pid: int) -> Vector3:
	var r1 := _hash(seed, pid, 21)
	var r2 := _hash(seed, pid, 22)
	var r3 := _hash(seed, pid, 23)
	match String(ev.get("t", "")):
		"ssphere":
			var r := lerpf(float(ev.r0), float(ev.r1), r1)
			var z := deg_to_rad(lerpf(float(ev.z0), float(ev.z1), r2))
			var a := deg_to_rad(lerpf(float(ev.a0), float(ev.a1), r3))
			var d := Vector3(sin(z) * cos(a), cos(z), sin(z) * sin(a))
			var s: Array = ev.get("scale", [1, 1, 1])
			var pv: Array = ev.get("pivot", [0, 0, 0])
			return d * r * Vector3(s[0], s[1], s[2]) + Vector3(pv[0], pv[1], pv[2])
		"sphere":
			var d := Vector3(r1 * 2.0 - 1.0, r2 * 2.0 - 1.0, r3 * 2.0 - 1.0)
			if d.length() > 1.0:
				d = d.normalized()
			var s: Array = ev.get("scale", [1, 1, 1])
			var pv: Array = ev.get("pivot", [0, 0, 0])
			return d * float(ev.r) * Vector3(s[0], s[1], s[2]) + Vector3(pv[0], pv[1], pv[2])
		"box":
			var sz: Array = ev.get("size", [0, 0, 0])
			var pv: Array = ev.get("pivot", [0, 0, 0])
			return Vector3((r1 - 0.5) * sz[0], (r2 - 0.5) * sz[1], (r3 - 0.5) * sz[2]) + Vector3(pv[0], pv[1], pv[2])
	return Vector3.ZERO
