extends Node
## Persistent pilot progression, upgrades, settings, stats and input actions.
## This is the single source of truth for anything that survives a session.

signal xp_changed
signal currency_changed
signal upgrades_changed
signal loadout_changed
signal settings_changed
signal stats_changed
signal level_up(new_level: int, old_level: int)

const SAVE_PATH := "user://storm_save.json"
const MAX_UPGRADE_LEVEL := 5

## Tests point this at a scratch file so they never touch the player's save.
var save_path := SAVE_PATH

const UPGRADE_DEFS := {
        "speed": {
                "name": "ENGINE",
                "desc": "Afterburner and top speed",
                "per_level": "+8% top speed",
                "costs": [250, 500, 800, 1150, 1550],
        },
        "turning": {
                "name": "CONTROL",
                "desc": "Pitch and roll authority",
                "per_level": "+10% turn rate",
                "costs": [250, 500, 800, 1150, 1550],
        },
        "armor": {
                "name": "ARMOR",
                "desc": "Hull plating",
                "per_level": "+12% hull",
                "costs": [250, 500, 800, 1150, 1550],
        },
        "fire_rate": {
                "name": "GUNS",
                "desc": "Cannon cyclic rate",
                "per_level": "+10% fire rate",
                "costs": [250, 500, 800, 1150, 1550],
        },
        "payload": {
                "name": "PAYLOAD",
                "desc": "Missile rack capacity",
                "per_level": "+1 missile",
                "costs": [250, 500, 800, 1150, 1550],
        },
}

const STREAK_DEFS := {
        "shield": {"name": "SHIELD", "req": 3, "desc": "8 s damage shield"},
        "turret": {"name": "TURRET", "req": 4, "desc": "10 s auto turret"},
        "stealth": {"name": "STEALTH", "req": 5, "desc": "8 s untargetable"},
        "jammer": {"name": "JAMMER", "req": 6, "desc": "10 s missile jam"},
        "storm": {"name": "STORM", "req": 7, "desc": "Lightning strike"},
}

var xp := 0
var currency := 0
var upgrades := {"speed": 0, "turning": 0, "armor": 0, "fire_rate": 0, "payload": 0}
var stats := {
        "kills": 0,
        "deaths": 0,
        "best_streak": 0,
        "matches": 0,
        "shots": 0,
        "hits": 0,
        "waves": 0,
        "currency_earned": 0,
}
var loadout := ["shield", "turret"]
var settings := {
        "sensitivity": 1.0,
        "invert_y": false,
        "auto_level": true,  # flight assist: wings settle level when the stick is centred
        "stick_auto_center": false,  # mouse stick re-centres when the mouse stops moving
        "volume": 0.8,
        "fullscreen": false,
}


func _init() -> void:
        _register_inputs()
        _load()


func _ready() -> void:
        apply_settings()


# ---------------------------------------------------------------- progression

func level() -> int:
        var lvl := 1
        var remaining := xp
        while remaining >= xp_for_level(lvl) and lvl < 99:
                remaining -= xp_for_level(lvl)
                lvl += 1
        return lvl


func xp_for_level(lvl: int) -> int:
        return 350 + 150 * (lvl - 1)


func xp_into_level() -> int:
        var total := 0
        for i in range(1, level()):
                total += xp_for_level(i)
        return xp - total


func xp_progress() -> float:
        return clampf(float(xp_into_level()) / float(xp_for_level(level())), 0.0, 1.0)


func add_xp(amount: int) -> void:
        if amount <= 0:
                return
        var old := level()
        xp += amount
        xp_changed.emit()
        var new := level()
        if new > old:
                level_up.emit(new, old)


func add_currency(amount: int) -> void:
        currency += amount
        stats["currency_earned"] = int(stats["currency_earned"]) + maxi(amount, 0)
        currency_changed.emit()
        stats_changed.emit()
        _save()


func start_match() -> void:
        stats["matches"] = int(stats["matches"]) + 1
        stats_changed.emit()
        _save()


