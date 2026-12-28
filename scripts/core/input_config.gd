class_name InputConfig
extends RefCounted

## Every input the game listens to. Gamepad and mouse bindings are fixed; the keyboard comes from
## one of three layouts. The one-handed ones need no mouse and never two action keys at once.
## Keys are physical positions, so the hand shape holds on QWERTZ and AZERTY keyboards too.

const ACTION_DEADZONE: float = 0.2

const LAYOUT_NAMES := {
	"standard": "Keyboard and mouse",
	"left_hand": "Left hand only",
	"right_hand": "Right hand only",
}

const LAYOUTS := {
	"standard": {
		"move_forward": KEY_W, "move_left": KEY_A, "move_back": KEY_S, "move_right": KEY_D,
		"light_attack": KEY_J, "heavy_attack": KEY_Q, "parry_guard": KEY_K, "dodge": KEY_SPACE,
		"weapon_art": KEY_F, "heal_flask": KEY_R, "lock_on": KEY_TAB, "interact": KEY_E,
		"his_list": KEY_L, "pause_menu": KEY_ESCAPE,
	},
	"left_hand": {
		"move_forward": KEY_W, "move_left": KEY_A, "move_back": KEY_S, "move_right": KEY_D,
		"light_attack": KEY_E, "heavy_attack": KEY_Q, "parry_guard": KEY_F, "dodge": KEY_SPACE,
		"weapon_art": KEY_C, "heal_flask": KEY_R, "lock_on": KEY_TAB, "interact": KEY_X,
		"his_list": KEY_Z, "pause_menu": KEY_ESCAPE,
	},
	"right_hand": {
		"move_forward": KEY_I, "move_left": KEY_J, "move_back": KEY_K, "move_right": KEY_L,
		"light_attack": KEY_U, "heavy_attack": KEY_O, "parry_guard": KEY_H, "dodge": KEY_SPACE,
		"weapon_art": KEY_N, "heal_flask": KEY_Y, "lock_on": KEY_P, "interact": KEY_M,
		"his_list": KEY_COMMA, "pause_menu": KEY_BACKSPACE,
	},
}

## Second keys of the standard layout, dropped when the player gives the key another job.
const STANDARD_EXTRAS := {
	"move_forward": KEY_UP, "move_left": KEY_LEFT, "move_back": KEY_DOWN, "move_right": KEY_RIGHT,
	"heavy_attack": KEY_U,
}

const ACTION_NAMES := {
	"move_forward": "Forward", "move_left": "Left", "move_back": "Back", "move_right": "Right",
	"light_attack": "Attack", "heavy_attack": "Heavy", "parry_guard": "Parry", "dodge": "Dodge",
	"weapon_art": "Art", "heal_flask": "Flask", "lock_on": "Lock on", "interact": "Interact",
	"his_list": "His List", "pause_menu": "Menu",
}


