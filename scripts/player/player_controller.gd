class_name PlayerController
extends CharacterBody3D

## Responsive Souls-like Pilgrim Knight controller for "Saint Nicholas, Lord of Ash & Frost".
## Features 0.18s input buffering, i-frame dodge roll, 3-step greatsword combo,
## charged heavy attack, Sekiro-style 0.22s parry/deflect, "Ashen Hearthcleave" weapon art,
## visceral riposte finisher, Hearth Flask healing, lock-on tracking, and procedural animations.

const LAYER_WORLD: int = 1
const LAYER_PLAYER: int = 2
const LAYER_BOSS: int = 4
const LAYER_PLAYER_HURTBOX: int = 8
const LAYER_DESTRUCTIBLE: int = 32

const NORMAL_COLLISION_MASK: int = LAYER_WORLD | LAYER_BOSS | LAYER_DESTRUCTIBLE
const IFRAME_COLLISION_MASK: int = LAYER_WORLD | LAYER_DESTRUCTIBLE

const MAX_HP: float = 100.0
const MAX_STAMINA: float = 100.0
const MAX_FOCUS: float = 100.0
const MAX_FLASKS: int = 5

const STAMINA_REGEN_RATE: float = 34.0
const STAMINA_REGEN_DELAY: float = 0.55
const FOCUS_GAIN_HIT: float = 8.0
const FOCUS_GAIN_PARRY: float = 18.0
const FLASK_HEAL_AMOUNT: float = 55.0

const RUN_SPEED: float = 6.6
const STRAFE_SPEED: float = 5.8
const HEAL_WALK_SPEED: float = 2.4
const GRAVITY: float = 24.0
const TURN_SPEED: float = 13.0
const STEP_LENGTH: float = 1.45 # metres covered per footfall

const INPUT_BUFFER_WINDOW: float = 0.18
const LOCK_ON_RANGE: float = 45.0
const RIPOSTE_RANGE: float = 3.2

const ROLL_DURATION: float = 0.52
const ROLL_IFRAME_START: float = 0.04
const ROLL_IFRAME_END: float = 0.34
const ROLL_STAMINA_COST: float = 20.0

const PARRY_WINDOW_DURATION: float = 0.22
const PARRY_MIN_DURATION: float = 0.30
const GUARD_DAMAGE_REDUCTION: float = 0.70
const GUARD_STAMINA_RATIO: float = 0.22

const HEAVY_CHARGE_THRESHOLD: float = 0.38
const HEAVY_MAX_HOLD: float = 0.92
const HEAVY_TAP_DMG: float = 105.0
const HEAVY_TAP_POSTURE: float = 28.0
const HEAVY_TAP_STAMINA: float = 24.0
const HEAVY_CHARGED_DMG: float = 165.0
const HEAVY_CHARGED_POSTURE: float = 48.0
const HEAVY_CHARGED_STAMINA: float = 34.0

const WEAPON_ART_FOCUS_COST: float = 25.0
const WEAPON_ART_STAMINA_COST: float = 25.0
const WEAPON_ART_DURATION: float = 0.78
const WEAPON_ART_MELEE_DMG: float = 95.0
const WEAPON_ART_MELEE_POSTURE: float = 26.0
const WEAPON_ART_WAVE_DMG: float = 155.0
const WEAPON_ART_WAVE_POSTURE: float = 34.0
const WEAPON_ART_WAVE_SPEED: float = 18.0
const WEAPON_ART_WAVE_LIFETIME: float = 0.65

const RIPOSTE_DURATION: float = 0.95
const RIPOSTE_IMPACT_TIME: float = 0.42
const RIPOSTE_DAMAGE: float = 360.0

const HEAL_DURATION: float = 0.90
const HEAL_APPLY_TIME: float = 0.50

const HITSTUN_DURATION: float = 0.34
const GUARD_BREAK_DURATION: float = 0.95

const LIGHT_STEPS: Array[Dictionary] = [
	{
		"name": "slash_rl",
		"damage": 48.0,
		"posture": 14.0,
		"stamina": 14.0,
		"duration": 0.50,
		"active_start": 0.13,
		"active_end": 0.29,
		"cancel_time": 0.30,
		"lunge": 4.2,
	},
	{
		"name": "slash_lr",
		"damage": 56.0,
		"posture": 18.0,
		"stamina": 16.0,
		"duration": 0.52,
		"active_start": 0.12,
		"active_end": 0.28,
		"cancel_time": 0.31,
		"lunge": 4.8,
	},
	{
		"name": "spin_finisher",
		"damage": 74.0,
		"posture": 26.0,
		"stamina": 20.0,
		"duration": 0.66,
		"active_start": 0.17,
		"active_end": 0.38,
		"cancel_time": 0.42,
		"lunge": 6.4,
	},
]

const TRAIL_DEFAULT := Color(0.86, 0.72, 0.48)
const TRAIL_CHARGED := Color(1.0, 0.78, 0.20)
const TRAIL_PARRY := Color(1.0, 0.95, 0.62)
const TRAIL_FLAME := Color(1.0, 0.48, 0.12)

enum State {
	LOCOMOTION,
	DODGE_ROLL,
	LIGHT_COMBO,
	HEAVY_ATTACK,
	PARRY_GUARD,
	WEAPON_ART,
	RIPOSTE,
	HEAL_FLASK,
	HITSTUN,
	GUARD_BREAK,
	DEAD,
}

var max_hp: float = MAX_HP
var hp: float = MAX_HP
var max_stamina: float = MAX_STAMINA
var stamina: float = MAX_STAMINA
var max_focus: float = MAX_FOCUS
var focus: float = 50.0
var max_flasks: int = MAX_FLASKS
var flasks: int = MAX_FLASKS

var _state: State = State.LOCOMOTION
var _state_time: float = 0.0
var _stamina_regen_timer: float = 0.0
var _last_step := 0
var _idle_time: float = 0.0
# Spring joints, legs and the trailing cloak
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _cloak_pivot: Node3D
var _joints: Dictionary = {} # name -> BodyMotion
var _gait := 0.0
var _socket_rest := Quaternion.IDENTITY
var _last_yaw := 0.0
var _parry_flash_timer: float = 0.0

var _buffered_action: String = ""
var _buffer_timer: float = 0.0

var _combo_step: int = 0
var _combo_queued: bool = false
var _hit_targets_this_swing: Dictionary = {}

var _dodge_dir: Vector3 = Vector3.FORWARD
var _lunge_dir: Vector3 = Vector3.FORWARD

var _heavy_charging: bool = false
var _heavy_charge_time: float = 0.0
var _heavy_charge_cued: bool = false
var _heavy_released: bool = false
var _heavy_release_time: float = 0.0
var _heavy_was_charged: bool = false

var _parry_elapsed: float = 0.0
var _parry_holding: bool = false

var _weapon_art_wave_spawned: bool = false
var _weapon_art_slash_active: bool = false

var _riposte_target: Node3D = null
var _riposte_impact_done: bool = false
var _riposte_start_pos: Vector3 = Vector3.ZERO
var _riposte_snap_pos: Vector3 = Vector3.ZERO

var _heal_applied: bool = false

var _camera_rig: Node3D = null
var _lock_target: Node3D = null
var _auto_lock: bool = true # camera help may lock on; off once the player lets go by hand
var _guard_latched: bool = false # tap-to-guard is holding the guard up
var _cutscene_pose: String = ""
var _hurtbox: Area3D = null

var _visual_root: Node3D = null
var _body_pivot: Node3D = null
var _torso_pivot: Node3D = null
var _head_pivot: Node3D = null
var _right_arm_pivot: Node3D = null
var _left_arm_pivot: Node3D = null
var _weapon_socket: Node3D = null
var _weapon_tip: Node3D = null
var _weapon_trail: Node3D = null
var _flask_mesh: MeshInstance3D = null

var _stats_dirty: bool = true
var _last_emitted_hp: float = -1.0
var _last_emitted_stamina: float = -1.0
var _last_emitted_focus: float = -1.0
var _last_emitted_flasks: int = -1


func _ready() -> void:
	add_to_group("player")
	collision_layer = LAYER_PLAYER
	collision_mask = NORMAL_COLLISION_MASK
	floor_snap_length = 0.35

	_build_collision_and_hurtbox()
	_build_visuals()
	_emit_stats(true)


func _build_collision_and_hurtbox() -> void:
	var body_col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if body_col == null:
		body_col = CollisionShape3D.new()
		body_col.name = "CollisionShape3D"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.38
		cap.height = 1.80
		body_col.shape = cap
		body_col.position = Vector3(0.0, 0.90, 0.0)
		add_child(body_col)

	_hurtbox = get_node_or_null("Hurtbox") as Area3D
	if _hurtbox == null:
		_hurtbox = Area3D.new()
		_hurtbox.name = "Hurtbox"
		_hurtbox.add_to_group("hitbox_debug")
		_hurtbox.collision_layer = LAYER_PLAYER_HURTBOX
		_hurtbox.collision_mask = 0
		_hurtbox.monitoring = false
		_hurtbox.monitorable = true
		var hshape := CollisionShape3D.new()
		hshape.name = "CollisionShape3D"
		var hcap := CapsuleShape3D.new()
		hcap.radius = 0.44
		hcap.height = 1.86
		hshape.shape = hcap
		hshape.position = Vector3(0.0, 0.93, 0.0)
		_hurtbox.add_child(hshape)
		add_child(_hurtbox)


