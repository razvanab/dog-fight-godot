extends CharacterBody3D
## Player jet: arcade flight model with auto-cruise, boost, high-G turns, a
## forgiving stall, cannon, lock-on missiles, kill streaks, snap roll and
## missile dodge/counter.
##
## Steering is a virtual stick: while flying the mouse is captured and its
## motion deflects the stick (drawn on the HUD); the keys deflect it too. The
## camera rolls with the jet, so screen-up is always the jet's up: stick up =
## nose up, stick right = roll right, however banked you are.
##
## Forward is -Z, up is +Y. All art is placeholder geometry under "Model".

signal health_changed(hp: float, max_hp: float)
signal ammo_changed(ammo: int, reloading: bool)
signal missiles_changed(count: int, capacity: int)
signal boost_changed(value: float)
signal streak_changed(streak: int)
signal lock_changed(target: Node3D, progress: float, locked: bool)
signal stall_changed(stalling: bool)
signal dodge_changed(active: bool, progress: float, window_open: bool)
signal hit_taken()
signal hit_dealt()
signal died(reason: String)
signal respawned
signal took_off
signal streak_activated(streak_name: String)
signal enemy_lock_warning
signal storm_flash

const ModelBuilder = preload("res://scripts/model_builder.gd")
const BulletScript = preload("res://scripts/bullet.gd")
const MissileScript = preload("res://scripts/missile.gd")
const ExplosionScript = preload("res://scripts/explosion.gd")
const StormStrikeScript = preload("res://scripts/storm_strike.gd")
const TurretScript = preload("res://scripts/turret.gd")

const BASE_MAX_SPEED := 220.0
const BOOST_MAX_SPEED := 300.0
const STALL_SPEED := 50.0
const TAKEOFF_SPEED := 75.0
const CRUISE_FRACTION := 0.8  # auto-throttle holds this share of max_speed
const ACCEL := 36.0
const BRAKE := 70.0
const AUTO_ACCEL := 14.0
const COAST_DRAG := 5.0
const BOOST_ACCEL := 55.0
const BOOST_DRAIN := 22.0
const BOOST_REGEN := 12.0
const PITCH_RATE := 1.91986  # 110 deg/s
const ROLL_RATE := 4.36332  # 250 deg/s
const YAW_RATE := 0.872665  # 50 deg/s
const AUTO_LEVEL_RATE := 0.65  # rad/s, flight-assist roll rate on a full bank error
const INPUT_SMOOTH_IN := 24.0  # 1/s, how fast a stick command ramps up
const INPUT_SMOOTH_OUT := 14.0  # 1/s, how fast it settles back to neutral
const MOUSE_STICK_PX := 600.0  # mouse px for full stick deflection at sensitivity 1 (reduced sensitivity)
const INPUT_DEADZONE := 0.06
const STICK_DECAY := 1.6  # stick units/s for the optional auto-centring stick
const CANNON_DAMAGE := 7.0
const CANNON_SPEED := 900.0
const CANNON_AMMO := 300
const MISSILE_DAMAGE := 55.0
const MISSILE_SPEED := 430.0
const LOCK_TIME := 1.2
const LOCK_CONE := 0.226893  # 13 deg
const LOCK_RANGE := 1600.0
const DODGE_RANGE := 420.0
const DODGE_WINDOW_DIST := 85.0
const RELOAD_TIME := 5.0
const GROUND_Y := 1.62

var max_speed := BASE_MAX_SPEED
var max_health := 100.0
var health := 100.0
var speed := 0.0
var boost := 100.0
var ammo := CANNON_AMMO
var missiles := 6
var missile_capacity := 6
var fire_cooldown := 0.0
var missile_cooldown := 0.0
var reload_timer := 0.0
var missile_reload_timer := 0.0
var lock_target: Node3D = null
var lock_progress := 0.0
var locked := false
var stalling := false
var grounded := true
var airborne := false
var alive := true
var streak := 0
var best_streak_session := 0
var rolling := false
var roll_amount := 0.0
var snap_roll_cooldown := 0.0
var shield_time := 0.0
var stealth_time := 0.0
var jam_time := 0.0
var turret_time := 0.0
var turret: Node3D = null
var dodge_active := false
var dodge_progress := 0.0
var dodge_window := false
var invuln_time := 0.0
## Virtual stick: x = roll (right +), y = pitch (up +), confined to the unit disc.
var stick := Vector2.ZERO
## True while the mouse is captured for flight (set through set_flight_mouse).
var stick_active := false
var _rel := Vector2.ZERO
var _ignore_motion_until := 0
var _pitch_cmd := 0.0
var _roll_cmd := 0.0
var _pitch_smooth := 0.0
var _roll_smooth := 0.0
var _muzzle_energy := 0.0
var _lock_warn_cd := 0.0
var _rng := RandomNumberGenerator.new()

