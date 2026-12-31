extends Node3D
## Practice range: runway, islands, waves of drones, respawn and session flow.
## All terrain is placeholder geometry built in code.

const ModelBuilder = preload("res://scripts/model_builder.gd")
const CameraRigScript = preload("res://scripts/camera_rig.gd")
const JET_SCENE := preload("res://scenes/jet.tscn")
const DRONE_SCENE := preload("res://scenes/drone.tscn")
const HUD_SCENE := preload("res://scenes/hud.tscn")

const RUNWAY_TOP := 1.0
const BOUNDS_RADIUS := 4800.0

var spawn_transform := Transform3D(Basis.IDENTITY, Vector3(0, 1.62, 600))

var jet: CharacterBody3D
var camera_rig: Node3D
var hud: CanvasLayer
var wave := 0
var drones_alive := 0
var wave_timer := 0.0
var session_kills := 0
var session_deaths := 0
var respawning := false
var respawn_timer := 0.0
var game_started := false
var oob_time := 0.0
var _clouds: Array = []
var _drone_counter := 0


func _ready() -> void:
        GameState.start_match()
        _build_world()
        _spawn_player()
        _spawn_camera()
        _spawn_hud()
        hud.set_wave(1)
        hud.announce("PRACTICE RANGE", 2.0)


## While flying, the mouse is captured and drives the virtual stick. It is
## released whenever the window loses focus so the cursor never gets stuck.
func _notification(what: int) -> void:
        if jet == null or not is_instance_valid(jet):
                return
        if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
                jet.set_flight_mouse(false)
        elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
                jet.set_flight_mouse(not get_tree().paused)


# ------------------------------------------------------------------------ world

func _build_world() -> void:
        _build_environment()
        _build_sea()
        _build_islands()
        _build_runway()
        _build_clouds()


func _build_environment() -> void:
        var env := Environment.new()
        env.background_mode = Environment.BG_SKY
        var sky_mat := ProceduralSkyMaterial.new()
        sky_mat.sky_top_color = Color(0.16, 0.36, 0.62)
        sky_mat.sky_horizon_color = Color(0.72, 0.82, 0.9)
        sky_mat.ground_bottom_color = Color(0.08, 0.12, 0.16)
        sky_mat.ground_horizon_color = Color(0.62, 0.72, 0.8)
        sky_mat.sun_angle_max = 25.0
        sky_mat.sun_curve = 0.15
        var sky := Sky.new()
        sky.sky_material = sky_mat
        env.sky = sky
        env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
        env.ambient_light_energy = 1.0
        env.fog_enabled = true
        env.fog_light_color = Color(0.7, 0.79, 0.88)
        env.fog_density = 0.00007
        env.fog_sky_affect = 0.1
        env.tonemap_mode = Environment.TONE_MAPPER_ACES
        env.glow_enabled = true
        env.glow_intensity = 0.5
        env.glow_bloom = 0.05
        var we := WorldEnvironment.new()
        we.environment = env
        add_child(we)

        var sun := DirectionalLight3D.new()
        sun.rotation_degrees = Vector3(-48, -32, 0)
        sun.light_energy = 1.25
        sun.light_color = Color(1.0, 0.96, 0.88)
        sun.shadow_enabled = true
        sun.directional_shadow_max_distance = 1200.0
        add_child(sun)


func _build_sea() -> void:
        var sea := MeshInstance3D.new()
        var mesh := PlaneMesh.new()
        mesh.size = Vector2(12000, 12000)
        mesh.subdivide_width = 8
        mesh.subdivide_depth = 8
        sea.mesh = mesh
        sea.material_override = ModelBuilder.material(Color(0.012, 0.055, 0.12), Color(0, 0, 0), 0.35, 0.45)
        add_child(sea)


func _build_islands() -> void:
        var configs := [
                [Vector3(900, 0, -300), 260.0, 55.0],
                [Vector3(-1100, 0, -900), 320.0, 42.0],
                [Vector3(1500, 0, -1400), 220.0, 70.0],
                [Vector3(-700, 0, 700), 180.0, 30.0],
                [Vector3(420, 0, -1900), 400.0, 60.0],
                [Vector3(2200, 0, 300), 300.0, 45.0],
                [Vector3(-2300, 0, -1500), 350.0, 50.0],
                [Vector3(-1700, 0, 900), 210.0, 35.0],
        ]
        for c in configs:
                var pos: Vector3 = c[0]
                var radius: float = c[1]
                var height: float = c[2]
                var body := StaticBody3D.new()
                body.position = Vector3(pos.x, 0.0, pos.z)
                add_child(body)

                var base := MeshInstance3D.new()
                var base_mesh := CylinderMesh.new()
                base_mesh.top_radius = radius * 0.92
                base_mesh.bottom_radius = radius
                base_mesh.height = height
                base_mesh.radial_segments = 20
                base.mesh = base_mesh
                base.material_override = ModelBuilder.material(Color(0.62, 0.52, 0.34))
                base.position = Vector3(0, height * 0.5, 0)
                body.add_child(base)

                var top := MeshInstance3D.new()
                var top_mesh := CylinderMesh.new()
                top_mesh.top_radius = radius * 0.72
                top_mesh.bottom_radius = radius * 0.86
                top_mesh.height = 9.0
                top_mesh.radial_segments = 20
                top.mesh = top_mesh
                top.material_override = ModelBuilder.material(Color(0.14, 0.42, 0.16))
                top.position = Vector3(0, height + 4.5, 0)
                body.add_child(top)

                var shape := CollisionShape3D.new()
                var cyl := CylinderShape3D.new()
                cyl.radius = radius
                cyl.height = height + 9.0
                shape.shape = cyl
                shape.position = Vector3(0, (height + 9.0) * 0.5, 0)
                body.add_child(shape)


