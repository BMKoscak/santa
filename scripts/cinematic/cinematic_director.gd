class_name CinematicDirector
extends Node

## Plays in-engine cutscenes: its own camera, letterbox, subtitles and a skip key.
## A shot is a Dictionary: dur, from/to (camera), look/look_to (target), fov/fov_to,
## events = [[seconds, Callable], ...]. While one plays, GameBus.cinematic_active is true.

const SKIP_GRACE := 0.7
const BAR_RATIO := 0.115

var _camera: Camera3D
var _return_camera: Camera3D
var _layer: CanvasLayer
var _top: ColorRect
var _bottom: ColorRect
var _fade: ColorRect
var _subtitle: Label
var _hint: Label

var _shots: Array = []
var _index := -1
var _t := 0.0
var _total := 0.0
var _bars := 0.0
var _fired := 0
var _sub_left := 0.0
var _looping := false
var _release_left := 0.0
var _on_done: Callable
var _on_skip: Callable


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_camera = Camera3D.new()
	_camera.name = "CinematicCamera"
	_camera.near = 0.1
	_camera.far = 260.0
	add_child(_camera)
	_build_overlay()


func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 24
	add_child(_layer)
	_fade = _rect(Color(0, 0, 0, 0))
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top = _rect(Color.BLACK)
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_bottom = _rect(Color.BLACK)
	_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)

	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Times New Roman", "Serif"])
	_subtitle = Label.new()
	_subtitle.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle.offset_top = -176
	_subtitle.offset_bottom = -120
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_subtitle.add_theme_font_override("font", serif)
	_subtitle.add_theme_font_size_override("font_size", 29)
	_subtitle.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
	_subtitle.add_theme_color_override("font_outline_color", Color(0.01, 0.01, 0.02, 0.9))
	_subtitle.add_theme_constant_override("outline_size", 6)
	_layer.add_child(_subtitle)

	_hint = Label.new()
	_hint.text = "[Space]  Skip"
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.offset_left = -200
	_hint.offset_right = -32
	_hint.offset_top = -52
	_hint.offset_bottom = -24
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_font_override("font", serif)
	_hint.add_theme_font_size_override("font_size", 14)
	_hint.add_theme_color_override("font_color", Color(0.75, 0.68, 0.52, 0.7))
	_layer.add_child(_hint)
	_apply_overlay()


func _rect(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(r)
	return r


func is_playing() -> bool:
	return _index >= 0


## Starts a cutscene. on_done always runs once at the end; on_skip runs first if skipped.
func play(shots: Array, on_done: Callable, on_skip: Callable = Callable(), looping: bool = false) -> void:
	if is_playing():
		stop(false)
	_shots = shots
	_on_done = on_done
	_on_skip = on_skip
	_looping = looping
	_total = 0.0
	_subtitle.text = ""
	var current := get_viewport().get_camera_3d()
	if current != _camera:
		_return_camera = current
	GameBus.cinematic_active = true
	_release_left = 0.0
	_start_shot(0)
	_camera.current = true


func stop(run_done: bool = true) -> void:
	if not is_playing():
		return
	_index = -1
	_subtitle.text = ""
	GameBus.voice_requested.emit("")
	_release_left = 0.15 # hold input briefly so the skip key does not also roll or attack
	if is_instance_valid(_return_camera):
		_return_camera.current = true
	var done := _on_done
	_on_done = Callable()
	if run_done and done.is_valid():
		done.call()


func say(text: String, seconds: float) -> void:
	_subtitle.text = text
	_sub_left = seconds


func fade_from_black(seconds: float) -> void:
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, seconds)


func _start_shot(i: int) -> void:
	_index = i
	_t = 0.0
	_fired = 0
	_apply_camera()


func _process(delta: float) -> void:
	_bars = move_toward(_bars, 1.0 if is_playing() and not _looping else 0.0, delta * 2.2)
	if _sub_left > 0.0:
		_sub_left -= delta
		if _sub_left <= 0.0:
			_subtitle.text = ""
	_apply_overlay()
	if not is_playing():
		if _release_left > 0.0:
			_release_left -= delta
			if _release_left <= 0.0:
				GameBus.cinematic_active = false
		return
	_t += delta
	_total += delta
	var shot: Dictionary = _shots[_index]
	var events: Array = shot.get("events", [])
	while is_playing() and _fired < events.size() and _t >= float(events[_fired][0]):
		_fired += 1
		(events[_fired - 1][1] as Callable).call()
	if not is_playing():
		return
	if _t >= float(shot["dur"]):
		if _index + 1 < _shots.size():
			_start_shot(_index + 1)
		elif _looping:
			_start_shot(0)
		else:
			stop()
			return
	_apply_camera()


func _apply_camera() -> void:
	var s: Dictionary = _shots[_index]
	var k := clampf(_t / float(s["dur"]), 0.0, 1.0)
	k = lerpf(k, smoothstep(0.0, 1.0, k), 0.6)
	var pos: Vector3 = (s["from"] as Vector3).lerp(s.get("to", s["from"]), k)
	var look: Vector3 = (s["look"] as Vector3).lerp(s.get("look_to", s["look"]), k)
	# Slow handheld drift keeps the frame alive.
	var c := _total
	look += Vector3(sin(c * 0.9), sin(c * 1.3 + 1.0), 0.0) * 0.035
	_camera.look_at_from_position(pos, look, Vector3.UP)
	_camera.fov = lerpf(float(s.get("fov", 45.0)), float(s.get("fov_to", s.get("fov", 45.0))), k)


func _apply_overlay() -> void:
	var h := _layer.get_viewport().get_visible_rect().size.y * BAR_RATIO * smoothstep(0.0, 1.0, _bars)
	_top.offset_bottom = h
	_bottom.offset_top = -h
	_top.visible = _bars > 0.0
	_bottom.visible = _bars > 0.0
	_hint.visible = is_playing() and not _looping and _total > SKIP_GRACE


func _input(event: InputEvent) -> void:
	if not is_playing() or _looping or _total < SKIP_GRACE:
		return
	var pressed := false
	if event is InputEventKey:
		pressed = event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]
	elif event is InputEventJoypadButton:
		pressed = event.pressed and event.button_index in [JOY_BUTTON_A, JOY_BUTTON_START]
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if _on_skip.is_valid():
		_on_skip.call()
	stop()
