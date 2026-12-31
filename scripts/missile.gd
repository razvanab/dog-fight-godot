extends Area3D
## Homing missile. Player missiles hunt drones; enemy missiles hunt the jet.
## Enemy missiles can be dodged with a snap roll when the two HUD rings meet.

const SCENE_PATH := "res://scenes/missile.tscn"
const TURN_RATE := 1.91986  # 110 deg/s
const ModelBuilder = preload("res://scripts/model_builder.gd")
const ExplosionScript = preload("res://scripts/explosion.gd")

var velocity := Vector3.ZERO
var speed := 430.0
var damage := 55.0
var team := 0
var target: Node3D
var life := 9.0
var dodgeable := false
var dodged := false
var shooter: Node3D
var _done := false
var _spawn_pos := Vector3.ZERO


static func spawn(tree: SceneTree, pos: Vector3, dir: Vector3, team_id: int, target_node: Node3D, dmg: float, from: Node3D = null, can_dodge := false) -> Node3D:
	var m: Node3D = load(SCENE_PATH).instantiate()
	m.setup(pos, dir, team_id, target_node, dmg, from, can_dodge)
	var parent := tree.current_scene
	if parent == null:
		parent = tree.root
	parent.add_child(m)
	return m


func setup(pos: Vector3, dir: Vector3, team_id: int, target_node: Node3D, dmg: float, from: Node3D = null, can_dodge := false) -> void:
	_spawn_pos = pos
	velocity = dir.normalized() * speed
	team = team_id
	target = target_node
	damage = dmg
	shooter = from
	dodgeable = can_dodge


func _ready() -> void:
	global_position = _spawn_pos
	if velocity.length() > 0.01:
		look_at(_spawn_pos + velocity, Vector3.UP)
	add_to_group("player_missiles" if team == 0 else "enemy_missiles")
	collision_layer = 0
	collision_mask = 1  # world
	if team == 0:
		collision_mask |= 1 << 1  # enemies
	else:
		collision_mask |= 1 << 2  # player
	body_entered.connect(_on_body_entered)
	_build_model()
	_build_trail()


func _build_model() -> void:
	var body_color := Color(0.85, 0.85, 0.9) if team == 0 else Color(0.55, 0.15, 0.12)
	var body := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.16
	mesh.bottom_radius = 0.16
	mesh.height = 2.4
	mesh.radial_segments = 8
	body.mesh = mesh
	body.material_override = ModelBuilder.material(body_color, Color(0, 0, 0), 0.6, 0.35)
	body.rotation.x = PI * 0.5
	add_child(body)

	var tip := MeshInstance3D.new()
	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.0
	tip_mesh.bottom_radius = 0.16
	tip_mesh.height = 0.7
	tip_mesh.radial_segments = 8
	tip.mesh = tip_mesh
	tip.material_override = ModelBuilder.material(Color(0.2, 0.2, 0.25), Color(0, 0, 0), 0.7, 0.3)
	tip.rotation.x = PI * 0.5
	tip.position = Vector3(0, 0, -1.55)
	add_child(tip)

	for side in [-1.0, 1.0]:
		var fin := MeshInstance3D.new()
		var fin_mesh := BoxMesh.new()
		fin_mesh.size = Vector3(0.9, 0.06, 0.5)
		fin.mesh = fin_mesh
		fin.material_override = ModelBuilder.material(body_color)
		fin.position = Vector3(side * 0.4, 0, 0.9)
		add_child(fin)

	var glow := MeshInstance3D.new()
	var glow_mesh := SphereMesh.new()
	glow_mesh.radius = 0.24
	glow_mesh.height = 0.48
	glow.mesh = glow_mesh
	glow.material_override = ModelBuilder.material(Color(1, 0.6, 0.15), Color(1, 0.45, 0.1), 0.0, 0.4)
	glow.position = Vector3(0, 0, 1.35)
	add_child(glow)


func _build_trail() -> void:
	var trail := CPUParticles3D.new()
	trail.amount = 36
	trail.lifetime = 0.55
	trail.local_coords = false
	trail.direction = Vector3(0, 0, 1)
	trail.spread = 10.0
	trail.gravity = Vector3.ZERO
	trail.initial_velocity_min = 2.0
	trail.initial_velocity_max = 4.0
	trail.scale_amount_min = 0.25
	trail.scale_amount_max = 0.55
	var mesh := SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.44
	mesh.radial_segments = 6
	mesh.rings = 3
	trail.mesh = mesh
	var grad := Gradient.new()
	grad.set_color(0, Color(0.95, 0.95, 0.95, 0.75))
	grad.set_color(1, Color(0.5, 0.5, 0.5, 0.0))
	trail.color_ramp = grad
	trail.emitting = true
	add_child(trail)


func _physics_process(delta: float) -> void:
	if _done:
		return
	life -= delta
	if life <= 0.0:
		_explode(false)
		return
	if target and is_instance_valid(target):
		if _target_lost():
			target = null
		else:
			var desired := (target.global_position - global_position).normalized()
			var current := -global_transform.basis.z
			var axis := current.cross(desired)
			var angle := current.angle_to(desired)
			if axis.length() > 0.0001 and angle > 0.0001:
				global_rotate(axis.normalized(), minf(angle, TURN_RATE * delta))
			if global_position.distance_to(target.global_position) < 9.0:
				_damage_target()
				_explode(true)
				return
	velocity = -global_transform.basis.z * speed
	var prev := global_position
	global_position += velocity * delta
	# Swept hit test so fast missiles cannot tunnel through a target or terrain.
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(prev, global_position, collision_mask)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		_on_body_entered(hit.get("collider"))


func _damage_target() -> void:
	if target == null or not is_instance_valid(target):
		return
	if not target.has_method("take_damage"):
		return
	if team == 0:
		target.take_damage(damage, true)
	else:
		target.take_damage(damage, global_position)


func _target_lost() -> bool:
	if not is_instance_valid(target):
		return true
	if team == 1 and target is Node3D:
		if "stealth_time" in target and float(target.stealth_time) > 0.0:
			return true
		if "jam_time" in target and float(target.jam_time) > 0.0:
			return true
	if "dead" in target and bool(target.dead):
		return true
	return false


func _on_body_entered(body: Node3D) -> void:
	if _done:
		return
	if body is StaticBody3D:
		_explode(false)
		return
	var hit := false
	if team == 0 and body.is_in_group("enemies"):
		if body.has_method("take_damage"):
			body.take_damage(damage, true)
		hit = true
	elif team == 1 and body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.take_damage(damage, global_position)
		hit = true
	if hit:
		_explode(true)


func dodge() -> void:
	if _done:
		return
	dodged = true
	_explode(false)


func _explode(hit_target: bool) -> void:
	if _done:
		return
	_done = true
	ExplosionScript.spawn(get_tree(), global_position, 0.8 if hit_target else 0.55)
	queue_free()
