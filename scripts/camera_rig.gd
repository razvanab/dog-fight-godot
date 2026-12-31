extends Node3D
## Arcade camera rig: three chase views and a cockpit view.
##
## The camera is locked to the jet: it rolls fully with the aircraft, so
## screen-up is always the jet's up and pulling back on the stick always means
## "nose toward the top of the screen", no matter how banked you are. The view
## swings onto the jet's heading with a short rotational lag for a sense of
## speed; the cockpit view is rigid, with a tiny speed vibration.

signal mode_changed(mode: int, label: String)

enum { VIEW_CHASE, VIEW_FAR, VIEW_CLOSE, VIEW_COCKPIT }

const MODE_NAMES := ["CHASE CAM", "FAR CAM", "CLOSE CAM", "COCKPIT"]
## Pilot's eye position in the jet's local frame (forward = -Z, up = +Y).
const COCKPIT_EYE := Vector3(0.0, 0.78, -0.35)
## Per view: back distance, height above the jet, extra downward tilt (deg),
## FOV at rest / at top speed.
const VIEWS := [
	{ "back": 12.0, "up": 3.2, "tilt": -3.0, "fov": [72.0, 88.0] },
	{ "back": 22.0, "up": 6.5, "tilt": -2.0, "fov": [70.0, 78.0] },
	{ "back": 6.8, "up": 2.2, "tilt": -2.5, "fov": [74.0, 90.0] },
	{ "back": 0.0, "up": 0.0, "tilt": 0.0, "fov": [76.0, 84.0] },
]
const ROT_SMOOTH := 16.0  # 1/s, how fast the view swings onto the jet's heading
const SPEED_PULLBACK := 2.0  # extra metres behind the jet at top speed

var target: Node3D
var camera: Camera3D
var mode := VIEW_CHASE
var _snap := true
var _shake := 0.0
var _rot := Quaternion.IDENTITY
var _time := 0.0
var _applied_target: Node3D = null


func _ready() -> void:
	camera = Camera3D.new()
	camera.near = 0.05
	camera.far = 9000.0
	camera.fov = 72.0
	add_child(camera)
	camera.current = true


func snap() -> void:
	_snap = true


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func set_mode(new_mode: int) -> void:
	mode = wrapi(new_mode, 0, VIEWS.size())
	_snap = true
	_apply_cockpit_visibility()
	mode_changed.emit(mode, MODE_NAMES[mode])


func cycle_mode() -> void:
	set_mode(mode + 1)


func is_cockpit() -> bool:
	return mode == VIEW_COCKPIT


func mode_label() -> String:
	return MODE_NAMES[mode]


func _apply_cockpit_visibility() -> void:
	if target != null and is_instance_valid(target) and target.has_method("set_cockpit_view"):
		target.set_cockpit_view(is_cockpit())


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	if target != _applied_target:
		_applied_target = target
		_snap = true
		_apply_cockpit_visibility()
	_time += delta
	var xform: Transform3D = target.global_transform
	var basis := xform.basis.orthonormalized()
	var speed := float(target.get("speed")) if "speed" in target else 0.0
	var view: Dictionary = VIEWS[mode]
	var cockpit := is_cockpit()

	# Orientation: the jet's orientation, tilted slightly down so the jet sits
	# in the lower part of the frame. The cockpit view is rigid.
	var want := Quaternion(basis) * Quaternion(Vector3.RIGHT, deg_to_rad(float(view["tilt"])))
	if _snap or cockpit:
		_rot = want
	else:
		_rot = _rot.slerp(want, 1.0 - exp(-ROT_SMOOTH * delta))
	_snap = false

	var offset := basis * Vector3(0.0, float(view["up"]), float(view["back"]))
	if cockpit:
		offset += basis * COCKPIT_EYE
		var vib := clampf(speed / 300.0, 0.0, 1.0) * 0.006
		offset += basis.x * (sin(_time * 31.0) * vib) + basis.y * (cos(_time * 37.0) * vib)
	else:
		offset += basis.z * (clampf(speed / 300.0, 0.0, 1.0) * SPEED_PULLBACK)
	global_position = xform.origin + offset
	global_transform.basis = Basis(_rot)
	if _shake > 0.0:
		var scale := 0.25 if cockpit else 1.0
		global_position += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake * scale
		_shake = maxf(_shake - 2.6 * delta, 0.0)
	var fov: Array = view["fov"]
	camera.fov = lerpf(float(fov[0]), float(fov[1]), clampf(speed / 300.0, 0.0, 1.0))
