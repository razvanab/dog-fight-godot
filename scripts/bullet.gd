extends Area3D
## Straight-flying cannon round. Team 0 = player, team 1 = enemies.

const SCENE_PATH := "res://scenes/bullet.tscn"

var velocity := Vector3.ZERO
var damage := 7.0
var team := 0
var life := 2.0
var shooter: Node3D
var _done := false
var _spawn_pos := Vector3.ZERO


static func spawn(tree: SceneTree, pos: Vector3, dir: Vector3, speed: float, dmg: float, team_id: int, from: Node3D = null) -> Node3D:
        var b: Node3D = load(SCENE_PATH).instantiate()
        b.setup(pos, dir, speed, dmg, team_id, from)
        var parent := tree.current_scene
        if parent == null:
                parent = tree.root
        parent.add_child(b)
        return b


func setup(pos: Vector3, dir: Vector3, speed: float, dmg: float, team_id: int, from: Node3D = null) -> void:
        _spawn_pos = pos
        velocity = dir.normalized() * speed
        damage = dmg
        team = team_id
        shooter = from
        life = 2.0


func _ready() -> void:
        global_position = _spawn_pos
        if velocity.length() > 0.01:
                look_at(_spawn_pos + velocity, Vector3.UP)
        add_to_group("bullets")
        collision_layer = 0
        collision_mask = 1  # world
        if team == 0:
                collision_mask |= 1 << 1  # enemies (layer 2)
        else:
                collision_mask |= 1 << 2  # player (layer 3)
        body_entered.connect(_on_body_entered)
        _build_model()


func _build_model() -> void:
        var color := Color(1.0, 0.85, 0.25) if team == 0 else Color(1.0, 0.25, 0.2)
        var mi := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(0.1, 0.1, 1.8)
        mi.mesh = mesh
        var mat := StandardMaterial3D.new()
        mat.albedo_color = color
        mat.emission_enabled = true
        mat.emission = color
        mat.emission_energy_multiplier = 3.0
        mi.material_override = mat
        add_child(mi)
        var light := OmniLight3D.new()
        light.light_color = color
        light.light_energy = 0.7
        light.omni_range = 6.0
        add_child(light)


func _physics_process(delta: float) -> void:
        if _done:
                return
        var prev := global_position
        global_position += velocity * delta
        life -= delta
        if life <= 0.0:
                queue_free()
                return
        # Swept hit test: tracers are fast enough to tunnel through a drone in one frame.
        var space := get_world_3d().direct_space_state
        var q := PhysicsRayQueryParameters3D.create(prev, global_position, collision_mask)
        var hit := space.intersect_ray(q)
        if not hit.is_empty():
                _hit_body(hit.get("collider"))


func _on_body_entered(body: Node3D) -> void:
        _hit_body(body)


func _hit_body(body: Node3D) -> void:
        if _done:
                return
        if team == 0 and body.is_in_group("enemies"):
                if body.has_method("take_damage"):
                        body.take_damage(damage, true)
                _notify_hit()
                _impact()
        elif team == 1 and body.is_in_group("player"):
                if body.has_method("take_damage"):
                        body.take_damage(damage, global_position)
                _impact()
        elif body is StaticBody3D:
                _impact()


func _notify_hit() -> void:
        if shooter and is_instance_valid(shooter) and shooter.has_method("notify_hit"):
                shooter.notify_hit()


func _impact() -> void:
        _done = true
        queue_free()
