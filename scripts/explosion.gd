extends Node3D
## One-shot explosion: particle burst, light flash and an expanding fireball.

static func spawn(tree: SceneTree, pos: Vector3, size := 1.0) -> Node3D:
	var e: Node3D = load("res://scenes/explosion.tscn").instantiate()
	e.position = pos
	e.scale = Vector3.ONE * size
	var parent := tree.current_scene
	if parent == null:
		parent = tree.root
	parent.add_child(e)
	return e


func _ready() -> void:
	_build()


func _build() -> void:
	var particles := CPUParticles3D.new()
	particles.amount = 46
	particles.lifetime = 1.15
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.direction = Vector3(0, 1, 0)
	particles.spread = 180.0
	particles.gravity = Vector3(0, -9.0, 0)
	particles.initial_velocity_min = 9.0
	particles.initial_velocity_max = 30.0
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 2.4
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 1.0
	var mesh := SphereMesh.new()
	mesh.radius = 0.3
	mesh.height = 0.6
	mesh.radial_segments = 6
	mesh.rings = 3
	particles.mesh = mesh
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.92, 0.55, 1.0))
	grad.set_color(1, Color(0.55, 0.12, 0.04, 0.0))
	particles.color_ramp = grad
	particles.emitting = true
	add_child(particles)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.2)
	light.light_energy = 8.0
	light.omni_range = 42.0
	add_child(light)

	var flash := MeshInstance3D.new()
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 1.0
	flash_mesh.height = 2.0
	flash_mesh.radial_segments = 12
	flash_mesh.rings = 6
	flash.mesh = flash_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.8, 0.4, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.55, 0.15)
	mat.emission_energy_multiplier = 4.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash.material_override = mat
	flash.scale = Vector3.ONE * 0.3
	add_child(flash)

	var tween := create_tween()
	tween.tween_property(flash, "scale", Vector3.ONE * 6.0, 0.22)
	tween.parallel().tween_property(light, "light_energy", 0.0, 0.45)
	tween.tween_property(flash, "scale", Vector3.ONE * 0.01, 0.35)
	tween.tween_callback(queue_free)
