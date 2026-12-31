extends CanvasLayer
## In-flight HUD: instruments, radar, streak slots, kill feed, warnings,
## death overlay and the pause / hangar / settings flow.

const RadarScript := preload("res://scripts/radar.gd")
const DrawLayerScript := preload("res://scripts/hud_draw_layer.gd")
const CockpitFrameScript := preload("res://scripts/cockpit_frame.gd")
const UpgradeMenuScript := preload("res://scripts/upgrade_menu.gd")
const SettingsMenuScript := preload("res://scripts/settings_menu.gd")

const ORANGE := Color(1.0, 0.55, 0.1)
const PANEL_BG := Color(0.03, 0.05, 0.08, 0.78)
const PANEL_BORDER := Color(0.18, 0.32, 0.42, 0.9)
const TEXT := Color(0.88, 0.93, 1.0)
const DIM := Color(0.55, 0.65, 0.75)

var jet: Node3D
var camera_rig: Node3D
var camera: Camera3D
var practice: Node3D
var hit_marker_time := 0.0

var _radar: Control
var _cockpit: Control
var _draw_layer: Control
var _speed_value: Label
var _alt_value: Label
var _boost_bar: ProgressBar
var _ammo_value: Label
var _msl_value: Label
var _msl_pips: HBoxContainer
var _slot_panel: Array[Panel] = []
var _slot_name: Array[Label] = []
var _slot_req: Array[Label] = []
var _slot_state: Array[Label] = []
var _xp_bar: ProgressBar
var _level_label: Label
var _currency_label: Label
var _wave_label: Label
var _feed_box: VBoxContainer
var _announce_label: Label
var _stall_label: Label
var _warning_label: Label
var _boundary_label: Label
var _takeoff_label: Label
var _view_label: Label
var _hint_label: Label
var _vignette: ColorRect
var _flash: ColorRect
var _death_overlay: Control
var _death_label: Label
var _death_timer_label: Label
var _pause_menu: Control
var _upgrade_menu
var _settings_menu

var _warning_time := 0.0
var _death_active := false
var _death_seconds := 0.0


func _ready() -> void:
        layer = 10
        process_mode = Node.PROCESS_MODE_ALWAYS
        _build_ui()
        GameState.xp_changed.connect(_refresh_xp)
        GameState.currency_changed.connect(_refresh_currency)
        GameState.loadout_changed.connect(_refresh_slots)
        GameState.level_up.connect(_on_level_up)
        _refresh_xp()
        _refresh_currency()


func setup(jet_node: Node3D, rig: Node3D, practice_node: Node3D) -> void:
        jet = jet_node
        camera_rig = rig
        camera = rig.camera if "camera" in rig else rig as Camera3D
        practice = practice_node
        _radar.set("jet", jet)
        _cockpit.set("camera_rig", camera_rig)
        jet.hit_taken.connect(_on_hit_taken)
        jet.hit_dealt.connect(_on_hit_dealt)
        jet.streak_changed.connect(func(_s: int) -> void: _refresh_slots())
        jet.enemy_lock_warning.connect(_on_enemy_lock)
        jet.storm_flash.connect(_on_storm_flash)
        jet.respawned.connect(hide_death)
        if camera_rig and "mode_changed" in camera_rig and not camera_rig.mode_changed.is_connected(_on_view_changed):
                camera_rig.mode_changed.connect(_on_view_changed)
        _refresh_slots()
        _refresh_missiles()


# ----------------------------------------------------------------------- build

func _build_ui() -> void:
        _build_cockpit()
        _build_radar()
        _build_instruments()
        _build_streak_slots()
        _build_progression()
        _build_feed()
        _build_center_labels()
        _build_overlays()
        _build_pause_menu()
        _upgrade_menu = UpgradeMenuScript.new()
        _upgrade_menu.visible = false
        add_child(_upgrade_menu)
        _upgrade_menu.closed.connect(_on_submenu_closed)
        _settings_menu = SettingsMenuScript.new()
        _settings_menu.visible = false
        add_child(_settings_menu)
        _settings_menu.closed.connect(_on_submenu_closed)


func _panel_style(bg: Color, border: Color, radius := 4) -> StyleBoxFlat:
        var sb := StyleBoxFlat.new()
        sb.bg_color = bg
        sb.border_color = border
        sb.set_border_width_all(1)
        sb.set_corner_radius_all(radius)
        return sb


