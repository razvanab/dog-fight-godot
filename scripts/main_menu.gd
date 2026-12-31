extends Control
## Main menu: fly, hangar, settings, pilot stats.

const UpgradeMenuScript := preload("res://scripts/upgrade_menu.gd")
const SettingsMenuScript := preload("res://scripts/settings_menu.gd")

const ORANGE := Color(1.0, 0.55, 0.1)
const TEXT := Color(0.88, 0.93, 1.0)
const DIM := Color(0.55, 0.65, 0.75)

var _level_value: Label
var _xp_bar: ProgressBar
var _cash_value: Label
var _kills_value: Label
var _deaths_value: Label
var _kd_value: Label
var _best_value: Label
var _waves_value: Label
var _open_menu


func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        _build()
        GameState.xp_changed.connect(_refresh_stats)
        GameState.currency_changed.connect(_refresh_stats)
        GameState.stats_changed.connect(_refresh_stats)
        GameState.upgrades_changed.connect(_refresh_stats)
        _refresh_stats()


func _build() -> void:
        _build_background()

        var title := _label("STORM", 96, ORANGE, HORIZONTAL_ALIGNMENT_CENTER)
        title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        title.offset_top = 44
        title.offset_bottom = 160
        title.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.0, 0.95))
        title.add_theme_constant_override("outline_size", 14)
        add_child(title)

        var subtitle := _label("F I R S T   L I G H T N I N G", 20, Color(0.95, 0.9, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
        subtitle.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        subtitle.offset_top = 160
        subtitle.offset_bottom = 188
        subtitle.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
        subtitle.add_theme_constant_override("outline_size", 6)
        add_child(subtitle)

        var tagline := _label("GODOT PRACTICE REPLICA  -  MECHANICS BUILD", 12, DIM, HORIZONTAL_ALIGNMENT_CENTER)
        tagline.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
        tagline.offset_top = 190
        tagline.offset_bottom = 210
        add_child(tagline)

        var buttons := VBoxContainer.new()
        buttons.anchor_left = 0.5
        buttons.anchor_right = 0.5
        buttons.anchor_top = 0.0
        buttons.anchor_bottom = 0.0
        buttons.offset_left = -160
        buttons.offset_right = 160
        buttons.offset_top = 300
        buttons.offset_bottom = 560
        buttons.add_theme_constant_override("separation", 12)
        add_child(buttons)

        buttons.add_child(_button("FLY", _fly))
        buttons.add_child(_button("HANGAR", _hangar))
        buttons.add_child(_button("SETTINGS", _settings))
        buttons.add_child(_button("QUIT", _quit))

        _build_stats_panel()

        var footer := _label("Fan-made mechanics study of storm.game  -  all art is placeholder geometry, swap in your own.", 11, DIM, HORIZONTAL_ALIGNMENT_CENTER)
        footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
        footer.offset_top = -46
        footer.offset_bottom = -26
        add_child(footer)

        var controls := _label("MOUSE / W S pitch  |  A D yaw  |  ARROWS roll  |  SHIFT throttle  |  X brake  |  LMB cannon  |  RMB missile  |  SPACE evade  |  C camera  |  1 / 2 streaks", 11, DIM, HORIZONTAL_ALIGNMENT_CENTER)
        controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
        controls.offset_top = -26
        controls.offset_bottom = -8
        add_child(controls)


func _build_background() -> void:
        var grad := Gradient.new()
        grad.offsets = PackedFloat32Array([0.0, 0.52, 0.58, 1.0])
        grad.colors = PackedColorArray([
                Color(0.02, 0.04, 0.09),
                Color(0.06, 0.13, 0.22),
                Color(0.75, 0.32, 0.1),
                Color(0.02, 0.03, 0.05),
        ])
        var tex := GradientTexture2D.new()
        tex.gradient = grad
        tex.fill_from = Vector2(0.0, 0.0)
        tex.fill_to = Vector2(0.0, 1.0)
        tex.width = 64
        tex.height = 256
        var bg := TextureRect.new()
        bg.texture = tex
        bg.stretch_mode = TextureRect.STRETCH_SCALE
        bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        add_child(bg)

        # Decorative horizon band.
        var horizon := ColorRect.new()
        horizon.color = Color(0.95, 0.45, 0.12, 0.35)
        horizon.anchor_left = 0.0
        horizon.anchor_right = 1.0
        horizon.anchor_top = 0.58
        horizon.anchor_bottom = 0.58
        horizon.offset_top = -1
        horizon.offset_bottom = 1
        add_child(horizon)


func _build_stats_panel() -> void:
        var panel := Panel.new()
        panel.anchor_left = 1.0
        panel.anchor_right = 1.0
        panel.anchor_top = 0.0
        panel.anchor_bottom = 0.0
        panel.offset_left = -392
        panel.offset_right = -40
        panel.offset_top = 250
        panel.offset_bottom = 560
        panel.add_theme_stylebox_override("panel", _style(Color(0.03, 0.05, 0.08, 0.72), Color(0.18, 0.3, 0.4)))
        add_child(panel)

        var vbox := VBoxContainer.new()
        vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        vbox.offset_left = 18
        vbox.offset_top = 14
        vbox.offset_right = -18
        vbox.offset_bottom = -14
        vbox.add_theme_constant_override("separation", 8)
        panel.add_child(vbox)

        var title := _label("PILOT", 22, Color(1, 0.85, 0.6))
        vbox.add_child(title)

        var level_row := _row("LEVEL", "1")
        vbox.add_child(level_row[0])
        _level_value = level_row[1]

        var xp_row := HBoxContainer.new()
        xp_row.add_theme_constant_override("separation", 10)
        vbox.add_child(xp_row)
        xp_row.add_child(_label("XP", 13, DIM))
        _xp_bar = ProgressBar.new()
        _xp_bar.min_value = 0.0
        _xp_bar.max_value = 100.0
        _xp_bar.show_percentage = false
        _xp_bar.custom_minimum_size = Vector2(180, 12)
        _xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        var bg := _style(Color(0, 0, 0, 0.5), Color(0.1, 0.15, 0.2), 2)
        var fill := _style(ORANGE, ORANGE, 2)
        _xp_bar.add_theme_stylebox_override("background", bg)
        _xp_bar.add_theme_stylebox_override("fill", fill)
        xp_row.add_child(_xp_bar)

        var cash_row := _row("CREDITS", "$0")
        vbox.add_child(cash_row[0])
        _cash_value = cash_row[1]
        var kills_row := _row("KILLS", "0")
        vbox.add_child(kills_row[0])
        _kills_value = kills_row[1]
        var deaths_row := _row("DEATHS", "0")
        vbox.add_child(deaths_row[0])
        _deaths_value = deaths_row[1]
        var kd_row := _row("K / D", "0.00")
        vbox.add_child(kd_row[0])
        _kd_value = kd_row[1]
        var best_row := _row("BEST STREAK", "0")
        vbox.add_child(best_row[0])
        _best_value = best_row[1]
        var waves_row := _row("WAVES CLEARED", "0")
        vbox.add_child(waves_row[0])
        _waves_value = waves_row[1]


func _row(label_text: String, value_text: String) -> Array:
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 10)
        var l := _label(label_text, 13, DIM)
        l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(l)
        var v := _label(value_text, 13, TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
        row.add_child(v)
        return [row, v]


func _refresh_stats() -> void:
        if _level_value == null:
                return
        _level_value.text = str(GameState.level())
        _xp_bar.value = GameState.xp_progress() * 100.0
        _cash_value.text = "$%d" % GameState.currency
        _kills_value.text = str(GameState.stats.get("kills", 0))
        _deaths_value.text = str(GameState.stats.get("deaths", 0))
        _kd_value.text = "%.2f" % GameState.kd_ratio()
        _best_value.text = str(GameState.stats.get("best_streak", 0))
        _waves_value.text = str(GameState.stats.get("waves", 0))


func _fly() -> void:
        Sfx.play("uiclick", -8.0)
        get_tree().change_scene_to_file("res://scenes/practice.tscn")


func _hangar() -> void:
        Sfx.play("uiclick", -8.0)
        _open_menu = UpgradeMenuScript.new()
        _open_menu.closed.connect(_close_open_menu)
        add_child(_open_menu)


func _settings() -> void:
        Sfx.play("uiclick", -8.0)
        _open_menu = SettingsMenuScript.new()
        _open_menu.closed.connect(_close_open_menu)
        add_child(_open_menu)


func _close_open_menu() -> void:
        if _open_menu and is_instance_valid(_open_menu):
                _open_menu.queue_free()
        _open_menu = null


func _unhandled_input(event: InputEvent) -> void:
        if event.is_action_pressed("pause") and _open_menu != null:
                _close_open_menu()


func _quit() -> void:
        get_tree().quit()


func _button(text: String, callback: Callable) -> Button:
        var b := Button.new()
        b.text = text
        b.custom_minimum_size = Vector2(300, 46)
        b.add_theme_font_size_override("font_size", 18)
        var normal := _style(Color(0.06, 0.09, 0.14, 0.92), Color(0.22, 0.34, 0.44))
        var hover := _style(Color(0.85, 0.36, 0.1, 0.95), Color(1, 0.6, 0.2))
        b.add_theme_stylebox_override("normal", normal)
        b.add_theme_stylebox_override("hover", hover)
        b.add_theme_stylebox_override("pressed", hover)
        b.add_theme_color_override("font_color", TEXT)
        b.add_theme_color_override("font_hover_color", Color.WHITE)
        b.pressed.connect(callback)
        return b


func _style(bg: Color, border: Color, radius := 4) -> StyleBoxFlat:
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
