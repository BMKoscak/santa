class_name CameraRig
extends Node3D

## Smooth third-person over-the-shoulder Souls camera rig with lock-on framing,
## directional trauma shake, FOV punch, and automatic mouse capture management.

const BASE_FOV: float = 62.0
const NEAR_CLIP: float = 0.15
const FAR_CLIP: float = 220.0

const PIVOT_HEIGHT: float = 1.65
const FREE_SHOULDER_OFFSET: float = 0.55
const LOCK_SHOULDER_OFFSET: float = 0.42
const FREE_ARM_LENGTH: float = 4.6
const LOCK_ARM_MIN: float = 5.0
const LOCK_ARM_MAX: float = 6.8

const MIN_PITCH: float = -0.92
const MAX_PITCH: float = 0.52
const MOUSE_SENSITIVITY: float = 0.0026
const STICK_SENSITIVITY: float = 2.6
const HELP_TURN_SPEED: float = 1.7 # camera help: how fast sidestepping swings the view

var _target: Node3D = null
var _lock_target: Node3D = null

var _yaw_pivot: Node3D = null
var _pitch_pivot: Node3D = null
var _spring_arm: SpringArm3D = null
var _camera: Camera3D = null

var _yaw: float = 0.0
var _pitch: float = -0.18
var _current_yaw: float = 0.0
var _current_pitch: float = -0.18
var _shoulder_offset: float = FREE_SHOULDER_OFFSET
var _arm_length: float = FREE_ARM_LENGTH

var _trauma: float = 0.0
var _shake_time: float = 0.0
var _shake_dir: Vector2 = Vector2(1.0, 0.3)
var _fov_punch: float = 0.0
var _last_menu_open: bool = false
var _initialized: bool = false


func _ready() -> void:
	_ensure_rig_nodes()
	var bus := _get_game_bus()
	if bus != null:
		if not bus.camera_juice_requested.is_connected(_on_camera_juice_requested):
			bus.camera_juice_requested.connect(_on_camera_juice_requested)
		_last_menu_open = bool(bus.practice_menu_open)
	if _is_interactive_display() and not _last_menu_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_initialized = true


func _exit_tree() -> void:
	var bus := _get_game_bus()
	if bus != null and bus.camera_juice_requested.is_connected(_on_camera_juice_requested):
		bus.camera_juice_requested.disconnect(_on_camera_juice_requested)


func _ensure_rig_nodes() -> void:
	if _yaw_pivot == null:
		_yaw_pivot = Node3D.new()
		_yaw_pivot.name = "YawPivot"
		add_child(_yaw_pivot)

	if _pitch_pivot == null:
		_pitch_pivot = Node3D.new()
		_pitch_pivot.name = "PitchPivot"
		_yaw_pivot.add_child(_pitch_pivot)

	if _spring_arm == null:
		_spring_arm = SpringArm3D.new()
		_spring_arm.name = "SpringArm3D"
		_spring_arm.spring_length = FREE_ARM_LENGTH
		_spring_arm.margin = 0.28
		# Collide only with static world geometry so the camera never snaps onto boss/player capsules.
		_spring_arm.collision_mask = 1
		var shape := SphereShape3D.new()
		shape.radius = 0.22
		_spring_arm.shape = shape
		_pitch_pivot.add_child(_spring_arm)

	if _camera == null:
		_camera = Camera3D.new()
		_camera.name = "Camera3D"
		_camera.fov = BASE_FOV
		_camera.near = NEAR_CLIP
		_camera.far = FAR_CLIP
		_camera.current = true
		_spring_arm.add_child(_camera)


func setup(target_player: Node3D) -> void:
	_target = target_player
	_ensure_rig_nodes()
	if is_instance_valid(_target):
		global_position = _target.global_position + Vector3(0.0, PIVOT_HEIGHT, 0.0)
	_apply_rig_transforms()