func _build_runway() -> void:
        var body := StaticBody3D.new()
        body.position = Vector3(0, RUNWAY_TOP * 0.5, 0)
        add_child(body)

        var surface := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(46, RUNWAY_TOP, 1400)
        surface.mesh = mesh
        surface.material_override = ModelBuilder.material(Color(0.11, 0.12, 0.13))
        body.add_child(surface)

        var shape := CollisionShape3D.new()
        var box := BoxShape3D.new()
        box.size = Vector3(46, RUNWAY_TOP, 1400)
        shape.shape = box
        body.add_child(shape)

        var white := Color(0.85, 0.86, 0.82)
        var yellow := Color(0.9, 0.7, 0.12)
        ModelBuilder.box(body, Vector3(0.6, 0.04, 1400), Vector3(-21.0, RUNWAY_TOP * 0.5 + 0.03, 0), white)
        ModelBuilder.box(body, Vector3(0.6, 0.04, 1400), Vector3(21.0, RUNWAY_TOP * 0.5 + 0.03, 0), white)
        for z in range(-640, 641, 100):
                ModelBuilder.box(body, Vector3(0.9, 0.04, 22), Vector3(0, RUNWAY_TOP * 0.5 + 0.03, z), white)
        for z in [-660.0, 660.0]:
                for i in range(-4, 5):
                        ModelBuilder.box(body, Vector3(2.4, 0.04, 12), Vector3(i * 5.0, RUNWAY_TOP * 0.5 + 0.03, z), yellow)
        for z in range(-660, 661, 80):
                ModelBuilder.box(body, Vector3(0.8, 0.3, 0.8), Vector3(-23.0, RUNWAY_TOP + 0.15, z), Color(1.0, 0.6, 0.15), Vector3.ZERO)
                ModelBuilder.box(body, Vector3(0.8, 0.3, 0.8), Vector3(23.0, RUNWAY_TOP + 0.15, z), Color(1.0, 0.6, 0.15), Vector3.ZERO)

        # A hangar and a control tower for scale.
        ModelBuilder.box(self, Vector3(34, 14, 44), Vector3(78, 7, 520), Color(0.2, 0.22, 0.24))
        ModelBuilder.box(self, Vector3(10, 34, 10), Vector3(74, 17, 470), Color(0.26, 0.28, 0.3))
        ModelBuilder.box(self, Vector3(14, 4, 14), Vector3(74, 35, 470), Color(0.18, 0.2, 0.22))
        ModelBuilder.box(self, Vector3(0.4, 0.4, 0.4), Vector3(74, 37.5, 470), Color(1.0, 0.2, 0.1), Vector3.ZERO)


func _build_clouds() -> void:
        for i in 18:
                var cloud := Node3D.new()
                cloud.position = Vector3(randf_range(-4500, 4500), randf_range(320, 720), randf_range(-4500, 4500))
                add_child(cloud)
                var count := randi_range(3, 6)
                for j in count:
                        var puff := MeshInstance3D.new()
                        var mesh := SphereMesh.new()
                        var radius := randf_range(18.0, 42.0)
                        mesh.radius = radius
                        mesh.height = radius * 1.1
                        mesh.radial_segments = 10
                        mesh.rings = 5
                        puff.mesh = mesh
                        puff.material_override = ModelBuilder.material(Color(0.94, 0.96, 1.0), Color(0, 0, 0), 0.0, 1.0)
                        puff.position = Vector3(randf_range(-40, 40), randf_range(-8, 8), randf_range(-30, 30))
                        cloud.add_child(puff)
                _clouds.append({"node": cloud, "speed": randf_range(1.5, 5.0)})


# ----------------------------------------------------------------------- spawn

func _spawn_player() -> void:
        jet = JET_SCENE.instantiate()
        add_child(jet)
        jet.global_transform = spawn_transform
        jet.took_off.connect(_on_took_off)
        jet.died.connect(_on_jet_died)
        jet.set_flight_mouse(true)


func _spawn_camera() -> void:
        camera_rig = CameraRigScript.new()
        add_child(camera_rig)
        camera_rig.target = jet
        camera_rig.snap()