var _model: Node3D
var _canopy: MeshInstance3D
var _shield_sphere: MeshInstance3D
var _engine_player: AudioStreamPlayer3D
var _muzzle_light: OmniLight3D
var _smoke: CPUParticles3D


func _ready() -> void:
        add_to_group("player")
        _build_model()
        _build_effects()
        _setup_engine_audio()
        apply_upgrades()
        GameState.upgrades_changed.connect(apply_upgrades)
        health = max_health
        missiles = missile_capacity
        health_changed.emit(health, max_health)
        ammo_changed.emit(ammo, false)
        missiles_changed.emit(missiles, missile_capacity)
        boost_changed.emit(boost)
        streak_changed.emit(streak)


func _input(event: InputEvent) -> void:
        if not (event is InputEventMouseMotion):
                return
        if not stick_active or not alive or get_tree().paused:
                return
        if Time.get_ticks_msec() < _ignore_motion_until:
                return
        _rel += event.relative


# ------------------------------------------------------------------- flight

func _physics_process(delta: float) -> void:
        if not alive:
                return
        _update_timers(delta)
        var inp := _gather_input(delta)
        if grounded:
                _ground_handling(inp, delta)
        else:
                _air_handling(inp, delta)
        _update_weapons(delta)
        _update_lock(delta)
        _update_dodge(delta)
        _handle_streak_input()
        _update_visuals(delta)


func _gather_input(delta: float) -> Dictionary:
        var key_pitch := 0.0
        var key_roll := 0.0
        var yaw := 0.0
        if Input.is_action_pressed("roll_left"):
                key_roll -= 1.0
        if Input.is_action_pressed("roll_right"):
                key_roll += 1.0
        if Input.is_action_pressed("yaw_left"):
                yaw -= 1.0
        if Input.is_action_pressed("yaw_right"):
                yaw += 1.0
        if Input.is_action_pressed("pitch_up"):
                key_pitch += 1.0
        if Input.is_action_pressed("pitch_down"):
                key_pitch -= 1.0

        # Virtual stick: relative mouse motion deflects it, the keys add to it.
        var settings: Dictionary = GameState.settings
        var sens := float(settings.get("sensitivity", 1.0))
        if stick_active:
                var gain := sens / MOUSE_STICK_PX
                var y_sign := 1.0 if bool(settings.get("invert_y", false)) else -1.0
                stick.x += _rel.x * gain
                stick.y += _rel.y * y_sign * gain
                if bool(settings.get("stick_auto_center", false)):
                        stick = stick.move_toward(Vector2.ZERO, STICK_DECAY * delta)
        _rel = Vector2.ZERO
        stick = stick.limit_length(1.0)
        var stick_x := 0.0
        var stick_y := 0.0
        if absf(stick.x) > INPUT_DEADZONE:
                stick_x = stick.x
        if absf(stick.y) > INPUT_DEADZONE:
                stick_y = stick.y
        _roll_cmd = clampf(key_roll + stick_x, -1.0, 1.0)
        _pitch_cmd = clampf(key_pitch + stick_y, -1.0, 1.0)

        return {
                "pitch": _pitch_cmd,
                "roll": _roll_cmd,
                "yaw": yaw,
                "accel": Input.is_action_pressed("throttle_up"),
                "brake": Input.is_action_pressed("throttle_down"),
        }


func stick_marker() -> Vector2:
        ## Combined stick command (keys + mouse) for the HUD marker, unit disc.
        return Vector2(_roll_cmd, _pitch_cmd)


func _response(x: float) -> float:
        ## Stick curve: soft around the centre for fine aim, full rate at the stop.
        return x * (0.6 + 0.4 * absf(x))


func _settle(current: float, target: float, delta: float) -> float:
        var k := INPUT_SMOOTH_IN if absf(target) > absf(current) else INPUT_SMOOTH_OUT
        return current + (target - current) * (1.0 - exp(-k * delta))


