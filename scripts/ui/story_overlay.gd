class_name StoryOverlay
extends CanvasLayer

## Title screen, His List and the gift he leaves behind.

signal title_dismissed
signal gift_closed

const GOLD := Color(0.86, 0.72, 0.44)
const PAPER_INK := Color(0.16, 0.09, 0.06)
const RED_INK := Color(0.52, 0.05, 0.06)

var _title: Control
var _press: Label
var _list: Control
var _list_box: VBoxContainer
var _gift: Control
var _gift_text: VBoxContainer
var _gift_opened := false
var _title_open := false
var _clock := 0.0
var _serif: SystemFont
var _tracked: FontVariation
var _italic: SystemFont


func _init() -> void:
	layer = 26
	name = "StoryOverlay"


func _ready() -> void:
	_serif = _font(500, false)
	_italic = _font(400, true)
	_tracked = FontVariation.new()
	_tracked.base_font = _serif
	_tracked.spacing_glyph = 9
	_build_title()
	_build_list()
	_build_gift()


func _font(weight: int, italic: bool) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Times New Roman", "Serif"])
	f.font_weight = weight
	f.font_italic = italic
	return f


func _label(text: String, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _full(parent: Node) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.visible = false
	parent.add_child(c)
	return c


func _rule(width: float, color: Color) -> Control:
	var grad := Gradient.new()
	grad.set_color(0, Color(color, 0.0))
	grad.set_color(1, Color(color, 0.0))
	grad.add_point(0.5, color)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.height = 1
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.custom_minimum_size = Vector2(width, 1)
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


# --- Title --------------------------------------------------------------------

func _build_title() -> void:
	_title = _full(self)
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.0, 0.0, 0.02, 0.62))
	grad.set_color(1, Color(0.0, 0.0, 0.02, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 1)
	tex.fill_to = Vector2(0, 0.25)
	shade.texture = tex
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(shade)

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	v.offset_top = -330
	v.offset_bottom = -44
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(v)
	var name_label := _label("SAINT NICHOLAS", _tracked, 76, Color(0.96, 0.93, 0.86))
	name_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	name_label.add_theme_constant_override("shadow_offset_y", 3)
	name_label.add_theme_constant_override("shadow_outline_size", 12)
	v.add_child(name_label)
	v.add_child(_rule(560, GOLD))
	v.add_child(_label("LORD OF ASH & FROST", _tracked, 21, GOLD))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
	v.add_child(gap)
	_press = _label("Press any key", _italic, 20, Color(0.92, 0.90, 0.84))
	v.add_child(_press)
	v.add_child(_label("[Esc]  Options and one-handed controls", _serif, 16, Color(0.85, 0.76, 0.56)))


func show_title() -> void:
	_title_open = true
	_title.visible = true
	_title.modulate.a = 0.0
	create_tween().tween_property(_title, "modulate:a", 1.0, 1.6).set_delay(0.6)


func dismiss_title() -> void:
	if not _title_open:
		return
	_title_open = false
	var tw := create_tween()
	tw.tween_property(_title, "modulate:a", 0.0, 0.7)
	tw.tween_callback(func() -> void: _title.visible = false)
	title_dismissed.emit()


func is_title_open() -> bool:
	return _title_open


# --- His List -----------------------------------------------------------------

func _paper(parent: Control, size: Vector2) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = size
	panel.rotation_degrees = -0.6
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.83, 0.75, 0.60)
	sb.border_color = Color(0.20, 0.09, 0.04)
	sb.set_border_width_all(3)
	sb.border_blend = true
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 44
	sb.content_margin_right = 44
	sb.content_margin_top = 34
	sb.content_margin_bottom = 30
	sb.shadow_color = Color(1.0, 0.36, 0.08, 0.28)
	sb.shadow_size = 26
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	panel.add_child(v)
	return v


func _build_list() -> void:
	_list = _full(self)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.01, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(dim)
	_list_box = _paper(_list, Vector2(660, 0))


func _fill_entries(box: VBoxContainer, report: Dictionary, limit: int) -> void:
	var entries: Array = report.get("entries", [])
	if entries.is_empty():
		box.add_child(_label("Nothing yet. He is still watching.", _italic, 23, PAPER_INK))
	for e: Dictionary in entries.slice(maxi(0, entries.size() - limit)):
		var row := _label(e["text"], _italic, 23, PAPER_INK if e["nice"] else RED_INK)
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.text = ("+  " if e["nice"] else "x  ") + str(e["text"])
		box.add_child(row)


