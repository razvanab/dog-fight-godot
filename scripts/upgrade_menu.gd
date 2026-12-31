extends Control
## Hangar / upgrade screen. Works both on the main menu and over the pause menu.

signal closed

const ORANGE := Color(1.0, 0.55, 0.1)
const TEXT := Color(0.88, 0.93, 1.0)
const DIM := Color(0.55, 0.65, 0.75)

var _cards := {}
var _currency_label: Label
var _loadout_buttons: Array[Button] = []


func _ready() -> void:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        process_mode = Node.PROCESS_MODE_ALWAYS
        _build()
        GameState.currency_changed.connect(_refresh)
        GameState.upgrades_changed.connect(_refresh)
        GameState.loadout_changed.connect(_refresh)
        _refresh()


func _build() -> void:
        var dim := ColorRect.new()
        dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        dim.color = Color(0.0, 0.0, 0.0, 0.72)
        add_child(dim)

        var centre := CenterContainer.new()
        centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        add_child(centre)

        var panel := Panel.new()
        panel.custom_minimum_size = Vector2(860, 650)
        panel.add_theme_stylebox_override("panel", _style(Color(0.04, 0.06, 0.1, 0.98), Color(0.25, 0.4, 0.5), 6))
        centre.add_child(panel)

        var vbox := VBoxContainer.new()
        vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        vbox.offset_left = 26
        vbox.offset_top = 18
        vbox.offset_right = -26
        vbox.offset_bottom = -18
        vbox.add_theme_constant_override("separation", 8)
        panel.add_child(vbox)

        var title := _label("HANGAR", 32, Color(1, 0.85, 0.6))
        title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        vbox.add_child(title)

        var subtitle := _label("Permanent upgrades. Credits are earned from kills and cleared waves.", 12, DIM)
        subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        vbox.add_child(subtitle)

        _currency_label = _label("$0", 22, Color(0.55, 1.0, 0.6))
        _currency_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        vbox.add_child(_currency_label)

        var grid := GridContainer.new()
        grid.columns = 2
        grid.add_theme_constant_override("h_separation", 12)
        grid.add_theme_constant_override("v_separation", 10)
        vbox.add_child(grid)
        for id in GameState.UPGRADE_DEFS.keys():
                var card := _make_card(str(id))
                grid.add_child(card)

        var loadout_title := _label("KILL STREAK LOADOUT  (keys 1 and 2)", 13, ORANGE)
        vbox.add_child(loadout_title)
        var loadout_row := HBoxContainer.new()
        loadout_row.add_theme_constant_override("separation", 12)
        vbox.add_child(loadout_row)
        for slot in 2:
                var b := Button.new()
                b.custom_minimum_size = Vector2(330, 40)
                b.add_theme_font_size_override("font_size", 14)
                b.pressed.connect(func() -> void:
                        GameState.cycle_loadout_slot(slot)
                        Sfx.play("uiclick", -8.0))
                _loadout_buttons.append(b)
                loadout_row.add_child(b)

        var streak_info := _label("SHIELD 3   TURRET 4   STEALTH 5   JAMMER 6   STORM 7", 11, DIM)
        streak_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        vbox.add_child(streak_info)

        var close := Button.new()
        close.text = "CLOSE"
        close.custom_minimum_size = Vector2(220, 42)
        close.add_theme_font_size_override("font_size", 16)
        close.pressed.connect(func() -> void:
                Sfx.play("uiclick", -8.0)
                closed.emit())
        vbox.add_child(close)


func _make_card(id: String) -> Panel:
        var def: Dictionary = GameState.UPGRADE_DEFS[id]
        var panel := Panel.new()
        panel.custom_minimum_size = Vector2(396, 118)
        panel.add_theme_stylebox_override("panel", _style(Color(0.05, 0.08, 0.12, 0.95), Color(0.16, 0.26, 0.34)))

        var v := VBoxContainer.new()
        v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        v.offset_left = 10
        v.offset_top = 7
        v.offset_right = -10
        v.offset_bottom = -7
        v.add_theme_constant_override("separation", 3)
        panel.add_child(v)

        var top := HBoxContainer.new()
        v.add_child(top)
        var name_label := _label(str(def["name"]), 15, ORANGE)
        name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        top.add_child(name_label)
        var lvl_label := _label("LVL 0", 12, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
        top.add_child(lvl_label)

        v.add_child(_label(str(def["desc"]) + "  -  " + str(def["per_level"]), 11, DIM))

        var pips := HBoxContainer.new()
        pips.add_theme_constant_override("separation", 4)
        v.add_child(pips)
        for i in GameState.MAX_UPGRADE_LEVEL:
                var pip := ColorRect.new()
                pip.custom_minimum_size = Vector2(46, 7)
                pip.color = Color(0.2, 0.26, 0.32)
                pips.add_child(pip)

        var bottom := HBoxContainer.new()
        v.add_child(bottom)
        var cost := _label("$0", 13, Color(0.55, 1.0, 0.6))
        cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        bottom.add_child(cost)
        var buy := Button.new()
        buy.text = "BUY"
        buy.custom_minimum_size = Vector2(92, 30)
        buy.add_theme_font_size_override("font_size", 13)
        buy.add_theme_stylebox_override("normal", _style(Color(0.07, 0.1, 0.15, 0.96), Color(0.2, 0.3, 0.4)))
        buy.add_theme_stylebox_override("hover", _style(Color(0.85, 0.36, 0.1, 0.96), Color(1, 0.6, 0.2)))
        buy.add_theme_stylebox_override("pressed", _style(Color(0.85, 0.36, 0.1, 0.96), Color(1, 0.6, 0.2)))
        buy.add_theme_color_override("font_color", TEXT)
        buy.add_theme_color_override("font_hover_color", Color.WHITE)
        buy.pressed.connect(func() -> void:
                if GameState.buy_upgrade(id):
                        Sfx.play("uiclick", -6.0)
                _refresh())
        bottom.add_child(buy)

        _cards[id] = {"lvl": lvl_label, "pips": pips, "cost": cost, "buy": buy}
        return panel


func _refresh() -> void:
        if _currency_label == null:
                return
        _currency_label.text = "$%d" % GameState.currency
        for id in _cards:
                var card: Dictionary = _cards[id]
                var lvl := GameState.upgrade_level(str(id))
                var lvl_label: Label = card["lvl"]
                lvl_label.text = "LVL %d" % lvl
                var pips: HBoxContainer = card["pips"]
                for i in pips.get_child_count():
                        var pip := pips.get_child(i) as ColorRect
                        pip.color = ORANGE if i < lvl else Color(0.2, 0.26, 0.32)
                var cost := GameState.upgrade_cost(str(id))
                var cost_label: Label = card["cost"]
                var buy: Button = card["buy"]
                if cost < 0:
                        cost_label.text = "MAX"
                        buy.text = "MAX"
                        buy.disabled = true
                else:
                        cost_label.text = "$%d" % cost
                        buy.text = "BUY"
                        buy.disabled = not GameState.can_buy(str(id))
        for slot in _loadout_buttons.size():
                var id := str(GameState.loadout[slot])
                var def: Dictionary = GameState.STREAK_DEFS.get(id, {})
                _loadout_buttons[slot].text = "SLOT %d: %s  (%d kills)" % [slot + 1, str(def.get("name", "--")), int(def.get("req", 0))]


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
