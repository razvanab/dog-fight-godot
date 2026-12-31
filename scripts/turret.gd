extends Node3D
## Temporary auto-turret granted by the TURRET kill streak. It flies with the jet
## and fires tracer rounds at the nearest enemy in range.

const ModelBuilder = preload("res://scripts/model_builder.gd")
const BulletScript = preload("res://scripts/bullet.gd")

var owner_jet: Node3D
var time := 10.0
var fire_cd := 0.0
var _barrel: Node3D


func _ready() -> void:
        _build_model()


func _build_model() -> void:
        var base := MeshInstance3D.new()
        var base_mesh := BoxMesh.new()
        base_mesh.size = Vector3(1.2, 0.5, 1.2)
        base.mesh = base_mesh
        base.material_override = ModelBuilder.material(Color(0.25, 0.28, 0.33), Color(0, 0, 0), 0.7, 0.35)
        add_child(base)

        _barrel = Node3D.new()
        add_child(_barrel)
        var barrel := MeshInstance3D.new()
        var barrel_mesh := CylinderMesh.new()
        barrel_mesh.top_radius = 0.08
        barrel_mesh.bottom_radius = 0.1
        barrel_mesh.height = 1.4
        barrel_mesh.radial_segments = 8
        barrel.mesh = barrel_mesh
        barrel.material_override = ModelBuilder.material(Color(0.15, 0.17, 0.2), Color(0, 0, 0), 0.8, 0.3)
        barrel.rotation.x = PI * 0.5
        barrel.position = Vector3(0, 0, -0.7)
        _barrel.add_child(barrel)

        var glow := MeshInstance3D.new()
        var glow_mesh := SphereMesh.new()
        glow_mesh.radius = 0.16
        glow_mesh.height = 0.32
        glow.mesh = glow_mesh
        glow.material_override = ModelBuilder.material(Color(0.4, 1.0, 0.6), Color(0.2, 1.0, 0.4), 0.0, 0.4)
        glow.position = Vector3(0, 0.35, 0)
        add_child(glow)


func _physics_process(delta: float) -> void:
        time -= delta
        if time <= 0.0:
                queue_free()
                return
        fire_cd -= delta
        if fire_cd <= 0.0:
                var t := _find_target()
                if t:
                        _fire(t)
                        fire_cd = 0.13


func _find_target() -> Node3D:
        var best: Node3D = null
        var best_d := 950.0
        for e in get_tree().get_nodes_in_group("enemies"):
                if not is_instance_valid(e):
                        continue
                if "dead" in e and bool(e.dead):
                        continue
                var d := global_position.distance_to(e.global_position)
                if d < best_d and _has_los(e):
                        best = e
                        best_d = d
        return best


func _has_los(e: Node3D) -> bool:
        var space := get_world_3d().direct_space_state
        var q := PhysicsRayQueryParameters3D.create(global_position, e.global_position, 1)
        return space.intersect_ray(q).is_empty()


func _fire(t: Node3D) -> void:
        var muzzle := global_position + Vector3(0, 0.2, 0)
        var aim: Vector3 = t.global_position
        if "velocity" in t:
                aim += t.velocity * 0.12
        var dir := (aim - muzzle).normalized()
        BulletScript.spawn(get_tree(), muzzle, dir, 950.0, 6.0, 0, owner_jet)
        Sfx.play("cannon", -14.0, randf_range(1.15, 1.3))
