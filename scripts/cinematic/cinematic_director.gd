class_name CutsceneDirector
extends Node

## Plays in-engine cutscenes: curved Bezier camera paths, Dutch roll, camera shake,
## flash cuts, gold-trimmed letterbox bars, speaker-tagged fading subtitles, and skip key.
## Shot dictionary keys:
##   dur, from, to, via (optional Bezier control point), look, look_to,
##   fov, fov_to, roll, roll_to (degrees), ease ("smooth"|"ease_out"|"ease_in"|"linear"),
##   focus, focus_to, focus_span, dof_amount, events = [[seconds, Callable], ...].
## While playing, GameBus.cinematic_active is true.

const BAR_RATIO := 0.115
const GOLD_TRIM := Color(0.72, 0.58, 0.34, 0.38)

enum State { IDLE, TRACKING, IMPACT, RESTORING }

var _camera: Camera3D
var _return_camera: Camera3D
var _camera_attributes: CameraAttributesPractical
var _layer: CanvasLayer
var _top: ColorRect
var _bottom: ColorRect
var _top_rule: ColorRect
var _bottom_rule: ColorRect
var _fade: ColorRect
var _flash: ColorRect
var _speaker: Label
var _subtitle: Label
var _hint: Label

var _shots: Array = []
var _index := -1
var _t := 0.0
var _total := 0.0
var _bars := 0.0
var _fired := 0
var _sub_left := 0.0
var _sub_total := 0.0
var _sub_alpha := 0.0
var _shake_trauma := 0.0
var _looping := false
var _state: State = State.IDLE
var _resume_state: State = State.TRACKING
var _previous_cinematic_active := false
var _owns_cinematic_lock := false
var _unlock_pending := false
var _impact_until_usec := 0
var _owns_impact_slowmo := false
var _fade_tween: Tween
var _flash_tween: Tween
var _on_done: Callable
var _on_skip: Callable


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_camera = Camera3D.new()
	_camera.name = "CinematicCamera"
	_camera.near = 0.1
	_camera.far = 260.0
	_camera_attributes = CameraAttributesPractical.new()
	_camera_attributes.dof_blur_near_enabled = true
	_camera_attributes.dof_blur_far_enabled = true
	_camera_attributes.dof_blur_near_distance = 1.2
	_camera_attributes.dof_blur_near_transition = 0.8
	_camera_attributes.dof_blur_far_distance = 24.0
	_camera_attributes.dof_blur_far_transition = 18.0
	_camera_attributes.dof_blur_amount = 0.06
	_camera.attributes = _camera_attributes
	add_child(_camera)
	_build_overlay()


func _exit_tree() -> void:
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_cancel_impact_slowmo()
	if _owns_cinematic_lock:
		GameBus.cinematic_active = _previous_cinematic_active
		_owns_cinematic_lock = false


func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 24
	add_child(_layer)
	_fade = _rect(Color(0, 0, 0, 0))
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash = _rect(Color(1, 1, 1, 0))
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top = _rect(Color.BLACK)
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_bottom = _rect(Color.BLACK)
	_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_top_rule = _rect(GOLD_TRIM)
	_top_rule.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_bottom_rule = _rect(GOLD_TRIM)
	_bottom_rule.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)

	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Times New Roman", "Serif"])
	var tracked := FontVariation.new()
	tracked.base_font = serif
	tracked.spacing_glyph = 5

	_speaker = Label.new()
	_speaker.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_speaker.offset_top = -194
	_speaker.offset_bottom = -168
	_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speaker.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_speaker.add_theme_font_override("font", tracked)
	_speaker.add_theme_font_size_override("font_size", 13)
	_speaker.add_theme_color_override("font_color", Color(0.90, 0.75, 0.44, 0.96))
	_speaker.add_theme_color_override("font_outline_color", Color(0.01, 0.01, 0.02, 0.9))
	_speaker.add_theme_constant_override("outline_size", 4)
	_speaker.modulate.a = 0.0
	_layer.add_child(_speaker)

	_subtitle = Label.new()
	_subtitle.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle.offset_top = -170
	_subtitle.offset_bottom = -114
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_subtitle.add_theme_font_override("font", serif)
	_subtitle.add_theme_font_size_override("font_size", 28)
	_subtitle.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
	_subtitle.add_theme_color_override("font_outline_color", Color(0.01, 0.01, 0.02, 0.92))
	_subtitle.add_theme_constant_override("outline_size", 6)
	_subtitle.modulate.a = 0.0
	_layer.add_child(_subtitle)

	_hint = Label.new()
	_hint.text = "[Space]  Skip"
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.offset_left = -220
	_hint.offset_right = -32
	_hint.offset_top = -52
	_hint.offset_bottom = -24
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_font_override("font", serif)
	_hint.add_theme_font_size_override("font_size", 14)
	_hint.add_theme_color_override("font_color", Color(0.78, 0.70, 0.54, 0.75))
	_layer.add_child(_hint)
	_apply_overlay()