func record_kill(xp_gain: int, cash: int, streak: int) -> void:
        stats["kills"] = int(stats["kills"]) + 1
        if streak > int(stats["best_streak"]):
                stats["best_streak"] = streak
        add_xp(xp_gain)
        currency += cash
        stats["currency_earned"] = int(stats["currency_earned"]) + cash
        currency_changed.emit()
        stats_changed.emit()
        _save()


func record_death() -> void:
        stats["deaths"] = int(stats["deaths"]) + 1
        stats_changed.emit()
        _save()


func record_shot() -> void:
        stats["shots"] = int(stats["shots"]) + 1


func record_hit() -> void:
        stats["hits"] = int(stats["hits"]) + 1


func record_wave() -> void:
        stats["waves"] = int(stats["waves"]) + 1
        stats_changed.emit()
        _save()


func kd_ratio() -> float:
        var deaths := int(stats["deaths"])
        if deaths == 0:
                return float(stats["kills"])
        return float(stats["kills"]) / float(deaths)


# ------------------------------------------------------------------- upgrades

func upgrade_level(id: String) -> int:
        return int(upgrades.get(id, 0))


func upgrade_cost(id: String) -> int:
        if not UPGRADE_DEFS.has(id):
                return -1
        var lvl := upgrade_level(id)
        if lvl >= MAX_UPGRADE_LEVEL:
                return -1
        return int(UPGRADE_DEFS[id]["costs"][lvl])


func can_buy(id: String) -> bool:
        var cost := upgrade_cost(id)
        return cost >= 0 and currency >= cost


func buy_upgrade(id: String) -> bool:
        if not can_buy(id):
                return false
        currency -= upgrade_cost(id)
        upgrades[id] = upgrade_level(id) + 1
        currency_changed.emit()
        upgrades_changed.emit()
        _save()
        return true


func max_speed() -> float:
        return 220.0 * (1.0 + 0.08 * upgrade_level("speed"))


func turn_mult() -> float:
        return 1.0 + 0.10 * upgrade_level("turning")


func max_hull() -> float:
        return 100.0 * (1.0 + 0.12 * upgrade_level("armor"))


func fire_interval() -> float:
        return 0.09 / (1.0 + 0.10 * upgrade_level("fire_rate"))


func missile_capacity() -> int:
        return 6 + upgrade_level("payload")


# -------------------------------------------------------------------- loadout

func set_loadout_slot(slot: int, id: String) -> void:
        if slot < 0 or slot > 1:
                return
        if not STREAK_DEFS.has(id):
                return
        if str(loadout[1 - slot]) == id:
                return
        loadout[slot] = id
        loadout_changed.emit()
        _save()


func cycle_loadout_slot(slot: int) -> void:
        if slot < 0 or slot > 1:
                return
        var keys := STREAK_DEFS.keys()
        var current := str(loadout[slot])
        var start := keys.find(current)
        for i in range(1, keys.size() + 1):
                var candidate := str(keys[(start + i) % keys.size()])
                if candidate != str(loadout[1 - slot]):
                        set_loadout_slot(slot, candidate)
                        return


# -------------------------------------------------------------------- settings

func set_setting(key: String, value) -> void:
        if not settings.has(key):
                return
        settings[key] = value
        settings_changed.emit()
        apply_settings()
        _save()


func apply_settings() -> void:
        var vol := clampf(float(settings.get("volume", 0.8)), 0.0, 1.0)
        AudioServer.set_bus_volume_db(0, linear_to_db(maxf(vol, 0.0001)))
        if settings.get("fullscreen", false):
                if DisplayServer.get_name() != "headless":
                        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
        else:
                if DisplayServer.get_name() != "headless":
                        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


# ------------------------------------------------------------------------ save

func _save() -> void:
        var data := {
                "version": 1,
                "xp": xp,
                "currency": currency,
                "upgrades": upgrades,
                "stats": stats,
                "loadout": loadout,
                "settings": settings,
        }
        var f := FileAccess.open(save_path, FileAccess.WRITE)
        if f == null:
                return
        f.store_string(JSON.stringify(data, "  "))
        f.close()