func _spawn_hud() -> void:
        hud = HUD_SCENE.instantiate()
        add_child(hud)
        hud.setup(jet, camera_rig, self)


# ------------------------------------------------------------------------- loop

func _process(delta: float) -> void:
        for c in _clouds:
                var node: Node3D = c.node
                node.position.x += float(c.speed) * delta
                if node.position.x > 6000.0:
                        node.position.x = -6000.0

        if respawning:
                respawn_timer -= delta
                if respawn_timer <= 0.0:
                        respawning = false
                        jet.respawn(spawn_transform)
                        camera_rig.snap()
                        hud.hide_death()

        if wave_timer > 0.0:
                wave_timer -= delta
                if wave_timer <= 0.0 and not respawning:
                        _spawn_wave()

        _check_bounds(delta)


func _check_bounds(delta: float) -> void:
        if jet == null or not is_instance_valid(jet) or not jet.alive:
                return
        var d := Vector2(jet.global_position.x, jet.global_position.z).length()
        if d > BOUNDS_RADIUS:
                oob_time += delta
                hud.set_boundary_warning(true, oob_time)
                if oob_time > 8.0:
                        jet.take_damage(14.0 * delta, jet.global_position)
        else:
                oob_time = 0.0
                hud.set_boundary_warning(false, 0.0)


func _unhandled_input(event: InputEvent) -> void:
        if event.is_action_pressed("change_view"):
                camera_rig.cycle_mode()


# ------------------------------------------------------------------------- waves

func _on_took_off() -> void:
        if game_started:
                return
        game_started = true
        _spawn_wave()


func _spawn_wave() -> void:
        if jet == null or not is_instance_valid(jet):
                return
        wave += 1
        GameState.record_wave()
        var count := mini(2 + wave, 7)
        for i in count:
                _spawn_drone()
        hud.set_wave(wave)
        hud.announce("WAVE %d" % wave, 1.4)


func _spawn_drone() -> void:
        var drone := DRONE_SCENE.instantiate()
        _drone_counter += 1
        drone.display_name = "DRONE-%d" % _drone_counter
        drone.wave = wave
        drone.target = jet
        add_child(drone)
        var angle := randf() * TAU
        var dist := randf_range(900.0, 1500.0)
        var pos := jet.global_position + Vector3(cos(angle), 0.0, sin(angle)) * dist
        pos.y = randf_range(180.0, 380.0)
        if Vector2(pos.x, pos.z).length() > 3800.0:
                var dir := Vector2(pos.x, pos.z).normalized()
                pos.x = dir.x * 3800.0
                pos.z = dir.y * 3800.0
        drone.global_position = pos
        drone.look_at(jet.global_position, Vector3.UP)
        drone.died.connect(_on_drone_died)
        drones_alive += 1


func _on_drone_died(drone: Node3D, by_player: bool) -> void:
        drones_alive -= 1
        if by_player:
                session_kills += 1
                if jet and is_instance_valid(jet):
                        jet.on_kill()
                        GameState.record_kill(100, 40, jet.streak)
                hud.add_feed("YOU  >  " + drone.display_name, Color(1.0, 0.85, 0.4))
                camera_rig.shake(0.35)
        else:
                hud.add_feed(drone.display_name + "  >  CRASHED", Color(0.7, 0.7, 0.75))
        if drones_alive <= 0 and not respawning:
                _on_wave_cleared()


func _on_wave_cleared() -> void:
        if wave_timer > 0.0:
                return
        GameState.add_currency(150)
        GameState.add_xp(60)
        if jet and is_instance_valid(jet):
                jet.refill()
        hud.announce("WAVE %d CLEARED   +$150" % wave, 2.2)
        hud.add_feed("WAVE %d CLEARED  +$150" % wave, Color(0.5, 1.0, 0.6))
        wave_timer = 4.0


# ---------------------------------------------------------------------- session

func _on_jet_died(reason: String) -> void:
        session_deaths += 1
        GameState.record_death()
        hud.show_death(reason, 3.0)
        for m in get_tree().get_nodes_in_group("enemy_missiles"):
                m.queue_free()
        respawning = true
        respawn_timer = 3.0
        camera_rig.shake(1.6)


func restart_session() -> void:
        for e in get_tree().get_nodes_in_group("enemies"):
                e.queue_free()
        for g in ["player_missiles", "enemy_missiles", "bullets"]:
                for n in get_tree().get_nodes_in_group(g):
                        n.queue_free()
        wave = 0
        drones_alive = 0
        wave_timer = 0.0
        session_kills = 0
        session_deaths = 0
        game_started = false
        respawning = false
        respawn_timer = 0.0
        oob_time = 0.0
        if jet and is_instance_valid(jet):
                jet.queue_free()
        _spawn_player()
        camera_rig.target = jet
        camera_rig.snap()
        hud.setup(jet, camera_rig, self)
        hud.hide_death()
        hud.set_wave(1)
        hud.announce("RESTART", 1.2)