func _ground_handling(inp: Dictionary, delta: float) -> void:
        var accel_held: bool = inp.accel
        var brake_held: bool = inp.brake

        # Nose-wheel steering: rudder keys and the stick's roll axis.
        var steer := float(inp.yaw) + float(inp.roll) * 0.7
        rotate_object_local(Vector3.UP, -steer * deg_to_rad(42.0) * delta)

        if accel_held:
                speed += ACCEL * delta
                if boost > 0.0 and speed > max_speed * 0.7:
                        speed += BOOST_ACCEL * 0.5 * delta
                        boost = maxf(boost - BOOST_DRAIN * delta, 0.0)
        elif brake_held:
                speed -= BRAKE * delta
        else:
                speed -= 7.0 * delta
        speed = clampf(speed, 0.0, max_speed)
        if not accel_held:
                boost = minf(boost + BOOST_REGEN * delta, 100.0)
        boost_changed.emit(boost)

        # Keep the jet on the runway surface.
        global_position.y = GROUND_Y
        var fwd := -global_transform.basis.z
        velocity = fwd * speed
        velocity.y = 0.0
        move_and_slide()
        global_position.y = GROUND_Y
        global_position.x = clampf(global_position.x, -22.0, 22.0)

        if global_position.z > 705.0 or global_position.z < -705.0:
                _crash("OVERAN THE RUNWAY")
                return

        # Rotation on the ground is cosmetic: keep the jet level.
        rotation.x = 0.0
        rotation.z = 0.0

        # Holding SHIFT is enough to take off. Raise the collision body clear
        # of the runway before pitching up: the long fuselage otherwise clips
        # the runway while rotating and the landing handler resets speed to 0.
        if speed >= TAKEOFF_SPEED:
                grounded = false
                airborne = true
                global_position.y = GROUND_Y + 0.85
                rotate_object_local(Vector3.RIGHT, deg_to_rad(8.0))
                took_off.emit()


func _air_handling(inp: Dictionary, delta: float) -> void:
        var accel_held: bool = inp.accel
        var brake_held: bool = inp.brake
        var yaw_input := float(inp.yaw)

        # Stick commands are smoothed so taps are crisp and releases are soft.
        var pitch_input := _settle(_pitch_smooth, _response(float(inp.pitch)), delta)
        var roll_input := _settle(_roll_smooth, _response(float(inp.roll)), delta)
        _pitch_smooth = pitch_input
        _roll_smooth = roll_input

        var auth := GameState.turn_mult() * clampf((speed - 30.0) / 60.0, 0.0, 1.0)
        var high_g := accel_held and brake_held and (absf(float(inp.roll)) + absf(float(inp.pitch)) > 0.35)
        var turn_mult := 1.5 if high_g else 1.0
        if stalling:
                auth *= 0.5

        rotate_object_local(Vector3.RIGHT, PITCH_RATE * auth * turn_mult * pitch_input * delta)
        rotate_object_local(Vector3.UP, -YAW_RATE * auth * yaw_input * delta)
        rotate_object_local(Vector3(0, 0, 1), -ROLL_RATE * auth * turn_mult * roll_input * delta)

        # Snap roll animation (full 360 around the forward axis).
        if rolling:
                var rate := deg_to_rad(760.0)
                var step := rate * delta
                roll_amount += step
                rotate_object_local(Vector3(0, 0, 1), -step)
                if roll_amount >= TAU:
                        rolling = false

        # Flight assist: with the stick centred the wings settle level.
        if bool(GameState.settings.get("auto_level", true)) and not stalling and not rolling and absf(roll_input) < 0.03:
                var bank := _bank_angle()
                if absf(bank) > deg_to_rad(0.5):
                        rotate_object_local(Vector3(0, 0, 1), clampf(bank * 2.5, -AUTO_LEVEL_RATE, AUTO_LEVEL_RATE) * delta)
        global_transform.basis = global_transform.basis.orthonormalized()

        # Speed and energy.
        var cruise := max_speed * CRUISE_FRACTION
        if accel_held:
                speed += ACCEL * delta
                if speed > max_speed:
                        if boost > 0.0:
                                speed += BOOST_ACCEL * 0.6 * delta
                                boost = maxf(boost - BOOST_DRAIN * delta, 0.0)
                        else:
                                speed = move_toward(speed, max_speed, 26.0 * delta)
        elif brake_held:
                speed -= BRAKE * delta
        elif speed < cruise:
                # Auto-throttle: with no throttle key held the jet settles at cruise speed.
                speed += AUTO_ACCEL * delta
        else:
                speed -= COAST_DRAG * delta
        if not accel_held:
                boost = minf(boost + BOOST_REGEN * delta, 100.0)
        var fwd := -global_transform.basis.z
        speed += -fwd.y * 9.8 * 0.5 * delta
        if high_g:
                speed -= 30.0 * delta
        if speed > max_speed and not (accel_held and boost > 0.0):
                speed = move_toward(speed, max_speed, 30.0 * delta)
        speed = clampf(speed, 0.0, BOOST_MAX_SPEED)
        boost_changed.emit(boost)

        # Stall: too slow, the nose falls and the jet sinks.
        var was_stalling := stalling
        stalling = speed < STALL_SPEED
        if stalling != was_stalling:
                stall_changed.emit(stalling)
        if stalling:
                rotate_object_local(Vector3.RIGHT, -deg_to_rad(12.0) * delta)
                rotate_object_local(Vector3(0, 0, 1), deg_to_rad(10.0) * delta)

        velocity = fwd * speed
        if stalling:
                velocity.y -= 10.0
        move_and_slide()

        # Collisions: runway landings are survivable, everything else is not.
        for i in get_slide_collision_count():
                var col := get_slide_collision(i)
                var n := col.get_normal()
                if n.y > 0.7:
                        if _over_runway() and speed < 95.0:
                                grounded = true
                                airborne = false
                                global_position.y = GROUND_Y
                                velocity = Vector3.ZERO
                                speed = 0.0
                                stalling = false
                                return
                        _crash("SLAMMED INTO THE GROUND")
                        return
                _crash("CRASHED INTO TERRAIN")
                return

        if global_position.y < 0.9:
                _crash("CRASHED INTO THE SEA")
                return


