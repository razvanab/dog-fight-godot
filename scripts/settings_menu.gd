extends Control
## Settings screen: mouse sensitivity, invert pitch, flight assist, volume, fullscreen, reset.

signal closed

const ORANGE := Color(1.0, 0.55, 0.1)
const TEXT := Color(0.88, 0.93, 1.0)
const DIM := Color(0.55, 0.65, 0.75)

var _sens_value: Label
var _vol_value: Label
var _reset_button: Button
var _reset_armed := false
var _reset_timer := 0.0


func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        process_mode = Node.PROCESS_MODE_ALWAYS
        _build()
        GameState.settings_changed.connect(_sync_labels)
        _sync_labels()


func _process(delta: float) -> void:
        if _reset_armed:
                _reset_timer -= delta
                if _reset_timer <= 0.0:
                        _reset_armed = false
                        _reset_button.text = "RESET PILOT PROGRESS"


func _build() -> void:
        var dim := ColorRect.new()
        dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        dim.color = Color(0.0, 0.0, 0.0, 0.72)
        add_child(dim)

        var centre := CenterContainer.new()
        centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        add_child(centre)

        var panel := Panel.new()
        panel.custom_minimum_size = Vector2(560, 500)
        panel.add_theme_stylebox_override("panel", _style(Color(0.04, 0.06, 0.1, 0.98), Color(0.25, 0.4, 0.5), 6))
        centre.add_child(panel)

        var vbox := VBoxContainer.new()
        vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        vbox.offset_left = 34
        vbox.offset_top = 24
        vbox.offset_right = -34
        vbox.offset_bottom = -24
        vbox.add_theme_constant_override("separation", 14)
        panel.add_child(vbox)

        var title := _label("SETTINGS", 30, Color(1, 0.85, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
        vbox.add_child(title)

        var sens_row := HBoxContainer.new()
        sens_row.add_theme_constant_override("separation", 12)
        vbox.add_child(sens_row)
        sens_row.add_child(_label("MOUSE SENSITIVITY", 14, TEXT))
        var sens := HSlider.new()
        sens.min_value = 0.05
        sens.max_value = 2.0
        sens.step = 0.05
        sens.value = float(GameState.settings.get("sensitivity", 1.0))
        sens.custom_minimum_size = Vector2(200, 24)
        sens.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        sens.value_changed.connect(func(v: float) -> void:
                GameState.set_setting("sensitivity", v)
                _sync_labels())
        sens_row.add_child(sens)
        _sens_value = _label("1.00", 14, ORANGE)
        sens_row.add_child(_sens_value)

        var invert := CheckBox.new()
        invert.text = "Invert mouse pitch"
        invert.add_theme_font_size_override("font_size", 14)
        invert.button_pressed = bool(GameState.settings.get("invert_y", false))
        invert.toggled.connect(func(on: bool) -> void: GameState.set_setting("invert_y", on))
        vbox.add_child(invert)

        var auto_level := CheckBox.new()
        auto_level.text = "Flight assist: wings level out when you let go"
        auto_level.add_theme_font_size_override("font_size", 14)
        auto_level.button_pressed = bool(GameState.settings.get("auto_level", true))
        auto_level.toggled.connect(func(on: bool) -> void: GameState.set_setting("auto_level", on))
        vbox.add_child(auto_level)

        var auto_center := CheckBox.new()
        auto_center.text = "Mouse stick re-centres when the mouse stops"
        auto_center.add_theme_font_size_override("font_size", 14)
        auto_center.button_pressed = bool(GameState.settings.get("stick_auto_center", false))
        auto_center.toggled.connect(func(on: bool) -> void: GameState.set_setting("stick_auto_center", on))
        vbox.add_child(auto_center)

        var vol_row := HBoxContainer.new()
        vol_row.add_theme_constant_override("separation", 12)
        vbox.add_child(vol_row)
        vol_row.add_child(_label("MASTER VOLUME", 14, TEXT))
        var vol := HSlider.new()
        vol.min_value = 0.0
        vol.max_value = 1.0
        vol.step = 0.05
        vol.value = float(GameState.settings.get("volume", 0.8))
        vol.custom_minimum_size = Vector2(200, 24)
        vol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        vol.value_changed.connect(func(v: float) -> void:
                GameState.set_setting("volume", v)
                _sync_labels())
        vol_row.add_child(vol)
        _vol_value = _label("80%", 14, ORANGE)
        vol_row.add_child(_vol_value)

        var fullscreen := CheckBox.new()
        fullscreen.text = "Fullscreen"
        fullscreen.add_theme_font_size_override("font_size", 14)
        fullscreen.button_pressed = bool(GameState.settings.get("fullscreen", false))
        fullscreen.toggled.connect(func(on: bool) -> void: GameState.set_setting("fullscreen", on))
        vbox.add_child(fullscreen)

        var spacer := Control.new()
        spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
        vbox.add_child(spacer)

        _reset_button = Button.new()
        _reset_button.text = "RESET PILOT PROGRESS"
        _reset_button.custom_minimum_size = Vector2(320, 40)
        _reset_button.add_theme_font_size_override("font_size", 14)
        _reset_button.pressed.connect(_on_reset_pressed)
        vbox.add_child(_reset_button)

        var close := Button.new()
        close.text = "CLOSE"
        close.custom_minimum_size = Vector2(220, 42)
        close.add_theme_font_size_override("font_size", 16)
        close.pressed.connect(func() -> void:
                Sfx.play("uiclick", -8.0)
                closed.emit())
        vbox.add_child(close)


func _on_reset_pressed() -> void:
        if not _reset_armed:
                _reset_armed = true
                _reset_timer = 3.0
                _reset_button.text = "PRESS AGAIN TO CONFIRM"
                Sfx.play("uiclick", -8.0)
                return
        GameState.reset_save()
        _reset_armed = false
        _reset_button.text = "PROGRESS RESET"
        Sfx.play("levelup", -6.0)


func _sync_labels() -> void:
        if _sens_value == null:
                return
        _sens_value.text = "%.2f" % float(GameState.settings.get("sensitivity", 1.0))
        _vol_value.text = "%d%%" % int(round(float(GameState.settings.get("volume", 0.8)) * 100.0))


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