func _build_visuals() -> void:
	if _visual_root != null:
		return

	_visual_root = ModelFactory.build_player_visual()
	_visual_root.name = "PlayerVisual"
	add_child(_visual_root)

	_body_pivot = _visual_root.find_child("BodyPivot", true, false) as Node3D
	_torso_pivot = _visual_root.find_child("TorsoPivot", true, false) as Node3D
	_head_pivot = _visual_root.find_child("HeadPivot", true, false) as Node3D
	_right_arm_pivot = _visual_root.find_child("RightArmPivot", true, false) as Node3D
	_left_arm_pivot = _visual_root.find_child("LeftArmPivot", true, false) as Node3D
	_weapon_socket = _visual_root.find_child("WeaponSocket", true, false) as Node3D
	_weapon_tip = _visual_root.find_child("WeaponTip", true, false) as Node3D
	if _weapon_socket != null:
		_socket_rest = _weapon_socket.quaternion

	for joint in ["pos", "body", "torso", "head", "r_arm", "l_arm", "hip_l", "hip_r", "knee_l", "knee_r", "cloak"]:
		_joints[joint] = BodyMotion.new()
	for sfx in ["L", "R"]:
		_hips.append(_visual_root.find_child("Hip" + sfx, true, false) as Node3D)
		_knees.append(_visual_root.find_child("Knee" + sfx, true, false) as Node3D)
	_cloak_pivot = BodyMotion.regroup(_torso_pivot, "CloakPivot", Vector3(0.0, 0.60, 0.14), ["WinterCloak"])

	if _left_arm_pivot != null:
		_flask_mesh = MeshInstance3D.new()
		_flask_mesh.name = "HearthFlaskProp"
		var sphere := SphereMesh.new()
		sphere.radius = 0.095
		sphere.height = 0.21
		_flask_mesh.mesh = sphere
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.62, 0.16)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.52, 0.10)
		mat.emission_energy_multiplier = 3.2
		mat.roughness = 0.15
		_flask_mesh.material_override = mat
		_flask_mesh.position = Vector3(0.0, -0.45, -0.14)
		_flask_mesh.visible = false
		_left_arm_pivot.add_child(_flask_mesh)

	if ResourceLoader.exists("res://scripts/vfx/weapon_trail_3d.gd"):
		var trail_script: GDScript = load("res://scripts/vfx/weapon_trail_3d.gd") as GDScript
		if trail_script != null:
			var trail_node = trail_script.new()
			if trail_node is Node3D:
				_weapon_trail = trail_node
				_weapon_trail.name = "WeaponTrail3D"
				add_child(_weapon_trail)
				if _weapon_trail.has_method("setup") and _weapon_socket != null and _weapon_tip != null:
					_weapon_trail.setup(_weapon_socket, _weapon_tip, TRAIL_DEFAULT)
				if _weapon_trail.has_method("set_emitting"):
					_weapon_trail.set_emitting(false)


func set_camera_rig(rig: Node3D) -> void:
	_camera_rig = rig
	if _camera_rig != null and _camera_rig.has_method("setup"):
		_camera_rig.setup(self)


func reset_for_respawn(spawn_pos: Vector3, yaw: float = 0.0) -> void:
	global_position = spawn_pos
	velocity = Vector3.ZERO
	rotation = Vector3(0.0, yaw, 0.0)
	collision_mask = NORMAL_COLLISION_MASK

	_state = State.LOCOMOTION
	_state_time = 0.0
	_buffered_action = ""
	_buffer_timer = 0.0
	_combo_step = 0
	_combo_queued = false
	_hit_targets_this_swing.clear()
	_heavy_charging = false
	_heavy_released = false
	_parry_holding = false
	_parry_elapsed = 0.0
	_riposte_target = null
	_weapon_art_wave_spawned = false
	_weapon_art_slash_active = false
	_heal_applied = false
	if _flask_mesh != null:
		_flask_mesh.visible = false

	_set_lock_target(null)
	set_visual_weapon_trail(false, TRAIL_DEFAULT)
	_reset_pose_immediate()
	refill_all()

	if _camera_rig != null:
		if _camera_rig.has_method("set_lock_target"):
			_camera_rig.set_lock_target(null)
		if _camera_rig.has_method("set_camera_angles"):
			_camera_rig.set_camera_angles(yaw, -0.18)


func refill_all() -> void:
	hp = max_hp
	stamina = max_stamina
	focus = max_focus
	flasks = max_flasks
	_stamina_regen_timer = 0.0
	_stats_dirty = true
	_emit_stats(true)


func toggle_lock_on() -> void:
	if _state == State.DEAD:
		return
	if is_instance_valid(_lock_target):
		_set_lock_target(null)
		return

	var best: Node3D = null
	var best_dist_sq: float = LOCK_ON_RANGE * LOCK_ON_RANGE
	for node in get_tree().get_nodes_in_group("boss"):
		if not (node is Node3D):
			continue
		var boss := node as Node3D
		if boss.has_method("get_hp") and float(boss.get_hp()) <= 0.0:
			continue
		var d_sq := global_position.distance_squared_to(boss.global_position)
		if d_sq <= best_dist_sq:
			best_dist_sq = d_sq
			best = boss

	_set_lock_target(best)


func _set_lock_target(target: Node3D) -> void:
	if _lock_target == target:
		return
	_lock_target = target
	if _camera_rig != null and _camera_rig.has_method("set_lock_target"):
		_camera_rig.set_lock_target(_lock_target)
	var bus := _get_game_bus()
	if bus != null:
		bus.lock_on_changed.emit(is_instance_valid(_lock_target), _lock_target)


func get_lock_target() -> Node3D:
	return _lock_target if is_instance_valid(_lock_target) else null


func is_invulnerable() -> bool:
	if _state == State.RIPOSTE:
		return true
	if _state == State.DODGE_ROLL:
		return _state_time >= ROLL_IFRAME_START and _state_time <= ROLL_IFRAME_END
	return false


func is_parry_window_active() -> bool:
	return _state == State.PARRY_GUARD and _parry_elapsed <= PARRY_WINDOW_DURATION


func set_cutscene_pose(pose_id: String) -> void:
	_cutscene_pose = pose_id


func get_state_name() -> String:
	return State.keys()[_state]


func set_visual_weapon_trail(enabled: bool, color: Color = TRAIL_DEFAULT) -> void:
	if _weapon_trail == null:
		return
	if _weapon_trail.has_method("set_color"):
		_weapon_trail.set_color(color, 2.8 if enabled else 1.8)
	if _weapon_trail.has_method("set_emitting"):
		_weapon_trail.set_emitting(enabled)


func force_state_for_test(state: String) -> void:
	var key := state.strip_edges().to_upper()
	_state_time = 0.0
	_buffered_action = ""
	_buffer_timer = 0.0
	_hit_targets_this_swing.clear()
	collision_mask = NORMAL_COLLISION_MASK
	if _flask_mesh != null:
		_flask_mesh.visible = false
	set_visual_weapon_trail(false, TRAIL_DEFAULT)

	match key:
		"LOCOMOTION", "IDLE":
			_state = State.LOCOMOTION
		"DODGE", "DODGE_ROLL":
			_state = State.DODGE_ROLL
			_state_time = 0.12
			_dodge_dir = _get_forward()
			collision_mask = IFRAME_COLLISION_MASK
		"LIGHT", "LIGHT_COMBO":
			_state = State.LIGHT_COMBO
			_combo_step = 0
			_combo_queued = false
		"HEAVY", "HEAVY_ATTACK":
			_state = State.HEAVY_ATTACK
			_heavy_charging = false
			_heavy_released = true
			_heavy_release_time = 0.0
			_heavy_was_charged = true
		"PARRY", "PARRY_GUARD":
			_state = State.PARRY_GUARD
			_parry_elapsed = 0.0
			_parry_holding = true
		"WEAPON_ART":
			_state = State.WEAPON_ART
			_weapon_art_wave_spawned = false
			_weapon_art_slash_active = false
		"RIPOSTE":
			_state = State.RIPOSTE
			_riposte_impact_done = false
		"HEAL", "HEAL_FLASK":
			_state = State.HEAL_FLASK
			_heal_applied = false
			if _flask_mesh != null:
				_flask_mesh.visible = true
		"HITSTUN":
			_state = State.HITSTUN
		"GUARD_BREAK":
			_state = State.GUARD_BREAK
		"DEAD":
			_state = State.DEAD
		_:
			push_warning("PlayerController.force_state_for_test: unknown state '%s'" % state)


func take_hit(hit_data: Dictionary) -> Dictionary:
	if _state == State.DEAD or GameBus.cinematic_active:
		return CombatTypes.make_result("immune", 0.0)

	var dmg: float = float(hit_data.get("damage", 0.0))
	var hit_pos: Vector3 = hit_data.get("hit_pos", global_position + Vector3(0.0, 1.25, 0.0))
	var hit_dir: Vector3 = hit_data.get("hit_dir", -_get_forward())
	var can_be_parried: bool = bool(hit_data.get("can_be_parried", true))
	var is_heavy: bool = bool(hit_data.get("is_heavy", false))

	if hit_dir.length_squared() > 0.0001:
		hit_dir = hit_dir.normalized()
	else:
		hit_dir = -_get_forward()

	# 1. Dodge roll i-frames & riposte immunity checked first so skill play still shines in God Mode.
	if _state == State.RIPOSTE:
		return CombatTypes.make_result("immune", 0.0)
	if _state == State.DODGE_ROLL and _state_time >= ROLL_IFRAME_START and _state_time <= ROLL_IFRAME_END:
		return CombatTypes.make_result("dodged", 0.0)

	var bus := _get_game_bus()

	# 2. Sekiro Deflect / Parry active window.
	if is_parry_window_active() and can_be_parried:
		focus = minf(focus + FOCUS_GAIN_PARRY, max_focus)
		_stats_dirty = true
		_parry_flash_timer = 0.24
		set_visual_weapon_trail(true, TRAIL_PARRY)
		if bus != null:
			var clash_pos := global_position + Vector3(0.0, 1.35, 0.0) + _get_forward() * 0.72
			bus.player_parried.emit(clash_pos, true)
			bus.vfx_requested.emit("parry_flash", clash_pos, hit_dir, 1.0)
			bus.sfx_requested.emit("parry_clang", clash_pos, 1.0, 2.0)
			bus.camera_juice_requested.emit(0.65, 0.09, 0.9, 0.75, clash_pos)
		_emit_stats(false)
		return CombatTypes.make_result("parried", 0.0)

	# 3. Practice God Mode ignores remaining damage.
	if bus != null and bool(bus.practice_god_mode):
		return CombatTypes.make_result("immune", 0.0)

	# 4. Holding Guard past parry window.
	if _state == State.PARRY_GUARD and _parry_elapsed > PARRY_WINDOW_DURATION:
		var chip: float = dmg * (1.0 - GUARD_DAMAGE_REDUCTION)
		var stam_cost: float = dmg * GUARD_STAMINA_RATIO
		_spend_stamina(stam_cost)
		hp = maxf(hp - chip, 0.0)
		_stats_dirty = true

		velocity.x += hit_dir.x * 3.8
		velocity.z += hit_dir.z * 3.8

		if bus != null:
			var block_pos := global_position + Vector3(0.0, 1.25, 0.0) + _get_forward() * 0.58
			bus.player_damaged.emit(chip, block_pos, hit_dir, true)
			bus.vfx_requested.emit("spark_hit", block_pos, hit_dir, 0.85)
			bus.sfx_requested.emit("guard_block", block_pos, 1.0, 0.0)
			bus.camera_juice_requested.emit(0.28, 0.03, 0.25, 0.2, block_pos)

		if hp <= 0.0:
			_enter_death()
		elif not _is_infinite_stamina() and stamina <= 0.01:
			_enter_guard_break()

		_emit_stats(false)
		return CombatTypes.make_result("blocked", chip)

	# 5. Clean hit.
	hp = maxf(hp - dmg, 0.0)
	_stats_dirty = true
	if _visual_root != null:
		ModelFactory.flash_damage(_visual_root, Color(1.0, 0.35, 0.28), 0.14)

	velocity.x = hit_dir.x * (6.8 if is_heavy else 4.2)
	velocity.z = hit_dir.z * (6.8 if is_heavy else 4.2)

	if bus != null:
		bus.player_damaged.emit(dmg, hit_pos, hit_dir, false)
		bus.vfx_requested.emit("blood_hit", hit_pos, hit_dir, 1.0)
		bus.sfx_requested.emit("player_hurt", global_position, 1.0, 0.5)
		bus.camera_juice_requested.emit(0.45 if is_heavy else 0.32, 0.045 if is_heavy else 0.025, 0.35 if is_heavy else 0.15, 0.45 if is_heavy else 0.25, hit_pos)

	if hp <= 0.0:
		_enter_death()
	else:
		_enter_hitstun()

	_emit_stats(false)
	return CombatTypes.make_result("hit", dmg)