func _label(text: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
        var l := Label.new()
        l.text = text
        l.add_theme_font_size_override("font_size", font_size)
        l.add_theme_color_override("font_color", color)
        l.horizontal_alignment = align
        return l


func _button(text: String, callback: Callable) -> Button:
        var b := Button.new()
        b.text = text
        b.custom_minimum_size = Vector2(280, 44)
        b.add_theme_font_size_override("font_size", 17)
        var normal := _panel_style(Color(0.07, 0.1, 0.15, 0.96), Color(0.2, 0.3, 0.4))
        var hover := _panel_style(Color(0.85, 0.36, 0.1, 0.96), Color(1, 0.6, 0.2))
        b.add_theme_stylebox_override("normal", normal)
        b.add_theme_stylebox_override("hover", hover)
        b.add_theme_stylebox_override("pressed", hover)
        b.add_theme_color_override("font_color", TEXT)
        b.add_theme_color_override("font_hover_color", Color.WHITE)
        b.pressed.connect(callback)
        return b


func _bar(color: Color, width := 120.0) -> ProgressBar:
        var pb := ProgressBar.new()
        pb.min_value = 0.0
        pb.max_value = 100.0
        pb.value = 100.0
        pb.show_percentage = false
        pb.custom_minimum_size = Vector2(width, 12.0)
        var bg := _panel_style(Color(0.0, 0.0, 0.0, 0.55), Color(0.1, 0.15, 0.2), 2)
        var fill := _panel_style(color, color, 2)
        pb.add_theme_stylebox_override("background", bg)
        pb.add_theme_stylebox_override("fill", fill)
        return pb


func _build_cockpit() -> void:
        # Added first so every HUD panel draws on top of the cockpit frame.
        _cockpit = CockpitFrameScript.new()
        _cockpit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _cockpit.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _cockpit.visible = false
        add_child(_cockpit)


func _build_radar() -> void:
        var frame := Panel.new()
        frame.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
        frame.position = Vector2(14, 14)
        frame.size = Vector2(198, 198)
        frame.add_theme_stylebox_override("panel", _panel_style(PANEL_BG, PANEL_BORDER))
        add_child(frame)

        _radar = RadarScript.new()
        _radar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _radar.offset_left = 4
        _radar.offset_top = 4
        _radar.offset_right = -4
        _radar.offset_bottom = -4
        _radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
        frame.add_child(_radar)

        _draw_layer = DrawLayerScript.new()
        _draw_layer.set("hud", self)
        _draw_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _draw_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_draw_layer)


func _build_instruments() -> void:
        var panel := Panel.new()
        panel.anchor_left = 0.0
        panel.anchor_top = 1.0
        panel.anchor_right = 0.0
        panel.anchor_bottom = 1.0
        panel.offset_left = 14
        panel.offset_top = -224
        panel.offset_right = 252
        panel.offset_bottom = -14
        panel.add_theme_stylebox_override("panel", _panel_style(PANEL_BG, PANEL_BORDER))
        add_child(panel)

        var grid := GridContainer.new()
        grid.columns = 2
        grid.position = Vector2(12, 10)
        grid.add_theme_constant_override("h_separation", 12)
        grid.add_theme_constant_override("v_separation", 7)
        panel.add_child(grid)

        grid.add_child(_label("SPD", 12, DIM))
        _speed_value = _label("0", 16, TEXT)
        grid.add_child(_speed_value)

        grid.add_child(_label("ALT", 12, DIM))
        _alt_value = _label("0", 16, TEXT)
        grid.add_child(_alt_value)

        grid.add_child(_label("BOOST", 12, DIM))
        _boost_bar = _bar(ORANGE)
        grid.add_child(_boost_bar)

        grid.add_child(_label("AMMO", 12, DIM))
        _ammo_value = _label("300", 16, TEXT)
        grid.add_child(_ammo_value)

        grid.add_child(_label("MSL", 12, DIM))
        var msl_row := HBoxContainer.new()
        msl_row.add_theme_constant_override("separation", 6)
        _msl_value = _label("6", 16, TEXT)
        msl_row.add_child(_msl_value)
        _msl_pips = HBoxContainer.new()
        _msl_pips.add_theme_constant_override("separation", 2)
        msl_row.add_child(_msl_pips)
        grid.add_child(msl_row)
        _refresh_missiles()


