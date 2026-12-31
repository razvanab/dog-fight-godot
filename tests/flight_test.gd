extends Node3D
## Headless flight-controls test: virtual-stick steering through real mouse
## events, auto-cruise speed, the flight-assist auto-level, turn rate and the
## camera views (full-roll chase camera and the cockpit view).
## Uses a scratch save file so the player's progress is never touched.

var practice: Node3D
var jet: Node3D
var _ok := true


func _ready() -> void:
	GameState.save_path = "user://storm_save_flight_test.json"
	GameState.reset_save()
	GameState.settings["sensitivity"] = 1.0
	GameState.settings["auto_level"] = true
	practice = load("res://scenes/practice.tscn").instantiate()
	add_child(practice)
	await get_tree().physics_frame
	jet = get_tree().get_first_node_in_group("player")
	jet.set_flight_mouse(true)
	_level_flight(160.0)

	# 1. Auto-cruise: with no throttle key held the jet settles at cruise speed.
	for i in 240:
		await get_tree().physics_frame
	var cruise: float = jet.max_speed * jet.CRUISE_FRACTION
	_check("auto-cruise", absf(jet.speed - cruise) < 3.0, "speed=%.1f cruise=%.1f" % [jet.speed, cruise])

	# 2. Virtual stick: real mouse events deflect the stick; full up pitches ~110 deg/s.
	_level_flight(170.0)
	jet.reset_stick()
	_motion(Vector2(0.0, -600.0))
	var fwd0: Vector3 = -jet.global_transform.basis.z
	for i in 60:
		await get_tree().physics_frame
	var fwd1: Vector3 = -jet.global_transform.basis.z
	var turned := rad_to_deg(fwd0.angle_to(fwd1))
	_check("stick deflected by mouse", jet.stick.y > 0.9, "stick=%s" % jet.stick)
	_check("full-stick pitch rate ~110 deg/s", turned > 95.0 and turned < 122.0, "turned=%.1f deg in 1 s" % turned)

	# 3. Roll remains on the arrow keys; horizontal mouse motion does not roll.
	_level_flight(170.0)
	jet.reset_stick()
	_motion(Vector2(600.0, 0.0))
	var bank0: float = jet._bank_angle()
	Input.action_press("roll_right")
	for i in 30:
		await get_tree().physics_frame
	Input.action_release("roll_right")
	var bank1: float = jet._bank_angle()
	_check("horizontal mouse does not roll", absf(jet.stick.x) < 0.001, "stick.x=%.3f" % jet.stick.x)
	_check("keyboard roll rate", absf(rad_to_deg(bank1 - bank0)) > 28.0, "bank delta=%.1f deg in 0.5 s" % rad_to_deg(bank1 - bank0))

	# 4. Flight assist: releasing the stick levels the wings; switched off, the bank holds.
	jet.reset_stick()
	for i in 240:
		await get_tree().physics_frame
		if absf(rad_to_deg(jet._bank_angle())) < 2.0:
			break
	_check("auto-level wings", absf(rad_to_deg(jet._bank_angle())) < 2.0, "bank=%.1f deg" % rad_to_deg(jet._bank_angle()))
	GameState.settings["auto_level"] = false
	_level_flight(170.0)
	jet.rotate_object_local(Vector3(0, 0, 1), deg_to_rad(-40.0))
	var held: float = jet._bank_angle()
	for i in 120:
		await get_tree().physics_frame
	_check("no auto-level when disabled", absf(jet._bank_angle() - held) < deg_to_rad(2.0), "bank drift=%.1f deg" % rad_to_deg(jet._bank_angle() - held))
	GameState.settings["auto_level"] = true

	# 5. Keyboard pitch still drives the same rate.
	_level_flight(170.0)
	Input.action_press("pitch_up")
	var k0: Vector3 = -jet.global_transform.basis.z
	for i in 60:
		await get_tree().physics_frame
	Input.action_release("pitch_up")
	_check("keyboard pitch rate ~110 deg/s", rad_to_deg(k0.angle_to(-jet.global_transform.basis.z)) > 90.0, "turned=%.1f" % rad_to_deg(k0.angle_to(-jet.global_transform.basis.z)))

	# 6. Chase camera rolls fully with the jet and never sits in front of it.
	# The rig is updated manually right before measuring so the jet cannot move
	# a physics tick in between.
	var rig: Node3D = practice.camera_rig
	_level_flight(200.0)
	jet.rotate_object_local(Vector3(0, 0, 1), deg_to_rad(-60.0))
	rig.set_mode(0)
	rig.snap()
	rig._process(1.0 / 60.0)
	var cam: Camera3D = rig.camera
	var up_dot := cam.global_transform.basis.y.dot(jet.global_transform.basis.y)
	var behind := jet.global_position.distance_squared_to(cam.global_position) > 100.0 and cam.global_position.distance_to(jet.global_position) < 20.0
	_check("chase camera rolls with jet", up_dot > 0.98, "up dot=%.3f" % up_dot)
	_check("chase camera sits behind jet", behind, "dist=%.1f" % cam.global_position.distance_to(jet.global_position))
	var canopy: Node3D = jet._canopy

	# 7. Cockpit view: rigid at the pilot's eye, looking along the nose, canopy hidden.
	rig.cycle_mode()
	rig.cycle_mode()
	rig.cycle_mode()
	rig._process(1.0 / 60.0)
	var eye: Vector3 = jet.global_position + jet.global_transform.basis * rig.COCKPIT_EYE
	var nose_dot := -cam.global_transform.basis.z.dot(-jet.global_transform.basis.z)
	_check("cycle to cockpit", rig.is_cockpit() and rig.mode_label() == "COCKPIT", "mode=%d" % rig.mode)
	_check("cockpit camera at eye point", cam.global_position.distance_to(eye) < 0.02, "err=%.3f" % cam.global_position.distance_to(eye))
	_check("cockpit looks along nose", nose_dot > 0.999, "nose dot=%.4f" % nose_dot)
	_check("canopy hidden in cockpit", not canopy.visible, "visible=%s" % canopy.visible)

	# 8. Back to the chase view: canopy returns, modes wrap around.
	rig.cycle_mode()
	_check("cycle wraps to chase", rig.mode == 0, "mode=%d" % rig.mode)
	_check("canopy visible outside", canopy.visible, "visible=%s" % canopy.visible)

	# 9. Pause flow: releasing the flight mouse recentres the stick.
	jet.stick = Vector2(0.5, 0.5)
	jet.set_flight_mouse(false)
	_check("release recentres stick", jet.stick == Vector2.ZERO and not jet.stick_active, "stick=%s" % jet.stick)

	print("FLIGHT: ", "PASS" if _ok else "FAIL")
	get_tree().quit(0 if _ok else 1)


func _level_flight(speed: float) -> void:
	jet.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 900, 0))
	jet.grounded = false
	jet.airborne = true
	jet.stalling = false
	jet.speed = speed
	jet.velocity = Vector3(0, 0, -speed)
	practice.camera_rig.snap()


func _motion(desired: Vector2) -> void:
	# The canvas_items stretch maps mouse motion into base-resolution pixels;
	# pre-scale by the stretch factor so the jet receives exactly `desired`.
	# (Headless windows are tiny, which would otherwise blow it up 20x.)
	var sc := get_viewport().get_final_transform().get_scale()
	var ev := InputEventMouseMotion.new()
	ev.position = Vector2(640, 360)
	ev.global_position = ev.position
	ev.relative = Vector2(desired.x * sc.x, desired.y * sc.y)
	ev.screen_relative = desired
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _check(name: String, condition: bool, detail: String) -> void:
	if not condition:
		_ok = false
	print("FLIGHT: ", "ok   " if condition else "FAIL ", name, "  (", detail, ")")