func _physics_process(delta: float) -> void:
	_idle_time += delta
	_state_time += delta

	if _parry_flash_timer > 0.0:
		_parry_flash_timer = maxf(_parry_flash_timer - delta, 0.0)
		if _parry_flash_timer <= 0.0 and _state == State.PARRY_GUARD:
			set_visual_weapon_trail(false, TRAIL_DEFAULT)

	if _buffer_timer > 0.0:
		_buffer_timer = maxf(_buffer_timer - delta, 0.0)
		if _buffer_timer <= 0.0:
			_buffered_action = ""

	# Validate lock-on target (drop if defeated/freed).
	if _lock_target != null:
		if not is_instance_valid(_lock_target):
			_set_lock_target(null)
		elif _lock_target.has_method("get_hp") and float(_lock_target.get_hp()) <= 0.0:
			_set_lock_target(null)

	var bus := _get_game_bus()
	var menu_open: bool = bus != null and bool(bus.is_input_locked())

	if not menu_open and _state != State.DEAD:
		_poll_inputs()
		_help_lock_on(bus)

	_update_stamina_regen(delta)
	_update_state(delta, menu_open)
	_apply_gravity(delta)
	move_and_slide()
	_update_procedural_animation(delta)
	_emit_stats(false)


func _poll_inputs() -> void:
	if Input.is_action_just_pressed("lock_on"):
		toggle_lock_on()
		_auto_lock = is_instance_valid(_lock_target)

	for action_name in ["dodge", "parry_guard", "light_attack", "heavy_attack", "weapon_art", "heal_flask"]:
		if Input.is_action_just_pressed(action_name):
			if GameSettings.guard_toggle:
				var lowering: bool = action_name == "parry_guard" and _guard_latched and _state == State.PARRY_GUARD
				_guard_latched = action_name == "parry_guard" and not lowering
				if lowering:
					continue
			_buffered_action = action_name
			_buffer_timer = INPUT_BUFFER_WINDOW
			if _state == State.LIGHT_COMBO and action_name == "light_attack":
				_combo_queued = true

	if _state == State.PARRY_GUARD:
		_parry_holding = _is_guard_held()


func _is_guard_held() -> bool:
	return _guard_latched if GameSettings.guard_toggle else Input.is_action_pressed("parry_guard")


## Camera help: keeps the boss locked on during the fight, so nobody needs a mouse to face him.
func _help_lock_on(bus: Node) -> void:
	if bus == null or bus.encounter_state != "FIGHTING":
		_auto_lock = true
	elif GameSettings.camera_help and _auto_lock and not is_instance_valid(_lock_target):
		toggle_lock_on()


func _update_stamina_regen(delta: float) -> void:
	if _is_infinite_stamina():
		if stamina < max_stamina:
			stamina = max_stamina
			_stats_dirty = true
		_stamina_regen_timer = 0.0
		return

	if _stamina_regen_timer > 0.0:
		_stamina_regen_timer = maxf(_stamina_regen_timer - delta, 0.0)
		return

	var regen_mult: float = 0.0
	match _state:
		State.LOCOMOTION, State.HEAL_FLASK:
			regen_mult = 1.0
		State.PARRY_GUARD:
			regen_mult = 0.25 if _parry_elapsed > PARRY_WINDOW_DURATION else 0.0
		_:
			regen_mult = 0.0

	if regen_mult > 0.0 and stamina < max_stamina:
		stamina = minf(stamina + STAMINA_REGEN_RATE * regen_mult * delta, max_stamina)
		_stats_dirty = true


func _update_state(delta: float, menu_open: bool) -> void:
	match _state:
		State.LOCOMOTION:
			_tick_locomotion(delta, menu_open)
		State.DODGE_ROLL:
			_tick_dodge_roll(delta)
		State.LIGHT_COMBO:
			_tick_light_combo(delta)
		State.HEAVY_ATTACK:
			_tick_heavy_attack(delta, menu_open)
		State.PARRY_GUARD:
			_tick_parry_guard(delta, menu_open)
		State.WEAPON_ART:
			_tick_weapon_art(delta)
		State.RIPOSTE:
			_tick_riposte(delta)
		State.HEAL_FLASK:
			_tick_heal_flask(delta, menu_open)
		State.HITSTUN:
			_tick_hitstun(delta)
		State.GUARD_BREAK:
			_tick_guard_break(delta)
		State.DEAD:
			velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-8.0 * delta))
			velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-8.0 * delta))


func _tick_locomotion(delta: float, menu_open: bool) -> void:
	if not menu_open and _try_consume_buffered_action(true):
		return

	var move_dir := Vector3.ZERO if menu_open else _get_camera_relative_move_dir()
	var locked := is_instance_valid(_lock_target)
	var speed := STRAFE_SPEED if locked else RUN_SPEED

	var target_vel := move_dir * speed
	var accel := 16.0 if move_dir.length_squared() > 0.01 else 14.0
	velocity.x = lerpf(velocity.x, target_vel.x, 1.0 - exp(-accel * delta))
	velocity.z = lerpf(velocity.z, target_vel.z, 1.0 - exp(-accel * delta))

	if locked:
		_face_world_position(_lock_target.global_position, delta, 14.0)
	elif move_dir.length_squared() > 0.02:
		_face_direction(move_dir, delta, TURN_SPEED)

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz_speed > 1.8:
		# One footfall per half stride, in time with the legs
		if floori(_gait / PI) != _last_step:
			_last_step = floori(_gait / PI)
			var bus := _get_game_bus()
			if bus != null:
				bus.sfx_requested.emit("footstep_snow", global_position, randf_range(0.92, 1.08), -7.0)


func _try_consume_buffered_action(allow_all: bool) -> bool:
	if _buffered_action == "":
		return false

	var act := _buffered_action
	if not allow_all and act != "dodge" and act != "parry_guard" and act != "light_attack" and act != "heavy_attack" and act != "weapon_art":
		return false

	match act:
		"dodge":
			if _can_afford_stamina(ROLL_STAMINA_COST):
				_clear_buffer()
				_enter_dodge_roll()
				return true
		"parry_guard":
			_clear_buffer()
			_enter_parry_guard()
			return true
		"light_attack":
			var riposte_boss := _find_riposte_target()
			if riposte_boss != null:
				_clear_buffer()
				_enter_riposte(riposte_boss)
				return true
			var step_cost: float = float(LIGHT_STEPS[0]["stamina"])
			if _can_afford_stamina(step_cost):
				_clear_buffer()
				_enter_light_combo(0)
				return true
		"heavy_attack":
			if _can_afford_stamina(HEAVY_TAP_STAMINA):
				_clear_buffer()
				_enter_heavy_attack()
				return true
		"weapon_art":
			if focus >= WEAPON_ART_FOCUS_COST and _can_afford_stamina(WEAPON_ART_STAMINA_COST):
				_clear_buffer()
				_enter_weapon_art()
				return true
		"heal_flask":
			if allow_all and flasks > 0:
				_clear_buffer()
				_enter_heal_flask()
				return true
	return false


func _enter_dodge_roll() -> void:
	_spend_stamina(ROLL_STAMINA_COST)
	_state = State.DODGE_ROLL
	_state_time = 0.0
	_hit_targets_this_swing.clear()
	set_visual_weapon_trail(false, TRAIL_DEFAULT)

	var move_dir := _get_camera_relative_move_dir()
	_dodge_dir = move_dir if move_dir.length_squared() > 0.02 else _get_forward()
	_dodge_dir = _dodge_dir.normalized()
	rotation.y = atan2(-_dodge_dir.x, -_dodge_dir.z)

	var bus := _get_game_bus()
	if bus != null:
		bus.vfx_requested.emit("dodge_snow", global_position + Vector3(0.0, 0.1, 0.0), -_dodge_dir, 1.0)
		bus.sfx_requested.emit("dodge_roll", global_position, 1.0, -1.5)