func _refresh_missiles() -> void:
        if _msl_pips == null:
                return
        for child in _msl_pips.get_children():
                child.queue_free()
        var capacity := 6
        var current := 6
        if jet != null and is_instance_valid(jet):
                capacity = int(jet.get("missile_capacity"))
                current = int(jet.get("missiles"))
        for i in capacity:
                var pip := ColorRect.new()
                pip.custom_minimum_size = Vector2(12, 7)
                pip.color = ORANGE if i < current else Color(0.2, 0.25, 0.3, 0.8)
                _msl_pips.add_child(pip)


func _build_streak_slots() -> void:
        for i in 2:
                var panel := Panel.new()
                panel.anchor_left = 0.5
                panel.anchor_right = 0.5
                panel.anchor_top = 0.0
                panel.anchor_bottom = 0.0
                panel.offset_left = -104.0 + i * 112.0
                panel.offset_right = -8.0 + i * 112.0
                panel.offset_top = 14.0
                panel.offset_bottom = 112.0
                panel.add_theme_stylebox_override("panel", _panel_style(PANEL_BG, Color(0.18, 0.28, 0.36)))
                add_child(panel)

                var vbox := VBoxContainer.new()
                vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
                vbox.offset_left = 6
                vbox.offset_top = 6
                vbox.offset_right = -6
                vbox.offset_bottom = -6
                vbox.alignment = BoxContainer.ALIGNMENT_CENTER
                panel.add_child(vbox)

                var name_label := _label("--", 12, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
                var req_label := _label("0 KILLS", 9, DIM, HORIZONTAL_ALIGNMENT_CENTER)
                var state_label := _label("0 / 0", 11, DIM, HORIZONTAL_ALIGNMENT_CENTER)
                vbox.add_child(name_label)
                vbox.add_child(req_label)
                vbox.add_child(state_label)
                _slot_panel.append(panel)
                _slot_name.append(name_label)
                _slot_req.append(req_label)
                _slot_state.append(state_label)


func _refresh_slots() -> void:
        for i in 2:
                var id := str(GameState.loadout[i])
                var def: Dictionary = GameState.STREAK_DEFS.get(id, {})
                var req := int(def.get("req", 0))
                _slot_name[i].text = str(def.get("name", "--"))
                _slot_req[i].text = "%d KILLS" % req
                var streak := 0
                if jet != null and is_instance_valid(jet):
                        streak = int(jet.get("streak"))
                var ready := streak >= req
                _slot_state[i].text = "READY" if ready else "%d / %d" % [streak, req]
                _slot_state[i].add_theme_color_override("font_color", ORANGE if ready else DIM)
                var border := ORANGE if ready else Color(0.18, 0.28, 0.36)
                _slot_panel[i].add_theme_stylebox_override("panel", _panel_style(PANEL_BG, border))


func _build_progression() -> void:
        _level_label = _label("LVL 1", 13, ORANGE)
        _level_label.anchor_left = 0.5
        _level_label.anchor_right = 0.5
        _level_label.anchor_top = 0.0
        _level_label.anchor_bottom = 0.0
        _level_label.offset_left = -150
        _level_label.offset_top = 96
        _level_label.offset_right = -110
        _level_label.offset_bottom = 114
        add_child(_level_label)

        _xp_bar = _bar(ORANGE, 300.0)
        _xp_bar.anchor_left = 0.5
        _xp_bar.anchor_right = 0.5
        _xp_bar.anchor_top = 0.0
        _xp_bar.anchor_bottom = 0.0
        _xp_bar.offset_left = -150
        _xp_bar.offset_right = 150
        _xp_bar.offset_top = 118
        _xp_bar.offset_bottom = 128
        add_child(_xp_bar)

        _currency_label = _label("$0", 16, Color(0.55, 1.0, 0.6), HORIZONTAL_ALIGNMENT_RIGHT)
        _currency_label.anchor_left = 1.0
        _currency_label.anchor_right = 1.0
        _currency_label.anchor_top = 0.0
        _currency_label.anchor_bottom = 0.0
        _currency_label.offset_left = -270
        _currency_label.offset_right = -16
        _currency_label.offset_top = 14
        _currency_label.offset_bottom = 36
        add_child(_currency_label)

        _wave_label = _label("WAVE 1", 14, TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
        _wave_label.anchor_left = 1.0
        _wave_label.anchor_right = 1.0
        _wave_label.anchor_top = 0.0
        _wave_label.anchor_bottom = 0.0
        _wave_label.offset_left = -270
        _wave_label.offset_right = -16
        _wave_label.offset_top = 38
        _wave_label.offset_bottom = 58
        add_child(_wave_label)


func _refresh_xp() -> void:
        if _xp_bar == null:
                return
        _xp_bar.value = GameState.xp_progress() * 100.0
        _level_label.text = "LVL %d" % GameState.level()


func _refresh_currency() -> void:
        if _currency_label == null:
                return
        _currency_label.text = "$%d" % GameState.currency


func _build_feed() -> void:
        _feed_box = VBoxContainer.new()
        _feed_box.anchor_left = 1.0
        _feed_box.anchor_right = 1.0
        _feed_box.anchor_top = 0.0
        _feed_box.anchor_bottom = 0.0
        _feed_box.offset_left = -316
        _feed_box.offset_right = -16
        _feed_box.offset_top = 64
        _feed_box.offset_bottom = 300
        _feed_box.alignment = BoxContainer.ALIGNMENT_BEGIN
        _feed_box.add_theme_constant_override("separation", 2)
        add_child(_feed_box)


func _build_center_labels() -> void:
        _announce_label = _label("", 34, Color(1, 0.85, 0.55), HORIZONTAL_ALIGNMENT_CENTER)
        _announce_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        _announce_label.offset_top = 180
        _announce_label.offset_bottom = 240
        _announce_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
        _announce_label.add_theme_constant_override("outline_size", 8)
        _announce_label.modulate.a = 0.0
        add_child(_announce_label)

        _stall_label = _label("STALL", 30, Color(1, 0.25, 0.2), HORIZONTAL_ALIGNMENT_CENTER)
        _stall_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        _stall_label.offset_top = 140
        _stall_label.offset_bottom = 180
        _stall_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        _stall_label.add_theme_constant_override("outline_size", 8)
        _stall_label.visible = false
        add_child(_stall_label)

        _warning_label = _label("MISSILE LOCK", 22, Color(1, 0.45, 0.15), HORIZONTAL_ALIGNMENT_CENTER)
        _warning_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        _warning_label.offset_top = 108
        _warning_label.offset_bottom = 136
        _warning_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        _warning_label.add_theme_constant_override("outline_size", 6)
        _warning_label.visible = false
        add_child(_warning_label)

        _boundary_label = _label("RETURN TO THE COMBAT AREA", 20, Color(1, 0.2, 0.15), HORIZONTAL_ALIGNMENT_CENTER)
        _boundary_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        _boundary_label.offset_top = 470
        _boundary_label.offset_bottom = 500
        _boundary_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        _boundary_label.add_theme_constant_override("outline_size", 6)
        _boundary_label.visible = false
        add_child(_boundary_label)

        _takeoff_label = _label("TAKE OFF   -   HOLD SHIFT", 24, Color(1, 0.9, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
        _takeoff_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        _takeoff_label.offset_top = 300
        _takeoff_label.offset_bottom = 336
        _takeoff_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        _takeoff_label.add_theme_constant_override("outline_size", 7)
        _takeoff_label.visible = false
        add_child(_takeoff_label)

        _view_label = _label("", 16, Color(0.85, 0.93, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
        _view_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        _view_label.offset_top = 236
        _view_label.offset_bottom = 260
        _view_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        _view_label.add_theme_constant_override("outline_size", 5)
        _view_label.modulate.a = 0.0
        add_child(_view_label)

        _hint_label = _label("MOUSE / W S pitch  |  A D yaw  |  LEFT RIGHT roll  |  SHIFT throttle  |  X brake  |  SPACE evade  |  RMB missile  |  C camera  |  1 / 2 streaks  |  ESC pause", 11, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
        _hint_label.anchor_left = 1.0
        _hint_label.anchor_right = 1.0
        _hint_label.anchor_top = 1.0
        _hint_label.anchor_bottom = 1.0
        _hint_label.offset_left = -620
        _hint_label.offset_right = -14
        _hint_label.offset_top = -32
        _hint_label.offset_bottom = -12
        add_child(_hint_label)


func _build_overlays() -> void:
        _vignette = ColorRect.new()
        _vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _vignette.color = Color(0.8, 0.05, 0.0, 0.0)
        _vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_vignette)

        _flash = ColorRect.new()
        _flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _flash.color = Color(0.8, 0.9, 1.0, 0.0)
        _flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_flash)

        _death_overlay = Control.new()
        _death_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _death_overlay.visible = false
        add_child(_death_overlay)
        var dim := ColorRect.new()
        dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        dim.color = Color(0.0, 0.0, 0.0, 0.45)
        dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _death_overlay.add_child(dim)
        var centre := CenterContainer.new()
        centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _death_overlay.add_child(centre)
        var vbox := VBoxContainer.new()
        vbox.alignment = BoxContainer.ALIGNMENT_CENTER
        vbox.add_theme_constant_override("separation", 10)
        centre.add_child(vbox)
        _death_label = _label("CRASHED", 34, Color(1, 0.4, 0.3), HORIZONTAL_ALIGNMENT_CENTER)
        _death_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        _death_label.add_theme_constant_override("outline_size", 8)
        _death_timer_label = _label("Respawning in 3", 16, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
        vbox.add_child(_death_label)
        vbox.add_child(_death_timer_label)


func _build_pause_menu() -> void:
        _pause_menu = Control.new()
        _pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _pause_menu.visible = false
        add_child(_pause_menu)
        var dim := ColorRect.new()
        dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        dim.color = Color(0.0, 0.0, 0.0, 0.55)
        _pause_menu.add_child(dim)
        var centre := CenterContainer.new()
        centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _pause_menu.add_child(centre)
        var panel := Panel.new()
        panel.custom_minimum_size = Vector2(380, 380)
        panel.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.06, 0.1, 0.97), Color(0.25, 0.4, 0.5), 6))
        centre.add_child(panel)
        var vbox := VBoxContainer.new()
        vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        vbox.offset_left = 40
        vbox.offset_top = 30
        vbox.offset_right = -40
        vbox.offset_bottom = -30
        vbox.alignment = BoxContainer.ALIGNMENT_CENTER
        vbox.add_theme_constant_override("separation", 10)
        panel.add_child(vbox)
        var title := _label("PAUSED", 30, Color(1, 0.85, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
        vbox.add_child(title)
        vbox.add_child(_button("RESUME", toggle_pause))
        vbox.add_child(_button("HANGAR", _open_hangar))
        vbox.add_child(_button("SETTINGS", _open_settings))
        vbox.add_child(_button("RESTART", _restart))
        vbox.add_child(_button("MAIN MENU", _to_main_menu))


# ----------------------------------------------------------------------- loop

func _process(delta: float) -> void:
        if jet == null or not is_instance_valid(jet):
                return
        hit_marker_time = maxf(hit_marker_time - delta, 0.0)
        _warning_time = maxf(_warning_time - delta, 0.0)
        _speed_value.text = str(int(jet.speed * 3.6))
        _alt_value.text = str(int(maxf(jet.global_position.y, 0.0)))
        _boost_bar.value = jet.boost
        if jet.reload_timer > 0.0:
                _ammo_value.text = "RELOAD %d" % int(ceil(jet.reload_timer))
        else:
                _ammo_value.text = str(jet.ammo)
        if jet.missile_reload_timer > 0.0:
                _msl_value.text = "RELOAD %d" % int(ceil(jet.missile_reload_timer))
        else:
                _msl_value.text = "%d / %d" % [jet.missiles, jet.missile_capacity]
        if _msl_pips.get_child_count() != jet.missile_capacity:
                _refresh_missiles()
        for i in _msl_pips.get_child_count():
                var pip := _msl_pips.get_child(i) as ColorRect
                if pip:
                        pip.color = ORANGE if i < jet.missiles else Color(0.2, 0.25, 0.3, 0.8)
        _stall_label.visible = jet.stalling and jet.alive
        if _stall_label.visible:
                _stall_label.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.02)
        _warning_label.visible = _warning_time > 0.0
        _warning_label.modulate.a = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.03)
        _takeoff_label.visible = jet.grounded and jet.alive and not _death_active
        var cockpit_on: bool = camera_rig != null and is_instance_valid(camera_rig) and "is_cockpit" in camera_rig and camera_rig.is_cockpit()
        if _cockpit.visible != cockpit_on:
                _cockpit.visible = cockpit_on
                _cockpit.queue_redraw()
        _radar.queue_redraw()
        _draw_layer.queue_redraw()
        if _death_active:
                _death_seconds = maxf(_death_seconds - delta, 0.0)
                _death_timer_label.text = "Respawning in %d" % int(ceil(_death_seconds))


func _on_hit_taken() -> void:
        _vignette.color.a = 0.38
        var tw := create_tween()
        tw.tween_property(_vignette, "color:a", 0.0, 0.4)


func _on_hit_dealt() -> void:
        hit_marker_time = 0.25


func _on_enemy_lock() -> void:
        _warning_time = 1.2


func _on_storm_flash() -> void:
        _flash.color.a = 0.55
        var tw := create_tween()
        tw.tween_property(_flash, "color:a", 0.0, 0.5)


func _on_view_changed(_mode: int, label: String) -> void:
        _view_label.text = "CAMERA: " + label
        _view_label.modulate.a = 1.0
        var tw := create_tween()
        tw.tween_interval(1.2)
        tw.tween_property(_view_label, "modulate:a", 0.0, 0.5)


func _on_level_up(new_level: int, _old_level: int) -> void:
        announce("LEVEL %d" % new_level, 1.8)
        Sfx.play("levelup", -4.0)


# ------------------------------------------------------------------- messages

func add_feed(text: String, color: Color = TEXT) -> void:
        if _feed_box == null:
                return
        var l := _label(text, 13, color, HORIZONTAL_ALIGNMENT_RIGHT)
        l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
        l.add_theme_constant_override("outline_size", 4)
        _feed_box.add_child(l)
        _feed_box.move_child(l, 0)
        while _feed_box.get_child_count() > 6:
                _feed_box.get_child(_feed_box.get_child_count() - 1).queue_free()
        var tw := create_tween()
        tw.tween_interval(3.6)
        tw.tween_property(l, "modulate:a", 0.0, 0.8)
        tw.tween_callback(l.queue_free)


func announce(text: String, hold := 1.6) -> void:
        _announce_label.text = text
        _announce_label.modulate.a = 1.0
        var tw := create_tween()
        tw.tween_interval(hold)
        tw.tween_property(_announce_label, "modulate:a", 0.0, 0.6)


func set_wave(wave: int) -> void:
        _wave_label.text = "WAVE %d" % wave


func set_boundary_warning(active: bool, time_outside: float) -> void:
        _boundary_label.visible = active
        if active:
                _boundary_label.text = "RETURN TO THE COMBAT AREA  %d" % int(maxf(8.0 - time_outside, 0.0))


func show_death(reason: String, seconds: float) -> void:
        _death_active = true
        _death_seconds = seconds
        _death_label.text = reason
        _death_overlay.visible = true
        _takeoff_label.visible = false


func hide_death() -> void:
        _death_active = false
        _death_overlay.visible = false


# --------------------------------------------------------------------- pause

func _unhandled_input(event: InputEvent) -> void:
        if event.is_action_pressed("pause"):
                if _upgrade_menu != null and _upgrade_menu.visible:
                        _upgrade_menu.visible = false
                        _on_submenu_closed()
                elif _settings_menu != null and _settings_menu.visible:
                        _settings_menu.visible = false
                        _on_submenu_closed()
                else:
                        toggle_pause()


func toggle_pause() -> void:
        if get_tree().paused:
                _resume()
        else:
                _pause()


func _pause() -> void:
        get_tree().paused = true
        _pause_menu.visible = true
        if jet and is_instance_valid(jet):
                jet.set_flight_mouse(false)
        Sfx.play("uiclick", -8.0)


func _resume() -> void:
        get_tree().paused = false
        _pause_menu.visible = false
        if _upgrade_menu:
                _upgrade_menu.visible = false
        if _settings_menu:
                _settings_menu.visible = false
        if jet and is_instance_valid(jet):
                jet.set_flight_mouse(true)


func _open_hangar() -> void:
        _pause_menu.visible = false
        _upgrade_menu.visible = true
        Sfx.play("uiclick", -8.0)


func _open_settings() -> void:
        _pause_menu.visible = false
        _settings_menu.visible = true
        Sfx.play("uiclick", -8.0)


func _on_submenu_closed() -> void:
        if get_tree().paused:
                _pause_menu.visible = true


func _restart() -> void:
        _resume()
        if practice and practice.has_method("restart_session"):
                practice.restart_session()


func _to_main_menu() -> void:
        _resume()
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
