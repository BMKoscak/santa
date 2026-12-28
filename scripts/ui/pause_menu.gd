class_name PauseMenu
extends CanvasLayer

## Pause and options. Everything works from either one-handed layout: the move keys walk the list
## and change values, Space (or the attack key) chooses, the menu key goes back.

const GOLD := Color(0.722, 0.596, 0.353)
const GOLD_BRIGHT := Color(0.945, 0.796, 0.455)
const TEXT := Color(0.93, 0.91, 0.86)
const MUTED := Color(0.72, 0.70, 0.66)
const LAYOUT_HELP := {
	"standard": "Move and fight with both hands. The mouse turns the camera.",
	"left_hand": "Everything sits under the left hand. No mouse, and no two action keys at once.",
	"right_hand": "Everything sits under the right hand. No mouse, and no two action keys at once.",
}

var _story: StoryOverlay
var _practice: CanvasLayer
var _hud: CanvasLayer
var _root: Control
var _shade: ColorRect
var _page: VBoxContainer
var _title: Label
var _help: Label
var _map: KeyMapView
var _foot: Label
var _rows: Array[Button] = []
var _on_keys_page := false
var _capture := "" # action waiting for its new key
var _serif: FontVariation
var _sans: SystemFont


func _init() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(hud: CanvasLayer, practice: CanvasLayer) -> void:
	_hud = hud
	_practice = practice
	_story = hud.get_story()


func _ready() -> void:
	var base := SystemFont.new()
	base.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Times New Roman", "Serif"])
	base.font_weight = 600
	_serif = FontVariation.new()
	_serif.base_font = base
	_serif.spacing_glyph = 3
	_sans = SystemFont.new()
	_sans.font_names = PackedStringArray(["Segoe UI", "Trebuchet MS", "Arial", "Sans-Serif"])
	_sans.font_weight = 500
	_build()
	_root.visible = false


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if is_open() or not _can_open():
		return
	get_tree().paused = true
	_root.visible = true
	_show_main_page()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	if not is_open():
		return
	_capture = ""
	_root.visible = false
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Cutscenes own the menu key (it skips them); the title screen gives it up.
func _can_open() -> bool:
	return not GameBus.practice_menu_open and (not GameBus.cinematic_active or _on_title())


func _on_title() -> bool:
	return _story != null and _story.is_title_open()


# --- Building -----------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_shade)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(centre)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 56)
	centre.add_child(columns)

	_page = VBoxContainer.new()
	_page.custom_minimum_size = Vector2(500, 660)
	_page.add_theme_constant_override("separation", 5)
	columns.add_child(_page)

	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(700, 0)
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 18)
	columns.add_child(side)
	_title = _label("", _serif, 24, GOLD_BRIGHT)
	side.add_child(_title)
	_map = KeyMapView.new()
	_map.font = _sans
	side.add_child(_map)
	_help = _label("", _sans, 17, TEXT)
	side.add_child(_help)
	_foot = _label("", _sans, 15, MUTED)
	side.add_child(_foot)


func _label(text: String, font: Font, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _start_page(heading: String) -> void:
	_rows.clear()
	for child in _page.get_children():
		_page.remove_child(child)
		child.queue_free()
	_page.add_child(_label(heading, _serif, 30, GOLD_BRIGHT))
	var rule := ColorRect.new()
	rule.color = Color(GOLD, 0.5)
	rule.custom_minimum_size = Vector2(0, 1)
	_page.add_child(rule)


## A row. `value` returns the text on the right; `change` gets -1 or +1, and is what choosing does
## too unless `press` is given.
func _row(text: String, press: Callable, value := Callable(), change := Callable()) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 38)
	b.add_theme_font_override("font", _sans)
	b.add_theme_font_size_override("font_size", 18)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.09, 0.10, 0.13, 0.75) if state == "normal" else Color(0.22, 0.17, 0.09, 0.95)
		box.border_color = GOLD_BRIGHT if state == "focus" else Color(GOLD, 0.35)
		box.set_border_width_all(2 if state == "focus" else 1)
		box.set_corner_radius_all(3)
		box.content_margin_left = 16
		b.add_theme_stylebox_override(state, box)
	if value.is_valid():
		var l := _label(value.call(), _sans, 18, GOLD_BRIGHT)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.offset_right = -16
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
		b.set_meta("refresh", func() -> void: l.text = value.call())
	if change.is_valid():
		b.set_meta("change", func(step: int) -> void:
			change.call(step)
			_after_change())
	b.pressed.connect(press if press.is_valid() else func() -> void: _change_row(b, 1))
	b.mouse_entered.connect(b.grab_focus)
	_page.add_child(b)
	_rows.append(b)
	return b


func _change_row(row: Button, step: int) -> void:
	if row != null and row.has_meta("change"):
		(row.get_meta("change") as Callable).call(step)


func _after_change() -> void:
	GameSettings.apply_volume()
	GameSettings.apply_window(get_window())
	if GameBus.cinematics_enabled: # leave the player's file alone in tests
		GameSettings.save_file()
	_refresh()