func _tick_dodge_roll(delta: float) -> void:
	var in_iframes := _state_time >= ROLL_IFRAME_START and _state_time <= ROLL_IFRAME_END
	collision_mask = IFRAME_COLLISION_MASK if in_iframes else NORMAL_COLLISION_MASK

	var progress := clampf(_state_time / ROLL_DURATION, 0.0, 1.0)
	var speed := lerpf(11.4, 3.6, progress * progress)
	velocity.x = _dodge_dir.x * speed
	velocity.z = _dodge_dir.z * speed

	if _state_time >= 0.42:
		if _try_consume_buffered_action(false):
			collision_mask = NORMAL_COLLISION_MASK
			return

	if _state_time >= ROLL_DURATION:
		collision_mask = NORMAL_COLLISION_MASK
		_state = State.LOCOMOTION
		_state_time = 0.0
		_face_direction(_dodge_dir, delta, 12.0)


func _enter_light_combo(step_index: int) -> void:
	var step: Dictionary = LIGHT_STEPS[clampi(step_index, 0, LIGHT_STEPS.size() - 1)]
	_spend_stamina(float(step["stamina"]))
	_state = State.LIGHT_COMBO
	_state_time = 0.0
	_combo_step = step_index
	_combo_queued = false
	_hit_targets_this_swing.clear()

	_lunge_dir = _get_attack_facing_dir()
	rotation.y = atan2(-_lunge_dir.x, -_lunge_dir.z)
	set_visual_weapon_trail(false, TRAIL_DEFAULT)

	var bus := _get_game_bus()
	if bus != null:
		var pitch := 0.96 + float(step_index) * 0.08
		bus.sfx_requested.emit("sword_swing", global_position, pitch, -1.0)


func _tick_light_combo(delta: float) -> void:
	var step: Dictionary = LIGHT_STEPS[_combo_step]
	var active_start := float(step["active_start"])
	var active_end := float(step["active_end"])
	var cancel_time := float(step["cancel_time"])
	var duration := float(step["duration"])
	var lunge := float(step["lunge"])

	if _state_time >= active_start - 0.03 and _state_time <= active_end + 0.04:
		set_visual_weapon_trail(true, TRAIL_DEFAULT)
	else:
		set_visual_weapon_trail(false, TRAIL_DEFAULT)

	if _state_time <= active_end:
		var speed := lunge if _state_time < active_start + 0.05 else lunge * 0.25
		velocity.x = _lunge_dir.x * speed
		velocity.z = _lunge_dir.z * speed
	else:
		velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-12.0 * delta))
		velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-12.0 * delta))

	if _state_time >= active_start and _state_time <= active_end:
		_perform_melee_sweep(float(step["damage"]), float(step["posture"]), false, "physical", 3.35)

	if _state_time >= cancel_time:
		if _buffered_action == "dodge" and _can_afford_stamina(ROLL_STAMINA_COST):
			_clear_buffer()
			_enter_dodge_roll()
			return
		if _buffered_action == "parry_guard":
			_clear_buffer()
			_enter_parry_guard()
			return
		if (_combo_queued or _buffered_action == "light_attack") and _combo_step < LIGHT_STEPS.size() - 1:
			var next_cost := float(LIGHT_STEPS[_combo_step + 1]["stamina"])
			if _can_afford_stamina(next_cost):
				_clear_buffer()
				_enter_light_combo(_combo_step + 1)
				return

	if _state_time >= duration:
		set_visual_weapon_trail(false, TRAIL_DEFAULT)
		_state = State.LOCOMOTION
		_state_time = 0.0


func _enter_heavy_attack() -> void:
	_state = State.HEAVY_ATTACK
	_state_time = 0.0
	_heavy_charging = true
	_heavy_charge_time = 0.0
	_heavy_charge_cued = false
	_heavy_released = false
	_heavy_release_time = 0.0
	_heavy_was_charged = false
	_hit_targets_this_swing.clear()
	_lunge_dir = _get_attack_facing_dir()
	set_visual_weapon_trail(false, TRAIL_CHARGED)


func _tick_heavy_attack(delta: float, menu_open: bool) -> void:
	if _heavy_charging:
		_heavy_charge_time += delta
		velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-12.0 * delta))
		velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-12.0 * delta))
		_lunge_dir = _get_attack_facing_dir()
		_face_direction(_lunge_dir, delta, 10.0)

		if _heavy_charge_time >= HEAVY_CHARGE_THRESHOLD and not _heavy_charge_cued:
			_heavy_charge_cued = true
			set_visual_weapon_trail(true, TRAIL_CHARGED)
			var bus := _get_game_bus()
			if bus != null:
				var tip_pos := _weapon_tip.global_position if _weapon_tip != null else global_position + Vector3(0.0, 1.6, 0.0)
				bus.vfx_requested.emit("heavy_spark", tip_pos, Vector3.UP, 0.85)
				bus.sfx_requested.emit("sword_swing", global_position, 0.72, -3.5)

		if menu_open or not Input.is_action_pressed("heavy_attack") or _heavy_charge_time >= HEAVY_MAX_HOLD:
			_heavy_charging = false
			_heavy_released = true
			_heavy_release_time = 0.0
			_heavy_was_charged = _heavy_charge_time >= HEAVY_CHARGE_THRESHOLD
			var cost := HEAVY_CHARGED_STAMINA if _heavy_was_charged else HEAVY_TAP_STAMINA
			_spend_stamina(cost)
			var bus := _get_game_bus()
			if bus != null:
				bus.sfx_requested.emit("sword_heavy", global_position, 0.90 if _heavy_was_charged else 1.0, 1.0)
				if _heavy_was_charged:
					bus.vfx_requested.emit("heavy_spark", global_position + Vector3(0.0, 1.25, 0.0) + _lunge_dir * 0.9, _lunge_dir, 1.1)
		return

	_heavy_release_time += delta
	var active_start := 0.08
	var active_end := 0.28
	var total := 0.56 if _heavy_was_charged else 0.48

	if _heavy_release_time >= active_start - 0.03 and _heavy_release_time <= active_end + 0.05:
		set_visual_weapon_trail(true, TRAIL_CHARGED if _heavy_was_charged else TRAIL_DEFAULT)
	else:
		set_visual_weapon_trail(false, TRAIL_DEFAULT)

	if _heavy_release_time < active_end:
		var spd := 8.8 if _heavy_was_charged else 6.2
		velocity.x = _lunge_dir.x * (spd if _heavy_release_time < 0.14 else spd * 0.22)
		velocity.z = _lunge_dir.z * (spd if _heavy_release_time < 0.14 else spd * 0.22)
	else:
		velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-12.0 * delta))
		velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-12.0 * delta))

	if _heavy_release_time >= active_start and _heavy_release_time <= active_end:
		var dmg := HEAVY_CHARGED_DMG if _heavy_was_charged else HEAVY_TAP_DMG
		var posture := HEAVY_CHARGED_POSTURE if _heavy_was_charged else HEAVY_TAP_POSTURE
		_perform_melee_sweep(dmg, posture, true, "physical", 3.65, _heavy_was_charged)

	if _heavy_release_time >= active_end + 0.04:
		if _try_consume_buffered_action(false):
			return

	if _heavy_release_time >= total:
		set_visual_weapon_trail(false, TRAIL_DEFAULT)
		_state = State.LOCOMOTION
		_state_time = 0.0


func _enter_parry_guard() -> void:
	_state = State.PARRY_GUARD
	_state_time = 0.0
	_parry_elapsed = 0.0
	_parry_holding = _is_guard_held()
	set_visual_weapon_trail(false, TRAIL_DEFAULT)


func _tick_parry_guard(delta: float, menu_open: bool) -> void:
	_parry_elapsed += delta
	_parry_holding = (not menu_open) and _is_guard_held()

	var move_dir := Vector3.ZERO if menu_open else _get_camera_relative_move_dir()
	var walk_spd := 2.6
	velocity.x = lerpf(velocity.x, move_dir.x * walk_spd, 1.0 - exp(-12.0 * delta))
	velocity.z = lerpf(velocity.z, move_dir.z * walk_spd, 1.0 - exp(-12.0 * delta))

	if is_instance_valid(_lock_target):
		_face_world_position(_lock_target.global_position, delta, 14.0)
	elif move_dir.length_squared() > 0.02:
		_face_direction(move_dir, delta, 10.0)

	# Quick taps keep the full 0.22s parry window before returning to locomotion at 0.30s.
	if _parry_elapsed >= PARRY_MIN_DURATION and not _parry_holding:
		set_visual_weapon_trail(false, TRAIL_DEFAULT)
		_state = State.LOCOMOTION
		_state_time = 0.0
		_try_consume_buffered_action(true)


func _enter_weapon_art() -> void:
	focus = maxf(focus - WEAPON_ART_FOCUS_COST, 0.0)
	_spend_stamina(WEAPON_ART_STAMINA_COST)
	_stats_dirty = true
	_state = State.WEAPON_ART
	_state_time = 0.0
	_weapon_art_wave_spawned = false
	_weapon_art_slash_active = false
	_hit_targets_this_swing.clear()
	_lunge_dir = _get_attack_facing_dir()
	rotation.y = atan2(-_lunge_dir.x, -_lunge_dir.z)
	set_visual_weapon_trail(true, TRAIL_FLAME)

	var bus := _get_game_bus()
	if bus != null:
		bus.sfx_requested.emit("weapon_art", global_position, 1.0, 1.5)
		bus.vfx_requested.emit("heavy_spark", global_position + Vector3(0.0, 1.35, 0.0), Vector3.UP, 1.1)
	_emit_stats(false)


func _tick_weapon_art(delta: float) -> void:
	set_visual_weapon_trail(_state_time <= 0.56, TRAIL_FLAME)

	if _state_time >= 0.20 and _state_time <= 0.42:
		velocity.x = _lunge_dir.x * 11.2
		velocity.z = _lunge_dir.z * 11.2
	else:
		velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-11.0 * delta))
		velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-11.0 * delta))

	if _state_time >= 0.24 and _state_time <= 0.44:
		_weapon_art_slash_active = true
		_perform_melee_sweep(WEAPON_ART_MELEE_DMG, WEAPON_ART_MELEE_POSTURE, true, "fire", 3.85, true)
	else:
		_weapon_art_slash_active = false

	if _state_time >= 0.28 and not _weapon_art_wave_spawned:
		_weapon_art_wave_spawned = true
		_spawn_ashen_flame_wave()

	if _state_time >= 0.56 and _try_consume_buffered_action(false):
		return

	if _state_time >= WEAPON_ART_DURATION:
		set_visual_weapon_trail(false, TRAIL_DEFAULT)
		_state = State.LOCOMOTION
		_state_time = 0.0


