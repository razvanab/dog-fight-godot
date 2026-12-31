extends Node3D
## Headless combat test: a player bullet must hit a drone, kill it, and credit
## XP, credits and the kill streak through the practice session.

func _ready() -> void:
        GameState.save_path = "user://storm_save_combat_test.json"
        GameState.reset_save()
        var practice = load("res://scenes/practice.tscn").instantiate()
        add_child(practice)
        await get_tree().physics_frame
        var jet = get_tree().get_first_node_in_group("player")
        var drone = load("res://scenes/drone.tscn").instantiate()
        practice.add_child(drone)
        drone.global_position = jet.global_position + Vector3(0, 60, -200)
        drone.target = null
        drone.speed = 0.0
        drone.health = 1.0
        var flag := {"dead": false}
        drone.died.connect(func(_d: Node3D, by_player: bool) -> void: flag.dead = by_player)
        drone.died.connect(practice._on_drone_died)
        practice.drones_alive += 1
        var bullet_script = load("res://scripts/bullet.gd")
        var muzzle: Vector3 = jet.global_position + Vector3(0, 60, 0)
        var dir: Vector3 = (drone.global_position - muzzle).normalized()
        bullet_script.spawn(get_tree(), muzzle, dir, 900.0, 50.0, 0, jet)
        for i in 30:
                await get_tree().physics_frame
                if flag.dead:
                        break
        print("COMBAT: drone_dead=", flag.dead, " kills=", GameState.stats.get("kills", 0), " streak=", jet.streak, " credits=", GameState.currency)
        var ok: bool = bool(flag.dead) and int(GameState.stats.get("kills", 0)) == 1 and jet.streak == 1 and GameState.currency >= 40

        # Missile path: a homing missile must kill a second drone.
        var drone2 = load("res://scenes/drone.tscn").instantiate()
        practice.add_child(drone2)
        drone2.global_position = jet.global_position + Vector3(0, 80, -160)
        drone2.target = null
        drone2.speed = 0.0
        drone2.health = 55.0
        var flag2 := {"dead": false}
        drone2.died.connect(func(_d: Node3D, by_player: bool) -> void: flag2.dead = by_player)
        drone2.died.connect(practice._on_drone_died)
        practice.drones_alive += 1
        var missile_script = load("res://scripts/missile.gd")
        missile_script.spawn(get_tree(), jet.global_position + Vector3(0, 80, -20), Vector3(0, 0, -1), 0, drone2, 55.0, jet)
        for i in 90:
                await get_tree().physics_frame
                if flag2.dead:
                        break
        print("COMBAT: missile_kill=", flag2.dead)
        ok = ok and bool(flag2.dead)

        # Damage path.
        var hp0: float = jet.health
        jet.take_damage(10.0)
        print("COMBAT: damage_applied=", jet.health == hp0 - 10.0, " hp=", jet.health)
        ok = ok and jet.health == hp0 - 10.0

        print("COMBAT: ", "PASS" if ok else "FAIL")
        get_tree().quit(0 if ok else 1)
