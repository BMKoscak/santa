class_name PracticeMenu
extends CanvasLayer

## Sleek dark-fantasy Practice / Boss Training overlay for "Saint Nicholas, Lord of Ash & Frost".
## Toggled via F1 / Joy Back (toggle_practice) or dismissed via Escape (pause_menu).

const COL_BG := Color(0.051, 0.055, 0.071, 0.90)          # #0D0E12E6
const COL_GOLD := Color(0.722, 0.596, 0.353, 1.0)         # #B8985A
const COL_GOLD_BRIGHT := Color(0.945, 0.796, 0.455, 1.0)
const COL_FROST := Color(0.49, 0.639, 0.722, 1.0)         # #7DA3B8
const COL_BTN := Color(0.09, 0.10, 0.13, 0.95)
const COL_BTN_HOVER := Color(0.16, 0.14, 0.10, 0.98)
const COL_BTN_PRESSED := Color(0.24, 0.18, 0.09, 1.0)
const COL_TEXT := Color(0.93, 0.91, 0.86, 0.98)
const COL_TEXT_MUTED := Color(0.72, 0.70, 0.66, 0.85)

var _open: bool = false
var _root: Control
var _panel: PanelContainer
var _checkboxes: Dictionary = {}

var _font_serif: SystemFont
var _font_serif_tracked: FontVariation
var _font_sans: SystemFont


func _init() -> void:
	layer = 30
	name = "PracticeMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_init_fonts()
	_build_ui()
	_sync_from_bus()
	_root.visible = false
	GameBus.practice_menu_open = false


func _init_fonts() -> void:
	_font_serif = SystemFont.new()
	_font_serif.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Book Antiqua", "Times New Roman", "Serif"])
	_font_serif.font_weight = 600

	_font_serif_tracked = FontVariation.new()
	_font_serif_tracked.base_font = _font_serif
	_font_serif_tracked.spacing_glyph = 3

	_font_sans = SystemFont.new()
	_font_sans.font_names = PackedStringArray(["Segoe UI", "Trebuchet MS", "Arial", "Sans-Serif"])
	_font_sans.font_weight = 500


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "PracticeRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Docked center-right (~360px wide) so top-left player bars and center arena stay clearly visible
	_panel = PanelContainer.new()
	_panel.name = "PracticePanel"
	_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_left = -388
	_panel.offset_right = -28
	_panel.offset_top = -428
	_panel.offset_bottom = 428
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var panel_style := _make_box(COL_BG, COL_GOLD, 1, 3)
	panel_style.content_margin_left = 18
	panel_style.content_margin_right = 18
	panel_style.content_margin_top = 16
	panel_style.content_margin_bottom = 14
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	panel_style.shadow_size = 14
	_panel.add_theme_stylebox_override("panel", panel_style)
	_root.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(vbox)

	# Header
	var title := Label.new()
	title.text = "PRACTICE & TRAINING"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", _font_serif_tracked)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "SAINT NICHOLAS  ·  ARENA CONTROLS"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_override("font", _font_sans)
	subtitle.add_theme_font_size_override("font_size", 10)
	subtitle.add_theme_color_override("font_color", COL_FROST)
	vbox.add_child(subtitle)

	vbox.add_child(_make_divider())

	# Toggles section
	vbox.add_child(_make_section_label("ASSISTS & DEBUG"))
	_add_toggle(vbox, "God Mode (Infinite HP)", "god_mode")
	_add_toggle(vbox, "Infinite Stamina & Focus", "infinite_stamina")
	_add_toggle(vbox, "Show 3D Hitboxes / Hurtboxes", "show_hitboxes")
	_add_toggle(vbox, "Freeze Boss AI", "freeze_boss_ai")

	vbox.add_child(_make_divider())

	# Commands section
	vbox.add_child(_make_section_label("ENCOUNTER COMMANDS"))
	_add_action_button(vbox, "Teleport Into Arena", "teleport_arena", COL_FROST)
	_add_action_button(vbox, "Skip to Phase 1 (100% Frost)", "force_phase_1", Color(0.55, 0.88, 1.0, 0.85))
	_add_action_button(vbox, "Skip to Phase 2 (65% Blazing Coal)", "force_phase_2", Color(1.0, 0.54, 0.22, 0.85))
	_add_action_button(vbox, "Skip to Phase 3 (30% Judgement)", "force_phase_3", Color(0.95, 0.26, 0.30, 0.85))
	_add_action_button(vbox, "Act II: Perchten Pack (Stage 1)", "force_krampus_1", Color(0.96, 0.48, 0.16, 0.85))
	_add_action_button(vbox, "Act II: Krampus 1v1 & Watchers", "force_krampus_3", Color(0.90, 0.20, 0.36, 0.85))
	_add_action_button(vbox, "Trigger Boss Posture Break", "break_boss_posture", COL_GOLD_BRIGHT)
	_add_action_button(vbox, "Refill HP & Flasks", "heal_full", Color(0.45, 0.86, 0.56, 0.85))
	_add_action_button(vbox, "Reset Full Encounter", "reset_fight", COL_GOLD)

	vbox.add_child(_make_divider())
	vbox.add_child(_make_section_label("CINEMATICS THEATER"))
	var cine_grid := GridContainer.new()
	cine_grid.columns = 2
	cine_grid.add_theme_constant_override("h_separation", 6)
	cine_grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(cine_grid)
	for pair: Array in [
		["Prologue", "replay_prologue"],
		["Boss Intro", "replay_boss_intro"],
		["Phase 2 Cutscene", "replay_phase_2"],
		["Phase 3 Eclipse", "replay_phase_3"],
		["Dawn Ending", "replay_ending"],
		["Krampus Usurp", "replay_krampus_intro"],
		["Helpers Watch", "replay_krampus_duel"],
		["Chains Broken", "replay_krampus_ending"],
	]:
		var cb := Button.new()
		cb.text = str(pair[0])
		cb.custom_minimum_size = Vector2(150, 28)
		cb.focus_mode = Control.FOCUS_ALL
		_style_button(cb, COL_GOLD)
		var cmd: String = str(pair[1])
		cb.pressed.connect(func() -> void:
			set_open(false)
			GameBus.practice_command_requested.emit(cmd)
		)
		cine_grid.add_child(cb)

	vbox.add_child(_make_divider())

	# Close footer
	var close_btn := Button.new()
	close_btn.text = "Close  [F1 or menu key]"
	close_btn.custom_minimum_size = Vector2(0, 30)
	_style_button(close_btn, Color(0.55, 0.52, 0.46, 0.65))
	close_btn.pressed.connect(func() -> void: set_open(false))
	vbox.add_child(close_btn)