func _load() -> void:
        if not FileAccess.file_exists(save_path):
                return
        var f := FileAccess.open(save_path, FileAccess.READ)
        if f == null:
                return
        var parsed = JSON.parse_string(f.get_as_text())
        f.close()
        if typeof(parsed) != TYPE_DICTIONARY:
                return
        xp = int(parsed.get("xp", 0))
        currency = int(parsed.get("currency", 0))
        var u = parsed.get("upgrades", {})
        if typeof(u) == TYPE_DICTIONARY:
                for k in upgrades.keys():
                        upgrades[k] = clampi(int(u.get(k, 0)), 0, MAX_UPGRADE_LEVEL)
        var s = parsed.get("stats", {})
        if typeof(s) == TYPE_DICTIONARY:
                for k in stats.keys():
                        stats[k] = int(s.get(k, 0))
        var lo = parsed.get("loadout", [])
        if typeof(lo) == TYPE_ARRAY and lo.size() == 2:
                if STREAK_DEFS.has(lo[0]) and STREAK_DEFS.has(lo[1]) and str(lo[0]) != str(lo[1]):
                        loadout = [str(lo[0]), str(lo[1])]
        var st = parsed.get("settings", {})
        if typeof(st) == TYPE_DICTIONARY:
                for k in settings.keys():
                        if st.has(k):
                                settings[k] = st[k]


func reset_save() -> void:
        xp = 0
        currency = 0
        upgrades = {"speed": 0, "turning": 0, "armor": 0, "fire_rate": 0, "payload": 0}
        stats = {
                "kills": 0,
                "deaths": 0,
                "best_streak": 0,
                "matches": 0,
                "shots": 0,
                "hits": 0,
                "waves": 0,
                "currency_earned": 0,
        }
        loadout = ["shield", "turret"]
        if FileAccess.file_exists(save_path):
                DirAccess.remove_absolute(save_path)
        xp_changed.emit()
        currency_changed.emit()
        upgrades_changed.emit()
        loadout_changed.emit()
        stats_changed.emit()
        _save()


# ----------------------------------------------------------------------- input

func _register_inputs() -> void:
        _action_key("throttle_up", KEY_SHIFT)
        _action_key("throttle_down", KEY_X)
        _action_key("roll_left", KEY_A)
        _action_key("roll_left", KEY_LEFT)
        _action_key("roll_right", KEY_D)
        _action_key("roll_right", KEY_RIGHT)
        _action_key("pitch_up", KEY_W)
        _action_key("pitch_up", KEY_UP)
        _action_key("pitch_down", KEY_S)
        _action_key("pitch_down", KEY_DOWN)
        _action_key("yaw_left", KEY_Q)
        _action_key("yaw_right", KEY_E)
        _action_key("fire_cannon_key", KEY_F)
        _action_key("fire_missile_key", KEY_M)
        _action_key("snap_roll_key", KEY_R)
        _action_key("look_around", KEY_C)
        _action_key("change_view", KEY_C)
        # Space is the primary missile-evasion snap roll; R remains an alternate.
        _action_key("snap_roll", KEY_SPACE)
        _action_key("snap_roll", KEY_R)
        _action_key("streak_1", KEY_1)
        _action_key("streak_2", KEY_2)
        _action_key("pause", KEY_ESCAPE)
        _action_mouse("fire_cannon", MOUSE_BUTTON_LEFT)
        _action_mouse("fire_missile", MOUSE_BUTTON_RIGHT)
        _action_mouse("snap_roll", MOUSE_BUTTON_MIDDLE)


func _action_key(action: String, key: Key) -> void:
        if not InputMap.has_action(action):
                InputMap.add_action(action, 0.2)
        var ev := InputEventKey.new()
        ev.physical_keycode = key
        InputMap.action_add_event(action, ev)


func _action_mouse(action: String, button: MouseButton) -> void:
        if not InputMap.has_action(action):
                InputMap.add_action(action, 0.2)
        var ev := InputEventMouseButton.new()
        ev.button_index = button
        InputMap.action_add_event(action, ev)