static func ensure_actions() -> void:
	_ensure_action("move_forward", [_make_joy_axis(JOY_AXIS_LEFT_Y, -1.0)])
	_ensure_action("move_back", [_make_joy_axis(JOY_AXIS_LEFT_Y, 1.0)])
	_ensure_action("move_left", [_make_joy_axis(JOY_AXIS_LEFT_X, -1.0)])
	_ensure_action("move_right", [_make_joy_axis(JOY_AXIS_LEFT_X, 1.0)])
	_ensure_action("light_attack", [_make_mouse_btn(MOUSE_BUTTON_LEFT), _make_joy_btn(JOY_BUTTON_RIGHT_SHOULDER)])
	_ensure_action("heavy_attack", [_make_joy_btn(JOY_BUTTON_Y), _make_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_ensure_action("parry_guard", [_make_mouse_btn(MOUSE_BUTTON_RIGHT), _make_joy_btn(JOY_BUTTON_LEFT_SHOULDER)])
	_ensure_action("dodge", [_make_joy_btn(JOY_BUTTON_B)])
	_ensure_action("weapon_art", [_make_joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	_ensure_action("heal_flask", [_make_joy_btn(JOY_BUTTON_X)])
	_ensure_action("lock_on", [_make_mouse_btn(MOUSE_BUTTON_MIDDLE), _make_joy_btn(JOY_BUTTON_RIGHT_STICK)])
	_ensure_action("interact", [_make_joy_btn(JOY_BUTTON_A)])
	_ensure_action("his_list", [_make_joy_btn(JOY_BUTTON_DPAD_UP)])
	_ensure_action("toggle_practice", [_make_key(KEY_F1), _make_joy_btn(JOY_BUTTON_BACK)])
	_ensure_action("pause_menu", [_make_joy_btn(JOY_BUTTON_START)])
	apply_layout()


## Swaps the keyboard half of every action to the chosen layout.
static func apply_layout() -> void:
	var keys := current_keys()
	for action: String in keys:
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				InputMap.action_erase_event(action, ev)
		InputMap.action_add_event(action, _make_physical_key(keys[action]))
		Input.action_release(action)
	if GameSettings.layout == "standard":
		for action: String in STANDARD_EXTRAS:
			if not keys.values().has(STANDARD_EXTRAS[action]):
				InputMap.action_add_event(action, _make_physical_key(STANDARD_EXTRAS[action]))
	# Escape opens the menu in every layout, unless it was given another job.
	if not keys.values().has(KEY_ESCAPE):
		InputMap.action_add_event("pause_menu", _make_physical_key(KEY_ESCAPE))


static func current_keys() -> Dictionary:
	var keys: Dictionary = (LAYOUTS[GameSettings.layout] as Dictionary).duplicate()
	keys.merge(GameSettings.key_overrides.get(GameSettings.layout, {}), true)
	return keys


## Gives an action a new key. If another action had it, the two swap, so nothing is left without one.
static func rebind(action: String, code: int) -> void:
	var keys := current_keys()
	var old: int = keys[action]
	for other: String in keys:
		if other != action and keys[other] == code:
			keys[other] = old
	keys[action] = code
	GameSettings.key_overrides[GameSettings.layout] = keys
	apply_layout()


static func is_one_handed() -> bool:
	return GameSettings.layout != "standard"


static func key_name(code: int) -> String:
	var shown := code
	if DisplayServer.get_name() != "headless":
		shown = DisplayServer.keyboard_get_keycode_from_physical(code as Key)
	match shown:
		KEY_ESCAPE: return "Esc"
		KEY_COMMA: return ","
		KEY_PERIOD: return "."
		KEY_SEMICOLON: return ";"
		KEY_SLASH: return "/"
		KEY_MINUS: return "-"
		KEY_APOSTROPHE: return "'"
		KEY_BRACKETLEFT: return "["
		KEY_BRACKETRIGHT: return "]"
	if shown > 127 and shown < 0x3000: # letters such as Č, which the engine reports in lower case
		return String.chr(shown).to_upper()
	return OS.get_keycode_string(shown)


static func action_key(action: String) -> String:
	return key_name(current_keys()[action])


## Prompts are written with the standard keys; this shows the ones the player really has.
static func localise_prompt(text: String) -> String:
	text = text.replace("[E]", "[%s]" % action_key("interact"))
	if is_one_handed():
		text = text.replace("[LMB]", "[%s]" % action_key("light_attack"))
	return text


static func legend() -> String:
	var one := is_one_handed()
	var move := ""
	for action: String in ["move_forward", "move_left", "move_back", "move_right"]:
		move += action_key(action)
	var parts := PackedStringArray([move + " Move"])
	parts.append(("%s Attack" % action_key("light_attack")) if one else "LMB Attack")
	parts.append("%s Heavy" % action_key("heavy_attack"))
	parts.append(("%s Parry" % action_key("parry_guard")) if one else "RMB Parry")
	for pair: Array in [["dodge", "Dodge"], ["weapon_art", "Art"], ["heal_flask", "Flask"],
			["lock_on", "Lock on"], ["his_list", "His List"], ["pause_menu", "Menu"]]:
		parts.append("%s %s" % [action_key(pair[0]), pair[1]])
	return "    ".join(parts)


static func _ensure_action(action_name: String, events: Array) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, ACTION_DEADZONE)
	var existing: Array[InputEvent] = InputMap.action_get_events(action_name)
	for ev in events:
		if not _has_equivalent_event(existing, ev):
			InputMap.action_add_event(action_name, ev)


static func _has_equivalent_event(existing: Array[InputEvent], candidate: InputEvent) -> bool:
	for ev in existing:
		if ev.get_class() != candidate.get_class():
			continue
		if candidate is InputEventKey and ev is InputEventKey:
			var ek := ev as InputEventKey
			var ck := candidate as InputEventKey
			if ek.keycode == ck.keycode and ck.keycode != KEY_NONE:
				return true
			if ek.physical_keycode == ck.physical_keycode and ck.physical_keycode != KEY_NONE:
				return true
		elif candidate is InputEventMouseButton and ev is InputEventMouseButton:
			if (ev as InputEventMouseButton).button_index == (candidate as InputEventMouseButton).button_index:
				return true
		elif candidate is InputEventJoypadButton and ev is InputEventJoypadButton:
			if (ev as InputEventJoypadButton).button_index == (candidate as InputEventJoypadButton).button_index:
				return true
		elif candidate is InputEventJoypadMotion and ev is InputEventJoypadMotion:
			var em := ev as InputEventJoypadMotion
			var cm := candidate as InputEventJoypadMotion
			if em.axis == cm.axis and signf(em.axis_value) == signf(cm.axis_value):
				return true
	return false


static func _make_key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	return ev


static func _make_physical_key(code: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code as Key
	return ev


static func _make_mouse_btn(idx: MouseButton) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = idx
	return ev


static func _make_joy_btn(idx: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = idx
	return ev


static func _make_joy_axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	return ev
