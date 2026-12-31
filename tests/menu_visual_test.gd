extends Node3D
## Visual capture helper: main menu with the hangar open.

func _ready() -> void:
	GameState.save_path = "user://storm_save_menu.json"
	GameState.reset_save()
	GameState.currency = 1250
	GameState.currency_changed.emit()
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	add_child(menu)
	await get_tree().create_timer(0.5).timeout
	menu._hangar()
	print("MENU: hangar open")
