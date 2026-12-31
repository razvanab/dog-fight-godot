extends Node3D
## Headless smoke test: boots the practice scene, takes off, exercises combat
## and progression code paths, then quits with exit code 0 on success.
## Uses a scratch save file so the player's progress is never touched.

var _t := 0.0
var _pressed := false
var _pulled := false
var _released := false
var _done := false
var practice: Node3D


func _ready() -> void:
	print("SMOKE: boot")
	GameState.save_path = "user://storm_save_smoke.json"
	GameState.reset_save()
	GameState.settings["sensitivity"] = 0.0  # keep pointer steering neutral in headless
	practice = load("res://scenes/practice.tscn").instantiate()
	add_child(practice)
	print("SMOKE: practice instantiated")


func _process(delta: float) -> void:
	_t += delta
	if _t > 0.5 and not _pressed:
		_pressed = true
		Input.action_press("throttle_up")
		print("SMOKE: throttle on")
	if _t > 4.0 and not _pulled:
		_pulled = true
		Input.action_press("pitch_up")
		print("SMOKE: pull up")
	if _t > 5.5 and not _released:
		_released = true
		Input.action_release("pitch_up")
		print("SMOKE: release pitch")
	if _t > 8.0 and not _done:
		_done = true
		_finish()


func _finish() -> void:
	var jet = get_tree().get_first_node_in_group("player")
	if jet == null:
		_fail("no player jet in group")
		return
	var drones := get_tree().get_nodes_in_group("enemies").size()
	print("SMOKE: jet pos=", jet.global_position, " speed=", jet.speed, " airborne=", jet.airborne, " alive=", jet.alive)
	print("SMOKE: drones=", drones, " wave=", practice.wave)

	jet._fire_cannon()
	print("SMOKE: ammo after cannon=", jet.ammo)
	jet._try_fire_missile()
	print("SMOKE: missiles after launch=", jet.missiles)

	GameState.currency = 2000
	GameState.currency_changed.emit()
	var bought_speed := GameState.buy_upgrade("speed")
	var bought_turn := GameState.buy_upgrade("turning")
	var bought_payload := GameState.buy_upgrade("payload")
	print("SMOKE: upgrades bought=", bought_speed, bought_turn, bought_payload, " max_speed=", GameState.max_speed(), " capacity=", GameState.missile_capacity())

	jet.streak = 7
	jet._activate_streak(0)
	print("SMOKE: shield_time=", jet.shield_time, " streak reset=", jet.streak)

	GameState.xp = 0
	GameState.add_xp(GameState.xp_for_level(1))
	print("SMOKE: level after one level of xp=", GameState.level())

	var speed_before: float = jet.speed
	jet.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 1.62, 600)))
	print("SMOKE: respawn alive=", jet.alive, " hp=", jet.health, " ammo=", jet.ammo)

	# Dodge path: an enemy missile inside the window must be defeated by a roll.
	jet.airborne = true
	jet.rolling = true
	var missile_script = load("res://scripts/missile.gd")
	var m: Node3D = missile_script.spawn(get_tree(), jet.global_position + Vector3(0, 0, -60), Vector3(0, 0, -1), 1, jet, 35.0, null, true)
	print("SMOKE: enemy missiles in group=", get_tree().get_nodes_in_group("enemy_missiles").size(), " target_ok=", m.get("target") == jet, " dist=", m.global_position.distance_to(jet.global_position), " rolling=", jet.rolling)
	jet._update_dodge(0.016)
	var dodged: bool = is_instance_valid(m) and bool(m.get("dodged"))
	print("SMOKE: dodge succeeded=", dodged)

	var ok: bool = speed_before > 1.0 and GameState.max_speed() > 220.0 and drones > 0 and dodged
	if ok:
		print("SMOKE: PASS")
		get_tree().quit(0)
	else:
		_fail("assertion failed")


func _fail(reason: String) -> void:
	print("SMOKE: FAIL - ", reason)
	get_tree().quit(1)
