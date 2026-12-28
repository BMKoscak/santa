class_name GameSettings
extends RefCounted

## Player options, kept in user://settings.cfg. Plain static state, so any script can read it.

const PATH := "user://settings.cfg"
const SPEEDS: Array[float] = [1.0, 0.9, 0.8, 0.7, 0.6]

static var layout: String = "standard" # a key of InputConfig.LAYOUTS
static var key_overrides: Dictionary = {} # layout -> { action: physical keycode }
static var camera_help: bool = false # auto lock-on, and the camera turns with the player
static var guard_toggle: bool = false # tap to raise the guard, tap again to lower it
static var game_speed: float = 1.0
static var shake: float = 1.0
static var volume: float = 1.0
static var mouse_speed: float = 1.0
static var fullscreen: bool = false


static func load_file() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	var saved_layout := str(cfg.get_value("controls", "layout", layout))
	if InputConfig.LAYOUTS.has(saved_layout):
		layout = saved_layout
	key_overrides = {}
	var saved_keys: Variant = cfg.get_value("controls", "keys", {})
	if saved_keys is Dictionary:
		for id: String in InputConfig.LAYOUTS:
			if not (saved_keys as Dictionary).get(id) is Dictionary:
				continue
			for action: String in InputConfig.LAYOUTS[id]:
				var code: Variant = saved_keys[id].get(action)
				if code is int:
					if not key_overrides.has(id):
						key_overrides[id] = {}
					key_overrides[id][action] = code
	camera_help = bool(cfg.get_value("controls", "camera_help", camera_help))
	guard_toggle = bool(cfg.get_value("controls", "guard_toggle", guard_toggle))
	mouse_speed = clampf(float(cfg.get_value("controls", "mouse_speed", mouse_speed)), 0.2, 3.0)
	game_speed = clampf(float(cfg.get_value("game", "speed", game_speed)), 0.6, 1.0)
	shake = clampf(float(cfg.get_value("game", "shake", shake)), 0.0, 1.0)
	volume = clampf(float(cfg.get_value("game", "volume", volume)), 0.0, 1.0)
	fullscreen = bool(cfg.get_value("game", "fullscreen", fullscreen))


static func save_file() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "layout", layout)
	cfg.set_value("controls", "keys", key_overrides)
	cfg.set_value("controls", "camera_help", camera_help)
	cfg.set_value("controls", "guard_toggle", guard_toggle)
	cfg.set_value("controls", "mouse_speed", mouse_speed)
	cfg.set_value("game", "speed", game_speed)
	cfg.set_value("game", "shake", shake)
	cfg.set_value("game", "volume", volume)
	cfg.set_value("game", "fullscreen", fullscreen)
	cfg.save(PATH)


static func set_layout(id: String) -> void:
	layout = id
	camera_help = id != "standard"
	InputConfig.apply_layout()


static func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(0, volume <= 0.0)


static func apply_window(window: Window) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var is_full := window.mode == Window.MODE_FULLSCREEN or window.mode == Window.MODE_EXCLUSIVE_FULLSCREEN
	if fullscreen != is_full:
		window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