func _bank_angle() -> float:
        ## Roll about the nose axis relative to the nearest wings-level attitude,
        ## in radians. Positive = right wing down. An inverted jet levels out
        ## inverted instead of rolling through.
        var b := global_transform.basis
        var theta := atan2(-b.x.y, b.y.y)
        if absf(theta) > PI * 0.5:
                theta -= signf(theta) * PI
        return theta


func _over_runway() -> bool:
        var p := global_position
        return absf(p.x) <= 24.0 and p.z >= -705.0 and p.z <= 705.0


func set_flight_mouse(active: bool) -> void:
        ## Capture the mouse for flight (stick steering) or release it for menus.
        ## The scene and HUD call this whenever the mouse mode changes.
        stick_active = active
        reset_stick()
        _ignore_motion_until = Time.get_ticks_msec() + 150 if active else 0
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if active else Input.MOUSE_MODE_VISIBLE


func reset_stick() -> void:
        stick = Vector2.ZERO
        _rel = Vector2.ZERO
        _pitch_cmd = 0.0
        _roll_cmd = 0.0
        _pitch_smooth = 0.0
        _roll_smooth = 0.0


func set_cockpit_view(on: bool) -> void:
        ## The cockpit camera sits inside the canopy, so the glass is hidden there.
        if _canopy:
                _canopy.visible = not on


# -------------------------------------------------------------------- weapons

func _update_weapons(delta: float) -> void:
        fire_cooldown = maxf(fire_cooldown - delta, 0.0)
        missile_cooldown = maxf(missile_cooldown - delta, 0.0)
        if reload_timer > 0.0:
                reload_timer -= delta
                if reload_timer <= 0.0:
                        reload_timer = 0.0
                        ammo = CANNON_AMMO
                        ammo_changed.emit(ammo, false)
                        Sfx.play("reload", -10.0)
        if missile_reload_timer > 0.0:
                missile_reload_timer -= delta
                if missile_reload_timer <= 0.0:
                        missile_reload_timer = 0.0
                        missiles = missile_capacity
                        missiles_changed.emit(missiles, missile_capacity)
                        Sfx.play("reload", -10.0)

        var cannon_input := Input.is_action_pressed("fire_cannon") or Input.is_action_pressed("fire_cannon_key")
        if cannon_input and airborne and fire_cooldown <= 0.0 and reload_timer <= 0.0:
                _fire_cannon()
        if airborne and (Input.is_action_just_pressed("fire_missile") or Input.is_action_just_pressed("fire_missile_key")):
                _try_fire_missile()
        if Input.is_action_just_pressed("snap_roll") and airborne:
                _try_snap_roll()


