extends Node3D
## Headless UI smoke test: builds the HUD, both menus and the main menu.

func _ready() -> void:
	var hud = load("res://scenes/hud.tscn").instantiate()
	add_child(hud)
	var upgrade = load("res://scripts/upgrade_menu.gd").new()
	add_child(upgrade)
	var settings = load("res://scripts/settings_menu.gd").new()
	add_child(settings)
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	add_child(menu)
	print("UI: built")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	print("UI: PASS")
	get_tree().quit(0)
