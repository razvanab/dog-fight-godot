extends Node3D
## Lightning bolt visual for the STORM kill streak.

func _ready() -> void:
	var beam := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(2.0, 520.0, 2.0)
	beam.mesh = mesh
	beam.position = Vector3(0, 260, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.92, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.8, 1.0)
	mat.emission_energy_multiplier = 6.0
	beam.material_override = mat
	add_child(beam)

	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 0.8, 1.0)
	light.light_energy = 12.0
	light.omni_range = 90.0
	add_child(light)

	var tween := create_tween()
	tween.tween_property(beam, "scale", Vector3(0.05, 1.0, 0.05), 0.22)
	tween.parallel().tween_property(light, "light_energy", 0.0, 0.28)
	tween.tween_callback(queue_free)