func _add_toggle(parent: VBoxContainer, label_text: String, setting_name: String) -> void:
	var cb := CheckBox.new()
	cb.text = label_text
	cb.focus_mode = Control.FOCUS_ALL
	cb.add_theme_font_override("font", _font_sans)
	cb.add_theme_font_size_override("font_size", 13)
	cb.add_theme_color_override("font_color", COL_TEXT)
	cb.add_theme_color_override("font_hover_color", COL_GOLD_BRIGHT)
	cb.add_theme_color_override("font_pressed_color", COL_GOLD_BRIGHT)
	cb.add_theme_color_override("font_hover_pressed_color", COL_GOLD_BRIGHT)

	var empty := StyleBoxEmpty.new()
	cb.add_theme_stylebox_override("normal", empty)
	cb.add_theme_stylebox_override("hover", empty)
	cb.add_theme_stylebox_override("pressed", empty)
	cb.add_theme_stylebox_override("focus", _make_box(Color(COL_GOLD, 0.16), COL_GOLD_BRIGHT, 1, 2))
	cb.add_theme_constant_override("h_separation", 8)

	cb.set_meta("label", label_text)
	cb.toggled.connect(func(enabled: bool) -> void:
		_show_state(cb)
		_on_toggle_changed(setting_name, enabled)
	)
	parent.add_child(cb)
	_checkboxes[setting_name] = cb


func _add_action_button(parent: VBoxContainer, label_text: String, command: String, accent: Color) -> void:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0, 33)
	btn.focus_mode = Control.FOCUS_ALL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_style_button(btn, accent)
	btn.pressed.connect(func() -> void:
		GameBus.practice_command_requested.emit(command)
	)
	parent.add_child(btn)


func _style_button(btn: Button, accent: Color) -> void:
	var normal := _make_box(COL_BTN, Color(accent.r, accent.g, accent.b, 0.50), 1, 2)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	var hover := _make_box(COL_BTN_HOVER, accent, 1, 2)
	hover.content_margin_left = 12
	hover.content_margin_right = 12
	var pressed := _make_box(COL_BTN_PRESSED, COL_GOLD_BRIGHT, 1, 2)
	pressed.content_margin_left = 12
	pressed.content_margin_right = 12

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_font_override("font", _font_sans)
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", COL_GOLD_BRIGHT)
	btn.add_theme_color_override("font_pressed_color", COL_GOLD_BRIGHT)


func _make_section_label(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", _font_serif_tracked)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", COL_TEXT_MUTED)
	return lbl


func _make_divider() -> Control:
	var line := ColorRect.new()
	line.color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.42)
	line.custom_minimum_size = Vector2(0, 1)
	return line


func _make_box(bg: Color, border: Color, border_w: int = 1, radius: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	return sb


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_practice") and not event.is_echo() and not GameBus.cinematic_active:
		set_open(not _open)
		get_viewport().set_input_as_handled()
	elif _open and event.is_action_pressed("pause_menu") and not event.is_echo():
		set_open(false)
		get_viewport().set_input_as_handled()
	elif _open and MenuKeys.handle(event, get_viewport()):
		get_viewport().set_input_as_handled()


func set_open(open: bool) -> void:
	_open = open
	GameBus.practice_menu_open = open
	if _root != null:
		_root.visible = open
	if open:
		_sync_from_bus()
		(_checkboxes["god_mode"] as CheckBox).grab_focus()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func is_open() -> bool:
	return _open


func _sync_from_bus() -> void:
	_set_cb_silent("god_mode", GameBus.practice_god_mode)
	_set_cb_silent("infinite_stamina", GameBus.practice_infinite_stamina)
	_set_cb_silent("show_hitboxes", GameBus.practice_show_hitboxes)
	_set_cb_silent("freeze_boss_ai", GameBus.practice_freeze_boss_ai)


func _set_cb_silent(setting_name: String, val: bool) -> void:
	if _checkboxes.has(setting_name):
		var cb: CheckBox = _checkboxes[setting_name]
		cb.set_pressed_no_signal(val)
		_show_state(cb)


func _show_state(cb: CheckBox) -> void:
	cb.text = "%s:  %s" % [cb.get_meta("label"), "ON" if cb.button_pressed else "off"]


func _on_toggle_changed(setting_name: String, enabled: bool) -> void:
	match setting_name:
		"god_mode":
			GameBus.practice_god_mode = enabled
		"infinite_stamina":
			GameBus.practice_infinite_stamina = enabled
		"show_hitboxes":
			GameBus.practice_show_hitboxes = enabled
		"freeze_boss_ai":
			GameBus.practice_freeze_boss_ai = enabled
	GameBus.practice_setting_changed.emit(setting_name, enabled)