func _spawn_ashen_flame_wave() -> void:
	var wave := AshenWaveProjectile.new()
	wave.name = "AshenHearthcleaveWave"
	var parent_node := get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if parent_node != null:
		parent_node.add_child(wave)
		var spawn_pos := global_position + Vector3(0.0, 1.1, 0.0) + _lunge_dir * 1.35
		wave.setup(spawn_pos, _lunge_dir, self, WEAPON_ART_WAVE_DMG, WEAPON_ART_WAVE_POSTURE, WEAPON_ART_WAVE_SPEED, WEAPON_ART_WAVE_LIFETIME)

	var bus := _get_game_bus()
	if bus != null:
		var origin := global_position + Vector3(0.0, 1.15, 0.0) + _lunge_dir * 1.2
		bus.vfx_requested.emit("flame_wave", origin, _lunge_dir, 1.25)
		bus.camera_juice_requested.emit(0.45, 0.055, 0.65, 0.4, origin)


func _enter_riposte(boss: Node3D) -> void:
	_state = State.RIPOSTE
	_state_time = 0.0
	_riposte_target = boss
	_riposte_impact_done = false
	_riposte_start_pos = global_position
	var from_boss := global_position - boss.global_position
	from_boss.y = 0.0
	if from_boss.length_squared() < 0.01:
		from_boss = Vector3(0.0, 0.0, 1.0)
	from_boss = from_boss.normalized()
	_riposte_snap_pos = boss.global_position + from_boss * 2.15
	_riposte_snap_pos.y = global_position.y
	set_visual_weapon_trail(true, TRAIL_CHARGED)


func _tick_riposte(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0

	if is_instance_valid(_riposte_target):
		if _state_time < 0.22:
			var t := clampf(_state_time / 0.20, 0.0, 1.0)
			global_position = _riposte_start_pos.lerp(_riposte_snap_pos, t)
		_face_world_position(_riposte_target.global_position, delta, 24.0)

		if _state_time >= RIPOSTE_IMPACT_TIME and not _riposte_impact_done:
			_riposte_impact_done = true
			var impact_pos := _riposte_target.global_position + Vector3(0.0, 1.75, 0.0)
			if _riposte_target.has_method("execute_riposte"):
				_riposte_target.execute_riposte(RIPOSTE_DAMAGE)
			var bus := _get_game_bus()
			if bus != null:
				bus.vfx_requested.emit("riposte_explosion", impact_pos, _get_forward(), 1.35)
				bus.sfx_requested.emit("riposte_impact", impact_pos, 1.0, 3.0)
				bus.camera_juice_requested.emit(0.95, 0.14, 1.0, 0.9, impact_pos)
	else:
		_riposte_impact_done = true

	if _state_time >= RIPOSTE_DURATION:
		_riposte_target = null
		set_visual_weapon_trail(false, TRAIL_DEFAULT)
		_state = State.LOCOMOTION
		_state_time = 0.0


func _enter_heal_flask() -> void:
	_state = State.HEAL_FLASK
	_state_time = 0.0
	_heal_applied = false
	if _flask_mesh != null:
		_flask_mesh.visible = true
	set_visual_weapon_trail(false, TRAIL_DEFAULT)
	var bus := _get_game_bus()
	if bus != null:
		bus.player_flask_started.emit(global_position)


func _tick_heal_flask(delta: float, menu_open: bool) -> void:
	var move_dir := Vector3.ZERO if menu_open else _get_camera_relative_move_dir()
	velocity.x = lerpf(velocity.x, move_dir.x * HEAL_WALK_SPEED, 1.0 - exp(-10.0 * delta))
	velocity.z = lerpf(velocity.z, move_dir.z * HEAL_WALK_SPEED, 1.0 - exp(-10.0 * delta))

	if is_instance_valid(_lock_target):
		_face_world_position(_lock_target.global_position, delta, 10.0)
	elif move_dir.length_squared() > 0.02:
		_face_direction(move_dir, delta, 9.0)

	if _state_time >= HEAL_APPLY_TIME and not _heal_applied:
		_heal_applied = true
		if flasks > 0:
			flasks = maxi(flasks - 1, 0)
			hp = minf(hp + FLASK_HEAL_AMOUNT, max_hp)
			_stats_dirty = true
			var bus := _get_game_bus()
			if bus != null:
				bus.vfx_requested.emit("heal_aura", global_position + Vector3(0.0, 0.9, 0.0), Vector3.UP, 1.0)
				bus.sfx_requested.emit("flask_drink", global_position, 1.0, 0.5)
			_emit_stats(true)

	if _state_time >= HEAL_DURATION:
		if _flask_mesh != null:
			_flask_mesh.visible = false
		_state = State.LOCOMOTION
		_state_time = 0.0
		_try_consume_buffered_action(true)


func _enter_hitstun() -> void:
	_state = State.HITSTUN
	_state_time = 0.0
	if _flask_mesh != null:
		_flask_mesh.visible = false
	collision_mask = NORMAL_COLLISION_MASK
	set_visual_weapon_trail(false, TRAIL_DEFAULT)


func _tick_hitstun(delta: float) -> void:
	velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-9.0 * delta))
	velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-9.0 * delta))
	if _state_time >= HITSTUN_DURATION:
		_state = State.LOCOMOTION
		_state_time = 0.0
		_try_consume_buffered_action(false)


func _enter_guard_break() -> void:
	_state = State.GUARD_BREAK
	_state_time = 0.0
	if _flask_mesh != null:
		_flask_mesh.visible = false
	set_visual_weapon_trail(false, TRAIL_DEFAULT)
	var bus := _get_game_bus()
	if bus != null:
		bus.sfx_requested.emit("posture_break", global_position, 1.15, -2.0)


func _tick_guard_break(delta: float) -> void:
	velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-10.0 * delta))
	velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-10.0 * delta))
	if _state_time >= GUARD_BREAK_DURATION:
		_state = State.LOCOMOTION
		_state_time = 0.0


func _enter_death() -> void:
	_state = State.DEAD
	_state_time = 0.0
	collision_mask = LAYER_WORLD
	if _flask_mesh != null:
		_flask_mesh.visible = false
	set_visual_weapon_trail(false, TRAIL_DEFAULT)
	_set_lock_target(null)
	var bus := _get_game_bus()
	if bus != null:
		bus.vfx_requested.emit("death_ash", global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, 1.1)
		bus.player_died.emit()


func _perform_melee_sweep(damage: float, posture: float, is_heavy: bool, element: String, reach: float, charged_fx: bool = false) -> void:
	var forward := _get_forward()
	var sweep_origin := global_position + Vector3(0.0, 1.15, 0.0)
	var tip_pos := _weapon_tip.global_position if _weapon_tip != null else (sweep_origin + forward * reach * 0.8)

	# Check bosses in group "boss".
	for node in get_tree().get_nodes_in_group("boss"):
		if not (node is Node3D):
			continue
		var boss := node as Node3D
		var id := boss.get_instance_id()
		if _hit_targets_this_swing.has(id):
			continue
		if boss.has_method("get_hp") and float(boss.get_hp()) <= 0.0:
			continue

		var to_boss := boss.global_position - global_position
		var flat_dist := Vector2(to_boss.x, to_boss.z).length()
		var boss_hit_radius := 1.45
		var in_range := flat_dist <= reach + boss_hit_radius
		var tip_close := tip_pos.distance_to(boss.global_position + Vector3(0.0, 1.7, 0.0)) <= 2.95
		var in_front := true
		if flat_dist > 0.35:
			var flat_dir := Vector3(to_boss.x, 0.0, to_boss.z).normalized()
			in_front = flat_dir.dot(forward) >= 0.05 or _combo_step == 2

		if (in_range and in_front) or tip_close:
			_hit_targets_this_swing[id] = true
			var hit_pos := (boss.global_position + Vector3(0.0, 1.55, 0.0)).lerp(tip_pos, 0.35)
			var hit_dir := (boss.global_position - global_position).normalized()
			if boss.has_method("take_hit"):
				var res: Dictionary = boss.take_hit(CombatTypes.make_hit(damage, posture, hit_pos, hit_dir, self, false, is_heavy, false, element))
				var result_str := str(res.get("result", "hit"))
				if result_str != "immune" and result_str != "dodged":
					focus = minf(focus + FOCUS_GAIN_HIT, max_focus)
					_stats_dirty = true
					var bus := _get_game_bus()
					if bus != null:
						if charged_fx or is_heavy:
							bus.vfx_requested.emit("heavy_spark", hit_pos, hit_dir, 1.15)
							bus.sfx_requested.emit("sword_hit_heavy", hit_pos, randf_range(0.94, 1.06), 1.5)
							bus.camera_juice_requested.emit(0.45 if charged_fx else 0.32, 0.065 if charged_fx else 0.045, 0.35 if charged_fx else 0.15, 0.35, hit_pos)
						else:
							bus.vfx_requested.emit("spark_hit", hit_pos, hit_dir, 1.0)
							bus.sfx_requested.emit("sword_hit", hit_pos, randf_range(0.93, 1.07), 0.0)
							bus.camera_juice_requested.emit(0.18, 0.032, 0.0, 0.0, hit_pos)
					_emit_stats(false)

	get_tree().call_group("arena_reactions", "strike", global_position, forward, reach)

	# Check destructible pillars.
	for node in get_tree().get_nodes_in_group("destructible_pillar"):
		if not (node is Node3D):
			continue
		var pillar := node as Node3D
		var pid := pillar.get_instance_id()
		if _hit_targets_this_swing.has(pid):
			continue
		var p_dist := Vector2(pillar.global_position.x - global_position.x, pillar.global_position.z - global_position.z).length()
		if p_dist <= reach + 1.35:
			var p_dir := Vector3(pillar.global_position.x - global_position.x, 0.0, pillar.global_position.z - global_position.z).normalized()
			if p_dir.dot(forward) >= 0.12 or p_dist <= 2.1:
				_hit_targets_this_swing[pid] = true
				var p_pos := pillar.global_position + Vector3(0.0, 1.3, 0.0)
				if pillar.has_method("take_hit"):
					pillar.take_hit(CombatTypes.make_hit(damage, posture, p_pos, p_dir, self, false, is_heavy, false, element))


