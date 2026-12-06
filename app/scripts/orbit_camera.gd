extends Camera3D
## Orbit camera: rotates around `target`. Input is fed in by main.gd.

var target := Vector3(0, 0.95, 0)
var yaw := 0.0
var pitch := -0.08
var distance := 5.2
var focal_mm := 50.0
var roll := 0.0   # dutch angle, radians


func _ready() -> void:
	near = 0.02
	far = 2000.0
	set_focal(focal_mm)
	apply()


func apply() -> void:
	var b := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	global_basis = b * Basis(Vector3(0, 0, 1), roll)
	global_position = target + b * Vector3(0, 0, distance)


func orbit(delta: Vector2) -> void:
	yaw -= delta.x * 0.007
	pitch = clampf(pitch - delta.y * 0.007, -1.56, 1.56)
	apply()


func pan(delta: Vector2) -> void:
	var s := distance * 0.0012 * (fov / 40.0)
	target += (-global_basis.x * delta.x + global_basis.y * delta.y) * s
	apply()


func zoom(factor: float) -> void:
	distance = clampf(distance * factor, 0.05, 1000.0)
	apply()


## Full-frame (36x24mm) equivalent focal length -> vertical FOV.
func set_focal(mm: float) -> void:
	focal_mm = mm
	fov = rad_to_deg(2.0 * atan(12.0 / maxf(mm, 1.0)))


func preset(yaw_deg: float, pitch_deg: float) -> void:
	yaw = deg_to_rad(yaw_deg)
	pitch = deg_to_rad(pitch_deg)
	roll = 0.0
	apply()


func to_dict() -> Dictionary:
	return {
		"target": [target.x, target.y, target.z],
		"yaw": yaw, "pitch": pitch, "distance": distance, "focal": focal_mm, "roll": roll,
	}


func from_dict(d: Dictionary) -> void:
	var t: Array = d.get("target", [0, 1, 0])
	target = Vector3(t[0], t[1], t[2])
	yaw = d.get("yaw", 0.0)
	pitch = d.get("pitch", 0.0)
	distance = d.get("distance", 3.4)
	set_focal(d.get("focal", 50.0))
	roll = d.get("roll", 0.0)
	apply()