func set_lock_target(target: Node3D) -> void:
	if is_instance_valid(target):
		_lock_target = target
	else:
		_lock_target = null


func set_camera_angles(yaw: float, pitch: float) -> void:
	_yaw = yaw
	_pitch = clampf(pitch, MIN_PITCH, MAX_PITCH)
	_current_yaw = _yaw
	_current_pitch = _pitch
	_apply_rig_transforms()


func get_camera() -> Camera3D:
	_ensure_rig_nodes()
	return _camera


func get_yaw() -> float:
	return _current_yaw


func _unhandled_input(event: InputEvent) -> void:
	var bus := _get_game_bus()
	var menu_open: bool = bus != null and bool(bus.is_input_locked())

	if menu_open:
		return

	if event is InputEventMouseButton and event.pressed:
		if _is_interactive_display() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if not is_instance_valid(_lock_target):
			_yaw -= event.relative.x * MOUSE_SENSITIVITY * GameSettings.mouse_speed
			_pitch = clampf(_pitch - event.relative.y * MOUSE_SENSITIVITY * GameSettings.mouse_speed, MIN_PITCH, MAX_PITCH)


func _process(delta: float) -> void:
	if not _initialized:
		return

	_sync_mouse_mode()
	_handle_right_stick(delta)
	_update_follow_and_lock(delta)
	_update_shake_and_fov(delta)


func _sync_mouse_mode() -> void:
	if not _is_interactive_display():
		return
	var bus := _get_game_bus()
	if bus == null:
		return
	var menu_open: bool = bool(bus.practice_menu_open)
	if menu_open != _last_menu_open:
		_last_menu_open = menu_open
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if menu_open else Input.MOUSE_MODE_CAPTURED


func _handle_right_stick(delta: float) -> void:
	var bus := _get_game_bus()
	if bus != null and bool(bus.is_input_locked()):
		return
	if is_instance_valid(_lock_target):
		return

	if GameSettings.camera_help:
		_yaw -= Input.get_axis("move_left", "move_right") * HELP_TURN_SPEED * delta

	var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(rx) > 0.16:
		_yaw -= rx * STICK_SENSITIVITY * delta
	if absf(ry) > 0.16:
		_pitch = clampf(_pitch - ry * STICK_SENSITIVITY * 0.72 * delta, MIN_PITCH, MAX_PITCH)


func _update_follow_and_lock(delta: float) -> void:
	if not is_instance_valid(_target):
		return

	var player_anchor := _target.global_position + Vector3(0.0, PIVOT_HEIGHT, 0.0)
	var desired_shoulder: float = FREE_SHOULDER_OFFSET
	var desired_arm: float = FREE_ARM_LENGTH
	var desired_anchor: Vector3 = player_anchor

	if is_instance_valid(_lock_target):
		var boss_chest := _lock_target.global_position + Vector3(0.0, 2.35, 0.0)
		if _lock_target.has_method("get_lock_on_point"):
			var custom_pt: Variant = _lock_target.call("get_lock_on_point")
			if custom_pt is Vector3:
				boss_chest = custom_pt
		var to_boss := boss_chest - player_anchor
		var horiz := Vector2(to_boss.x, to_boss.z)
		var dist := horiz.length()

		if dist > 0.3:
			_yaw = atan2(-to_boss.x, -to_boss.z)
			# Frame both player (lower-left/center third) and towering 3.8m Saint Nicholas clearly.
			var target_angle_y := atan2(to_boss.y + 0.35, maxf(dist, 2.0))
			_pitch = clampf(target_angle_y - 0.14, -0.45, 0.38)

		# Gently blend focal anchor toward boss upper mass as fight gets close.
		var boss_weight := clampf(remap(dist, 3.0, 18.0, 0.24, 0.34), 0.20, 0.36)
		desired_anchor = player_anchor.lerp(Vector3(boss_chest.x, player_anchor.y + 0.55, boss_chest.z), boss_weight)
		desired_anchor.y = maxf(desired_anchor.y, player_anchor.y + 0.15)
		desired_shoulder = LOCK_SHOULDER_OFFSET
		desired_arm = clampf(remap(dist, 3.5, 16.0, LOCK_ARM_MIN, LOCK_ARM_MAX), LOCK_ARM_MIN, LOCK_ARM_MAX)

		var yaw_t := 1.0 - exp(-9.5 * delta)
		var pitch_t := 1.0 - exp(-7.5 * delta)
		_current_yaw = lerp_angle(_current_yaw, _yaw, yaw_t)
		_current_pitch = lerpf(_current_pitch, _pitch, pitch_t)
	else:
		var free_t := 1.0 - exp(-18.0 * delta)
		_current_yaw = lerp_angle(_current_yaw, _yaw, free_t)
		_current_pitch = lerpf(_current_pitch, _pitch, free_t)

	var pos_t := 1.0 - exp(-12.0 * delta)
	global_position = global_position.lerp(desired_anchor, pos_t)
	_shoulder_offset = lerpf(_shoulder_offset, desired_shoulder, 1.0 - exp(-8.0 * delta))
	_arm_length = lerpf(_arm_length, desired_arm, 1.0 - exp(-6.5 * delta))

	_apply_rig_transforms()