func _fire_cannon() -> void:
        if ammo <= 0:
                if reload_timer <= 0.0:
                        reload_timer = RELOAD_TIME
                        ammo_changed.emit(0, true)
                        Sfx.play("reload", -8.0)
                return
        ammo -= 1
        fire_cooldown = GameState.fire_interval()
        GameState.record_shot()
        var dir := -global_transform.basis.z
        dir = dir.rotated(global_transform.basis.x, deg_to_rad(_rng.randf_range(-0.6, 0.6)))
        dir = dir.rotated(global_transform.basis.y, deg_to_rad(_rng.randf_range(-0.6, 0.6)))
        var muzzle := global_position + (-global_transform.basis.z) * 4.2
        BulletScript.spawn(get_tree(), muzzle, dir, CANNON_SPEED, CANNON_DAMAGE, 0, self)
        ammo_changed.emit(ammo, false)
        Sfx.play("cannon", -9.0, _rng.randf_range(0.95, 1.05))
        _muzzle_energy = 4.0
        if ammo <= 0:
                reload_timer = RELOAD_TIME
                ammo_changed.emit(0, true)
                Sfx.play("reload", -8.0)


func _try_fire_missile() -> void:
        if missiles <= 0 or missile_reload_timer > 0.0 or missile_cooldown > 0.0:
                return
        missiles -= 1
        missile_cooldown = 0.6
        var dir := -global_transform.basis.z
        var pos := global_position + dir * 3.0 + global_transform.basis.y * -0.4
        var target := lock_target if locked else null
        MissileScript.spawn(get_tree(), pos, dir, 0, target, MISSILE_DAMAGE, self, false)
        missiles_changed.emit(missiles, missile_capacity)
        Sfx.play("missile", -7.0, _rng.randf_range(0.95, 1.05))
        if missiles <= 0:
                missile_reload_timer = RELOAD_TIME
                Sfx.play("reload", -8.0)


func _update_lock(delta: float) -> void:
        if not airborne:
                if lock_target != null or lock_progress > 0.0:
                        lock_target = null
                        lock_progress = 0.0
                        locked = false
                        lock_changed.emit(null, 0.0, false)
                return
        var best: Node3D = null
        var best_angle := LOCK_CONE
        var fwd := -global_transform.basis.z
        for e in get_tree().get_nodes_in_group("enemies"):
                if not is_instance_valid(e):
                        continue
                if "dead" in e and bool(e.dead):
                        continue
                var to: Vector3 = e.global_position - global_position
                var d := to.length()
                if d > LOCK_RANGE or d < 1.0:
                        continue
                var ang := fwd.angle_to(to / d)
                if ang < best_angle and _has_los(e):
                        best = e
                        best_angle = ang
        if best != null:
                if best == lock_target:
                        lock_progress = minf(lock_progress + delta / LOCK_TIME, 1.0)
                else:
                        lock_target = best
                        lock_progress = 0.0
                locked = lock_progress >= 1.0
        else:
                lock_target = null
                locked = false
                lock_progress = maxf(lock_progress - delta * 2.0, 0.0)
        lock_changed.emit(lock_target, lock_progress, locked)


func _has_los(e: Node3D) -> bool:
        var space := get_world_3d().direct_space_state
        var q := PhysicsRayQueryParameters3D.create(global_position, e.global_position, 1)
        return space.intersect_ray(q).is_empty()


func _try_snap_roll() -> void:
        if rolling or snap_roll_cooldown > 0.0:
                return
        rolling = true
        roll_amount = 0.0
        snap_roll_cooldown = 1.4
        speed = maxf(speed - 10.0, 0.0)
        Sfx.play("dodge", -12.0, 1.2)


func _update_dodge(delta: float) -> void:
        dodge_active = false
        dodge_window = false
        dodge_progress = 0.0
        if not alive or not airborne:
                dodge_changed.emit(false, 0.0, false)
                return
        var worst: Node3D = null
        var worst_d := 1e9
        for m in get_tree().get_nodes_in_group("enemy_missiles"):
                if not is_instance_valid(m):
                        continue
                if m.get("target") != self:
                        continue
                var d: float = m.global_position.distance_to(global_position)
                if d < DODGE_RANGE and d < worst_d:
                        worst = m
                        worst_d = d
        if worst != null:
                dodge_active = true
                dodge_progress = clampf(1.0 - (worst_d - 20.0) / DODGE_RANGE, 0.0, 1.0)
                dodge_window = worst_d <= DODGE_WINDOW_DIST
                if dodge_window and rolling and not bool(worst.get("dodged")):
                        worst.call("dodge")
                        dodge_active = false
                        _counter_fire()
                        Sfx.play("dodge", -4.0, 1.0)
        dodge_changed.emit(dodge_active, dodge_progress, dodge_window)


