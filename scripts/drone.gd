extends CharacterBody3D
## Practice drone. Pursues the player, fires cannon bursts and lock-on missiles,
## evades incoming missiles and crashes into terrain if it flies too low.

signal died(drone: Node3D, by_player: bool)

const ModelBuilder = preload("res://scripts/model_builder.gd")
const BulletScript = preload("res://scripts/bullet.gd")
const MissileScript = preload("res://scripts/missile.gd")
const ExplosionScript = preload("res://scripts/explosion.gd")

const BULLET_SPEED := 700.0
const CANNON_DAMAGE := 4.0
const MISSILE_DAMAGE := 35.0
const LOCK_TIME := 1.2

var display_name := "DRONE"
var health := 100.0
var max_health := 100.0
var speed := 155.0
var turn_rate := deg_to_rad(72.0)
var target: Node3D
var dead := false
var wave := 1
var fire_cd := 0.0
var burst_left := 0
var burst_pause := 0.0
var missile_cd := 14.0
var lock_time := 0.0
var locked := false
var evade_time := 0.0
var _warned := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
        add_to_group("enemies")
        collision_layer = 1 << 1
        collision_mask = 1
        max_health = 100.0 + 12.0 * float(wave - 1)
        health = max_health
        speed = _rng.randf_range(145.0, 180.0)
        missile_cd = _rng.randf_range(9.0, 16.0)
        _build_model()


func _build_model() -> void:
        var model := Node3D.new()
        model.name = "Model"
        add_child(model)

        var hull := Color(0.32, 0.1, 0.09)
        var dark := Color(0.18, 0.16, 0.16)
        var glow := Color(1.0, 0.2, 0.15)

        var body := MeshInstance3D.new()
        var body_mesh := SphereMesh.new()
        body_mesh.radius = 1.15
        body_mesh.height = 2.3
        body_mesh.radial_segments = 4
        body_mesh.rings = 2
        body.mesh = body_mesh
        body.material_override = ModelBuilder.material(hull, Color(0.35, 0.03, 0.02), 0.4, 0.5)
        body.scale = Vector3(1.0, 0.62, 1.35)
        model.add_child(body)

        var core := MeshInstance3D.new()
        var core_mesh := SphereMesh.new()
        core_mesh.radius = 0.42
        core_mesh.height = 0.84
        core_mesh.radial_segments = 10
        core_mesh.rings = 5
        core.mesh = core_mesh
        core.material_override = ModelBuilder.material(glow, glow, 0.0, 0.4)
        core.position = Vector3(0, 0.05, -0.5)
        model.add_child(core)

        for side in [-1.0, 1.0]:
                var wing := MeshInstance3D.new()
                var wing_mesh := BoxMesh.new()
                wing_mesh.size = Vector3(2.6, 0.08, 0.9)
                wing.mesh = wing_mesh
                wing.material_override = ModelBuilder.material(dark)
                wing.position = Vector3(side * 1.5, 0.0, 0.35)
                wing.rotation.z = side * 0.12
                model.add_child(wing)

        var fin := MeshInstance3D.new()
        var fin_mesh := BoxMesh.new()
        fin_mesh.size = Vector3(0.08, 0.9, 0.7)
        fin.mesh = fin_mesh
        fin.material_override = ModelBuilder.material(dark)
        fin.position = Vector3(0, 0.5, 0.7)
        model.add_child(fin)

        var engine := MeshInstance3D.new()
        var engine_mesh := SphereMesh.new()
        engine_mesh.radius = 0.3
        engine_mesh.height = 0.6
        engine_mesh.radial_segments = 8
        engine_mesh.rings = 4
        engine.mesh = engine_mesh
        engine.material_override = ModelBuilder.material(Color(1, 0.45, 0.1), Color(1, 0.3, 0.05), 0.0, 0.4)
        engine.position = Vector3(0, 0, 1.15)
        model.add_child(engine)