func _find_riposte_target() -> Node3D:
	for node in get_tree().get_nodes_in_group("boss"):
		if not (node is Node3D):
			continue
		var boss := node as Node3D
		if boss.has_method("can_be_riposted") and boss.can_be_riposted():
			var flat_dist := Vector2(boss.global_position.x - global_position.x, boss.global_position.z - global_position.z).length()
			if flat_dist <= RIPOSTE_RANGE:
				return boss
	return null


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.1


func _get_camera_relative_move_dir() -> Vector3:
	var ix := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	var iy := Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	var input_vec := Vector2(ix, iy)
	if input_vec.length_squared() < 0.01:
		return Vector3.ZERO
	if input_vec.length() > 1.0:
		input_vec = input_vec.normalized()

	var cam_yaw: float = rotation.y
	if _camera_rig != null and _camera_rig.has_method("get_yaw"):
		cam_yaw = float(_camera_rig.get_yaw())
	elif get_viewport().get_camera_3d() != null:
		var cb := get_viewport().get_camera_3d().global_basis
		var fwd := Vector3(cb.z.x, 0.0, cb.z.z)
		if fwd.length_squared() > 0.001:
			cam_yaw = atan2(fwd.x, fwd.z)

	var basis_yaw := Basis(Vector3.UP, cam_yaw)
	var dir := (basis_yaw * Vector3(input_vec.x, 0.0, input_vec.y))
	dir.y = 0.0
	return dir.normalized() if dir.length_squared() > 0.0001 else Vector3.ZERO


func _get_attack_facing_dir() -> Vector3:
	if is_instance_valid(_lock_target):
		var to_t := _lock_target.global_position - global_position
		to_t.y = 0.0
		if to_t.length_squared() > 0.01:
			return to_t.normalized()
	var move_dir := _get_camera_relative_move_dir()
	if move_dir.length_squared() > 0.01:
		return move_dir
	return _get_forward()


func _get_forward() -> Vector3:
	var fwd := -global_basis.z
	fwd.y = 0.0
	return fwd.normalized() if fwd.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)


func _face_direction(dir: Vector3, delta: float, rate: float) -> void:
	if dir.length_squared() < 0.001:
		return
	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-rate * delta))


func _face_world_position(pos: Vector3, delta: float, rate: float) -> void:
	var d := pos - global_position
	d.y = 0.0
	_face_direction(d, delta, rate)


func _can_afford_stamina(cost: float) -> bool:
	return _is_infinite_stamina() or stamina >= minf(cost, 8.0)


func _spend_stamina(cost: float) -> void:
	if _is_infinite_stamina():
		return
	stamina = maxf(stamina - cost, 0.0)
	_stamina_regen_timer = STAMINA_REGEN_DELAY
	_stats_dirty = true


func _is_infinite_stamina() -> bool:
	var bus := _get_game_bus()
	return bus != null and bool(bus.practice_infinite_stamina)


func _clear_buffer() -> void:
	_buffered_action = ""
	_buffer_timer = 0.0


func _emit_stats(force: bool) -> void:
	var bus := _get_game_bus()
	if bus == null:
		return
	if not force and not _stats_dirty:
		return
	if not force:
		var same_hp := absf(hp - _last_emitted_hp) < 0.05
		var same_st := absf(stamina - _last_emitted_stamina) < 0.05
		var same_fc := absf(focus - _last_emitted_focus) < 0.05
		var same_fl := flasks == _last_emitted_flasks
		if same_hp and same_st and same_fc and same_fl:
			_stats_dirty = false
			return
	_last_emitted_hp = hp
	_last_emitted_stamina = stamina
	_last_emitted_focus = focus
	_last_emitted_flasks = flasks
	_stats_dirty = false
	bus.player_stats_updated.emit(hp, max_hp, stamina, max_stamina, focus, max_focus, flasks, max_flasks)


func _reset_pose_immediate() -> void:
	for joint: BodyMotion in _joints.values():
		joint.snap(Vector3.ZERO)
	if _body_pivot != null:
		_body_pivot.position = Vector3.ZERO
	for pivot in [_body_pivot, _torso_pivot, _head_pivot, _right_arm_pivot, _left_arm_pivot]:
		if pivot != null:
			pivot.rotation = Vector3.ZERO