func _counter_fire() -> void:
        var targets: Array = []
        for e in get_tree().get_nodes_in_group("enemies"):
                if is_instance_valid(e) and not (bool(e.get("dead"))):
                        targets.append(e)
        targets.sort_custom(func(a: Node3D, b: Node3D) -> bool:
                return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position))
        var count := mini(3, targets.size())
        for i in count:
                var e: Node3D = targets[i]
                var dir := (e.global_position - global_position).normalized()
                MissileScript.spawn(get_tree(), global_position - global_transform.basis.z * 3.0, dir, 0, e, MISSILE_DAMAGE, self, false)
        if count > 0:
                Sfx.play("missile", -6.0, 0.9)


# ------------------------------------------------------------------- streaks

func _handle_streak_input() -> void:
        if Input.is_action_just_pressed("streak_1"):
                _activate_streak(0)
        if Input.is_action_just_pressed("streak_2"):
                _activate_streak(1)


func _activate_streak(slot: int) -> void:
        if not alive or slot < 0 or slot > 1:
                return
        var id := str(GameState.loadout[slot])
        if not GameState.STREAK_DEFS.has(id):
                return
        var req := int(GameState.STREAK_DEFS[id]["req"])
        if streak < req:
                return
        streak = 0
        streak_changed.emit(streak)
        match id:
                "shield":
                        shield_time = 8.0
                "turret":
                        turret_time = 10.0
                        _spawn_turret()
                "stealth":
                        stealth_time = 8.0
                "jammer":
                        jam_time = 10.0
                        _jam_missiles()
                "storm":
                        _storm_strike()
        streak_activated.emit(str(GameState.STREAK_DEFS[id]["name"]))
        Sfx.play("levelup", -8.0, 1.2)


func _spawn_turret() -> void:
        if turret and is_instance_valid(turret):
                turret.queue_free()
        var t: Node3D = TurretScript.new()
        t.owner_jet = self
        add_child(t)
        t.position = Vector3(0, 1.4, 0)
        turret = t


func _jam_missiles() -> void:
        for m in get_tree().get_nodes_in_group("enemy_missiles"):
                if is_instance_valid(m) and m.has_method("dodge"):
                        m.dodge()


func _storm_strike() -> void:
        var victims: Array = []
        for e in get_tree().get_nodes_in_group("enemies"):
                if not is_instance_valid(e):
                        continue
                if global_position.distance_to(e.global_position) <= 1100.0:
                        victims.append(e)
        for e in victims:
                var strike: Node3D = StormStrikeScript.new()
                strike.position = e.global_position
                get_tree().current_scene.add_child(strike)
                if e.has_method("take_damage"):
                        e.take_damage(60.0, true)
        storm_flash.emit()
        Sfx.play("thunder", -3.0)


func on_kill() -> void:
        streak += 1
        best_streak_session = maxi(best_streak_session, streak)
        streak_changed.emit(streak)


# --------------------------------------------------------------------- damage

func take_damage(amount: float, _from_pos: Vector3 = Vector3.ZERO) -> void:
        if not alive or invuln_time > 0.0:
                return
        if shield_time > 0.0:
                amount *= 0.15
        health -= amount
        health_changed.emit(health, max_health)
        hit_taken.emit()
        Sfx.play("hit", -7.0, _rng.randf_range(0.9, 1.1))
        if health <= 0.0:
                _die("SHOT DOWN")


func notify_hit() -> void:
        GameState.record_hit()
        hit_dealt.emit()


func notify_enemy_lock() -> void:
        if _lock_warn_cd > 0.0:
                return
        _lock_warn_cd = 1.4
        enemy_lock_warning.emit()
        Sfx.play("warning", -8.0)


func _die(reason: String) -> void:
        if not alive:
                return
        alive = false
        grounded = false
        airborne = false
        speed = 0.0
        velocity = Vector3.ZERO
        ExplosionScript.spawn(get_tree(), global_position, 1.8)
        Sfx.play("explosion", -2.0)
        _model.visible = false
        _shield_sphere.visible = false
        if _engine_player:
                _engine_player.stop()
        collision_layer = 0
        collision_mask = 0
        streak = 0
        streak_changed.emit(0)
        died.emit(reason)


func _crash(reason: String) -> void:
        if alive:
                _die(reason)