func _rect(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(r)
	return r


func is_playing() -> bool:
	return _state == State.TRACKING or _state == State.IMPACT


## Starts a cutscene. on_done always runs once at the end; on_skip runs first if skipped.
func play(shots: Array, on_done: Callable, on_skip: Callable = Callable(), looping: bool = false) -> void:
	if is_playing():
		stop(false)
	if not _owns_cinematic_lock:
		_previous_cinematic_active = GameBus.cinematic_active
		_owns_cinematic_lock = true
	_unlock_pending = false
	_shots = shots
	_on_done = on_done
	_on_skip = on_skip
	_looping = looping
	_state = State.TRACKING
	_total = 0.0
	_bars = 0.0
	_shake_trauma = 0.0
	_sub_left = 0.0
	_sub_total = 0.0
	_sub_alpha = 0.0
	_speaker.text = ""
	_subtitle.text = ""
	_hint.text = "[%s]  Skip" % InputConfig.action_key("dodge")
	var current := get_viewport().get_camera_3d()
	if current != _camera:
		_return_camera = current
	GameBus.cinematic_active = true
	_start_shot(0)
	_camera.current = true


func stop(run_done: bool = true) -> void:
	if not is_playing():
		return
	_index = -1
	_state = State.RESTORING
	_unlock_pending = true
	_speaker.text = ""
	_subtitle.text = ""
	_sub_left = 0.0
	_sub_total = 0.0
	_sub_alpha = 0.0
	_shake_trauma = 0.0
	_bars = 0.0
	GameBus.voice_requested.emit("")
	_cancel_impact_slowmo()
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_fade.color.a = 0.0
	_flash.color.a = 0.0
	_camera.current = false
	if is_instance_valid(_return_camera):
		_return_camera.current = true
	var done := _on_done
	_on_done = Callable()
	_on_skip = Callable()
	_apply_overlay()
	if run_done and done.is_valid():
		done.call()
	if _state != State.RESTORING:
		_unlock_pending = false


func say(text: String, seconds: float, speaker: String = "") -> void:
	_subtitle.text = text
	_speaker.text = speaker.to_upper()
	_sub_left = seconds
	_sub_total = maxf(seconds, 0.25)
	_sub_alpha = 0.01


func fade_from_black(seconds: float) -> void:
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade.color.a = 1.0
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade, "color:a", 0.0, seconds)


func flash(color: Color = Color(1.0, 0.95, 0.88, 0.72), duration: float = 0.42) -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash.color = color
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, maxf(duration, 0.08)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func shake(trauma: float = 0.45) -> void:
	_shake_trauma = clampf(_shake_trauma + trauma, 0.0, 1.0)


func impact_slowmo(duration_sec: float = 0.30, impact_scale: float = 0.22) -> void:
	if not is_playing():
		return
	if _state != State.IMPACT:
		_resume_state = State.TRACKING
	_state = State.IMPACT
	_impact_until_usec = maxi(_impact_until_usec, Time.get_ticks_usec() + int(maxf(duration_sec, 0.0) * 1_000_000.0))
	var vfx := get_tree().root.find_child("VfxManager", true, false)
	if vfx and vfx.has_method("trigger_cinematic_slowmo"):
		vfx.call("trigger_cinematic_slowmo", duration_sec, impact_scale)
		_owns_impact_slowmo = true


func _cancel_impact_slowmo() -> void:
	_impact_until_usec = 0
	if not _owns_impact_slowmo:
		return
	_owns_impact_slowmo = false
	var vfx := get_tree().root.find_child("VfxManager", true, false) if is_inside_tree() else null
	if vfx and vfx.has_method("cancel_cinematic_slowmo"):
		vfx.call("cancel_cinematic_slowmo")


func _start_shot(i: int) -> void:
	_index = i
	_t = 0.0
	_fired = 0
	if _state != State.IMPACT:
		_state = State.TRACKING
	_apply_camera()


func _process(delta: float) -> void:
	if _unlock_pending:
		_unlock_pending = false
		if _state == State.RESTORING:
			_state = State.IDLE
			if _owns_cinematic_lock:
				GameBus.cinematic_active = _previous_cinematic_active
				_owns_cinematic_lock = false
	if _state == State.IMPACT and Time.get_ticks_usec() >= _impact_until_usec:
		_state = _resume_state
		_impact_until_usec = 0
		_owns_impact_slowmo = false
	_bars = move_toward(_bars, 1.0 if is_playing() and not _looping else 0.0, delta * 2.2)
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 1.45)
	if _sub_left > 0.0:
		_sub_left -= delta
		var elapsed := _sub_total - _sub_left
		var fade_in := clampf(elapsed / 0.18, 0.0, 1.0)
		var fade_out := clampf(_sub_left / 0.25, 0.0, 1.0)
		_sub_alpha = minf(fade_in, fade_out)
		if _sub_left <= 0.0:
			_subtitle.text = ""
			_speaker.text = ""
			_sub_alpha = 0.0
	_apply_overlay()
	if not is_playing():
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


