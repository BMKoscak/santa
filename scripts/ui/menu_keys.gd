class_name MenuKeys
extends RefCounted

## Lets the player's own move and attack keys drive a menu, beside Godot's arrows, Enter and Space.


## Returns true if the event was used. `change` gets (focused Button, -1 or +1) for left and right.
static func handle(event: InputEvent, viewport: Viewport, change := Callable()) -> bool:
	if not (event is InputEventKey or event is InputEventJoypadButton) or not event.is_pressed():
		return false
	var focused := viewport.gui_get_focus_owner()
	if focused == null:
		return false
	for pair: Array in [["ui_left", "move_left", -1], ["ui_right", "move_right", 1]]:
		if event.is_action_pressed(pair[0], true) or event.is_action_pressed(pair[1], true):
			if change.is_valid():
				change.call(focused as Button, pair[2])
			return true
	for pair: Array in [["ui_up", "move_forward", true], ["ui_down", "move_back", false]]:
		if event.is_action_pressed(pair[0], true) or event.is_action_pressed(pair[1], true):
			var next := focused.find_prev_valid_focus() if pair[2] else focused.find_next_valid_focus()
			if next != null:
				next.grab_focus()
			return true
	if event is InputEventKey and event.is_action_pressed("light_attack") and focused is Button:
		var button := focused as Button
		if button.toggle_mode:
			button.button_pressed = not button.button_pressed
		else:
			button.pressed.emit()
		return true
	return false