func respawn(at: Transform3D) -> void:
        global_transform = at
        max_health = GameState.max_hull()
        max_speed = GameState.max_speed()
        missile_capacity = GameState.missile_capacity()
        health = max_health
        ammo = CANNON_AMMO
        missiles = missile_capacity
        boost = 100.0
        speed = 0.0
        velocity = Vector3.ZERO
        alive = true
        grounded = true
        airborne = false
        stalling = false
        rolling = false
        roll_amount = 0.0
        streak = 0
        lock_target = null
        lock_progress = 0.0
        locked = false
        shield_time = 0.0
        stealth_time = 0.0
        jam_time = 0.0
        turret_time = 0.0
        invuln_time = 2.0
        reload_timer = 0.0
        missile_reload_timer = 0.0
        fire_cooldown = 0.0
        missile_cooldown = 0.0
        reset_stick()
        if turret and is_instance_valid(turret):
                turret.queue_free()
                turret = null
        _model.visible = true
        collision_layer = 1 << 2
        collision_mask = 1
        if _engine_player:
                _engine_player.play()
        health_changed.emit(health, max_health)
        ammo_changed.emit(ammo, false)
        missiles_changed.emit(missiles, missile_capacity)
        boost_changed.emit(boost)
        streak_changed.emit(0)
        stall_changed.emit(false)
        dodge_changed.emit(false, 0.0, false)
        lock_changed.emit(null, 0.0, false)
        respawned.emit()


func refill() -> void:
        health = minf(max_health, health + max_health * 0.35)
        ammo = CANNON_AMMO
        missiles = missile_capacity
        boost = 100.0
        reload_timer = 0.0
        missile_reload_timer = 0.0
        health_changed.emit(health, max_health)
        ammo_changed.emit(ammo, false)
        missiles_changed.emit(missiles, missile_capacity)
        boost_changed.emit(boost)


func apply_upgrades() -> void:
        var ratio := health / max_health if max_health > 0.0 else 1.0
        max_speed = GameState.max_speed()
        max_health = GameState.max_hull()
        health = max_health * ratio
        missile_capacity = GameState.missile_capacity()
        missiles = mini(missiles, missile_capacity)
        health_changed.emit(health, max_health)
        missiles_changed.emit(missiles, missile_capacity)


# --------------------------------------------------------------------- visuals

func _update_timers(delta: float) -> void:
        shield_time = maxf(shield_time - delta, 0.0)
        stealth_time = maxf(stealth_time - delta, 0.0)
        jam_time = maxf(jam_time - delta, 0.0)
        turret_time = maxf(turret_time - delta, 0.0)
        invuln_time = maxf(invuln_time - delta, 0.0)
        snap_roll_cooldown = maxf(snap_roll_cooldown - delta, 0.0)
        _lock_warn_cd = maxf(_lock_warn_cd - delta, 0.0)
        if turret_time <= 0.0 and turret and is_instance_valid(turret):
                turret.queue_free()
                turret = null


func _update_visuals(delta: float) -> void:
        _muzzle_energy = maxf(_muzzle_energy - 22.0 * delta, 0.0)
        if _muzzle_light:
                _muzzle_light.light_energy = _muzzle_energy
        if _shield_sphere:
                _shield_sphere.visible = shield_time > 0.0
        if _smoke:
                _smoke.emitting = health < max_health * 0.4 and alive
        if _engine_player and alive:
                var s := clampf(speed / BOOST_MAX_SPEED, 0.0, 1.0)
                _engine_player.pitch_scale = 0.8 + s * 0.7
                _engine_player.volume_db = -20.0 + s * 10.0


