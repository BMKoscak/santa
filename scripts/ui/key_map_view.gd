class_name KeyMapView
extends Control

## Draws the current keyboard layout: the letter block, with the game's keys lit and named.

const ROWS: Array[Array] = [
	[KEY_TAB, KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y, KEY_U, KEY_I, KEY_O, KEY_P],
	[KEY_A, KEY_S, KEY_D, KEY_F, KEY_G, KEY_H, KEY_J, KEY_K, KEY_L, KEY_SEMICOLON],
	[KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B, KEY_N, KEY_M, KEY_COMMA, KEY_PERIOD, KEY_SLASH],
]
const INDENT: Array[float] = [0.0, 1.25, 1.75]
const GAP := 4.0
const GOLD := Color(0.945, 0.796, 0.455)
const FROST := Color(0.55, 0.78, 0.92)

var font: Font


func _init() -> void:
	custom_minimum_size = Vector2(700, 262)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if font == null:
		return
	var by_key := {}
	var keys := InputConfig.current_keys()
	for action: String in keys:
		by_key[keys[action]] = action
	var unit := size.x / 11.75
	for r in ROWS.size():
		for c in ROWS[r].size():
			var at := Vector2((INDENT[r] + c) * unit, r * (unit + GAP))
			_draw_key(Rect2(at, Vector2(unit - GAP, unit)), ROWS[r][c], by_key)
	_draw_key(Rect2(3.25 * unit, 3.0 * (unit + GAP), 5.0 * unit, unit * 0.8), KEY_SPACE, by_key)

	var others := PackedStringArray()
	for code: int in by_key: # whatever is left was not on the drawing
		others.append("%s  %s" % [InputConfig.key_name(code), InputConfig.ACTION_NAMES[by_key[code]]])
	draw_string(font, Vector2(8.5 * unit, 3.5 * (unit + GAP)), "     ".join(others), HORIZONTAL_ALIGNMENT_LEFT, 3.25 * unit, 14, GOLD)


func _draw_key(rect: Rect2, code: int, by_key: Dictionary) -> void:
	var action: String = by_key.get(code, "")
	by_key.erase(code)
	var tint := FROST if action.begins_with("move_") else GOLD
	var used := action != ""
	draw_rect(rect, Color(tint, 0.20) if used else Color(1, 1, 1, 0.035))
	draw_rect(rect, Color(tint, 0.85) if used else Color(1, 1, 1, 0.12), false, 1.0)
	var middle := rect.position.y + rect.size.y * (0.46 if used else 0.6)
	draw_string(font, Vector2(rect.position.x, middle), InputConfig.key_name(code), HORIZONTAL_ALIGNMENT_CENTER,
		rect.size.x, 18, Color(1, 1, 1, 0.95 if used else 0.28))
	if used:
		draw_string(font, Vector2(rect.position.x, rect.end.y - 9.0), InputConfig.ACTION_NAMES[action],
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, tint)
