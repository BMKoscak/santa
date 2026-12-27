class_name InputConfig
extends RefCounted

const ACTION_DEADZONE: float = 0.2


static func ensure_actions() -> void:
	_ensure_action("move_forward", [
		_make_key(KEY_W),
		_make_key(KEY_UP),
		_make_joy_axis(JOY_AXIS_LEFT_Y, -1.0),
	])
	_ensure_action("move_back", [
		_make_key(KEY_S),
		_make_key(KEY_DOWN),
		_make_joy_axis(JOY_AXIS_LEFT_Y, 1.0),
	])
	_ensure_action("move_left", [
		_make_key(KEY_A),
		_make_key(KEY_LEFT),
		_make_joy_axis(JOY_AXIS_LEFT_X, -1.0),
	])
	_ensure_action("move_right", [
		_make_key(KEY_D),
		_make_key(KEY_RIGHT),
		_make_joy_axis(JOY_AXIS_LEFT_X, 1.0),
	])
	_ensure_action("light_attack", [
		_make_mouse_btn(MOUSE_BUTTON_LEFT),
		_make_key(KEY_J),
		_make_joy_btn(JOY_BUTTON_RIGHT_SHOULDER),
	])
	_ensure_action("heavy_attack", [
		_make_key(KEY_Q),
		_make_key(KEY_U),
		_make_joy_btn(JOY_BUTTON_Y),
		_make_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0),
	])
	_ensure_action("parry_guard", [
		_make_mouse_btn(MOUSE_BUTTON_RIGHT),
		_make_key(KEY_K),
		_make_joy_btn(JOY_BUTTON_LEFT_SHOULDER),
	])
	_ensure_action("dodge", [
		_make_key(KEY_SPACE),
		_make_joy_btn(JOY_BUTTON_B),
	])
	_ensure_action("weapon_art", [
		_make_key(KEY_F),
		_make_joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0),
	])
	_ensure_action("heal_flask", [
		_make_key(KEY_R),
		_make_joy_btn(JOY_BUTTON_X),
	])
	_ensure_action("lock_on", [
		_make_mouse_btn(MOUSE_BUTTON_MIDDLE),
		_make_key(KEY_TAB),
		_make_joy_btn(JOY_BUTTON_RIGHT_STICK),
	])
	_ensure_action("interact", [
		_make_key(KEY_E),
		_make_joy_btn(JOY_BUTTON_A),
	])
	_ensure_action("his_list", [
		_make_key(KEY_L),
		_make_joy_btn(JOY_BUTTON_DPAD_UP),
	])
	_ensure_action("toggle_practice", [
		_make_key(KEY_F1),
		_make_joy_btn(JOY_BUTTON_BACK),
	])
	_ensure_action("ui_cancel_mouse", [
		_make_key(KEY_ESCAPE),
	])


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