func _build_model() -> void:
        _model = Node3D.new()
        _model.name = "Model"
        add_child(_model)

        var dark := Color(0.13, 0.15, 0.18)
        var grey := Color(0.16, 0.18, 0.2)
        var orange := Color(0.92, 0.36, 0.1)
        var glass := Color(0.06, 0.18, 0.26)

        ModelBuilder.box(_model, Vector3(1.15, 0.95, 5.4), Vector3(0, 0, 0.2), dark)
        ModelBuilder.cylinder(_model, 0.0, 0.58, 2.4, Vector3(0, 0, -3.6), grey, Vector3(-PI * 0.5, 0, 0))
        # Canopy: hidden while the cockpit camera is active.
        _canopy = ModelBuilder.sphere(_model, 0.42, Vector3(0, 0.56, -1.0), glass, Color(0.02, 0.06, 0.09), Vector3(1.0, 0.62, 1.45))
        ModelBuilder.box(_model, Vector3(7.6, 0.12, 2.0), Vector3(0, -0.05, 0.6), grey)
        ModelBuilder.box(_model, Vector3(7.6, 0.14, 0.5), Vector3(0, 0.03, 0.2), orange)
        ModelBuilder.box(_model, Vector3(3.0, 0.1, 0.9), Vector3(0, 0.1, 2.5), grey)
        ModelBuilder.box(_model, Vector3(0.1, 1.05, 1.0), Vector3(0.85, 0.55, 2.35), dark, Vector3(0, 0, -0.35))
        ModelBuilder.box(_model, Vector3(0.1, 1.05, 1.0), Vector3(-0.85, 0.55, 2.35), dark, Vector3(0, 0, 0.35))
        ModelBuilder.sphere(_model, 0.28, Vector3(0.35, 0, 2.75), Color(1, 0.6, 0.15), Color(1, 0.45, 0.1))
        ModelBuilder.sphere(_model, 0.28, Vector3(-0.35, 0, 2.75), Color(1, 0.6, 0.15), Color(1, 0.45, 0.1))
        ModelBuilder.sphere(_model, 0.09, Vector3(3.7, 0.0, 0.6), Color(1, 0.1, 0.1), Color(1, 0.1, 0.1))
        ModelBuilder.sphere(_model, 0.09, Vector3(-3.7, 0.0, 0.6), Color(0.1, 1, 0.2), Color(0.1, 1, 0.2))
        ModelBuilder.box(_model, Vector3(0.5, 0.16, 0.9), Vector3(2.1, -0.18, 0.3), Color(0.7, 0.7, 0.75))
        ModelBuilder.box(_model, Vector3(0.5, 0.16, 0.9), Vector3(-2.1, -0.18, 0.3), Color(0.7, 0.7, 0.75))

        _shield_sphere = MeshInstance3D.new()
        var mesh := SphereMesh.new()
        mesh.radius = 4.8
        mesh.height = 9.6
        mesh.radial_segments = 24
        mesh.rings = 12
        _shield_sphere.mesh = mesh
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color(0.3, 0.75, 1.0, 0.18)
        mat.emission_enabled = true
        mat.emission = Color(0.2, 0.6, 1.0)
        mat.emission_energy_multiplier = 1.2
        mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        _shield_sphere.material_override = mat
        _shield_sphere.visible = false
        add_child(_shield_sphere)

        _muzzle_light = OmniLight3D.new()
        _muzzle_light.light_color = Color(1.0, 0.75, 0.3)
        _muzzle_light.light_energy = 0.0
        _muzzle_light.omni_range = 18.0
        _muzzle_light.position = Vector3(0, 0, -4.2)
        add_child(_muzzle_light)


func _build_effects() -> void:
        _smoke = CPUParticles3D.new()
        _smoke.amount = 26
        _smoke.lifetime = 1.1
        _smoke.local_coords = false
        _smoke.direction = Vector3(0, 1, 1)
        _smoke.spread = 18.0
        _smoke.gravity = Vector3(0, 1.0, 0)
        _smoke.initial_velocity_min = 2.0
        _smoke.initial_velocity_max = 5.0
        _smoke.scale_amount_min = 0.6
        _smoke.scale_amount_max = 1.6
        var mesh := SphereMesh.new()
        mesh.radius = 0.35
        mesh.height = 0.7
        mesh.radial_segments = 6
        mesh.rings = 3
        _smoke.mesh = mesh
        var grad := Gradient.new()
        grad.set_color(0, Color(0.25, 0.25, 0.25, 0.7))
        grad.set_color(1, Color(0.1, 0.1, 0.1, 0.0))
        _smoke.color_ramp = grad
        _smoke.position = Vector3(0, 0, 2.6)
        _smoke.emitting = false
        add_child(_smoke)


func _setup_engine_audio() -> void:
        var path := "res://assets/sfx/engine.wav"
        if not ResourceLoader.exists(path):
                return
        var stream: AudioStreamWAV = load(path)
        if stream == null:
                return
        stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
        stream.loop_begin = 0
        stream.loop_end = stream.data.size() / 2
        _engine_player = AudioStreamPlayer3D.new()
        _engine_player.stream = stream
        _engine_player.volume_db = -20.0
        _engine_player.unit_size = 40.0
        add_child(_engine_player)
        _engine_player.play()