func _ease_factor(raw_t: float, mode: String) -> float:
	match mode:
		"linear":
			return raw_t
		"ease_out":
			return 1.0 - pow(1.0 - raw_t, 2.4)
		"ease_in":
			return pow(raw_t, 2.2)
		_:
			return lerpf(raw_t, smoothstep(0.0, 1.0, raw_t), 0.65)


func _apply_camera() -> void:
	var s: Dictionary = _shots[_index]
	var raw_k := clampf(_t / maxf(float(s["dur"]), 0.01), 0.0, 1.0)
	var k := _ease_factor(raw_k, String(s.get("ease", "smooth")))
	var p_from: Vector3 = s["from"]
	var p_to: Vector3 = s.get("to", p_from)
	var pos: Vector3
	if s.has("via"):
		var via: Vector3 = s["via"]
		var u := 1.0 - k
		pos = u * u * p_from + 2.0 * u * k * via + k * k * p_to
	else:
		pos = p_from.lerp(p_to, k)
	var look: Vector3 = (s["look"] as Vector3).lerp(s.get("look_to", s["look"]), k)
	# Slow handheld drift + trauma shake kick keeps every frame alive and visceral.
	var c := _total
	look += Vector3(sin(c * 0.9), sin(c * 1.3 + 1.0), 0.0) * 0.032
	var shake_pow := _shake_trauma * _shake_trauma
	if shake_pow > 0.0001:
		pos += Vector3(sin(c * 53.0), cos(c * 61.0), sin(c * 43.0) * 0.5) * (shake_pow * 0.34)
		look += Vector3(cos(c * 47.0), sin(c * 59.0), 0.0) * (shake_pow * 0.22)
	_camera.look_at_from_position(pos, look, Vector3.UP)
	var roll_deg := lerpf(float(s.get("roll", 0.0)), float(s.get("roll_to", s.get("roll", 0.0))), k)
	_camera.rotate_object_local(Vector3.BACK, deg_to_rad(roll_deg + sin(c * 41.0) * shake_pow * 2.2))
	_camera.fov = lerpf(float(s.get("fov", 45.0)), float(s.get("fov_to", s.get("fov", 45.0))), k)
	var focus_from := float(s.get("focus", 14.0))
	var focus_to := float(s.get("focus_to", focus_from))
	var focus := lerpf(focus_from, focus_to, k)
	var focus_span := maxf(float(s.get("focus_span", 4.0)), 0.5)
	_camera_attributes.dof_blur_near_distance = maxf(0.1, focus - focus_span)
	_camera_attributes.dof_blur_near_transition = maxf(0.2, focus_span * 0.55)
	_camera_attributes.dof_blur_far_distance = focus + focus_span
	_camera_attributes.dof_blur_far_transition = maxf(0.5, focus_span * 1.5)
	_camera_attributes.dof_blur_amount = float(s.get("dof_amount", 0.08))


func _apply_overlay() -> void:
	var h := _layer.get_viewport().get_visible_rect().size.y * BAR_RATIO * smoothstep(0.0, 1.0, _bars)
	_top.offset_bottom = h
	_bottom.offset_top = -h
	_top.visible = _bars > 0.0
	_bottom.visible = _bars > 0.0
	_top_rule.offset_top = h - 1.0
	_top_rule.offset_bottom = h
	_top_rule.visible = _bars > 0.1
	_bottom_rule.offset_top = -h
	_bottom_rule.offset_bottom = -h + 1.0
	_bottom_rule.visible = _bars > 0.1
	_subtitle.modulate.a = _sub_alpha
	_speaker.modulate.a = _sub_alpha
	_hint.visible = is_playing() and not _looping


func _input(event: InputEvent) -> void:
	if not is_playing() or _looping:
		return
	var pressed := false
	if event is InputEventKey:
		pressed = event.pressed and not event.echo and (event.keycode == KEY_SPACE or event.physical_keycode == KEY_SPACE)
	elif event is InputEventJoypadButton:
		pressed = event.pressed and event.button_index == JOY_BUTTON_A
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	var skip_callback := _on_skip
	if skip_callback.is_valid():
		skip_callback.call()
	if is_playing():
		stop()