func _physics_process(delta: float) -> void:
        if dead:
                return
        if target == null or not is_instance_valid(target) or not bool(target.get("alive")):
                velocity = -global_transform.basis.z * speed * 0.5
                move_and_slide()
                return

        var to_target: Vector3 = target.global_position - global_position
        var dist := to_target.length()
        var aim_point: Vector3 = target.global_position
        if aim_point.y < 120.0:
                aim_point.y = 120.0
        var to: Vector3 = aim_point - global_position
        var dir := to / maxf(to.length(), 0.001)
        var side := dir.cross(Vector3.UP).normalized()

        if dist < 420.0:
                dir = (dir + side * 0.85).normalized()
        elif dist < 800.0:
                dir = (dir + side * 0.35).normalized()

        if global_position.y < 110.0:
                dir.y = maxf(dir.y, 0.45)

        if _incoming_missile():
                evade_time = 1.2
        if evade_time > 0.0:
                evade_time -= delta
                dir = (dir + side * 1.4 + Vector3.UP * 0.25).normalized()

        _steer(dir, delta)
        velocity = -global_transform.basis.z * speed
        move_and_slide()

        if get_slide_collision_count() > 0:
                _die(false)
                return
        if global_position.y < 6.0:
                _die(false)
                return

        fire_cd -= delta
        burst_pause -= delta
        var stealthed := _target_stealthed()
        var aim_angle := (-global_transform.basis.z).angle_to(to_target / maxf(dist, 0.001))
        if not stealthed and burst_pause <= 0.0 and dist < 620.0 and aim_angle < deg_to_rad(18.0):
                if burst_left <= 0:
                        burst_left = 4
                if fire_cd <= 0.0 and burst_left > 0:
                        _fire_cannon()
                        burst_left -= 1
                        fire_cd = 0.14
                        if burst_left <= 0:
                                burst_pause = _rng.randf_range(1.1, 1.8)

        missile_cd -= delta
        var can_lock := not _target_stealthed()
        if missile_cd <= 0.0 and dist < 1300.0 and aim_angle < deg_to_rad(25.0) and can_lock:
                if not _warned:
                        _warned = true
                        if target.has_method("notify_enemy_lock"):
                                target.notify_enemy_lock()
                lock_time += delta
                if lock_time >= LOCK_TIME:
                        _fire_missile()
                        missile_cd = _rng.randf_range(13.0, 19.0)
                        lock_time = 0.0
                        _warned = false
        else:
                lock_time = maxf(lock_time - delta, 0.0)
                if lock_time <= 0.0:
                        _warned = false


func _target_stealthed() -> bool:
        if target == null:
                return false
        if "stealth_time" in target and float(target.stealth_time) > 0.0:
                return true
        if "jam_time" in target and float(target.jam_time) > 0.0:
                return true
        return false


func _incoming_missile() -> bool:
        for m in get_tree().get_nodes_in_group("player_missiles"):
                if is_instance_valid(m) and m.get("target") == self:
                        return true
        return false


func _steer(dir: Vector3, delta: float) -> void:
        var current := -global_transform.basis.z
        var axis := current.cross(dir)
        var angle := current.angle_to(dir)
        if axis.length() > 0.0001 and angle > 0.0001:
                global_rotate(axis.normalized(), minf(angle, turn_rate * delta))
        var lateral := -global_transform.basis.x.dot(dir)
        rotate_object_local(Vector3(0, 0, 1), lateral * deg_to_rad(120.0) * delta)


func _fire_cannon() -> void:
        var muzzle := global_position + (-global_transform.basis.z) * 2.0
        var aim: Vector3 = target.global_position
        if "velocity" in target:
                aim += target.velocity * 0.12
        var dir := (aim - muzzle).normalized()
        dir = dir.rotated(global_transform.basis.x, deg_to_rad(_rng.randf_range(-1.5, 1.5)))
        dir = dir.rotated(global_transform.basis.y, deg_to_rad(_rng.randf_range(-1.5, 1.5)))
        BulletScript.spawn(get_tree(), muzzle, dir, BULLET_SPEED, CANNON_DAMAGE, 1, self)
        Sfx.play("cannon", -16.0, _rng.randf_range(0.9, 1.05))


func _fire_missile() -> void:
        var dir := (target.global_position - global_position).normalized()
        var pos := global_position + dir * 3.0
        MissileScript.spawn(get_tree(), pos, dir, 1, target, MISSILE_DAMAGE, self, true)
        Sfx.play("missile", -10.0, 0.95)
        if target.has_method("notify_enemy_lock"):
                target.notify_enemy_lock()


func take_damage(amount: float, by_player: bool = true) -> void:
        if dead:
                return
        health -= amount
        if health <= 0.0:
                _die(by_player)


func _die(by_player: bool) -> void:
        if dead:
                return
        dead = true
        died.emit(self, by_player)
        ExplosionScript.spawn(get_tree(), global_position, 1.2)
        Sfx.play("explosion", -9.0)
        queue_free()
