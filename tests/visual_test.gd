extends Node3D
## Visual capture helper: level flight with drones in front of the camera.
## Uses a scratch save file so the player's progress is never touched.

const ModelBuilder = preload("res://scripts/model_builder.gd")

var practice: Node3D


func _ready() -> void:
	GameState.save_path = "user://storm_save_visual_test.json"
	GameState.reset_save()
	GameState.settings["sensitivity"] = 0.0
	practice = load("res://scenes/practice.tscn").instantiate()
	add_child(practice)
	await get_tree().create_timer(0.8).timeout
	Input.action_press("throttle_up")
	await get_tree().create_timer(3.2).timeout
	var jet = get_tree().get_first_node_in_group("player")
	if jet:
		jet.global_position = Vector3(0, 320, 0)
		jet.rotation = Vector3.ZERO
		jet.speed = 190.0
		jet.airborne = true
		jet.grounded = false
	var enemies = get_tree().get_nodes_in_group("enemies")
	for i in enemies.size():
		var e = enemies[i]
		e.global_position = Vector3(-150.0 + i * 150.0, 360.0, -800.0)
		e.speed = 0.0
		e.target = null
	print("VISUAL: enemies=", enemies.size())
	await get_tree().create_timer(1.5).timeout
	if jet and practice.camera_rig:
		var cam: Camera3D = practice.camera_rig.camera
		print("VISUAL: jet=", jet.global_position, " cam=", cam.global_position, " dist=", cam.global_position.distance_to(jet.global_position))
		print("VISUAL: model_visible=", jet._model.visible, " children=", jet._model.get_child_count(), " in_frustum=", cam.is_position_in_frustum(jet.global_position), " alive=", jet.alive)