func set_list_open(open: bool, report: Dictionary) -> void:
	_list.visible = open
	if not open:
		return
	for c in _list_box.get_children():
		_list_box.remove_child(c)
		c.queue_free()
	_list_box.add_child(_label("HIS LIST", _tracked, 36, PAPER_INK))
	_list_box.add_child(_rule(420, PAPER_INK))
	_fill_entries(_list_box, report, 14)
	_list_box.add_child(_rule(420, PAPER_INK))
	var foot := "%d of %d habits noticed" % [(report.get("entries", []) as Array).size(), int(report.get("habit_count", 24))]
	var beard := int(report.get("beard_locks_cut", 0))
	if beard > 0:
		foot += "   ·   %d locks of beard cut" % beard
	_list_box.add_child(_label(foot, _serif, 17, Color(PAPER_INK, 0.8)))


func is_list_open() -> bool:
	return _list.visible


# --- The gift -----------------------------------------------------------------

func _build_gift() -> void:
	_gift = _full(self)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.01, 0.74)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gift.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gift.add_child(center)
	_gift_text = VBoxContainer.new()
	_gift_text.custom_minimum_size = Vector2(760, 0)
	_gift_text.add_theme_constant_override("separation", 16)
	center.add_child(_gift_text)


func show_gift(report: Dictionary) -> void:
	_gift_opened = false
	_gift.set_meta("report", report)
	_set_gift_rows([
		_label("He had this with him, all night.", _italic, 32, Color(0.96, 0.93, 0.86)),
		_rule(420, GOLD),
		_label("[Space]  Open it", _serif, 19, GOLD),
	])
	_gift.visible = true
	_gift.modulate.a = 0.0
	create_tween().tween_property(_gift, "modulate:a", 1.0, 0.8)


func is_gift_open() -> bool:
	return _gift.visible


func _set_gift_rows(rows: Array) -> void:
	for c in _gift_text.get_children():
		_gift_text.remove_child(c)
		c.queue_free()
	for r: Control in rows:
		_gift_text.add_child(r)


func advance_gift() -> void:
	if not _gift.visible:
		return
	if _gift_opened:
		_gift.visible = false
		gift_closed.emit()
		return
	_gift_opened = true
	var report: Dictionary = _gift.get_meta("report")
	var entries: Array = report["entries"]
	var rows: Array = [
		_label(str(report["gift_name"]).to_upper(), _tracked, 46, Color(1.0, 0.86, 0.55)),
		_label(report["gift_desc"], _italic, 23, Color(0.95, 0.92, 0.85)),
		_rule(520, GOLD),
	]
	for e: Dictionary in entries.slice(maxi(0, entries.size() - 8)):
		rows.append(_label(e["text"], _italic, 17, Color(0.80, 0.84, 0.86) if e["nice"] else Color(0.86, 0.50, 0.46)))
	rows.append(_label("%s   ·   %d of %d habits" % [report["verdict"], entries.size(), int(report["habit_count"])], _tracked, 16, GOLD))
	if bool(report.get("freed_nicholas", false)):
		rows.append(_label("Beneath the ribbon, a broken iron link from Krampus's chain, still cold.", _italic, 18, Color(0.96, 0.82, 0.56)))
	rows.append(_label("[Space]  Merry Christmas", _serif, 18, Color(0.85, 0.82, 0.74)))
	_set_gift_rows(rows)


func _process(delta: float) -> void:
	_clock += delta
	if _title_open:
		_press.modulate.a = 0.55 + 0.45 * sin(_clock * 2.2)


func _input(event: InputEvent) -> void:
	if not (_title_open or _gift.visible) or not event.is_pressed() or event.is_echo():
		return
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		return
	if _title_open:
		if _title.modulate.a < 0.4:
			return
		get_viewport().set_input_as_handled()
		dismiss_title()
	elif _gift.modulate.a >= 0.9:
		var ok: bool = (event is InputEventKey and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E]) \
			or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A) \
			or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
		if ok:
			get_viewport().set_input_as_handled()
			advance_gift()