func _update_procedural_animation(delta: float) -> void:
	if _body_pivot == null:
		return

	var body_rot := Vector3.ZERO
	var body_pos_y := 0.0
	var torso_rot := Vector3.ZERO
	var head_rot := Vector3.ZERO
	var r_arm_rot := Vector3(0.18, -0.10, -0.16)
	var l_arm_rot := Vector3(0.08, 0.14, 0.16)
	var snap: float = 14.0
	# Legs: (hip pitch, hip splay) and knee bend for left and right
	var hip_l := Vector3(0.10, 0.0, -0.05)
	var hip_r := Vector3(-0.10, 0.0, 0.05)
	var knee_l := 0.12
	var knee_r := 0.12
	var body_offset := Vector3.ZERO
	var local_vel := global_transform.basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
	var ground_speed := local_vel.length()
	_gait += ground_speed * delta * PI / STEP_LENGTH

	var pose_override := GameBus.cinematic_active and not _cutscene_pose.is_empty()
	if pose_override:
		snap = 7.0
		match _cutscene_pose:
			"bonfire_kneel":
				body_pos_y = -0.34
				hip_l = Vector3(0.88, 0.0, -0.08)
				hip_r = Vector3(-0.08, 0.0, 0.10)
				knee_l = 1.48
				knee_r = 1.52
				torso_rot = Vector3(-0.26, 0.0, 0.0)
				head_rot = Vector3(-0.18, 0.0, 0.0)
				r_arm_rot = Vector3(0.42, -0.15, -0.22)
				l_arm_rot = Vector3(0.85, 0.12, 0.18)
			"ready_greatsword":
				body_pos_y = -0.08
				hip_l = Vector3(0.32, 0.0, -0.08)
				hip_r = Vector3(-0.24, 0.0, 0.10)
				knee_l = 0.42
				knee_r = 0.34
				torso_rot = Vector3(-0.10, -0.22, 0.0)
				head_rot = Vector3(0.06, 0.22, 0.0)
				r_arm_rot = Vector3(0.82, 0.38, 0.30)
				l_arm_rot = Vector3(0.62, 0.24, 0.16)
			"brace_wind":
				body_pos_y = -0.16
				body_rot = Vector3(-0.16, 0.0, 0.0)
				hip_l = Vector3(0.48, 0.0, -0.12)
				hip_r = Vector3(-0.44, 0.0, 0.14)
				knee_l = 0.62
				knee_r = 0.48
				torso_rot = Vector3(-0.28, 0.18, 0.0)
				head_rot = Vector3(-0.22, -0.16, 0.0)
				r_arm_rot = Vector3(0.35, -0.28, -0.24)
				l_arm_rot = Vector3(1.52, 0.56, 0.34)
			"watch_dawn":
				body_pos_y = -0.04
				torso_rot = Vector3(0.04, 0.0, 0.0)
				head_rot = Vector3(0.24, 0.0, 0.0)
				r_arm_rot = Vector3(-0.28, -0.10, -0.16)
				l_arm_rot = Vector3(0.10, 0.12, 0.16)
			_:
				pose_override = false

	if not pose_override:
		match _state:
			State.LOCOMOTION:
				var horiz := Vector2(velocity.x, velocity.z).length()
				var move_t := clampf(horiz / RUN_SPEED, 0.0, 1.0)
				var bob := lerpf(sin(_idle_time * 2.2), sin(_gait), move_t)
				var sway := lerpf(cos(_idle_time * 1.1), cos(_gait), move_t)
				body_pos_y = absf(sin(_gait)) * 0.055 * move_t - 0.03 * move_t + sin(_idle_time * 2.2) * 0.006
				var along := -local_vel.z / RUN_SPEED
				var across := local_vel.x / RUN_SPEED
				body_rot = Vector3(-0.10 * along, 0.0, -0.10 * across)
				for i in range(2):
					var ph := _gait + PI * float(i)
					var hip := Vector3(cos(ph) * 0.72 * along + 0.10 * move_t, 0.0, cos(ph) * 0.42 * across)
					var bend := 0.14 + move_t * (0.16 + 1.15 * maxf(0.0, -sin(ph)))
					if i == 0:
						hip_l = hip + Vector3(0.08, 0.0, -0.05) * (1.0 - move_t)
						knee_l = bend
					else:
						hip_r = hip + Vector3(-0.08, 0.0, 0.05) * (1.0 - move_t)
						knee_r = bend
				torso_rot = Vector3(-0.18 * move_t + bob * 0.02, -sway * 0.20 * along, sway * 0.03 * move_t)
				head_rot = Vector3(0.08 * move_t, sway * 0.14 * along, 0.0)
				r_arm_rot = Vector3(0.22 + move_t * 0.36 - sway * 0.22 * along, -0.14, -0.18)
				l_arm_rot = Vector3(0.15 - move_t * 0.25 + sway * 0.62 * along, 0.16, 0.18)

			State.DODGE_ROLL:
				var p := clampf(_state_time / ROLL_DURATION, 0.0, 1.0)
				# Tuck and turn over about the hips, close to the ground
				var turn := smoothstep(0.02, 0.86, p) * TAU
				var tuck := sin(clampf(p * 1.1, 0.0, 1.0) * PI)
				var centre := Vector3(0.0, 0.78, 0.0)
				body_rot = Vector3(-turn, 0.0, 0.0)
				var hub := Vector3(0.0, lerpf(0.78, 0.50, minf(1.0, tuck * 1.6)), 0.0) - Basis(Vector3.RIGHT, -turn) * centre
				body_pos_y = hub.y
				body_offset = Vector3(0.0, 0.0, hub.z)
				torso_rot = Vector3(-1.05 * tuck, 0.0, 0.0)
				head_rot = Vector3(-0.65 * tuck, 0.0, 0.0)
				hip_l = Vector3(1.75 * tuck, 0.0, -0.1)
				hip_r = Vector3(1.55 * tuck, 0.0, 0.1)
				knee_l = 2.1 * tuck
				knee_r = 1.9 * tuck
				r_arm_rot = Vector3(-0.9, 0.25, -0.25)
				l_arm_rot = Vector3(-0.9, -0.25, 0.25)
				snap = 28.0

			State.LIGHT_COMBO:
				snap = 22.0
				# Step through every cut, leading with alternate feet
				var drive := smoothstep(0.0, 0.16, _state_time) * (1.0 - smoothstep(0.42, 0.75, _state_time))
				var lead := 1.0 if _combo_step == 1 else -1.0
				hip_l = Vector3((0.62 if lead > 0.0 else -0.52) * drive, 0.0, -0.08)
				hip_r = Vector3((0.62 if lead < 0.0 else -0.52) * drive, 0.0, 0.08)
				knee_l = 0.15 + (0.62 if lead > 0.0 else 0.18) * drive
				knee_r = 0.15 + (0.62 if lead < 0.0 else 0.18) * drive
				body_pos_y = -0.13 * drive
				body_rot = Vector3(-0.10 * drive, 0.0, 0.0)
				var step: Dictionary = LIGHT_STEPS[_combo_step]
				var a0 := float(step["active_start"])
				var a1 := float(step["active_end"])
				if _combo_step == 0:
					if _state_time < a0:
						torso_rot = Vector3(-0.10, -0.82, 0.0)
						r_arm_rot = Vector3(1.15, -0.95, -0.95)
						l_arm_rot = Vector3(0.65, -0.45, 0.2)
					elif _state_time <= a1:
						var s := (_state_time - a0) / maxf(a1 - a0, 0.01)
						torso_rot = Vector3(-0.22, lerpf(-0.82, 0.88, s), 0.0)
						r_arm_rot = Vector3(lerpf(1.15, 0.35, s), lerpf(-0.95, 1.15, s), lerpf(-0.95, 0.65, s))
						l_arm_rot = Vector3(0.55, lerpf(-0.45, 0.65, s), 0.25)
					else:
						torso_rot = Vector3(-0.16, 0.72, 0.0)
						r_arm_rot = Vector3(0.28, 0.95, 0.55)
				elif _combo_step == 1:
					if _state_time < a0:
						torso_rot = Vector3(-0.12, 0.85, 0.0)
						r_arm_rot = Vector3(0.85, 1.10, 0.78)
						l_arm_rot = Vector3(0.75, 0.60, 0.2)
					elif _state_time <= a1:
						var s := (_state_time - a0) / maxf(a1 - a0, 0.01)
						torso_rot = Vector3(-0.24, lerpf(0.85, -0.92, s), 0.0)
						r_arm_rot = Vector3(lerpf(0.85, 0.45, s), lerpf(1.10, -1.15, s), lerpf(0.78, -0.82, s))
						l_arm_rot = Vector3(0.6, lerpf(0.6, -0.45, s), 0.15)
					else:
						torso_rot = Vector3(-0.18, -0.78, 0.0)
						r_arm_rot = Vector3(0.35, -0.95, -0.68)
				else:
					# Spinning diagonal finisher.
					if _state_time < a0:
						body_rot = Vector3(0.0, -0.8, 0.0)
						torso_rot = Vector3(-0.18, -0.5, 0.15)
						r_arm_rot = Vector3(1.55, -0.65, -0.75)
					elif _state_time <= a1:
						var s := (_state_time - a0) / maxf(a1 - a0, 0.01)
						body_rot = Vector3(0.0, -s * TAU, 0.0)
						torso_rot = Vector3(-0.32, 0.3, -0.12)
						r_arm_rot = Vector3(lerpf(1.55, -0.25, s), lerpf(-0.65, 1.25, s), -0.35)
						l_arm_rot = Vector3(0.45, 0.55, 0.35)
					else:
						torso_rot = Vector3(-0.26, 0.42, 0.0)
						r_arm_rot = Vector3(-0.20, 0.85, 0.38)

			State.HEAVY_ATTACK:
				snap = 18.0
				if _heavy_charging:
					var c := clampf(_heavy_charge_time / HEAVY_CHARGE_THRESHOLD, 0.0, 1.0)
					body_pos_y = -0.16 * c
					hip_l = Vector3(0.55 * c, 0.0, -0.1)
					hip_r = Vector3(-0.42 * c, 0.0, 0.12)
					knee_l = 0.15 + 0.65 * c
					knee_r = 0.15 + 0.40 * c
					if c >= 1.0:
						torso_rot.z = sin(_idle_time * 55.0) * 0.012
					torso_rot = Vector3(0.22 * c, -0.75 * c, 0.0)
					r_arm_rot = Vector3(lerpf(0.5, 2.35, c), -0.35 * c, -0.55 * c)
					l_arm_rot = Vector3(lerpf(0.3, 1.55, c), -0.25 * c, 0.25 * c)
				else:
					var settle := 1.0 - smoothstep(0.30, 0.70, _heavy_release_time)
					body_pos_y = -0.22 * settle
					body_rot = Vector3(-0.16 * settle, 0.0, 0.0)
					hip_l = Vector3(-0.60 * settle, 0.0, -0.08)
					hip_r = Vector3(0.80 * settle, 0.0, 0.1)
					knee_l = 0.15 + 0.35 * settle
					knee_r = 0.15 + 0.85 * settle
					if _heavy_release_time < 0.16:
						var s := clampf(_heavy_release_time / 0.15, 0.0, 1.0)
						torso_rot = Vector3(lerpf(0.22, -0.46, s), lerpf(-0.75, 0.38, s), 0.0)
						r_arm_rot = Vector3(lerpf(2.35, -0.48, s), lerpf(-0.35, 0.25, s), lerpf(-0.55, 0.15, s))
						l_arm_rot = Vector3(lerpf(1.55, -0.15, s), 0.0, 0.18)
					else:
						torso_rot = Vector3(-0.38, 0.28, 0.0)
						r_arm_rot = Vector3(-0.42, 0.20, 0.10)

			State.PARRY_GUARD:
				snap = 24.0
				body_pos_y = -0.09
				hip_l = Vector3(0.42, 0.0, -0.10)
				hip_r = Vector3(-0.30, 0.0, 0.14)
				knee_l = 0.55
				knee_r = 0.42
				if _parry_flash_timer > 0.0:
					torso_rot = Vector3(0.14, 0.35, 0.0)
					r_arm_rot = Vector3(1.55, 0.85, 0.72)
					l_arm_rot = Vector3(0.85, 0.25, 0.28)
				elif _parry_elapsed <= PARRY_WINDOW_DURATION:
					torso_rot = Vector3(-0.08, 0.28, 0.0)
					r_arm_rot = Vector3(1.28, 0.65, 0.62)
					l_arm_rot = Vector3(0.75, 0.20, 0.20)
				else:
					torso_rot = Vector3(-0.14, 0.22, 0.0)
					r_arm_rot = Vector3(1.08, 0.55, 0.48)
					l_arm_rot = Vector3(0.62, 0.24, 0.16)

			State.WEAPON_ART:
				snap = 20.0
				var plant := smoothstep(0.0, 0.2, _state_time) * (1.0 - smoothstep(0.55, 0.78, _state_time))
				body_pos_y = -0.18 * plant
				hip_l = Vector3(-0.50 * plant, 0.0, -0.12)
				hip_r = Vector3(0.70 * plant, 0.0, 0.12)
				knee_l = 0.15 + 0.35 * plant
				knee_r = 0.15 + 0.75 * plant
				if _state_time < 0.24:
					torso_rot = Vector3(0.18, -0.68, 0.0)
					r_arm_rot = Vector3(1.85, -0.62, -0.58)
					l_arm_rot = Vector3(1.15, -0.35, 0.25)
				elif _state_time < 0.48:
					torso_rot = Vector3(-0.36, 0.72, 0.0)
					r_arm_rot = Vector3(0.15, 0.98, 0.45)
					l_arm_rot = Vector3(0.32, 0.55, 0.25)
				else:
					torso_rot = Vector3(-0.22, 0.45, 0.0)
					r_arm_rot = Vector3(0.05, 0.68, 0.28)

			State.RIPOSTE:
				snap = 20.0
				var thrust := smoothstep(0.18, 0.34, _state_time) * (1.0 - smoothstep(0.62, 0.92, _state_time))
				body_pos_y = -0.16 * thrust
				hip_l = Vector3(-0.62 * thrust, 0.0, -0.06)
				hip_r = Vector3(0.78 * thrust, 0.0, 0.06)
				knee_l = 0.15 + 0.2 * thrust
				knee_r = 0.15 + 0.8 * thrust
				if _state_time < 0.24:
					torso_rot = Vector3(0.10, -0.45, 0.0)
					r_arm_rot = Vector3(0.82, -0.25, -0.15)
					l_arm_rot = Vector3(0.72, -0.10, 0.18)
				elif _state_time < 0.56:
					torso_rot = Vector3(-0.38, 0.22, 0.0)
					r_arm_rot = Vector3(1.52, 0.0, 0.0)
					l_arm_rot = Vector3(1.22, 0.12, 0.10)
				else:
					torso_rot = Vector3(0.16, -0.24, 0.0)
					r_arm_rot = Vector3(0.55, -0.35, -0.30)
					l_arm_rot = Vector3(0.45, -0.12, 0.22)

			State.HEAL_FLASK:
				snap = 12.0
				torso_rot = Vector3(0.14, 0.08, 0.0)
				head_rot = Vector3(0.36, 0.0, 0.0)
				l_arm_rot = Vector3(1.75, 0.18, -0.22)
				r_arm_rot = Vector3(0.18, -0.18, -0.22)

			State.HITSTUN:
				snap = 22.0
				body_rot = Vector3(0.16, 0.0, 0.05)
				hip_l = Vector3(-0.35, 0.0, -0.08)
				hip_r = Vector3(0.30, 0.0, 0.12)
				knee_l = 0.5
				knee_r = 0.3
				torso_rot = Vector3(0.36, 0.18, -0.14)
				head_rot = Vector3(0.28, 0.0, 0.0)
				r_arm_rot = Vector3(0.45, -0.42, -0.58)
				l_arm_rot = Vector3(0.55, 0.35, 0.55)

			State.GUARD_BREAK:
				snap = 12.0
				body_pos_y = -0.40
				hip_l = Vector3(0.95, 0.0, -0.08)
				hip_r = Vector3(0.05, 0.0, 0.10)
				knee_l = 1.45
				knee_r = 1.55
				torso_rot = Vector3(-0.35, 0.0, 0.0)
				head_rot = Vector3(-0.32, 0.0, 0.0)
				r_arm_rot = Vector3(-0.25, -0.75, -0.95)
				l_arm_rot = Vector3(-0.20, 0.72, 0.90)

			State.DEAD:
				snap = 8.0
				var d := clampf(_state_time / 0.9, 0.0, 1.0)
				# Drops to his knees, then pitches onto his face
				var kneel := smoothstep(0.0, 0.40, d)
				var fall := smoothstep(0.50, 1.0, d)
				body_rot = Vector3(-1.46 * fall * fall, 0.0, 0.08 * kneel)
				body_pos_y = lerpf(-0.46 * kneel, 0.16, fall)
				torso_rot = Vector3(-0.35 * kneel * (1.0 - fall), 0.0, 0.0)
				head_rot = Vector3(-0.45 * kneel * (1.0 - fall), 0.25 * fall, 0.0)
				hip_l = Vector3(0.35 * kneel * (1.0 - fall), 0.0, -0.10)
				hip_r = Vector3(0.10 * kneel * (1.0 - fall), 0.0, 0.14)
				knee_l = lerpf(1.75 * kneel, 0.12, fall)
				knee_r = lerpf(1.60 * kneel, 0.30, fall)
				r_arm_rot = Vector3(0.4, -0.35, -0.6)
				l_arm_rot = Vector3(0.35, 0.35, 0.6)

	var w := snap * 1.75
	var rolling := _state == State.DODGE_ROLL
	_joint("body").unwind(body_rot)
	if rolling:
		_joint("body").snap(body_rot)
		_joint("pos").snap(Vector3(0.0, body_pos_y, body_offset.z))
	_body_pivot.rotation = _joint("body").step(body_rot, w, 0.85, delta)
	var body_at := _joint("pos").step(Vector3(0.0, body_pos_y, body_offset.z), w, 0.85, delta)
	_body_pivot.position = Vector3(0.0, body_at.y, body_at.z)
	if _torso_pivot != null:
		_torso_pivot.rotation = _joint("torso").step(torso_rot, w, 0.70, delta)
	if _head_pivot != null:
		_head_pivot.rotation = _joint("head").step(head_rot - torso_rot * 0.35 * float(not rolling), w, 0.75, delta)
	if _right_arm_pivot != null:
		_right_arm_pivot.rotation = _joint("r_arm").step(r_arm_rot, w, 0.70, delta)
	if _left_arm_pivot != null:
		_left_arm_pivot.rotation = _joint("l_arm").step(l_arm_rot, w * 0.9, 0.62, delta)

	_steer_blade(delta)

	var leg_w := maxf(w, 34.0)
	if _hips.size() == 2 and _hips[0] != null and _hips[1] != null:
		_hips[0].rotation = _joint("hip_l").step(hip_l, leg_w, 0.85, delta)
		_hips[1].rotation = _joint("hip_r").step(hip_r, leg_w, 0.85, delta)
		_knees[0].rotation = _joint("knee_l").step(Vector3(-knee_l, 0.0, 0.0), leg_w, 0.85, delta)
		_knees[1].rotation = _joint("knee_r").step(Vector3(-knee_r, 0.0, 0.0), leg_w, 0.85, delta)

	# The cloak streams behind him and settles late
	if _cloak_pivot != null:
		var yaw_rate := clampf(wrapf(rotation.y - _last_yaw, -PI, PI) / maxf(delta, 0.001), -10.0, 10.0)
		var ripple := sin(_idle_time * (3.0 + ground_speed * 1.3)) * (0.02 + ground_speed * 0.010)
		var stream := Vector3(local_vel.z * 0.115 + ripple - torso_rot.x * 0.5, -yaw_rate * 0.03, -local_vel.x * 0.05 - yaw_rate * 0.03)
		var c := _joint("cloak").step(stream, 9.0, 0.36, delta)
		_cloak_pivot.rotation = Vector3(clampf(c.x, -1.05, 0.06), clampf(c.y, -0.4, 0.4), clampf(c.z, -0.4, 0.4))
	_last_yaw = rotation.y