func _refresh() -> void:
	for row in _rows:
		if row.has_meta("refresh"):
			(row.get_meta("refresh") as Callable).call()
	_title.text = InputConfig.LAYOUT_NAMES[GameSettings.layout]
	_help.text = LAYOUT_HELP[GameSettings.layout]
	if _capture != "":
		_help.text = "Press the new key for: %s" % InputConfig.ACTION_NAMES[_capture]
	_foot.text = "%s / %s  move      %s / %s  change      Space  choose      %s  back      F11  fullscreen" % [
		InputConfig.action_key("move_forward"), InputConfig.action_key("move_back"),
		InputConfig.action_key("move_left"), InputConfig.action_key("move_right"),
		InputConfig.action_key("pause_menu")]
	_map.queue_redraw()
	if _hud != null:
		_hud.refresh_key_hints()


# --- Pages --------------------------------------------------------------------

func _show_main_page(focus := 0) -> void:
	_on_keys_page = false
	var title_screen := _on_title()
	_shade.color = Color(0.01, 0.012, 0.02, 0.95 if title_screen else 0.80) # hides the big title
	_start_page("OPTIONS" if title_screen else "PAUSED")
	_row("Back to the title" if title_screen else "Resume", close)
	_row("Controls", Callable(), func() -> String: return InputConfig.LAYOUT_NAMES[GameSettings.layout], _change_layout)
	_row("Change keys", _show_keys_page)
	_row("Camera help", Callable(), func() -> String: return "On" if GameSettings.camera_help else "Off",
		func(_step: int) -> void: GameSettings.camera_help = not GameSettings.camera_help)
	_row("Guard", Callable(), func() -> String: return "Tap on, tap off" if GameSettings.guard_toggle else "Hold",
		func(_step: int) -> void: GameSettings.guard_toggle = not GameSettings.guard_toggle)
	_row("Game speed", Callable(), func() -> String: return "%d%%" % roundi(GameSettings.game_speed * 100.0), _change_speed)
	_row("Screen shake", Callable(), func() -> String: return ["Off", "Half", "Full"][roundi(GameSettings.shake * 2.0)],
		func(step: int) -> void: GameSettings.shake = posmod(roundi(GameSettings.shake * 2.0) + step, 3) / 2.0)
	_row("Volume", Callable(), func() -> String: return "%d%%" % roundi(GameSettings.volume * 100.0),
		func(step: int) -> void: GameSettings.volume = posmod(roundi(GameSettings.volume * 10.0) + step, 11) / 10.0)
	_row("Mouse speed", Callable(), func() -> String: return "%d%%" % roundi(GameSettings.mouse_speed * 100.0),
		func(step: int) -> void: GameSettings.mouse_speed = wrapi(roundi(GameSettings.mouse_speed * 5.0) + step, 1, 16) / 5.0)
	_row("Fullscreen", Callable(), func() -> String: return "On" if GameSettings.fullscreen else "Off",
		func(_step: int) -> void: GameSettings.fullscreen = not GameSettings.fullscreen)
	if not title_screen:
		_row("Practice menu", func() -> void:
			close()
			_practice.set_open(true))
		_row("Back to the bonfire", func() -> void:
			close()
			GameBus.practice_command_requested.emit("reset_fight"))
	_row("Quit game", func() -> void: get_tree().quit())
	_refresh()
	_rows[focus].grab_focus()


func _show_keys_page(focus := 0) -> void:
	_on_keys_page = true
	_start_page("CHANGE KEYS")
	_page.add_child(_label("If a key is already used, the two actions swap.", _sans, 15, MUTED))
	for action: String in InputConfig.ACTION_NAMES:
		_row(InputConfig.ACTION_NAMES[action], _start_capture.bind(action),
			func() -> String: return "press a key..." if _capture == action else InputConfig.action_key(action))
	_row("Reset this layout", func() -> void:
		GameSettings.key_overrides.erase(GameSettings.layout)
		InputConfig.apply_layout()
		_after_change())
	_row("Back", _show_main_page.bind(2))
	for row in _rows:
		row.custom_minimum_size.y = 33
	_refresh()
	_rows[focus].grab_focus()


func _change_layout(step: int) -> void:
	var ids := InputConfig.LAYOUTS.keys()
	GameSettings.set_layout(ids[posmod(ids.find(GameSettings.layout) + step, ids.size())])


func _change_speed(step: int) -> void:
	var speeds := GameSettings.SPEEDS
	var at := 0
	for i in speeds.size():
		if is_equal_approx(speeds[i], GameSettings.game_speed):
			at = i
	GameSettings.game_speed = speeds[posmod(at + step, speeds.size())]


func _start_capture(action: String) -> void:
	_capture = action
	_refresh()


# --- Input --------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	var is_key := event is InputEventKey
	if is_key and event.pressed and not event.echo and event.keycode == KEY_F11:
		GameSettings.fullscreen = not GameSettings.fullscreen
		_after_change()
		get_viewport().set_input_as_handled()
		return
	if _capture != "":
		if is_key and event.pressed and not event.echo:
			_finish_capture(event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode)
		if is_key or event is InputEventJoypadButton:
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("pause_menu"):
		if not is_open():
			if not _can_open():
				return
			open()
		elif _on_keys_page:
			_show_main_page(2)
		else:
			close()
		get_viewport().set_input_as_handled()
	elif is_open() and MenuKeys.handle(event, get_viewport(), _change_row):
		get_viewport().set_input_as_handled()
	elif is_open() and event.is_action_pressed("toggle_practice"):
		get_viewport().set_input_as_handled()


func _finish_capture(code: int) -> void:
	var action := _capture
	_capture = ""
	if code != KEY_NONE and code != KEY_F1 and code != KEY_F11:
		InputConfig.rebind(action, code)
	_after_change()