func _apply_rig_transforms() -> void:
	if _yaw_pivot == null or _pitch_pivot == null or _spring_arm == null:
		return
	_yaw_pivot.rotation = Vector3(0.0, _current_yaw, 0.0)
	_pitch_pivot.rotation = Vector3(_current_pitch, 0.0, 0.0)
	_pitch_pivot.position = Vector3(_shoulder_offset, 0.0, 0.0)
	_spring_arm.spring_length = _arm_length


func _update_shake_and_fov(delta: float) -> void:
	if _camera == null:
		return

	_shake_time += delta
	if _trauma > 0.0:
		_trauma = maxf(_trauma - delta * 1.95, 0.0)

	var shake_pow := _trauma * _trauma
	var wave_x := sin(_shake_time * 57.0) * 0.65 + cos(_shake_time * 91.0) * 0.35
	var wave_y := cos(_shake_time * 63.0) * 0.65 + sin(_shake_time * 83.0) * 0.35
	var offset_mag := shake_pow * 0.38

	var kick_x := (_shake_dir.x * 0.55 + wave_x * 0.85) * offset_mag
	var kick_y := (_shake_dir.y * 0.55 + wave_y * 0.85) * offset_mag
	_camera.h_offset = kick_x
	_camera.v_offset = kick_y
	_camera.rotation.z = sin(_shake_time * 49.0) * shake_pow * 0.042

	if _fov_punch > 0.0:
		_fov_punch = maxf(_fov_punch - delta * 22.0, 0.0)
	_camera.fov = BASE_FOV + _fov_punch


func _on_camera_juice_requested(trauma: float, _hitstop_sec: float, shockwave_strength: float, _chromatic_strength: float, world_origin: Vector3) -> void:
	_trauma = clampf(_trauma + trauma * 0.95 * GameSettings.shake, 0.0, 1.0)
	if shockwave_strength > 0.15 or trauma >= 0.45:
		_fov_punch = maxf(_fov_punch, clampf(shockwave_strength * 7.5 + trauma * 3.5, 0.0, 10.5) * GameSettings.shake)

	if _camera != null and world_origin != Vector3.ZERO:
		var to_origin := world_origin - _camera.global_position
		if to_origin.length_squared() > 0.001:
			var local_dir := _camera.global_basis.inverse() * to_origin.normalized()
			var d := Vector2(local_dir.x, local_dir.y)
			if d.length_squared() > 0.01:
				_shake_dir = d.normalized()


func _is_interactive_display() -> bool:
	return DisplayServer.get_name() != "headless"


func _get_game_bus() -> Node:
	if is_inside_tree():
		return get_node_or_null("/root/GameBus")
	return null