## The first two light cuts carry the sword flat through the front arc at chest height.
func _steer_blade(delta: float) -> void:
	if _weapon_socket == null:
		return
	var goal := _socket_rest
	var rate := 10.0
	if _state == State.LIGHT_COMBO and _combo_step < 2:
		var step: Dictionary = LIGHT_STEPS[_combo_step]
		var way := 1.0 if _combo_step == 0 else -1.0
		var u := smoothstep(float(step["active_start"]) - 0.03, float(step["active_end"]) + 0.02, _state_time)
		if _state_time < float(step["active_end"]) + 0.12:
			var cut := BodyMotion.cut_basis(deg_to_rad(lerpf(125.0, -115.0, u)) * way, lerpf(0.55, 0.05, sin(u * PI)), way)
			var hand := (_weapon_socket.get_parent() as Node3D).global_basis.orthonormalized()
			goal = (hand.inverse() * _body_pivot.global_basis.orthonormalized() * cut).get_rotation_quaternion()
			rate = 38.0
	_weapon_socket.quaternion = _weapon_socket.quaternion.slerp(goal, 1.0 - exp(-rate * delta))


func _joint(id: String) -> BodyMotion:
	return _joints[id] as BodyMotion


func _get_game_bus() -> Node:
	if is_inside_tree():
		return get_node_or_null("/root/GameBus")
	return null


class AshenWaveProjectile extends Node3D:

	var _dir: Vector3 = Vector3.FORWARD
	var _speed: float = 18.0
	var _lifetime: float = 0.65
	var _elapsed: float = 0.0
	var _damage: float = 155.0
	var _posture: float = 34.0
	var _attacker: Node3D = null
	var _hit_ids: Dictionary = {}
	var _mesh_pivot: Node3D = null

	func setup(origin: Vector3, direction: Vector3, attacker: Node3D, damage: float, posture: float, speed: float, lifetime: float) -> void:
		global_position = origin
		_dir = Vector3(direction.x, 0.0, direction.z).normalized()
		if _dir.length_squared() < 0.01:
			_dir = Vector3(0.0, 0.0, -1.0)
		rotation.y = atan2(-_dir.x, -_dir.z)
		_attacker = attacker
		_damage = damage
		_posture = posture
		_speed = speed
		_lifetime = lifetime
		_build_visual()

	func _build_visual() -> void:
		_mesh_pivot = Node3D.new()
		add_child(_mesh_pivot)

		var arc := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 1.05
		torus.outer_radius = 1.62
		torus.rings = 24
		torus.ring_segments = 12
		arc.mesh = torus
		arc.scale = Vector3(1.15, 0.24, 0.68)
		arc.rotation = Vector3(0.08, 0.0, 0.0)

		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.56, 0.14)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.42, 0.06)
		mat.emission_energy_multiplier = 4.2
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = 0.90
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		arc.material_override = mat
		_mesh_pivot.add_child(arc)

		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.55, 0.18)
		glow.light_energy = 3.2
		glow.omni_range = 7.5
		_mesh_pivot.add_child(glow)

	func _physics_process(delta: float) -> void:
		_elapsed += delta
		global_position += _dir * _speed * delta
		if _mesh_pivot != null:
			var fade := clampf(1.0 - (_elapsed / _lifetime), 0.0, 1.0)
			var s := lerpf(0.85, 1.45, _elapsed / _lifetime)
			_mesh_pivot.scale = Vector3(s, 0.9 + 0.3 * fade, s * 0.85)

		_check_hits()

		if _elapsed >= _lifetime:
			queue_free()

	func _check_hits() -> void:
		for node in get_tree().get_nodes_in_group("boss"):
			if not (node is Node3D):
				continue
			var boss := node as Node3D
			var id := boss.get_instance_id()
			if _hit_ids.has(id):
				continue
			var flat_dist := Vector2(boss.global_position.x - global_position.x, boss.global_position.z - global_position.z).length()
			if flat_dist <= 2.75:
				_hit_ids[id] = true
				if boss.has_method("take_hit"):
					var hit_pos := boss.global_position + Vector3(0.0, 1.5, 0.0)
					boss.take_hit(CombatTypes.make_hit(_damage, _posture, hit_pos, _dir, _attacker, false, true, false, "fire"))
					var bus := get_node_or_null("/root/GameBus")
					if bus != null:
						bus.vfx_requested.emit("coal_explosion", hit_pos, _dir, 0.85)
						bus.sfx_requested.emit("sword_hit_heavy", hit_pos, 0.92, 1.5)
						bus.camera_juice_requested.emit(0.42, 0.055, 0.45, 0.35, hit_pos)

		for node in get_tree().get_nodes_in_group("destructible_pillar"):
			if not (node is Node3D):
				continue
			var pillar := node as Node3D
			var pid := pillar.get_instance_id()
			if _hit_ids.has(pid):
				continue
			var pd := Vector2(pillar.global_position.x - global_position.x, pillar.global_position.z - global_position.z).length()
			if pd <= 2.35:
				_hit_ids[pid] = true
				if pillar.has_method("take_hit"):
					pillar.take_hit(CombatTypes.make_hit(_damage, _posture, pillar.global_position + Vector3(0.0, 1.4, 0.0), _dir, _attacker, false, true, false, "fire"))
