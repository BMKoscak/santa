class_name SantaBoss
extends CharacterBody3D

# Horizontal cuts: [hold from, swing start, swing end, direction]. 1 cuts right to left,
# -1 left to right, 0 holds the blade out while the body spins.
const SWINGS := {
	"glacial_sweep": [[0.0, 0.62, 0.90, 1.0], [0.95, 1.32, 1.60, -1.0]],
	"cinder_fury": [[0.0, 0.45, 0.70, 1.0], [0.72, 0.72, 1.15, 0.0]],
	"frostfire_cross_wave": [[0.0, 0.52, 0.82, 1.0], [0.88, 1.05, 1.36, -1.0]],
	"execution_flurry": [[0.0, 0.40, 0.62, 1.0], [0.63, 0.67, 0.92, -1.0], [0.93, 0.97, 1.24, 1.0]],
}
const ATTACK_WARNINGS: Dictionary = {
	"glacial_sweep": ["cone", 5.8, 1.955, 0.62],
	"gift_volley": ["cone", 8.5, 1.292, 0.58],
	"cinder_fury": ["cone", 6.0, 1.815, 0.45],
	"frostfire_cross_wave": ["line", 2.6, 15.0, 0.52],
	"execution_flurry": ["cone", 6.0, 2.094, 0.40],
}
const SKIRT_TOP: float = 1.92
const STEP_LENGTH: float = 1.75
const BOSS_NAME := "SAINT NICHOLAS"
const BOSS_TITLE := "LORD OF ASH & FROST"
const ARENA_CENTER := Vector3(0.0, 0.0, 0.0)
const ARENA_LEASH_RADIUS := 22.5
## Cannot be parried: a red cross warns the player to dodge instead.
const UNBLOCKABLE_ATTACKS: Array[String] = ["hoarfrost_stomp", "gift_volley", "coal_bomb_scatter", "frostfire_cross_wave", "sleigh_sky_dive", "naughty_list_pillars"]
const DORMANT_POS := Vector3(0.0, 0.0, -14.0)

const PHASE_2_RATIO := 0.65
const PHASE_3_RATIO := 0.30

const TRAIL_SCRIPT := preload("res://scripts/vfx/weapon_trail_3d.gd")
const PROJECTILE_SCRIPT := preload("res://scripts/boss/boss_projectile.gd")
const HAZARD_SCRIPT := preload("res://scripts/boss/judgement_hazard.gd")

const PHASE_1_TRAIL := Color(0.55, 0.88, 1.0)
const PHASE_2_TRAIL := Color(1.0, 0.48, 0.12)
const PHASE_3_TRAIL := Color(0.95, 0.16, 0.42)

enum State {
	DORMANT,
	INTRO_RISE,
	NEUTRAL,
	ATTACK,
	TRANSITION,
	PARRY_RECOIL,
	STAGGERED,
	RIPOSTE_LOCK,
	DEAD,
}

# Core combat stats
@export var max_hp: float = 2400.0
@export var max_posture: float = 140.0
@export var posture_decay_delay: float = 4.2
@export var posture_decay_rate: float = 14.0

var hp: float = 2400.0
var posture: float = 0.0
var phase: int = 1
var is_active: bool = false
var is_staggered: bool = false
var is_dead: bool = false

var _state: State = State.DORMANT
var _state_time: float = 0.0
var _player: Node3D = null
var _pending_phase: int = 1
var _transition_duration: float = 2.0
var _transition_burst_fired: bool = false
var _transition_burst_at: float = 0.42
var _naughty_list: NaughtyList = null
var _parry_glint_shown: bool = false

var _time_since_posture_hit: float = 0.0
var _stagger_duration: float = 3.2
var _recoil_duration: float = 0.65
var _riposte_duration: float = 1.05
var _intro_duration: float = 1.65

# Neutral AI steering
var _attack_cooldown: float = 0.9
var _strafe_dir: float = 1.0
var _strafe_timer: float = 2.4
# Spring joints and the loose parts that trail behind them
var _sp_pos := BodyMotion.new()
var _sp_body := BodyMotion.new()
var _sp_torso := BodyMotion.new()
var _sp_head := BodyMotion.new()
var _sp_rarm := BodyMotion.new()
var _sp_larm := BodyMotion.new()
var _sp_weapon := BodyMotion.new()
var _sp_skirt := BodyMotion.new()
var _sp_beard := BodyMotion.new()
var _sp_lantern := BodyMotion.new()
var _skirt_pivot: Node3D
var _beard_pivot: Node3D
var _beard_multimesh: MultiMeshInstance3D
var _beard_spring_angles := PackedVector3Array()
var _beard_spring_velocities := PackedVector3Array()
var _beard_spring_seeds := PackedFloat32Array()
var _lantern_pivot: Node3D
var _lantern_scale := Vector3.ONE
var _feet: Array[Node3D] = []
var _gait := 0.0
var _blade_q := Quaternion.IDENTITY
var _gait_amp := 0.0
var _last_pos := Vector3.ZERO
var _last_yaw := 0.0
var _last_hook := Vector3.ZERO
var _motion := Vector3.ZERO # smoothed velocity in his own frame
var _lean := Vector3.ZERO
var _look := Vector2.ZERO
var _last_attack: String = ""
var _attack_counter: int = 0
var _heal_punish_queued: bool = false
var _heal_punish_cooldown: float = 0.0
var _cutscene_pose: String = ""
var _chained: bool = false
var _chains_rig: Node3D = null

# Current attack deterministic runner
var _current_attack: String = ""
var _attack_time: float = 0.0
var _attack_beat: int = -1
var _beat_flags: Dictionary = {}
var _swing_hit_resolved: Dictionary = {}
var _sweep_fx_mask: int = 0
var _rush_dir: Vector3 = Vector3.BACK
var _dive_target: Vector3 = Vector3.ZERO
var _dive_start_pos: Vector3 = Vector3.ZERO
var _pillar_spawn_count: int = 0
var _pillar_next_time: float = 0.0
var _coal_bombed: bool = false
var _idle_clock: float = 0.0
var _gravity: float = 26.0

# Visual rig references
var _visual_root: Node3D = null
var _body_pivot: Node3D = null
var _torso_pivot: Node3D = null
var _head_pivot: Node3D = null
var _right_arm_pivot: Node3D = null
var _left_arm_pivot: Node3D = null
var _weapon_socket: Node3D = null
var _weapon_tip: Node3D = null
var _furnace_socket: Node3D = null
var _crown_socket: Node3D = null
var _weapon_trail: Node3D = null
var _glint_light: OmniLight3D = null
var _aura_light: OmniLight3D = null
var _hurtbox: Area3D = null
var _weapon_debug_area: Area3D = null

# Rest poses captured once after build_santa_visual()
var _rest_body_pos: Vector3 = Vector3.ZERO
var _rest_body_rot: Vector3 = Vector3.ZERO
var _rest_torso_rot: Vector3 = Vector3.ZERO
var _rest_head_rot: Vector3 = Vector3.ZERO
var _rest_rarm_rot: Vector3 = Vector3.ZERO
var _rest_larm_rot: Vector3 = Vector3.ZERO
var _rest_weapon_rot: Vector3 = Vector3.ZERO

# Procedural target pose (smoothly interpolated in _update_procedural_pose)
var _target_body_pos: Vector3 = Vector3.ZERO
var _target_body_rot: Vector3 = Vector3.ZERO
var _target_torso_rot: Vector3 = Vector3.ZERO
var _target_head_rot: Vector3 = Vector3.ZERO
var _target_rarm_rot: Vector3 = Vector3.ZERO
var _target_larm_rot: Vector3 = Vector3.ZERO
var _target_weapon_rot: Vector3 = Vector3.ZERO
var _pose_lerp_speed: float = 10.0


func _ready() -> void:
	add_to_group("boss")
	collision_layer = CombatTypes.LAYER_BOSS
	collision_mask = CombatTypes.LAYER_WORLD | CombatTypes.LAYER_PLAYER

	_build_collisions()
	_build_visuals()
	_connect_bus()
	reset_boss()


func _build_collisions() -> void:
	var body_col := CollisionShape3D.new()
	body_col.name = "BossBodyShape"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.90
	cap.height = 3.55
	body_col.shape = cap
	body_col.position = Vector3(0.0, 1.78, 0.0)
	add_child(body_col)

	_hurtbox = Area3D.new()
	_hurtbox.name = "BossHurtbox"
	_hurtbox.add_to_group("hitbox_debug")
	_hurtbox.collision_layer = CombatTypes.LAYER_BOSS_HURTBOX
	_hurtbox.collision_mask = 0
	_hurtbox.monitoring = false
	_hurtbox.monitorable = true
	var h_col := CollisionShape3D.new()
	h_col.name = "BossHurtboxShape"
	var h_cap := CapsuleShape3D.new()
	h_cap.radius = 1.22
	h_cap.height = 3.95
	h_col.shape = h_cap
	h_col.position = Vector3(0.0, 1.98, 0.0)
	_hurtbox.add_child(h_col)
	add_child(_hurtbox)


func _build_visuals() -> void:
	_visual_root = ModelFactory.build_santa_visual()
	if _visual_root == null:
		_visual_root = Node3D.new()
	add_child(_visual_root)

	_body_pivot = _visual_root.find_child("BodyPivot", true, false) as Node3D
	_torso_pivot = _visual_root.find_child("TorsoPivot", true, false) as Node3D
	_head_pivot = _visual_root.find_child("HeadPivot", true, false) as Node3D
	_right_arm_pivot = _visual_root.find_child("RightArmPivot", true, false) as Node3D
	_left_arm_pivot = _visual_root.find_child("LeftArmPivot", true, false) as Node3D
	_weapon_socket = _visual_root.find_child("WeaponSocket", true, false) as Node3D
	_weapon_tip = _visual_root.find_child("WeaponTip", true, false) as Node3D
	_furnace_socket = _visual_root.find_child("FurnaceMantleSocket", true, false) as Node3D
	_crown_socket = _visual_root.find_child("CrownSocket", true, false) as Node3D

	_build_motion_parts()
	if _body_pivot != null:
		_rest_body_pos = _body_pivot.position
		_rest_body_rot = _body_pivot.rotation
	if _torso_pivot != null:
		_rest_torso_rot = _torso_pivot.rotation
	if _head_pivot != null:
		_rest_head_rot = _head_pivot.rotation
	if _right_arm_pivot != null:
		_rest_rarm_rot = _right_arm_pivot.rotation
	if _left_arm_pivot != null:
		_rest_larm_rot = _left_arm_pivot.rotation
	if _weapon_socket != null:
		_rest_weapon_rot = _weapon_socket.rotation

	# Attach weapon trail ribbon tracking WeaponSocket -> WeaponTip
	if _weapon_socket != null and _weapon_tip != null and TRAIL_SCRIPT != null:
		var trail := TRAIL_SCRIPT.new() as Node3D
		if trail != null:
			trail.name = "SantaWeaponTrail"
			add_child(trail)
			if trail.has_method("setup"):
				trail.call("setup", _weapon_socket, _weapon_tip, PHASE_1_TRAIL)
			if trail.has_method("set_emitting"):
				trail.call("set_emitting", false)
			_weapon_trail = trail

	# Telegraph glint light at weapon tip (flashes sharply before parries / Execution Thrust)
	_glint_light = OmniLight3D.new()
	_glint_light.name = "TelegraphGlintLight"
	_glint_light.light_color = Color(0.85, 0.96, 1.0)
	_glint_light.light_energy = 0.0
	_glint_light.omni_range = 7.5
	_glint_light.shadow_enabled = false
	if _weapon_tip != null:
		_weapon_tip.add_child(_glint_light)
	else:
		_glint_light.position = Vector3(0.0, 2.2, -1.6)
		add_child(_glint_light)

	# Debug wireframe hitbox marker on weapon head
	_weapon_debug_area = Area3D.new()
	_weapon_debug_area.name = "BossWeaponHitboxDebug"
	_weapon_debug_area.add_to_group("hitbox_debug")
	_weapon_debug_area.collision_layer = 0
	_weapon_debug_area.collision_mask = 0
	_weapon_debug_area.monitoring = false
	_weapon_debug_area.monitorable = false
	var w_col := CollisionShape3D.new()
	var w_sph := SphereShape3D.new()
	w_sph.radius = 1.35
	w_col.shape = w_sph
	_weapon_debug_area.add_child(w_col)
	if _weapon_tip != null:
		_weapon_tip.add_child(_weapon_debug_area)
	else:
		_weapon_debug_area.position = Vector3(0.0, 2.0, -2.0)
		add_child(_weapon_debug_area)

	# Reuse FurnaceLight created by ModelFactory if present to avoid double-bright phase lighting
	var existing_furnace := _visual_root.find_child("FurnaceLight", true, false) as OmniLight3D
	if existing_furnace != null:
		_aura_light = existing_furnace
	else:
		_aura_light = OmniLight3D.new()
		_aura_light.name = "BossPhaseAuraLight"
		_aura_light.light_color = Color(0.45, 0.85, 1.0)
		_aura_light.light_energy = 2.0
		_aura_light.omni_range = 10.5
		_aura_light.shadow_enabled = false
		if _furnace_socket != null:
			_furnace_socket.add_child(_aura_light)
		else:
			_aura_light.position = Vector3(0.0, 2.5, 0.6)
			add_child(_aura_light)

	ModelFactory.apply_santa_phase_visuals(_visual_root, 1)


func _connect_bus() -> void:
	if _naughty_list == null:
		_naughty_list = NaughtyList.new()
		_naughty_list.name = "NaughtyList"
		add_child(_naughty_list)
	if not GameBus.player_flask_started.is_connected(_on_player_flask_started):
		GameBus.player_flask_started.connect(_on_player_flask_started)


func _on_player_flask_started(_player_pos: Vector3) -> void:
	if not is_active or is_dead or is_staggered:
		return
	if GameBus.practice_freeze_boss_ai:
		return
	if _heal_punish_cooldown > 0.0:
		return
	if _state == State.NEUTRAL or (_state == State.ATTACK and _attack_time > 0.9):
		var p := _get_player()
		if p == null:
			return
		var dist := _flat_distance_to(p.global_position)
		if dist >= 3.5 and dist <= 20.0:
			_heal_punish_queued = true
			_heal_punish_cooldown = 5.5
			if _state == State.NEUTRAL:
				_start_attack("heal_punish_impale")


# ==============================================================================
# PUBLIC API
# ==============================================================================

func activate_boss(target_player: Node3D) -> void:
	_player = target_player
	if is_dead:
		reset_boss()
		_player = target_player
	if is_active:
		return
	is_active = true
	_state = State.INTRO_RISE
	_state_time = 0.0
	_attack_cooldown = 1.05
	_face_target_instant(_player.global_position if is_instance_valid(_player) else Vector3(0, 0, 20))
	GameBus.boss_activated.emit(self, BOSS_NAME, BOSS_TITLE)
	GameBus.sfx_requested.emit("sleigh_bells", global_position, 0.86, 0.0)
	_emit_stats()
	if GameBus.cinematic_active:
		return # the cutscene stages the roar itself
	GameBus.boss_taunt.emit("You are on the list.", 1)
	GameBus.sfx_requested.emit("phase_roar", global_position, 0.95, 1.0)
	GameBus.vfx_requested.emit("frost_nova", global_position + Vector3(0, 0.6, 0), Vector3.UP, 1.35)
	_emit_stats()


## Habits he has noticed, the verdict and the gift that goes with it.
func get_naughty_list_report() -> Dictionary:
	return _naughty_list.get_report()


## Ends a skipped or finished phase cutscene and hands him back to his AI.
func set_cutscene_pose(pose_id: String) -> void:
	_cutscene_pose = pose_id


func finish_transition() -> void:
	if _state != State.TRANSITION:
		return
	if not _transition_burst_fired:
		_transition_burst_fired = true
		_fire_transition_burst(_pending_phase)
	_state = State.NEUTRAL
	_state_time = 0.0
	_attack_cooldown = 1.2
	_set_glint(0.0, Color.WHITE)


func reset_boss() -> void:
	_clear_active_hazards()
	if _naughty_list != null:
		_naughty_list.reset()
	ModelFactory.reset_santa_beard(_visual_root)
	_reset_beard_springs()
	hp = max_hp
	posture = 0.0
	phase = 1
	is_active = false
	is_staggered = false
	is_dead = false
	_state = State.DORMANT
	_state_time = 0.0
	_current_attack = ""
	_attack_time = 0.0
	_attack_beat = -1
	_beat_flags.clear()
	_swing_hit_resolved.clear()
	_sweep_fx_mask = 0
	_time_since_posture_hit = 0.0
	_attack_cooldown = 1.0
	_last_attack = ""
	_heal_punish_queued = false
	_heal_punish_cooldown = 0.0
	_transition_burst_fired = false

	global_position = DORMANT_POS
	velocity = Vector3.ZERO
	rotation = Vector3(0.0, PI, 0.0) # Facing +Z toward bridge
	_chained = false
	_clear_chains_rig()
	if not is_in_group("boss"):
		add_to_group("boss")

	collision_layer = CombatTypes.LAYER_BOSS
	if _hurtbox != null:
		_hurtbox.collision_layer = CombatTypes.LAYER_BOSS_HURTBOX
		_hurtbox.monitorable = true

	_set_trail_state(false, PHASE_1_TRAIL, 2.4)
	_set_glint(0.0, Color.WHITE)
	_update_aura_light(1)
	ModelFactory.apply_santa_phase_visuals(_visual_root, 1)
	_apply_dormant_pose(true)
	_emit_stats()


func force_phase(target_phase: int) -> void:
	var clamped := clampi(target_phase, 1, 3)
	if is_dead:
		reset_boss()
	if not is_active:
		is_active = true
		_player = _get_player()
		GameBus.boss_activated.emit(self, BOSS_NAME, BOSS_TITLE)

	_clear_active_hazards()
	is_staggered = false
	posture = 0.0
	_current_attack = ""
	_beat_flags.clear()
	_swing_hit_resolved.clear()
	_set_trail_state(false, _get_phase_trail_color(clamped), 2.5)
	_set_glint(0.0, Color.WHITE)
	global_position.y = 0.0

	match clamped:
		1:
			phase = 1
			hp = max_hp
			_state = State.NEUTRAL
			_state_time = 0.0
			_attack_cooldown = 0.8
			_update_aura_light(1)
			ModelFactory.apply_santa_phase_visuals(_visual_root, 1)
			GameBus.boss_phase_changed.emit(1)
			GameBus.music_state_requested.emit("PHASE_1")
			GameBus.banner_requested.emit("phase", "SILENT FROST MONARCH", "WINTER AWAKENS")
			GameBus.vfx_requested.emit("frost_nova", global_position + Vector3(0, 0.5, 0), Vector3.UP, 1.4)
			GameBus.sfx_requested.emit("frost_cast", global_position, 0.9, 0.0)
		2:
			hp = max_hp * PHASE_2_RATIO
			_begin_phase_transition(2)
		3:
			hp = max_hp * PHASE_3_RATIO
			_begin_phase_transition(3)

	_emit_stats()


func force_posture_break() -> void:
	if is_dead:
		return
	if not is_active:
		is_active = true
		_player = _get_player()
		GameBus.boss_activated.emit(self, BOSS_NAME, BOSS_TITLE)
	posture = max_posture
	_enter_staggered()


func can_be_riposted() -> bool:
	return is_staggered and not is_dead


func execute_riposte(damage: float = 360.0) -> void:
	if not can_be_riposted():
		return
	is_staggered = false
	posture = 0.0
	_time_since_posture_hit = 0.0
	_state = State.RIPOSTE_LOCK
	_state_time = 0.0
	global_position.y = 0.0
	_set_trail_state(false, _get_phase_trail_color(phase), 2.4)

	hp = maxf(0.0, hp - damage)
	var hit_pos := global_position + Vector3(0.0, 1.9, 0.0)
	ModelFactory.flash_damage(_visual_root, Color(1.0, 0.72, 0.25), 0.22)
	_cut_beard(global_position + Vector3(0.0, 2.6, 0.0) - global_transform.basis.z * 0.6, 16)
	GameBus.boss_riposted.emit(hit_pos)
	GameBus.boss_damaged.emit(damage, 0.0, hit_pos, true)
	GameBus.vfx_requested.emit("riposte_explosion", hit_pos, -global_transform.basis.z, 1.35)
	GameBus.camera_juice_requested.emit(0.75, 0.11, 0.95, 0.85, hit_pos)

	if hp <= 0.0:
		_enter_dead()
	else:
		_check_phase_threshold()
		_emit_stats()


func take_hit(hit_data: Dictionary) -> Dictionary:
	if is_dead:
		return CombatTypes.make_result("immune", 0.0)
	if _state == State.TRANSITION or _state == State.RIPOSTE_LOCK:
		return CombatTypes.make_result("immune", 0.0)

	# Attacking a dormant boss wakes him up immediately!
	if _state == State.DORMANT:
		activate_boss(_get_player())

	var dmg := float(hit_data.get("damage", 0.0))
	var post_dmg := float(hit_data.get("posture_damage", 0.0))
	var hit_pos: Vector3 = hit_data.get("hit_pos", global_position + Vector3(0.0, 1.8, 0.0))
	var is_heavy := bool(hit_data.get("is_heavy", false))
	var is_riposte := bool(hit_data.get("is_riposte", false))

	if _state == State.STAGGERED:
		dmg *= 1.15

	hp = maxf(0.0, hp - dmg)
	posture = minf(max_posture, posture + post_dmg)
	_time_since_posture_hit = 0.0

	_flinch(hit_pos, 1.0 if is_heavy or is_riposte else 0.45)
	ModelFactory.flash_damage(_visual_root, Color(1.0, 0.85, 0.65) if not is_heavy else Color(1.0, 0.62, 0.25), 0.1)
	GameBus.boss_damaged.emit(dmg, post_dmg, hit_pos, is_heavy or is_riposte)
	var to_hit := Vector3(hit_pos.x - global_position.x, 0.0, hit_pos.z - global_position.z)
	if to_hit.normalized().dot(-global_transform.basis.z) > 0.35:
		_cut_beard(hit_pos + Vector3(0.0, 0.8, 0.0), 8 if is_heavy else 3)

	if hp <= 0.0:
		_emit_stats()
		_enter_dead()
		return CombatTypes.make_result("hit", dmg)

	if _check_phase_threshold():
		_emit_stats()
		return CombatTypes.make_result("hit", dmg)

	if not is_staggered and posture >= max_posture:
		_enter_staggered()
	else:
		_emit_stats()

	return CombatTypes.make_result("hit", dmg)


func _cut_beard(near: Vector3, locks: int) -> void:
	var cut := ModelFactory.sever_santa_beard_locks(_visual_root, near, locks)
	if cut <= 0:
		return
	_naughty_list.note_beard_cut(cut)
	GameBus.vfx_requested.emit("beard_sever", near, -global_transform.basis.z, 0.6 + 0.05 * cut)


func apply_projectile_parry_posture(amount: float) -> void:
	if is_dead or _state == State.TRANSITION or _state == State.RIPOSTE_LOCK:
		return
	posture = minf(max_posture, posture + amount)
	_time_since_posture_hit = 0.0
	ModelFactory.flash_damage(_visual_root, Color(1.0, 0.88, 0.45), 0.08)
	if not is_staggered and posture >= max_posture:
		_enter_staggered()
	else:
		_emit_stats()


func get_phase() -> int:
	return phase


func get_hp() -> float:
	return hp


func get_max_hp() -> float:
	return max_hp


func get_posture() -> float:
	return posture


func get_attack_name() -> String:
	return _current_attack


func get_lock_on_point() -> Vector3:
	var h := 1.45 if (is_staggered or _state == State.DORMANT) else 2.25
	return global_position + Vector3(0.0, h, 0.0)


func trigger_attack_for_showcase(attack_id: String) -> void:
	if is_dead:
		reset_boss()
	if not is_active:
		is_active = true
		_player = _get_player()
		GameBus.boss_activated.emit(self, BOSS_NAME, BOSS_TITLE)
	is_staggered = false
	_start_attack(attack_id)


# ==============================================================================
# MAIN LOOP
# ==============================================================================

func _physics_process(delta: float) -> void:
	_idle_clock += delta
	_state_time += delta
	if _heal_punish_cooldown > 0.0:
		_heal_punish_cooldown -= delta

	# Posture slow decay outside stagger/dead/transition
	if is_active and not is_dead and not is_staggered and _state != State.TRANSITION:
		_time_since_posture_hit += delta
		if _time_since_posture_hit >= posture_decay_delay and posture > 0.0:
			posture = maxf(0.0, posture - posture_decay_rate * delta)
			_emit_stats()

	match _state:
		State.DORMANT:
			_tick_dormant(delta)
		State.INTRO_RISE:
			_tick_intro_rise(delta)
		State.NEUTRAL:
			_tick_neutral(delta)
		State.ATTACK:
			_tick_attack(delta)
		State.TRANSITION:
			_tick_transition(delta)
		State.PARRY_RECOIL:
			_tick_parry_recoil(delta)
		State.STAGGERED:
			_tick_staggered(delta)
		State.RIPOSTE_LOCK:
			_tick_riposte_lock(delta)
		State.DEAD:
			_tick_dead(delta)

	# Keep boss inside cathedral arena leash (except sky dive altitude)
	if _state != State.DORMANT and _state != State.DEAD:
		var flat := Vector2(global_position.x - ARENA_CENTER.x, global_position.z - ARENA_CENTER.z)
		if flat.length() > ARENA_LEASH_RADIUS:
			var clamped := flat.normalized() * ARENA_LEASH_RADIUS
			global_position.x = ARENA_CENTER.x + clamped.x
			global_position.z = ARENA_CENTER.z + clamped.y

	_update_procedural_pose(delta)


func is_chained() -> bool:
	return _chained


## Act II: Kneels Saint Nicholas at the Sleigh-Throne, bound by 4 glowing iron chains.
func enter_chained_state(throne_pos: Vector3) -> void:
	_clear_active_hazards()
	_chained = true
	is_dead = true
	is_active = false
	is_staggered = false
	hp = 0.0
	_state = State.DEAD
	_state_time = 2.0
	global_position = throne_pos
	rotation = Vector3(0.0, PI, 0.0) # Face +Z toward arena center
	velocity = Vector3.ZERO
	collision_layer = 0
	if _hurtbox != null:
		_hurtbox.collision_layer = 0
		_hurtbox.monitorable = false
	if is_in_group("boss"):
		remove_from_group("boss")
	_set_trail_state(false, _get_phase_trail_color(phase), 0.0)
	_set_glint(0.0, Color.WHITE)
	if _aura_light != null:
		_aura_light.light_energy = 0.4
		_aura_light.light_color = Color(0.55, 0.78, 1.0)
	if _chains_rig == null:
		_chains_rig = ModelFactory.build_shackle_chains_rig()
		add_child(_chains_rig)
	_chains_rig.visible = true
	for c in _chains_rig.get_children():
		if bool(c.get_meta("chain_span", false)):
			c.visible = true


## Act II Finale: Shatters Krampus's iron chains so Nicholas rises free into the dawn.
func break_chains_for_dawn() -> void:
	if not _chained and _chains_rig == null:
		return
	_chained = false
	var burst_at := global_position + Vector3(0.0, 1.9, 0.0)
	GameBus.vfx_requested.emit("posture_break", burst_at, Vector3.UP, 1.55)
	GameBus.vfx_requested.emit("parry_flash", burst_at + Vector3(-0.7, 0.0, 0.2), Vector3.LEFT, 1.35)
	GameBus.vfx_requested.emit("parry_flash", burst_at + Vector3(0.7, 0.0, 0.2), Vector3.RIGHT, 1.35)
	GameBus.sfx_requested.emit("ice_shatter", burst_at, 0.78, 2.5)
	GameBus.sfx_requested.emit("parry_clang", burst_at, 0.72, 2.0)
	if _chains_rig != null:
		for c in _chains_rig.get_children():
			if bool(c.get_meta("chain_span", false)):
				c.visible = false
	if _aura_light != null:
		_aura_light.light_color = Color(1.0, 0.84, 0.52)
		_aura_light.light_energy = 2.4


func _clear_chains_rig() -> void:
	if _chains_rig != null and is_instance_valid(_chains_rig):
		_chains_rig.queue_free()
	_chains_rig = null


func _apply_cutscene_pose() -> bool:
	var b := sin(_idle_clock * 1.8) * 0.04
	if _chained and (not GameBus.cinematic_active or _cutscene_pose.is_empty()):
		_pose_lerp_speed = 5.0
		_target_body_pos = _rest_body_pos + Vector3(0.0, -0.96, 0.0)
		_target_body_rot = Vector3(-0.24, 0.0, 0.02 * sin(_idle_clock * 1.1))
		_target_torso_rot = _rest_torso_rot + Vector3(-0.30 + b, 0.0, 0.0)
		_target_head_rot = _rest_head_rot + Vector3(-0.22 + b * 0.5, 0.08 * sin(_idle_clock * 0.6), 0.06)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.55, -0.20, 0.92)
		_target_larm_rot = _rest_larm_rot + Vector3(0.55, 0.20, -0.92)
		_target_weapon_rot = _rest_weapon_rot + Vector3(-0.55, 0.0, 0.40)
		return true
	if not GameBus.cinematic_active or _cutscene_pose.is_empty():
		return false
	_pose_lerp_speed = 6.2
	match _cutscene_pose:
		"throne_brood":
			_target_body_pos = _rest_body_pos + Vector3(0.0, -0.78, 0.0)
			_target_body_rot = Vector3(-0.18, 0.0, 0.0)
			_target_torso_rot = _rest_torso_rot + Vector3(-0.30 + b, 0.0, 0.0)
			_target_head_rot = _rest_head_rot + Vector3(-0.34 + b * 0.5, 0.0, 0.0)
			_target_rarm_rot = _rest_rarm_rot + Vector3(0.28, 0.0, 0.24)
			_target_larm_rot = _rest_larm_rot + Vector3(0.32, 0.14, -0.18)
			_target_weapon_rot = _rest_weapon_rot + Vector3(-0.16, 0.0, 0.0)
		"inspect_list":
			_target_body_pos = _rest_body_pos + Vector3(0.0, -0.18, 0.0)
			_target_body_rot = Vector3(0.0, 0.0, 0.0)
			_target_torso_rot = _rest_torso_rot + Vector3(-0.08 + b, -0.14, 0.0)
			_target_head_rot = _rest_head_rot + Vector3(0.08, 0.08, -0.06)
			_target_rarm_rot = _rest_rarm_rot + Vector3(-0.14, 0.0, 0.26)
			_target_larm_rot = _rest_larm_rot + Vector3(1.18, 0.28, -0.34)
			_target_weapon_rot = _rest_weapon_rot + Vector3(-0.08, 0.0, 0.10)
		"crook_slam":
			_target_body_pos = _rest_body_pos + Vector3(0.0, -0.32, -0.18)
			_target_body_rot = Vector3(-0.10, 0.0, 0.0)
			_target_torso_rot = _rest_torso_rot + Vector3(-0.28, 0.0, 0.0)
			_target_head_rot = _rest_head_rot + Vector3(0.16, 0.0, 0.0)
			_target_rarm_rot = _rest_rarm_rot + Vector3(0.62, -0.08, 0.22)
			_target_larm_rot = _rest_larm_rot + Vector3(0.24, 0.10, -0.34)
			_target_weapon_rot = _rest_weapon_rot + Vector3(-0.72, 0.0, 0.0)
		"furnace_roar":
			var tr := sin(_idle_clock * 38.0) * 0.03
			_target_body_pos = _rest_body_pos + Vector3(0.0, 0.12, 0.0)
			_target_body_rot = Vector3(0.08, 0.0, 0.0)
			_target_torso_rot = _rest_torso_rot + Vector3(0.36 + tr, 0.0, tr)
			_target_head_rot = _rest_head_rot + Vector3(0.46, tr, 0.0)
			_target_rarm_rot = _rest_rarm_rot + Vector3(1.38, 0.0, 0.88)
			_target_larm_rot = _rest_larm_rot + Vector3(1.22, 0.0, -0.84)
			_target_weapon_rot = _rest_weapon_rot + Vector3(0.32, 0.0, 0.25)
		"eclipse_summon":
			_target_body_pos = _rest_body_pos + Vector3(0.0, 0.18, 0.0)
			_target_body_rot = Vector3(0.04, 0.0, 0.0)
			_target_torso_rot = _rest_torso_rot + Vector3(0.24, 0.0, 0.0)
			_target_head_rot = _rest_head_rot + Vector3(0.44, 0.0, 0.0)
			_target_rarm_rot = _rest_rarm_rot + Vector3(2.25, -0.18, 0.20)
			_target_larm_rot = _rest_larm_rot + Vector3(2.05, 0.18, -0.20)
			_target_weapon_rot = _rest_weapon_rot + Vector3(0.40, 0.0, 0.0)
		"dawn_kneel":
			_target_body_pos = _rest_body_pos + Vector3(0.0, -0.98, 0.0)
			_target_body_rot = Vector3(-0.26, 0.0, 0.04)
			_target_torso_rot = _rest_torso_rot + Vector3(-0.34 + b * 0.5, 0.0, 0.0)
			_target_head_rot = _rest_head_rot + Vector3(0.22, 0.0, 0.08)
			_target_rarm_rot = _rest_rarm_rot + Vector3(0.72, 0.0, 0.52)
			_target_larm_rot = _rest_larm_rot + Vector3(0.64, 0.0, -0.48)
			_target_weapon_rot = _rest_weapon_rot + Vector3(-0.38, 0.0, 0.26)
		"chained_throne":
			_target_body_pos = _rest_body_pos + Vector3(0.0, -0.96, 0.0)
			_target_body_rot = Vector3(-0.24, 0.0, 0.0)
			_target_torso_rot = _rest_torso_rot + Vector3(-0.28 + b, 0.0, 0.0)
			_target_head_rot = _rest_head_rot + Vector3(0.10 + b * 0.5, 0.0, 0.0)
			_target_rarm_rot = _rest_rarm_rot + Vector3(0.58, -0.22, 0.96)
			_target_larm_rot = _rest_larm_rot + Vector3(0.58, 0.22, -0.96)
			_target_weapon_rot = _rest_weapon_rot + Vector3(-0.55, 0.0, 0.42)
		"freed_kneel":
			_target_body_pos = _rest_body_pos + Vector3(0.0, -0.72, 0.0)
			_target_body_rot = Vector3(-0.14, 0.0, 0.0)
			_target_torso_rot = _rest_torso_rot + Vector3(-0.12 + b, 0.0, 0.0)
			_target_head_rot = _rest_head_rot + Vector3(0.26, 0.0, 0.0)
			_target_rarm_rot = _rest_rarm_rot + Vector3(0.24, 0.0, 0.26)
			_target_larm_rot = _rest_larm_rot + Vector3(0.24, 0.0, -0.26)
			_target_weapon_rot = _rest_weapon_rot
		"freed_stand":
			_target_body_pos = _rest_body_pos
			_target_body_rot = Vector3.ZERO
			_target_torso_rot = _rest_torso_rot + Vector3(b * 0.5, 0.0, 0.0)
			_target_head_rot = _rest_head_rot + Vector3(0.20, 0.0, 0.0)
			_target_rarm_rot = _rest_rarm_rot + Vector3(0.18, 0.0, 0.16)
			_target_larm_rot = _rest_larm_rot + Vector3(0.16, 0.0, -0.16)
			_target_weapon_rot = _rest_weapon_rot
		_:
			return false
	return true


func _tick_dormant(_delta: float) -> void:
	velocity = Vector3.ZERO
	_apply_dormant_pose(false)


func _tick_intro_rise(_delta: float) -> void:
	velocity = Vector3.ZERO
	var t := clampf(_state_time / _intro_duration, 0.0, 1.0)
	var b := sin(_idle_clock * 2.0) * 0.05
	_pose_lerp_speed = 6.5
	_target_body_pos = _rest_body_pos + Vector3(0.0, lerpf(-0.92, 0.0, ease(t, 0.45)), 0.0)
	_target_body_rot = Vector3(lerpf(-0.22, 0.0, t), 0.0, 0.0)
	_target_torso_rot = _rest_torso_rot + Vector3(lerpf(-0.34, 0.16 * sin(t * PI), t) + b, 0.0, 0.0)
	_target_head_rot = _rest_head_rot + Vector3(lerpf(-0.24, 0.16 * sin(t * PI), t), 0.0, 0.0)
	_target_rarm_rot = _rest_rarm_rot + Vector3(lerpf(0.35, 1.15 * sin(t * PI), t), 0.0, 0.25 * sin(t * PI))
	_target_larm_rot = _rest_larm_rot + Vector3(lerpf(0.18, 0.55 * sin(t * PI), t), 0.0, -0.25 * sin(t * PI))
	_target_weapon_rot = _rest_weapon_rot + Vector3(lerpf(-0.22, 0.35, t), 0.0, 0.0)

	if _state_time >= _intro_duration:
		_state = State.NEUTRAL
		_state_time = 0.0
		_attack_cooldown = 0.85


func _tick_neutral(delta: float) -> void:
	_set_trail_state(false, _get_phase_trail_color(phase), 2.4)
	_set_glint(0.0, Color.WHITE)
	global_position.y = lerpf(global_position.y, 0.0, clampf(delta * 10.0, 0.0, 1.0))

	if GameBus.practice_freeze_boss_ai or GameBus.cinematic_active:
		velocity.x = lerpf(velocity.x, 0.0, delta * 8.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 8.0)
		_apply_idle_pose()
		return

	var p := _get_player()
	if p == null:
		velocity = Vector3.ZERO
		_apply_idle_pose()
		return

	if _heal_punish_queued:
		_heal_punish_queued = false
		_start_attack("heal_punish_impale")
		return

	var to_player := p.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	var dir := to_player / maxf(dist, 0.001)
	_turn_toward(p.global_position, delta, 5.2)

	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		_strafe_dir = -_strafe_dir
		_strafe_timer = randf_range(1.8, 3.3)

	var base_speed := 3.6 if phase == 1 else (4.5 if phase == 2 else 5.2)
	var move_vec := Vector3.ZERO
	if dist > 6.4:
		move_vec = dir * base_speed
	elif dist < 3.6:
		move_vec = -dir * (base_speed * 0.45) + Vector3(-dir.z, 0.0, dir.x) * (_strafe_dir * base_speed * 0.5)
	else:
		move_vec = Vector3(-dir.z, 0.0, dir.x) * (_strafe_dir * base_speed * 0.62) + dir * (base_speed * 0.25)

	velocity.x = lerpf(velocity.x, move_vec.x, delta * 6.0)
	velocity.z = lerpf(velocity.z, move_vec.z, delta * 6.0)
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	move_and_slide()

	var spd := Vector2(velocity.x, velocity.z).length()
	if spd > 1.0:
		_apply_walk_pose(spd)
	else:
		_apply_idle_pose()

	_attack_cooldown -= delta
	if _attack_cooldown <= 0.0:
		var chosen := _choose_next_attack(dist)
		_start_attack(chosen)


func _tick_transition(delta: float) -> void:
	velocity = Vector3.ZERO
	global_position.y = lerpf(global_position.y, 0.0, clampf(delta * 8.0, 0.0, 1.0))
	var t := clampf(_state_time / _transition_duration, 0.0, 1.0)
	_pose_lerp_speed = 9.0

	if t < _transition_burst_at:
		# Crouch and gather overwhelming furnace/eclipse power
		var ct := t / _transition_burst_at
		_target_body_pos = _rest_body_pos + Vector3(0.0, -0.45 * ct, 0.0)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.34 * ct, 0.0, 0.0)
		_target_head_rot = _rest_head_rot + Vector3(-0.24 * ct, 0.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.45 * ct, 0.0, 0.55 * ct)
		_target_larm_rot = _rest_larm_rot + Vector3(0.45 * ct, 0.0, -0.55 * ct)
		_target_weapon_rot = _rest_weapon_rot + Vector3(-0.2 * ct, 0.0, 0.0)
		_set_glint(3.5 * ct, _get_phase_trail_color(_pending_phase))
	else:
		if not _transition_burst_fired:
			_transition_burst_fired = true
			_fire_transition_burst(_pending_phase)
		# Skyward roar pose!
		var rt := clampf((t - _transition_burst_at) / (1.0 - _transition_burst_at), 0.0, 1.0)
		var tremor := sin(_idle_clock * 48.0) * 0.04 * (1.0 - rt)
		_target_body_pos = _rest_body_pos + Vector3(0.0, 0.14 * (1.0 - rt), 0.0)
		_target_torso_rot = _rest_torso_rot + Vector3(0.32 * (1.0 - rt * 0.4) + tremor, 0.0, tremor)
		_target_head_rot = _rest_head_rot + Vector3(0.42 * (1.0 - rt * 0.3), tremor, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(1.35 * (1.0 - rt * 0.2), 0.0, 0.82)
		_target_larm_rot = _rest_larm_rot + Vector3(1.15 * (1.0 - rt * 0.2), 0.0, -0.78)
		_target_weapon_rot = _rest_weapon_rot + Vector3(0.35, 0.0, 0.25)
		_set_glint(5.0 * (1.0 - rt), _get_phase_trail_color(_pending_phase))

	if _state_time >= _transition_duration:
		_state = State.NEUTRAL
		_state_time = 0.0
		_attack_cooldown = 0.72 if phase == 2 else 0.58
		_set_glint(0.0, Color.WHITE)


func _tick_parry_recoil(delta: float) -> void:
	velocity.x = lerpf(velocity.x, 0.0, delta * 6.5)
	velocity.z = lerpf(velocity.z, 0.0, delta * 6.5)
	velocity.y = 0.0
	move_and_slide()
	_set_trail_state(false, _get_phase_trail_color(phase), 2.4)
	_set_glint(0.0, Color.WHITE)

	var t := clampf(_state_time / _recoil_duration, 0.0, 1.0)
	var rec := sin(t * PI)
	_pose_lerp_speed = 14.0
	_target_body_pos = _rest_body_pos + Vector3(0.0, -0.18 * rec, 0.38 * rec)
	_target_torso_rot = _rest_torso_rot + Vector3(0.34 * rec, 0.38 * rec, 0.14 * rec)
	_target_head_rot = _rest_head_rot + Vector3(0.22 * rec, -0.25 * rec, 0.0)
	_target_rarm_rot = _rest_rarm_rot + Vector3(0.55 * rec, 0.65 * rec, 0.85 * rec)
	_target_larm_rot = _rest_larm_rot + Vector3(0.45 * rec, 0.0, -0.65 * rec)
	_target_weapon_rot = _rest_weapon_rot + Vector3(0.35 * rec, 0.0, 0.55 * rec)

	if _state_time >= _recoil_duration:
		_state = State.NEUTRAL
		_state_time = 0.0
		_attack_cooldown = 0.75


func _tick_staggered(_delta: float) -> void:
	velocity = Vector3.ZERO
	global_position.y = 0.0
	_set_trail_state(false, _get_phase_trail_color(phase), 2.4)
	_set_glint(0.0, Color.WHITE)
	var heave := sin(_idle_clock * 5.2) * 0.05
	_pose_lerp_speed = 8.5
	_target_body_pos = _rest_body_pos + Vector3(0.0, -0.88 + heave * 0.5, 0.22)
	_target_body_rot = Vector3(-0.18, 0.0, 0.0)
	_target_torso_rot = _rest_torso_rot + Vector3(-0.44 + heave, 0.08, 0.0)
	_target_head_rot = _rest_head_rot + Vector3(-0.38 + heave, 0.0, 0.08)
	_target_rarm_rot = _rest_rarm_rot + Vector3(0.55, -0.15, 0.25)
	_target_larm_rot = _rest_larm_rot + Vector3(0.65, 0.2, -0.15)
	_target_weapon_rot = _rest_weapon_rot + Vector3(-0.55, 0.0, 0.2)

	if _state_time >= _stagger_duration:
		is_staggered = false
		posture = max_posture * 0.28
		_state = State.NEUTRAL
		_state_time = 0.0
		_attack_cooldown = 0.7
		_emit_stats()


func _tick_riposte_lock(delta: float) -> void:
	velocity.x = lerpf(velocity.x, 0.0, delta * 5.0)
	velocity.z = lerpf(velocity.z, 0.0, delta * 5.0)
	_pose_lerp_speed = 11.0
	var t := clampf(_state_time / _riposte_duration, 0.0, 1.0)
	var recoil := sin(t * PI)
	_target_body_pos = _rest_body_pos + Vector3(0.0, -0.45 * (1.0 - t * 0.4), 0.55 * recoil)
	_target_torso_rot = _rest_torso_rot + Vector3(0.52 * recoil, 0.12 * recoil, 0.0)
	_target_head_rot = _rest_head_rot + Vector3(0.40 * recoil, 0.0, 0.0)
	_target_rarm_rot = _rest_rarm_rot + Vector3(0.72 * recoil, 0.0, 0.85 * recoil)
	_target_larm_rot = _rest_larm_rot + Vector3(0.58 * recoil, 0.0, -0.75 * recoil)

	if _state_time >= _riposte_duration:
		_state = State.NEUTRAL
		_state_time = 0.0
		_attack_cooldown = 0.9


func _tick_dead(_delta: float) -> void:
	velocity = Vector3.ZERO
	_set_trail_state(false, _get_phase_trail_color(phase), 0.0)
	_set_glint(0.0, Color.WHITE)
	var t := clampf(_state_time / 1.5, 0.0, 1.0)
	_pose_lerp_speed = 4.2
	_target_body_pos = _rest_body_pos + Vector3(0.0, lerpf(-0.65, -1.02, t), 0.0)
	_target_body_rot = Vector3(lerpf(-0.20, -0.30, t), 0.0, 0.05 * t) # sinks to his knees and stays there
	_target_torso_rot = _rest_torso_rot + Vector3(lerpf(-0.22, -0.46, t), 0.0, 0.0)
	_target_head_rot = _rest_head_rot + Vector3(lerpf(0.10, -0.42, t), 0.0, 0.14 * t)
	_target_rarm_rot = _rest_rarm_rot + Vector3(0.85, 0.0, 0.65)
	_target_larm_rot = _rest_larm_rot + Vector3(0.75, 0.0, -0.65)
	_target_weapon_rot = _rest_weapon_rot + Vector3(-0.45, 0.0, 0.3)


# ==============================================================================
# PHASE TRANSITIONS & DEATH
# ==============================================================================

func _check_phase_threshold() -> bool:
	var ratio := hp / maxf(max_hp, 1.0)
	if phase < 3 and ratio <= PHASE_3_RATIO:
		_begin_phase_transition(3)
		return true
	if phase < 2 and ratio <= PHASE_2_RATIO:
		_begin_phase_transition(2)
		return true
	return false


func _begin_phase_transition(target_phase: int) -> void:
	_clear_active_hazards()
	phase = target_phase
	_pending_phase = target_phase
	is_staggered = false
	posture = 0.0
	_current_attack = ""
	_transition_burst_fired = false
	_transition_duration = 1.9 if target_phase == 2 else 2.15
	_transition_burst_at = 0.42
	_state = State.TRANSITION
	_state_time = 0.0
	global_position.y = 0.0
	_set_trail_state(false, _get_phase_trail_color(target_phase), 2.8)

	# Emit phase change & music shift immediately for crisp audio swell & test assertions
	GameBus.boss_phase_changed.emit(target_phase)
	if GameBus.cinematic_active:
		# A cutscene took over: stretch the roar so the burst lands on the shouted line.
		_transition_duration = 7.6 if target_phase == 2 else 6.4
		_transition_burst_at = 0.65 if target_phase == 2 else 0.54
	elif target_phase == 2:
		GameBus.music_state_requested.emit("PHASE_2")
		GameBus.banner_requested.emit("phase", "WARLORD OF BLAZING COAL", "THE FURNACE AWAKENS")
		GameBus.boss_taunt.emit("Ho... ho... HO! The coal still BURNS!", 2)
		GameBus.voice_requested.emit("santa_phase2")
	else:
		GameBus.music_state_requested.emit("PHASE_3")
		GameBus.banner_requested.emit("phase", "THE NAUGHTY LIST JUDGEMENT", "ECLIPSE OF ASH & CRIMSON")
		GameBus.boss_taunt.emit("No more names. No more gifts. JUDGEMENT... upon the naughty!", 3)
		GameBus.voice_requested.emit("santa_phase3")
		GameBus.sfx_requested.emit("sleigh_bells", global_position, 0.78, 1.0)

	_update_aura_light(target_phase)
	ModelFactory.apply_santa_phase_visuals(_visual_root, target_phase)


func _fire_transition_burst(target_phase: int) -> void:
	var burst_pos := global_position + Vector3(0.0, 1.6, 0.0)
	if target_phase == 2:
		GameBus.vfx_requested.emit("phase2_burst", burst_pos, Vector3.UP, 1.5)
		GameBus.sfx_requested.emit("phase_roar", global_position, 1.0, 1.5)
		GameBus.sfx_requested.emit("coal_explode", global_position, 0.85, 0.5)
		GameBus.camera_juice_requested.emit(0.68, 0.06, 0.85, 0.65, burst_pos)
		if not GameBus.cinematic_active:
			_spawn_hazard("shockwave_ring", global_position, global_position, Vector3.BACK, 16.0, 14.0, 0.15, 22.0, 18.0, 2)
	else:
		GameBus.vfx_requested.emit("phase3_eclipse", burst_pos, Vector3.UP, 1.65)
		GameBus.sfx_requested.emit("phase_roar", global_position, 0.82, 2.0)
		GameBus.sfx_requested.emit("judgement_lightning", global_position, 0.88, 1.0)
		GameBus.camera_juice_requested.emit(0.82, 0.08, 1.0, 0.85, burst_pos)
		if not GameBus.cinematic_active:
			_spawn_hazard("shockwave_ring", global_position, global_position, Vector3.BACK, 18.5, 16.0, 0.18, 28.0, 22.0, 3)


func _enter_staggered() -> void:
	is_staggered = true
	_state = State.STAGGERED
	_state_time = 0.0
	_current_attack = ""
	_set_trail_state(false, _get_phase_trail_color(phase), 2.4)
	_set_glint(0.0, Color.WHITE)
	global_position.y = 0.0
	GameBus.boss_posture_broken.emit(global_position + Vector3(0.0, 1.8, 0.0))
	GameBus.vfx_requested.emit("posture_break", global_position + Vector3(0.0, 1.9, 0.0), Vector3.UP, 1.25)
	GameBus.sfx_requested.emit("posture_break", global_position, 1.0, 1.0)
	GameBus.camera_juice_requested.emit(0.55, 0.08, 0.68, 0.55, global_position + Vector3(0, 1.8, 0))
	_emit_stats()


func _enter_dead() -> void:
	is_dead = true
	is_staggered = false
	_current_attack = ""
	_state = State.DEAD
	_state_time = 0.0
	global_position.y = 0.0
	_clear_active_hazards()
	collision_layer = 0
	if _hurtbox != null:
		_hurtbox.collision_layer = 0
		_hurtbox.monitorable = false
	if _aura_light != null:
		_aura_light.light_energy = 0.2
	_set_trail_state(false, _get_phase_trail_color(phase), 0.0)
	GameBus.vfx_requested.emit("boss_dissolve", global_position + Vector3(0.0, 1.8, 0.0), Vector3.UP, 1.6)
	GameBus.sfx_requested.emit("boss_death", global_position, 1.0, 2.0)
	GameBus.boss_defeated.emit(global_position)
	GameBus.camera_juice_requested.emit(0.75, 0.10, 0.9, 0.6, global_position + Vector3(0, 1.8, 0))
	_emit_stats()


# ==============================================================================
# ATTACK SELECTION & RUNNER (ALL 12 ATTACKS)
# ==============================================================================

func _choose_next_attack(dist: float) -> String:
	_attack_counter += 1
	var pool: Array[String] = []
	match phase:
		1:
			if dist > 11.0:
				pool = ["gift_volley", "permafrost_guillotine", "glacial_sweep"]
			elif dist > 5.8:
				pool = ["permafrost_guillotine", "glacial_sweep", "gift_volley", "hoarfrost_stomp"]
			else:
				pool = ["glacial_sweep", "hoarfrost_stomp", "permafrost_guillotine"]
		2:
			if dist > 10.5:
				pool = ["furnace_bull_rush", "frostfire_cross_wave", "coal_bomb_scatter"]
			elif dist > 5.5:
				pool = ["cinder_fury", "furnace_bull_rush", "coal_bomb_scatter", "frostfire_cross_wave"]
			else:
				pool = ["cinder_fury", "coal_bomb_scatter", "hoarfrost_stomp", "frostfire_cross_wave"]
		_:
			if dist > 11.0:
				pool = ["sleigh_sky_dive", "naughty_list_pillars", "furnace_bull_rush", "frostfire_cross_wave"]
			elif dist > 5.5:
				pool = ["execution_flurry", "sleigh_sky_dive", "naughty_list_pillars", "cinder_fury"]
			else:
				pool = ["execution_flurry", "cinder_fury", "naughty_list_pillars", "sleigh_sky_dive"]

	var filtered: Array[String] = []
	for atk in pool:
		if atk != _last_attack:
			filtered.append(atk)
	if filtered.is_empty():
		filtered = pool
	var pick := filtered[randi() % filtered.size()]
	_last_attack = pick
	return pick


func _start_attack(attack_id: String) -> void:
	_state = State.ATTACK
	_state_time = 0.0
	_attack_time = 0.0
	_current_attack = attack_id
	_attack_beat = 0
	_beat_flags.clear()
	_swing_hit_resolved.clear()
	_pillar_spawn_count = 0
	_pillar_next_time = 0.55
	_coal_bombed = false
	_parry_glint_shown = false
	global_position.y = 0.0
	if attack_id in UNBLOCKABLE_ATTACKS:
		GameBus.vfx_requested.emit("perilous_cross_glint", global_position + Vector3(0.0, 4.4, 0.0), Vector3.UP, 1.0)
	_set_glint(0.0, Color.WHITE)
	_set_trail_state(false, _get_phase_trail_color(phase), 2.8)

	var p := _get_player()
	var target_pos := p.global_position if p != null else global_position + Vector3(0.0, 0.0, 10.0)
	var flat_dir := Vector3(target_pos.x - global_position.x, 0.0, target_pos.z - global_position.z)
	if flat_dir.length_squared() < 0.01:
		flat_dir = -global_transform.basis.z
	flat_dir = flat_dir.normalized()
	var warning: Array = ATTACK_WARNINGS.get(attack_id, [])
	if not warning.is_empty():
		GameBus.telegraph_requested.emit(str(warning[0]), global_position + Vector3(0.0, 0.05, 0.0), flat_dir, float(warning[1]), float(warning[2]), float(warning[3]), phase)

	match attack_id:
		"permafrost_guillotine":
			_face_target_instant(target_pos)
			GameBus.telegraph_requested.emit("line", global_position + Vector3(0, 0.05, 0), flat_dir, 2.4, 18.0, 0.92, phase)
		"hoarfrost_stomp":
			GameBus.telegraph_requested.emit("circle", global_position + Vector3(0, 0.05, 0), Vector3.FORWARD, 6.2, 0.0, 0.85, phase)
		"furnace_bull_rush":
			_face_target_instant(target_pos)
			_rush_dir = flat_dir
			GameBus.telegraph_requested.emit("line", global_position + Vector3(0, 0.05, 0), _rush_dir, 3.0, 22.0, 0.85, 2)
			GameBus.sfx_requested.emit("phase_roar", global_position, 1.05, -1.0)
		"sleigh_sky_dive":
			_dive_start_pos = global_position
			_dive_target = target_pos
			GameBus.sfx_requested.emit("sleigh_bells", global_position, 0.9, 1.5)
			GameBus.sfx_requested.emit("santa_laugh", global_position, 0.95, 0.5)
		"naughty_list_pillars":
			GameBus.sfx_requested.emit("sleigh_bells", global_position, 0.8, 0.5)
			GameBus.boss_taunt.emit("Your name is carved in ash!", 3)
			GameBus.voice_requested.emit("santa_ash")
		"heal_punish_impale":
			_face_target_instant(target_pos)
			GameBus.boss_taunt.emit("Drink, little cinder. It will not warm you.", phase)
			GameBus.voice_requested.emit("santa_drink")
			_rush_dir = flat_dir
			GameBus.telegraph_requested.emit("line", global_position + Vector3(0, 0.05, 0), _rush_dir, 2.0, 12.0, 0.48, phase)


func _tick_attack(delta: float) -> void:
	_attack_time += delta
	match _current_attack:
		"glacial_sweep":
			_atk_glacial_sweep(delta)
		"permafrost_guillotine":
			_atk_permafrost_guillotine(delta)
		"hoarfrost_stomp":
			_atk_hoarfrost_stomp(delta)
		"gift_volley":
			_atk_gift_volley(delta)
		"heal_punish_impale":
			_atk_heal_punish_impale(delta)
		"cinder_fury":
			_atk_cinder_fury(delta)
		"coal_bomb_scatter":
			_atk_coal_bomb_scatter(delta)
		"furnace_bull_rush":
			_atk_furnace_bull_rush(delta)
		"frostfire_cross_wave":
			_atk_frostfire_cross_wave(delta)
		"sleigh_sky_dive":
			_atk_sleigh_sky_dive(delta)
		"naughty_list_pillars":
			_atk_naughty_list_pillars(delta)
		"execution_flurry":
			_atk_execution_flurry(delta)
		_:
			_end_attack(0.6)


func _end_attack(cooldown_sec: float) -> void:
	_state = State.NEUTRAL
	_state_time = 0.0
	_current_attack = ""
	_attack_cooldown = cooldown_sec * (1.0 if phase == 1 else (0.82 if phase == 2 else 0.7))
	_set_trail_state(false, _get_phase_trail_color(phase), 2.4)
	_set_glint(0.0, Color.WHITE)
	global_position.y = 0.0
	velocity = Vector3.ZERO


# --- 1. GLACIAL SWEEP (2-hit wide halberd combo, both parryable) ---
func _atk_glacial_sweep(delta: float) -> void:
	var t := _attack_time
	var p := _get_player()
	_pose_lerp_speed = 13.0
	if t < 0.62:
		if p != null:
			_turn_toward(p.global_position, delta, 4.0)
		_set_glint(lerpf(0.0, 4.0, maxf(0.0, (t - 0.35) / 0.27)), PHASE_1_TRAIL)
		var draw := smoothstep(0.0, 0.42, t)
		_target_body_pos = _rest_body_pos + Vector3(0.0, -0.18 * draw, 0.16 * draw)
		_target_body_rot = _rest_body_rot + Vector3(-0.06 * draw, -0.18 * draw, 0.0)
		_target_torso_rot = _rest_torso_rot + Vector3(0.10, -0.94, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(-0.38, -0.92, 0.98)
		_target_larm_rot = _rest_larm_rot + Vector3(0.25, 0.48, -0.36)
		_target_weapon_rot = _rest_weapon_rot + Vector3(0.0, -0.48, 0.78)
	elif t < 0.92:
		if _claim_once("gs1_sfx"):
			GameBus.sfx_requested.emit("boss_swing", global_position, 0.96, 0.0)
		_set_trail_state(true, _get_phase_trail_color(phase), 2.8)
		_set_glint(0.0, Color.WHITE)
		_lunge_forward(delta, 7.2)
		_target_body_rot = _rest_body_rot + Vector3(-0.12, 0.30, 0.0)
		_target_body_pos = _rest_body_pos + Vector3(0.0, -0.20, -0.18)
		_target_torso_rot = _rest_torso_rot + Vector3(0.20, 1.02, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(-0.08, 1.12, 0.32)
		_target_larm_rot = _rest_larm_rot + Vector3(-0.24, 0.10, -0.46)
		_target_weapon_rot = _rest_weapon_rot + Vector3(0.25, 0.35, -0.55)
		if (_sweep_fx_mask & 1) == 0:
			_sweep_fx_mask |= 1
			var fwd := -global_transform.basis.z
			GameBus.vfx_requested.emit("dodge_snow", global_position + Vector3(0.0, 0.10, 0.0), -fwd, 0.92)
			GameBus.vfx_requested.emit("spark_hit", _weapon_tip.global_position if _weapon_tip != null else global_position + fwd * 2.0 + Vector3(0.0, 2.0, 0.0), fwd, 0.9)
		_check_weapon_hit_player("gs1", 26.0, 22.0, true, false, false, 4.9, _phase_element())
	elif t < 1.32:
		_set_trail_state(false, _get_phase_trail_color(phase), 2.4)
		if p != null:
			_turn_toward(p.global_position, delta, 3.8)
		_set_glint(lerpf(0.0, 4.2, maxf(0.0, (t - 1.08) / 0.24)), PHASE_1_TRAIL)
		_target_torso_rot = _rest_torso_rot + Vector3(0.12, 0.88, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(-0.45, 0.92, 0.45)
		_target_weapon_rot = _rest_weapon_rot + Vector3(-0.2, 0.35, -0.68)
	elif t < 1.62:
		if _claim_once("gs2_sfx"):
			GameBus.sfx_requested.emit("boss_swing", global_position, 1.06, 0.5)
		_set_trail_state(true, _get_phase_trail_color(phase), 3.1)
		_set_glint(0.0, Color.WHITE)
		_lunge_forward(delta, 8.2)
		_target_body_rot = _rest_body_rot + Vector3(-0.16, -0.34, 0.0)
		_target_body_pos = _rest_body_pos + Vector3(0.0, -0.22, -0.22)
		_target_torso_rot = _rest_torso_rot + Vector3(0.22, -1.04, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.12, -1.12, 0.92)
		_target_larm_rot = _rest_larm_rot + Vector3(-0.12, -0.12, 0.42)
		_target_weapon_rot = _rest_weapon_rot + Vector3(0.35, -0.4, 0.72)
		if (_sweep_fx_mask & 2) == 0:
			_sweep_fx_mask |= 2
			var fwd := -global_transform.basis.z
			GameBus.vfx_requested.emit("dodge_snow", global_position + Vector3(0.0, 0.10, 0.0), -fwd, 1.0)
			GameBus.vfx_requested.emit("spark_hit", _weapon_tip.global_position if _weapon_tip != null else global_position + fwd * 2.0 + Vector3(0.0, 2.0, 0.0), fwd, 1.0)
		_check_weapon_hit_player("gs2", 30.0, 24.0, true, true, false, 5.2, _phase_element())
	elif t < 2.25:
		_set_trail_state(false, _get_phase_trail_color(phase), 2.4)
		_apply_idle_pose()
	else:
		_end_attack(1.1)


# --- 2. PERMAFROST GUILLOTINE (heavy overhead slam + travelling ice spike line) ---
func _atk_permafrost_guillotine(delta: float) -> void:
	var t := _attack_time
	_pose_lerp_speed = 12.0
	if t < 0.92:
		var raise := smoothstep(0.0, 0.58, t)
		_set_glint(lerpf(0.0, 5.2, maxf(0.0, (t - 0.55) / 0.37)), PHASE_1_TRAIL)
		_target_body_pos = _rest_body_pos + Vector3(0.0, 0.25 * raise, 0.08 * raise)
		_target_torso_rot = _rest_torso_rot + Vector3(0.34, -0.08, 0.0)
		_target_head_rot = _rest_head_rot + Vector3(0.22, 0.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(2.18, -0.12, 0.24)
		_target_larm_rot = _rest_larm_rot + Vector3(1.98, 0.12, -0.20)
		_target_weapon_rot = _rest_weapon_rot + Vector3(0.35, 0.0, 0.0)
	elif t < 1.18:
		_set_trail_state(true, _get_phase_trail_color(phase), 3.4)
		_set_glint(0.0, Color.WHITE)
		_lunge_forward(delta, 7.0)
		_target_body_pos = _rest_body_pos + Vector3(0, -0.34, -0.25)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.52, 0.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.95, 0.0, 0.1)
		_target_larm_rot = _rest_larm_rot + Vector3(0.85, 0.0, -0.1)
		_target_weapon_rot = _rest_weapon_rot + Vector3(-1.05, 0.0, 0.0)
		_check_weapon_hit_player("pg_slam", 36.0, 28.0, true, true, false, 5.4, "frost")
		if _claim_once("pg_impact"):
			var fwd := -global_transform.basis.z
			var slam_pos := global_position + fwd * 3.2
			GameBus.sfx_requested.emit("boss_slam", slam_pos, 0.94, 1.0)
			GameBus.vfx_requested.emit("frost_nova", slam_pos + Vector3(0, 0.2, 0), Vector3.UP, 1.05)
			GameBus.camera_juice_requested.emit(0.5, 0.04, 0.55, 0.35, slam_pos)
			_spawn_hazard("ice_spike_line", slam_pos, slam_pos + fwd * 18.0, fwd, 2.4, 18.0, 0.18, 28.0, 20.0, phase)
	elif t < 1.38:
		velocity = Vector3.ZERO
		_target_body_pos = _rest_body_pos + Vector3(0.0, -0.34, -0.23)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.50, 0.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.88, 0.0, 0.08)
		_target_larm_rot = _rest_larm_rot + Vector3(0.78, 0.0, -0.08)
		_target_weapon_rot = _rest_weapon_rot + Vector3(-1.08, 0.0, 0.0)
	elif t < 1.95:
		_set_trail_state(false, _get_phase_trail_color(phase), 2.4)
		_target_body_pos = _rest_body_pos + Vector3(0, -0.22, -0.1)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.30, 0.0, 0.0)
	else:
		_end_attack(1.25)


# --- 3. HOARFROST STOMP (expanding frost crystal nova + dodgeable ring) ---
func _atk_hoarfrost_stomp(_delta: float) -> void:
	var t := _attack_time
	_pose_lerp_speed = 11.0
	if t < 0.85:
		_target_body_pos = _rest_body_pos + Vector3(0, 0.42 * (t / 0.85), 0.1)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.22, 0.0, 0.12)
		_target_rarm_rot = _rest_rarm_rot + Vector3(-0.55, 0.0, 0.65)
		_target_larm_rot = _rest_larm_rot + Vector3(-0.45, 0.0, -0.55)
		_set_glint(lerpf(0.0, 3.0, t / 0.85), PHASE_1_TRAIL)
	elif t < 1.15:
		if _claim_once("hf_stomp"):
			_set_glint(0.0, Color.WHITE)
			GameBus.sfx_requested.emit("boss_slam", global_position, 0.86, 1.5)
			GameBus.sfx_requested.emit("ice_shatter", global_position, 0.92, 0.0)
			GameBus.vfx_requested.emit("frost_nova", global_position + Vector3(0, 0.2, 0), Vector3.UP, 1.65)
			for i in range(6):
				var around := Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 6.0)
				GameBus.vfx_requested.emit("ice_geyser", global_position + around * 4.2, around, 1.0)
			GameBus.camera_juice_requested.emit(0.55, 0.04, 0.62, 0.4, global_position)
			_check_aoe_hit_player("hf_aoe", global_position, 6.2, 26.0, 22.0, "frost")
			_spawn_hazard("shockwave_ring", global_position, global_position, Vector3.BACK, 13.5, 11.5, 0.08, 22.0, 16.0, phase)
		_target_body_pos = _rest_body_pos + Vector3(0, -0.45, -0.15)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.36, 0.0, -0.08)
	elif t < 1.38:
		velocity = Vector3.ZERO
		_target_body_pos = _rest_body_pos + Vector3(0.0, -0.43, -0.14)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.38, 0.0, -0.08)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.62, 0.0, 0.1)
		_target_larm_rot = _rest_larm_rot + Vector3(0.52, 0.0, -0.1)
	elif t < 1.85:
		_apply_idle_pose()
	else:
		_end_attack(1.15)


# --- 4. GIFT VOLLEY (3 arcing parryable frost-reliquary spheres) ---
func _atk_gift_volley(delta: float) -> void:
	var t := _attack_time
	var p := _get_player()
	_pose_lerp_speed = 10.0
	if p != null and t < 0.7:
		_turn_toward(p.global_position, delta, 5.0)
	if t < 0.58:
		_target_torso_rot = _rest_torso_rot + Vector3(0.18, 0.35, 0.0)
		_target_larm_rot = _rest_larm_rot + Vector3(1.15, 0.0, -0.65)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.3, 0.0, 0.4)
		_set_glint(3.2 * (t / 0.58), PHASE_1_TRAIL)
	elif t < 1.25:
		if _claim_once("gv_cast"):
			_set_glint(0.0, Color.WHITE)
			GameBus.sfx_requested.emit("frost_cast", global_position, 1.0, 0.0)
			GameBus.sfx_requested.emit("sleigh_bells", global_position, 1.15, -4.0)
			var origin := global_position + Vector3(0.0, 2.7, 0.0)
			var base_dir := -global_transform.basis.z
			for spread_deg in [-24.0, 0.0, 24.0]:
				var dir := base_dir.rotated(Vector3.UP, deg_to_rad(spread_deg))
				var vel := dir * 13.5 + Vector3(0.0, 2.2, 0.0)
				_spawn_projectile("frost_gift", origin + dir * 1.4, vel, 22.0, 16.0, "frost", 4.2, 1.25)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.15, -0.35, 0.0)
		_target_larm_rot = _rest_larm_rot + Vector3(0.85, 0.0, -0.85)
	elif t < 1.75:
		_apply_idle_pose()
	else:
		_end_attack(1.05)


# --- 5. HEAL PUNISH IMPALE (crisp lunging thrust when player drinks flask) ---
func _atk_heal_punish_impale(delta: float) -> void:
	var t := _attack_time
	_pose_lerp_speed = 16.0
	if t < 0.48:
		_set_glint(lerpf(0.0, 5.5, t / 0.48), Color(1.0, 0.85, 0.35))
		_target_body_pos = _rest_body_pos + Vector3(0, -0.25, 0.35)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.22, -0.45, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.25, -0.4, 0.3)
		_target_weapon_rot = _rest_weapon_rot + Vector3(-0.95, 0.0, 0.0)
	elif t < 0.88:
		if _claim_once("hp_sfx"):
			GameBus.sfx_requested.emit("boss_swing", global_position, 1.28, 1.0)
		_set_trail_state(true, _get_phase_trail_color(phase), 3.4)
		_set_glint(0.0, Color.WHITE)
		_lunge_along(delta, _rush_dir, 17.5)
		_target_body_pos = _rest_body_pos + Vector3(0, -0.18, -0.42)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.34, 0.25, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(1.15, 0.1, 0.08)
		_target_weapon_rot = _rest_weapon_rot + Vector3(-1.35, 0.0, 0.0)
		_check_weapon_hit_player("hp_impale", 32.0, 26.0, true, true, false, 5.2, _phase_element())
	elif t < 1.45:
		_set_trail_state(false, _get_phase_trail_color(phase), 2.4)
		_apply_idle_pose()
	else:
		_end_attack(0.95)


# --- 6. CINDER FURY (Phase 2: 3-hit combo -> slash, spinning cleave, leaping slam) ---
func _atk_cinder_fury(delta: float) -> void:
	var t := _attack_time
	var p := _get_player()
	_pose_lerp_speed = 15.0
	if t < 0.45:
		if p != null:
			_turn_toward(p.global_position, delta, 5.0)
		_set_glint(4.2 * (t / 0.45), PHASE_2_TRAIL)
		_target_torso_rot = _rest_torso_rot + Vector3(0.15, -0.95, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(-0.3, -0.8, 0.9)
	elif t < 0.72:
		if _claim_once("cf1_sfx"):
			GameBus.sfx_requested.emit("boss_swing", global_position, 1.05, 0.5)
		_set_trail_state(true, PHASE_2_TRAIL, 3.4)
		_set_glint(0.0, Color.WHITE)
		_lunge_forward(delta, 9.5)
		_target_torso_rot = _rest_torso_rot + Vector3(0.22, 1.02, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(-0.1, 1.05, 0.25)
		_check_weapon_hit_player("cf1", 26.0, 20.0, true, false, false, 5.0, "fire")
	elif t < 1.15:
		if _claim_once("cf2_sfx"):
			GameBus.sfx_requested.emit("boss_swing", global_position, 1.16, 1.0)
		_lunge_forward(delta, 8.5)
		var spin := ((t - 0.72) / 0.43) * TAU
		_target_body_rot = Vector3(0.0, spin, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(-0.15, 0.3, 1.25)
		_target_weapon_rot = _rest_weapon_rot + Vector3(0.45, 0.0, 0.8)
		_check_weapon_hit_player("cf2", 28.0, 22.0, true, false, false, 5.4, "fire")
	elif t < 1.65:
		_target_body_rot = Vector3.ZERO
		if p != null:
			_turn_toward(p.global_position, delta, 5.0)
		var jt := (t - 1.15) / 0.50
		global_position.y = sin(jt * PI) * 4.4
		_lunge_forward(delta, 9.2)
		_target_torso_rot = _rest_torso_rot + Vector3(0.32, 0.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(2.15, 0.0, 0.25)
		_target_larm_rot = _rest_larm_rot + Vector3(1.85, 0.0, -0.25)
	elif t < 1.98:
		global_position.y = 0.0
		if _claim_once("cf3_slam"):
			var impact := global_position + (-global_transform.basis.z) * 2.2
			GameBus.sfx_requested.emit("boss_slam", impact, 0.9, 1.5)
			GameBus.sfx_requested.emit("coal_explode", impact, 1.0, 0.0)
			GameBus.vfx_requested.emit("coal_explosion", impact + Vector3(0, 0.3, 0), Vector3.UP, 1.35)
			GameBus.camera_juice_requested.emit(0.58, 0.05, 0.65, 0.45, impact)
			_check_aoe_hit_player("cf3_aoe", impact, 5.8, 34.0, 28.0, "fire")
			_spawn_hazard("shockwave_ring", impact, impact, Vector3.BACK, 14.0, 13.0, 0.06, 22.0, 16.0, 2)
		_target_body_pos = _rest_body_pos + Vector3(0, -0.45, -0.25)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.52, 0.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.92, 0.0, 0.1)
		_target_weapon_rot = _rest_weapon_rot + Vector3(-1.05, 0.0, 0.0)
	elif t < 2.18:
		global_position.y = 0.0
		velocity = Vector3.ZERO
		_target_body_pos = _rest_body_pos + Vector3(0.0, -0.46, -0.24)
		_target_body_rot = _rest_body_rot + Vector3(-0.16, 0.0, 0.0)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.54, 0.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.90, 0.0, 0.10)
		_target_larm_rot = _rest_larm_rot + Vector3(0.76, 0.0, -0.08)
	elif t < 2.55:
		_set_trail_state(false, _get_phase_trail_color(phase), 2.4)
		_apply_idle_pose()
	else:
		_end_attack(1.0)


# --- 7. COAL BOMB SCATTER (lobs 6 delayed molten coal bombs onto telegraphed circles) ---
func _atk_coal_bomb_scatter(_delta: float) -> void:
	var t := _attack_time
	_pose_lerp_speed = 10.0
	if t < 0.62:
		_target_torso_rot = _rest_torso_rot + Vector3(0.28, 0.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(1.55, 0.0, 0.45)
		_target_larm_rot = _rest_larm_rot + Vector3(1.45, 0.0, -0.45)
		_set_glint(4.2 * (t / 0.62), PHASE_2_TRAIL)
	elif t < 1.35:
		if not _coal_bombed:
			_coal_bombed = true
			_set_glint(0.0, Color.WHITE)
			GameBus.sfx_requested.emit("boss_slam", global_position, 0.96, 0.5)
			GameBus.vfx_requested.emit("coal_explosion", global_position + Vector3(0, 1.2, 0), Vector3.UP, 0.8)
			var p := _get_player()
			var p_pos := p.global_position if p != null else Vector3(0, 0, 4)
			var launch := global_position + Vector3(0, 3.0, 0)
			for i in range(6):
				var angle := float(i) * TAU / 6.0 + randf_range(-0.25, 0.25)
				var dst := p_pos + Vector3(cos(angle), 0.0, sin(angle)) * (3.6 if i > 0 else 0.6)
				if dst.length() > ARENA_LEASH_RADIUS - 2.0:
					dst = dst.normalized() * (ARENA_LEASH_RADIUS - 2.0)
				_spawn_hazard("coal_bomb", launch, dst, Vector3.BACK, 3.2, 0.0, 0.95 + float(i) * 0.16, 28.0, 20.0, 2)
		_target_body_pos = _rest_body_pos + Vector3(0, -0.25, 0)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.34, 0.0, 0.0)
	elif t < 1.95:
		_apply_idle_pose()
	else:
		_end_attack(1.1)


# --- 8. FURNACE BULL RUSH (charges straight across arena smashing destructible pillars!) ---
func _atk_furnace_bull_rush(delta: float) -> void:
	var t := _attack_time
	_pose_lerp_speed = 14.0
	if t < 0.85:
		_set_glint(lerpf(0.0, 5.2, maxf(0.0, (t - 0.35) / 0.5)), PHASE_2_TRAIL)
		_target_body_pos = _rest_body_pos + Vector3(0, -0.32, 0.35)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.36, -0.25, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.65, -0.25, 0.3)
		_target_weapon_rot = _rest_weapon_rot + Vector3(-1.18, 0.0, 0.0)
	elif t < 2.02:
		_set_trail_state(true, PHASE_2_TRAIL, 3.8)
		_set_glint(2.2, PHASE_2_TRAIL)
		_lunge_along(delta, _rush_dir, 17.0)
		_target_body_pos = _rest_body_pos + Vector3(0, -0.28, -0.35)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.48, 0.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(1.05, 0.0, 0.22)
		_target_weapon_rot = _rest_weapon_rot + Vector3(-1.32, 0.0, 0.0)
		_smash_pillars_in_path(2.45)
		_check_weapon_hit_player("bull_rush", 36.0, 30.0, true, true, false, 4.4, "fire")
		if _claim_once("rush_sfx"):
			GameBus.sfx_requested.emit("boss_swing", global_position, 0.78, 1.5)
	elif t < 2.55:
		_set_trail_state(false, _get_phase_trail_color(phase), 2.4)
		_set_glint(0.0, Color.WHITE)
		_apply_idle_pose()
	else:
		_end_attack(1.0)


# --- 9. FROSTFIRE CROSS WAVE (dual arcing frost + fire projectile waves) ---
func _atk_frostfire_cross_wave(delta: float) -> void:
	var t := _attack_time
	var p := _get_player()
	_pose_lerp_speed = 13.0
	if p != null and t < 0.55:
		_turn_toward(p.global_position, delta, 5.2)
	if t < 0.52:
		_set_glint(3.6 * (t / 0.52), PHASE_1_TRAIL)
		_target_torso_rot = _rest_torso_rot + Vector3(0.1, -0.9, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(-0.25, -0.85, 0.9)
	elif t < 1.05:
		if _claim_once("ff_frost"):
			_set_trail_state(true, PHASE_1_TRAIL, 3.3)
			GameBus.sfx_requested.emit("frost_cast", global_position, 1.05, 0.0)
			var dir := -global_transform.basis.z
			_spawn_projectile("frostfire_wave", global_position + dir * 2.0 + Vector3(0, 1.15, 0), dir * 16.5, 24.0, 18.0, "frost", 0.0, 0.2)
		_target_torso_rot = _rest_torso_rot + Vector3(0.18, 0.95, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(-0.05, 0.92, 0.35)
	elif t < 1.48:
		if _claim_once("ff_fire"):
			if p != null:
				_face_target_instant(p.global_position)
			_set_trail_state(true, PHASE_2_TRAIL, 3.5)
			GameBus.sfx_requested.emit("coal_explode", global_position, 1.18, -2.0)
			var dir := -global_transform.basis.z
			for spread_deg in [-14.0, 14.0]:
				var sdir := dir.rotated(Vector3.UP, deg_to_rad(spread_deg))
				_spawn_projectile("frostfire_wave", global_position + sdir * 2.0 + Vector3(0, 1.15, 0), sdir * 17.5, 26.0, 20.0, "fire", 0.0, 0.15)
		_target_torso_rot = _rest_torso_rot + Vector3(0.2, -0.95, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.05, -0.95, 0.85)
	elif t < 1.98:
		_set_trail_state(false, _get_phase_trail_color(phase), 2.4)
		_set_glint(0.0, Color.WHITE)
		_apply_idle_pose()
	else:
		_end_attack(0.95)


# --- 10. SLEIGH SKY DIVE (Phase 3 signature meteoric crash slam + shockwave dome/ring!) ---
func _atk_sleigh_sky_dive(delta: float) -> void:
	var t := _attack_time
	var p := _get_player()
	_pose_lerp_speed = 13.0
	if t < 0.42:
		# Crouch launch windup
		_set_glint(5.0 * (t / 0.42), PHASE_3_TRAIL)
		_target_body_pos = _rest_body_pos + Vector3(0, -0.58, 0)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.42, 0.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.45, 0.0, 0.65)
	elif t < 0.92:
		# Leap skyward into crimson vortex
		var lt := (t - 0.42) / 0.50
		global_position.y = lerpf(0.0, 15.5, ease(lt, 0.35))
		_target_body_pos = _rest_body_pos
		_target_torso_rot = _rest_torso_rot + Vector3(0.28, 0.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(2.15, 0.0, 0.38)
		_target_larm_rot = _rest_larm_rot + Vector3(1.85, 0.0, -0.38)
		if _claim_once("sky_launch"):
			GameBus.vfx_requested.emit("phase3_eclipse", global_position + Vector3(0, 1.0, 0), Vector3.UP, 0.9)
	elif t < 1.58:
		# Track player while crimson reticle locks onto floor
		global_position.y = 15.5 + sin(_idle_clock * 9.0) * 0.45
		if p != null:
			_dive_target = _dive_target.lerp(Vector3(p.global_position.x, 0.0, p.global_position.z), clampf(delta * 4.5, 0.0, 1.0))
			var flat := Vector2(_dive_target.x, _dive_target.z)
			if flat.length() > ARENA_LEASH_RADIUS - 2.0:
				flat = flat.normalized() * (ARENA_LEASH_RADIUS - 2.0)
				_dive_target = Vector3(flat.x, 0.0, flat.y)
		global_position.x = lerpf(global_position.x, _dive_target.x, delta * 3.5)
		global_position.z = lerpf(global_position.z, _dive_target.z, delta * 3.5)
		if _claim_once("sky_telegraph"):
			GameBus.telegraph_requested.emit("circle", _dive_target + Vector3(0, 0.05, 0), Vector3.FORWARD, 7.2, 0.0, 0.95, 3)
			GameBus.sfx_requested.emit("sleigh_bells", _dive_target, 0.72, 1.5)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.65, 0.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(2.25, 0.0, 0.25)
		_target_weapon_rot = _rest_weapon_rot + Vector3(0.25, 0.0, 0.0)
	elif t < 1.88:
		# Meteoric crash slam!
		var dt := clampf((t - 1.58) / 0.30, 0.0, 1.0)
		_set_trail_state(true, PHASE_3_TRAIL, 4.4)
		global_position.x = lerpf(global_position.x, _dive_target.x, dt)
		global_position.z = lerpf(global_position.z, _dive_target.z, dt)
		global_position.y = lerpf(15.5, 0.0, dt * dt)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.68, 0.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.95, 0.0, 0.15)
		_target_weapon_rot = _rest_weapon_rot + Vector3(-1.1, 0.0, 0.0)
	elif t < 2.65:
		global_position.y = 0.0
		if _claim_once("sky_impact"):
			_set_glint(0.0, Color.WHITE)
			_set_trail_state(false, PHASE_3_TRAIL, 2.8)
			GameBus.vfx_requested.emit("sky_dive_impact", global_position + Vector3(0, 0.3, 0), Vector3.UP, 1.6)
			GameBus.sfx_requested.emit("boss_slam", global_position, 0.72, 2.5)
			GameBus.sfx_requested.emit("judgement_lightning", global_position, 0.9, 1.0)
			GameBus.camera_juice_requested.emit(0.88, 0.08, 1.0, 0.85, global_position)
			_check_aoe_hit_player("sky_aoe", global_position, 7.2, 42.0, 32.0, "eclipse")
			_smash_pillars_in_path(6.8)
			_spawn_hazard("shockwave_ring", global_position, global_position, Vector3.BACK, 19.5, 17.5, 0.06, 26.0, 20.0, 3)
		_target_body_pos = _rest_body_pos + Vector3(0, -0.58, -0.22)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.56, 0.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.85, 0.0, 0.15)
		_target_weapon_rot = _rest_weapon_rot + Vector3(-1.05, 0.0, 0.0)
	else:
		_end_attack(0.95)


# --- 11. NAUGHTY LIST PILLARS (5 sequential towering crimson ash-lightning pillars) ---
func _atk_naughty_list_pillars(_delta: float) -> void:
	var t := _attack_time
	_pose_lerp_speed = 9.0
	if t < 2.35:
		_target_torso_rot = _rest_torso_rot + Vector3(0.28, 0.0, 0.0)
		_target_head_rot = _rest_head_rot + Vector3(0.36, 0.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(2.35, 0.0, 0.35)
		_target_larm_rot = _rest_larm_rot + Vector3(1.65, 0.0, -0.55)
		_target_weapon_rot = _rest_weapon_rot + Vector3(0.15, 0.0, 0.0)
		_set_glint(5.2, PHASE_3_TRAIL)
		if _pillar_spawn_count < 5 and t >= _pillar_next_time:
			var p := _get_player()
			var base_pos := p.global_position if p != null else Vector3(0, 0, 5)
			var offset := Vector3.ZERO
			if _pillar_spawn_count == 1:
				offset = Vector3(4.8, 0.0, 2.2)
			elif _pillar_spawn_count == 2:
				offset = Vector3(-4.8, 0.0, -1.8)
			elif _pillar_spawn_count == 3:
				offset = Vector3(2.8, 0.0, -4.6)
			elif _pillar_spawn_count == 4:
				offset = Vector3(-2.6, 0.0, 4.6)
			var dst := base_pos + offset
			var flat := Vector2(dst.x, dst.z)
			if flat.length() > ARENA_LEASH_RADIUS - 2.0:
				flat = flat.normalized() * (ARENA_LEASH_RADIUS - 2.0)
				dst = Vector3(flat.x, 0.0, flat.y)
			_spawn_hazard("judgement_pillar", global_position + Vector3(0, 3.0, 0), dst, Vector3.BACK, 2.85, 0.0, 0.72, 38.0, 24.0, 3)
			_pillar_spawn_count += 1
			_pillar_next_time += 0.32
	elif t < 2.85:
		_set_glint(0.0, Color.WHITE)
		_apply_idle_pose()
	else:
		_end_attack(0.95)


# --- 12. EXECUTION FLURRY (4-hit combo culminating in glowing parryable Execution Thrust -> 65 posture recoil!) ---
func _atk_execution_flurry(delta: float) -> void:
	var t := _attack_time
	var p := _get_player()
	_pose_lerp_speed = 16.0
	if t < 0.40:
		if p != null: _turn_toward(p.global_position, delta, 5.5)
		_set_glint(3.2, PHASE_3_TRAIL)
		_target_torso_rot = _rest_torso_rot + Vector3(0.1, -0.95, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(-0.3, -0.85, 0.92)
	elif t < 0.65:
		if _claim_once("ef1"):
			GameBus.sfx_requested.emit("boss_swing", global_position, 1.08, 0.5)
		_set_trail_state(true, PHASE_3_TRAIL, 3.6)
		_lunge_forward(delta, 9.0)
		_target_torso_rot = _rest_torso_rot + Vector3(0.2, 0.98, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(-0.1, 1.05, 0.25)
		_check_weapon_hit_player("ef1", 24.0, 18.0, true, false, false, 5.0, "eclipse")
	elif t < 0.95:
		if _claim_once("ef2"):
			GameBus.sfx_requested.emit("boss_swing", global_position, 1.18, 0.5)
		_lunge_forward(delta, 8.5)
		_target_torso_rot = _rest_torso_rot + Vector3(0.2, -1.0, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.0, -1.02, 0.88)
		_check_weapon_hit_player("ef2", 26.0, 20.0, true, false, false, 5.0, "eclipse")
	elif t < 1.28:
		if _claim_once("ef3"):
			GameBus.sfx_requested.emit("boss_swing", global_position, 1.25, 0.5)
		_lunge_forward(delta, 9.2)
		_target_torso_rot = _rest_torso_rot + Vector3(0.28, 0.98, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.2, 0.88, 0.22)
		_check_weapon_hit_player("ef3", 28.0, 22.0, true, false, false, 5.2, "eclipse")
	elif t < 1.88:
		# Dramatic glowing telegraphed pause before Execution Thrust!
		_set_trail_state(false, PHASE_3_TRAIL, 3.0)
		if p != null: _turn_toward(p.global_position, delta, 5.0)
		if _claim_once("ef4_tel"):
			var fwd := -global_transform.basis.z
			GameBus.telegraph_requested.emit("line", global_position + Vector3(0, 0.05, 0), fwd, 2.2, 13.0, 0.58, 3)
			GameBus.sfx_requested.emit("sleigh_bells", global_position, 1.3, 0.0)
		_set_glint(6.8, Color(1.0, 0.86, 0.35))
		_target_body_pos = _rest_body_pos + Vector3(0, -0.3, 0.42)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.24, -0.5, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(0.35, -0.45, 0.3)
		_target_weapon_rot = _rest_weapon_rot + Vector3(-1.02, 0.0, 0.0)
	elif t < 2.24:
		if _claim_once("ef4_sfx"):
			GameBus.sfx_requested.emit("boss_swing", global_position, 0.88, 2.0)
		_set_trail_state(true, Color(1.0, 0.22, 0.32), 4.6)
		_set_glint(3.0, Color(1.0, 0.8, 0.25))
		_lunge_forward(delta, 18.0)
		_target_body_pos = _rest_body_pos + Vector3(0, -0.22, -0.48)
		_target_torso_rot = _rest_torso_rot + Vector3(-0.36, 0.22, 0.0)
		_target_rarm_rot = _rest_rarm_rot + Vector3(1.22, 0.08, 0.06)
		_target_weapon_rot = _rest_weapon_rot + Vector3(-1.42, 0.0, 0.0)
		# EXECUTION THRUST: parrying deals massive 65.0 self-posture damage!
		_check_weapon_hit_player("ef_exec", 44.0, 34.0, true, true, true, 5.5, "eclipse")
	elif t < 2.85:
		_set_trail_state(false, PHASE_3_TRAIL, 2.4)
		_set_glint(0.0, Color.WHITE)
		_apply_idle_pose()
	else:
		_end_attack(1.0)


# ==============================================================================
# COMBAT HIT CHECKS & SPAWNERS
# ==============================================================================

func _check_weapon_hit_player(
	beat_id: String,
	dmg: float,
	post_dmg: float,
	can_be_parried: bool,
	is_heavy: bool,
	is_execution_thrust: bool,
	reach: float,
	elem: String
) -> void:
	if _swing_hit_resolved.has(beat_id):
		return
	var p := _get_player()
	if p == null or not p.has_method("take_hit"):
		return

	var p_pos := p.global_position + Vector3(0.0, 1.0, 0.0)
	var hit := false
	if _weapon_socket != null and _weapon_tip != null:
		var seg_d := _point_to_segment_distance(p_pos, _weapon_socket.global_position, _weapon_tip.global_position)
		if seg_d <= 1.75:
			hit = true

	if not hit:
		var to_p := Vector3(p.global_position.x - global_position.x, 0.0, p.global_position.z - global_position.z)
		var dist := to_p.length()
		if dist <= reach:
			var fwd := -global_transform.basis.z
			var dot := fwd.dot(to_p / maxf(dist, 0.001))
			if dot >= (0.35 if is_execution_thrust else -0.15):
				hit = true

	if not hit:
		return

	_swing_hit_resolved[beat_id] = true
	var hit_dir := Vector3(p.global_position.x - global_position.x, 0.0, p.global_position.z - global_position.z).normalized()
	if hit_dir.length_squared() < 0.01:
		hit_dir = -global_transform.basis.z
	var hit_pos := p.global_position + Vector3(0.0, 1.25, 0.0)
	var hit_data := CombatTypes.make_hit(dmg, post_dmg, hit_pos, hit_dir, self, can_be_parried, is_heavy, false, elem)
	var res: Dictionary = p.take_hit(hit_data)
	var result_str := str(res.get("result", "hit"))

	if result_str == "parried":
		var self_posture := 65.0 if is_execution_thrust else 38.0
		posture = minf(max_posture, posture + self_posture)
		_time_since_posture_hit = 0.0
		_recoil_duration = 0.95 if is_execution_thrust else 0.62
		ModelFactory.flash_damage(_visual_root, Color(1.0, 0.9, 0.45), 0.16)
		_current_attack = ""
		_set_trail_state(false, _get_phase_trail_color(phase), 2.4)
		_set_glint(0.0, Color.WHITE)
		if posture >= max_posture:
			_enter_staggered()
		else:
			_state = State.PARRY_RECOIL
			_state_time = 0.0
			_emit_stats()


func _check_aoe_hit_player(beat_id: String, center: Vector3, hit_radius: float, dmg: float, post_dmg: float, elem: String) -> void:
	if _swing_hit_resolved.has(beat_id):
		return
	var p := _get_player()
	if p == null or not p.has_method("take_hit"):
		return
	var flat_dist := Vector2(p.global_position.x - center.x, p.global_position.z - center.z).length()
	if flat_dist <= hit_radius and p.global_position.y <= 3.0:
		_swing_hit_resolved[beat_id] = true
		var out_dir := Vector3(p.global_position.x - center.x, 0.0, p.global_position.z - center.z).normalized()
		if out_dir.length_squared() < 0.01:
			out_dir = Vector3.BACK
		var hit_data := CombatTypes.make_hit(dmg, post_dmg, p.global_position + Vector3(0, 1.0, 0), out_dir, self, false, true, false, elem)
		p.take_hit(hit_data)


func _smash_pillars_in_path(hit_radius: float) -> void:
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group("destructible_pillar"):
		var pillar := node as Node3D
		if not is_instance_valid(pillar):
			continue
		var flat_dist := Vector2(pillar.global_position.x - global_position.x, pillar.global_position.z - global_position.z).length()
		if flat_dist <= hit_radius and pillar.has_method("shatter"):
			pillar.shatter(global_position + Vector3(0, 1.5, 0))


func _spawn_projectile(
	kind: String,
	spawn_pos: Vector3,
	vel: Vector3,
	dmg: float,
	post_dmg: float,
	elem: String,
	grav: float,
	homing: float
) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var proj := PROJECTILE_SCRIPT.new() as Node3D
	if proj == null:
		return
	parent.add_child(proj)
	proj.call("setup", kind, spawn_pos, vel, dmg, post_dmg, self, elem, grav, homing)
	var p := _get_player()
	if p != null:
		proj.call("set_target", p)


func _spawn_hazard(
	h_type: String,
	origin: Vector3,
	target_pos: Vector3,
	dir: Vector3,
	rad: float,
	len_m: float,
	delay_sec: float,
	dmg: float,
	post_dmg: float,
	h_phase: int
) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var hz := HAZARD_SCRIPT.new() as Node3D
	if hz == null:
		return
	parent.add_child(hz)
	hz.call("setup", h_type, origin, target_pos, dir, rad, len_m, delay_sec, dmg, post_dmg, h_phase, self, _get_player())


func _clear_active_hazards() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group("boss_hazard"):
		if is_instance_valid(node):
			if node.has_method("cancel_and_free"):
				node.call("cancel_and_free")
			else:
				node.queue_free()


# ==============================================================================
# PROCEDURAL ANIMATION
# ==============================================================================

func _apply_dormant_pose(snap: bool) -> void:
	var b := sin(_idle_clock * 1.4) * 0.04
	_pose_lerp_speed = 5.0
	_target_body_pos = _rest_body_pos + Vector3(0.0, -0.92, 0.0)
	_target_body_rot = Vector3(-0.22, 0.0, 0.0)
	_target_torso_rot = _rest_torso_rot + Vector3(-0.34 + b, 0.0, 0.0)
	_target_head_rot = _rest_head_rot + Vector3(-0.26 + b * 0.5, 0.0, 0.0)
	_target_rarm_rot = _rest_rarm_rot + Vector3(0.35, 0.0, 0.22)
	_target_larm_rot = _rest_larm_rot + Vector3(0.18, 0.0, -0.18)
	_target_weapon_rot = _rest_weapon_rot + Vector3(-0.20, 0.0, 0.0)
	if snap:
		if _body_pivot != null:
			_snap_springs()
			_body_pivot.position = _target_body_pos
			_body_pivot.rotation = _target_body_rot
		if _torso_pivot != null: _torso_pivot.rotation = _target_torso_rot
		if _head_pivot != null: _head_pivot.rotation = _target_head_rot
		if _right_arm_pivot != null: _right_arm_pivot.rotation = _target_rarm_rot
		if _left_arm_pivot != null: _left_arm_pivot.rotation = _target_larm_rot
		if _weapon_socket != null: _weapon_socket.rotation = _target_weapon_rot


func _apply_idle_pose() -> void:
	var b := sin(_idle_clock * (2.2 if phase == 1 else 3.2)) * 0.055
	_pose_lerp_speed = 7.5
	_target_body_pos = _rest_body_pos + Vector3(0.0, b * 0.6, 0.0)
	_target_body_rot = Vector3.ZERO
	_target_torso_rot = _rest_torso_rot + Vector3(0.06 + b, sin(_idle_clock * 1.1) * 0.04, 0.0)
	_target_head_rot = _rest_head_rot + Vector3(-0.04, 0.0, 0.0)
	_target_rarm_rot = _rest_rarm_rot + Vector3(-0.18 + b * 0.8, 0.0, 0.28)
	_target_larm_rot = _rest_larm_rot + Vector3(0.12 - b * 0.6, 0.0, -0.22)
	_target_weapon_rot = _rest_weapon_rot + Vector3(-0.12, 0.0, 0.14)


func _apply_walk_pose(speed: float) -> void:
	var stride := _gait
	var amp := clampf(speed / 5.0, 0.4, 1.15)
	_pose_lerp_speed = 8.5
	_target_body_pos = _rest_body_pos + Vector3(-sin(stride) * 0.11 * amp, absf(sin(stride)) * 0.13 * amp - 0.05, 0.0)
	_target_body_rot = Vector3(-0.07, sin(stride + 1.2) * 0.05 * amp, sin(stride) * 0.055 * amp)
	_target_torso_rot = _rest_torso_rot + Vector3(-0.10 * amp, sin(stride) * 0.12 * amp, 0.0)
	_target_head_rot = _rest_head_rot + Vector3(0.05, -sin(stride) * 0.08 * amp, 0.0)
	_target_rarm_rot = _rest_rarm_rot + Vector3(-0.2 + sin(stride) * 0.18 * amp, 0.0, 0.32)
	_target_larm_rot = _rest_larm_rot + Vector3(-sin(stride) * 0.28 * amp, 0.0, -0.24)
	_target_weapon_rot = _rest_weapon_rot + Vector3(-0.18, 0.0, 0.18)


func _build_motion_parts() -> void:
	_skirt_pivot = BodyMotion.regroup(_body_pivot, "SkirtPivot", Vector3(0.0, SKIRT_TOP, 0.0), ["CoatSkirt", "CoatLining", "GoldBand", "Embroidery", "Hem", "FrontTrim"])
	_beard_pivot = BodyMotion.regroup(_head_pivot, "BeardPivot", Vector3(0.0, 0.06, -0.20), ["Beard"])
	_beard_multimesh = _visual_root.find_child("BeardMultiMesh", true, false) as MultiMeshInstance3D
	if _beard_multimesh != null and _beard_multimesh.multimesh != null:
		var count := _beard_multimesh.multimesh.instance_count
		_beard_spring_angles.resize(count)
		_beard_spring_velocities.resize(count)
		_beard_spring_seeds.resize(count)
		for i in range(count):
			var seed := _beard_multimesh.multimesh.get_instance_custom_data(i).r
			_beard_spring_seeds[i] = seed
			_beard_multimesh.multimesh.set_instance_custom_data(i, Color(seed, 0.5, 0.5, 0.5))
	for sfx in ["L", "R"]:
		var foot := BodyMotion.regroup(_body_pivot, "Foot" + sfx, Vector3(-0.40 if sfx == "L" else 0.40, 0.0, 0.0), ["Boot_" + sfx, "BootToe_" + sfx])
		if foot != null:
			_feet.append(foot)
	_lantern_pivot = _visual_root.find_child("LanternPivot", true, false) as Node3D
	if _lantern_pivot != null:
		_lantern_scale = _lantern_pivot.scale


## A blow shoves the shoulders and snaps the head without interrupting the attack.
func _flinch(from: Vector3, strength: float) -> void:
	var local := global_transform.basis.inverse() * Vector3(from.x - global_position.x, 0.0, from.z - global_position.z).normalized()
	_sp_torso.v += Vector3(-local.z * 3.2, -local.x * 3.0, local.x * 2.0) * strength
	_sp_head.v += Vector3(-local.z * 5.5, local.x * 3.5, local.x * 2.5) * strength
	_sp_beard.v += Vector3(5.0, 0.0, randf_range(-3.0, 3.0)) * strength


func _snap_springs() -> void:
	_sp_pos.snap(_target_body_pos)
	_sp_body.snap(_target_body_rot)
	_sp_torso.snap(_target_torso_rot)
	_sp_head.snap(_target_head_rot)
	_sp_rarm.snap(_target_rarm_rot)
	_sp_larm.snap(_target_larm_rot)
	_sp_weapon.snap(_target_weapon_rot)
	_last_pos = global_position
	_last_yaw = rotation.y
	_look = Vector2.ZERO


func _update_procedural_pose(delta: float) -> void:
	if delta <= 0.0 or _body_pivot == null:
		return
	_apply_cutscene_pose()
	# How he is really moving, whichever state moved him
	var moved := (global_position - _last_pos) / delta
	_last_pos = global_position
	moved.y = 0.0
	if moved.length() > 30.0:
		moved = Vector3.ZERO
	var before := _motion
	_motion = _motion.lerp(global_transform.basis.inverse() * moved, 1.0 - exp(-12.0 * delta))
	var accel := (_motion - before) / delta
	_lean = _lean.lerp(Vector3(clampf(accel.z * 0.010, -0.16, 0.16), 0.0, clampf(-accel.x * 0.010, -0.12, 0.12)), 1.0 - exp(-7.0 * delta))
	var yaw_rate := clampf(wrapf(rotation.y - _last_yaw, -PI, PI) / delta, -8.0, 8.0)
	_last_yaw = rotation.y

	# Eyes on the player, neck first and shoulders after
	var want := Vector2.ZERO
	var p := _get_player()
	if p != null and is_active and (_state == State.NEUTRAL or _state == State.ATTACK or _state == State.INTRO_RISE):
		var to := p.global_position - global_position
		var flat := Vector2(to.x, to.z).length()
		var yaw := wrapf(atan2(-to.x, -to.z) - rotation.y, -PI, PI)
		want = Vector2(clampf(yaw, -0.8, 0.8), -clampf(atan2(1.6, maxf(flat, 1.0)), 0.0, 0.42)) * (1.0 if _state == State.NEUTRAL else 0.45)
	_look = _look.lerp(want, 1.0 - exp(-5.0 * delta))

	var w := _pose_lerp_speed * 1.75
	_sp_body.unwind(_target_body_rot)
	_body_pivot.position = _sp_pos.step(_target_body_pos, w, 0.80, delta)
	_body_pivot.rotation = _sp_body.step(_target_body_rot + _lean, w, 0.80, delta)
	if _torso_pivot != null:
		_torso_pivot.rotation = _sp_torso.step(_target_torso_rot + Vector3(0.0, _look.x * 0.22, 0.0) + _lean * 0.6, w, 0.68, delta)
	if _head_pivot != null:
		_head_pivot.rotation = _sp_head.step(_target_head_rot + Vector3(_look.y, _look.x * 0.7, 0.0), w * 0.9, 0.62, delta)
	if _right_arm_pivot != null:
		_right_arm_pivot.rotation = _sp_rarm.step(_target_rarm_rot, w, 0.70, delta)
	if _left_arm_pivot != null:
		_left_arm_pivot.rotation = _sp_larm.step(_target_larm_rot, w * 0.92, 0.62, delta)
	if _weapon_socket != null:
		_weapon_socket.rotation = _sp_weapon.step(_target_weapon_rot, w, 0.66, delta)
		_steer_blade(w, delta)

	_blade_q = _weapon_socket.quaternion if _weapon_socket != null else Quaternion.IDENTITY
	_update_footwork(delta)
	_update_loose_parts(delta, yaw_rate)


## In a horizontal cut the staff follows an arc round him, edge first, instead of
## going wherever the shoulder leaves it (which was through his own face).
func _steer_blade(w: float, delta: float) -> void:
	# Resting on it beside him, or thrust at the sky as he roars: never across his face
	var staff := Vector3.ZERO
	if _state == State.DORMANT:
		staff = Vector3(0.34, 1.0, -0.10)
	elif _state == State.TRANSITION:
		staff = Vector3(0.42, 1.0, -0.25) if _transition_burst_fired else Vector3(0.62, 0.85, -0.45)
	elif _state == State.NEUTRAL and _motion.length() < 0.6:
		staff = Vector3(0.40, 0.95, -0.42)
	if staff != Vector3.ZERO:
		var y := staff.normalized()
		var out := Vector3(1.0, 0.0, -0.35)
		var back := -(out - y * out.dot(y)).normalized()
		_aim_blade(global_basis.orthonormalized() * Basis(y.cross(back), y, back), w * 0.6, delta)
		return
	if _state != State.ATTACK or not SWINGS.has(_current_attack):
		return
	for cut: Array in SWINGS[_current_attack]:
		if _attack_time < float(cut[0]) or _attack_time > float(cut[2]) + 0.10:
			continue
		var way: float = cut[3]
		var u := smoothstep(float(cut[1]), float(cut[2]), _attack_time)
		var turn := deg_to_rad(80.0) if way == 0.0 else deg_to_rad(lerpf(118.0, -118.0, u)) * way
		# Drawn back high, through the player at chest height
		var dip := lerpf(0.40, -0.30, sin(u * PI)) if way != 0.0 else -0.22
		var goal := _body_pivot.global_basis.orthonormalized() * BodyMotion.cut_basis(turn, dip, 1.0 if way == 0.0 else way)
		_aim_blade(goal, w * 1.3, delta)
		return


## Turns the staff toward a world orientation, whatever the arm is doing.
func _aim_blade(goal: Basis, rate: float, delta: float) -> void:
	var hand := (_weapon_socket.get_parent() as Node3D).global_basis.orthonormalized()
	var local := (hand.inverse() * goal).get_rotation_quaternion()
	_weapon_socket.quaternion = _blade_q.slerp(local, 1.0 - exp(-rate * delta))
	_blade_q = _weapon_socket.quaternion
	_sp_weapon.snap(_weapon_socket.rotation)


func _update_footwork(delta: float) -> void:
	var speed := Vector2(_motion.x, _motion.z).length()
	var airborne := global_position.y > 0.35
	var steps_before := floori(_gait / PI)
	_gait += minf(speed, 9.0) * delta * PI / STEP_LENGTH
	_gait_amp = lerpf(_gait_amp, 0.0 if airborne else clampf(speed / 3.0, 0.0, 1.0), 1.0 - exp(-9.0 * delta))
	if floori(_gait / PI) != steps_before and not airborne and speed > 0.9:
		var planted := global_position + global_transform.basis * Vector3(0.40 if steps_before % 2 == 0 else -0.40, 0.1, -0.3)
		GameBus.sfx_requested.emit("boss_footstep", planted, randf_range(0.85, 1.04), -3.5)
		GameBus.vfx_requested.emit("dodge_snow", planted, _motion.normalized(), 0.55)
		GameBus.ground_shock.emit(planted, 0.12)

	var travel := Vector3(_motion.x, 0.0, _motion.z) / maxf(speed, 0.1)
	var stance := 0.24 if _state == State.ATTACK else 0.0
	for i in range(_feet.size()):
		var ph := _gait + PI * float(i)
		var side := -1.0 if i == 0 else 1.0
		var swing := travel * cos(ph) * 0.52 * _gait_amp
		var lift := maxf(0.0, -sin(ph)) * 0.34 * _gait_amp
		# Feet stay on the ground when the body crouches or leans over them.
		var foot := _feet[i]
		foot.position = Vector3(side * 0.40 - _body_pivot.position.x, lift - _body_pivot.position.y, -_body_pivot.position.z + stance * side) + swing
		foot.rotation = Vector3(-lift * 1.1 - _body_pivot.rotation.x, 0.0, -_body_pivot.rotation.z)


func _update_loose_parts(delta: float, yaw_rate: float) -> void:
	if _skirt_pivot != null:
		var sway := Vector3(clampf(_motion.z * 0.032, -0.20, 0.20), -yaw_rate * 0.05, clampf(-_motion.x * 0.032, -0.18, 0.18))
		sway += Vector3(cos(_gait * 2.0) * 0.025, 0.0, sin(_gait) * 0.045) * _gait_amp
		_skirt_pivot.rotation = _sp_skirt.step(sway - Vector3(_body_pivot.rotation.x, 0.0, _body_pivot.rotation.z) * 0.6, 8.0, 0.30, delta)
		# Kneeling folds the coat instead of pushing it through the ground.
		var fold := clampf((SKIRT_TOP + _body_pivot.position.y) / SKIRT_TOP, 0.35, 1.0)
		_skirt_pivot.scale = Vector3(1.0 + (1.0 - fold) * 0.28, fold, 1.0 + (1.0 - fold) * 0.28)
	if _beard_pivot != null and _torso_pivot != null and _head_pivot != null:
		var tilt := _body_pivot.rotation.x + _torso_pivot.rotation.x + _head_pivot.rotation.x
		var hang := Vector3(-tilt * 0.65 + _motion.z * 0.02, 0.0, -(_torso_pivot.rotation.z + _head_pivot.rotation.z) * 0.7 - _motion.x * 0.03 + yaw_rate * 0.03)
		var b := _sp_beard.step(hang, 10.0, 0.24, delta)
		_beard_pivot.rotation = Vector3(clampf(b.x, -0.10, 0.75), b.y, clampf(b.z, -0.5, 0.5))
		_update_beard_springs(delta, yaw_rate, tilt)
	if _lantern_pivot != null:
		var hook := _lantern_pivot.global_position
		var hv := ((hook - _last_hook) / delta).limit_length(16.0)
		_last_hook = hook
		var t := _sp_lantern.step(Vector3(hv.z * 0.07, 0.0, -hv.x * 0.07), 7.0, 0.16, delta)
		_lantern_pivot.global_basis = Basis.from_euler(t.clampf(-1.1, 1.1)).scaled_local(_lantern_scale)


func _update_beard_springs(delta: float, yaw_rate: float, tilt: float) -> void:
	if _beard_multimesh == null or _beard_multimesh.multimesh == null:
		return
	var dt := clampf(delta, 0.0, 1.0 / 30.0)
	if dt <= 0.0:
		return
	var severed: Dictionary = _beard_multimesh.get_meta("severed")
	var attack_whip := clampf(_sp_torso.v.x * 0.026 + _sp_torso.v.y * 0.018, -0.22, 0.22) if _state == State.ATTACK else 0.0
	var root_whip := clampf(-_motion.z * 0.025 + yaw_rate * 0.022 - tilt * 0.10 + attack_whip, -0.46, 0.46)
	var side_whip := clampf(-_motion.x * 0.020 - yaw_rate * 0.014 + _sp_head.v.z * 0.022, -0.34, 0.34)
	for i in range(_beard_spring_angles.size()):
		if severed.has(i):
			continue
		var seed := _beard_spring_seeds[i]
		var jitter := (seed - 0.5) * 0.06
		var target := Vector3(root_whip * 0.34 + jitter, root_whip * 0.72 + side_whip * 0.28, root_whip * 1.08 + side_whip * 0.48 + jitter)
		var angle := _beard_spring_angles[i]
		var velocity_i := _beard_spring_velocities[i]
		var k0 := 18.0
		var k1 := 15.0
		var k2 := 12.5
		var a0 := 1.0 - exp(-k0 * dt)
		var a1 := 1.0 - exp(-k1 * dt)
		var a2 := 1.0 - exp(-k2 * dt)
		velocity_i.x = lerpf(velocity_i.x, (target.x - angle.x) * k0, a0) * exp(-0.74 * k0 * dt)
		velocity_i.y = lerpf(velocity_i.y, (target.y - angle.y) * k1, a1) * exp(-0.78 * k1 * dt)
		velocity_i.z = lerpf(velocity_i.z, (target.z - angle.z) * k2, a2) * exp(-0.82 * k2 * dt)
		angle += velocity_i * dt
		angle = Vector3(clampf(angle.x, -0.40, 0.40), clampf(angle.y, -0.38, 0.38), clampf(angle.z, -0.44, 0.44))
		_beard_spring_angles[i] = angle
		_beard_spring_velocities[i] = velocity_i
		_beard_multimesh.multimesh.set_instance_custom_data(i, Color(seed, 0.5 + angle.x * 0.55, 0.5 + angle.y * 0.55, 0.5 + angle.z * 0.55))


func _reset_beard_springs() -> void:
	if _beard_multimesh == null or _beard_multimesh.multimesh == null:
		return
	for i in range(_beard_spring_angles.size()):
		_beard_spring_angles[i] = Vector3.ZERO
		_beard_spring_velocities[i] = Vector3.ZERO
		_beard_multimesh.multimesh.set_instance_custom_data(i, Color(_beard_spring_seeds[i], 0.5, 0.5, 0.5))


# ==============================================================================
# HELPERS
# ==============================================================================

func _claim_once(key: String) -> bool:
	if _beat_flags.has(key):
		return false
	_beat_flags[key] = true
	return true


func _lunge_forward(delta: float, speed: float) -> void:
	_lunge_along(delta, -global_transform.basis.z, speed)


func _lunge_along(_delta: float, dir: Vector3, speed: float) -> void:
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	velocity.y = 0.0
	move_and_slide()


func _get_player() -> Node3D:
	if is_instance_valid(_player):
		return _player
	var tree := get_tree()
	if tree != null:
		_player = tree.get_first_node_in_group("player") as Node3D
	return _player


func _flat_distance_to(pos: Vector3) -> float:
	return Vector2(pos.x - global_position.x, pos.z - global_position.z).length()


func _face_target_instant(pos: Vector3) -> void:
	var dir := Vector3(pos.x - global_position.x, 0.0, pos.z - global_position.z)
	if dir.length_squared() > 0.001:
		rotation.y = atan2(-dir.x, -dir.z)


func _turn_toward(pos: Vector3, delta: float, turn_rate: float) -> void:
	var dir := Vector3(pos.x - global_position.x, 0.0, pos.z - global_position.z)
	if dir.length_squared() < 0.001:
		return
	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_rate * delta, 0.0, 1.0))


func _set_trail_state(active: bool, col: Color, intensity: float) -> void:
	if _weapon_trail == null:
		return
	if _weapon_trail.has_method("set_color"):
		_weapon_trail.call("set_color", col, intensity)
	if _weapon_trail.has_method("set_emitting"):
		_weapon_trail.call("set_emitting", active)


func _set_glint(energy: float, col: Color) -> void:
	if _glint_light == null:
		return
	_glint_light.light_energy = energy
	_glint_light.light_color = col
	# One gold star at the weapon tip just before a blow that can be parried.
	if energy >= 3.0 and _state == State.ATTACK and not _parry_glint_shown and not (_current_attack in UNBLOCKABLE_ATTACKS):
		_parry_glint_shown = true
		GameBus.vfx_requested.emit("parry_star_glint", _glint_light.global_position, Vector3.UP, 1.0)
	elif energy <= 0.0:
		_parry_glint_shown = false


func _update_aura_light(p_phase: int) -> void:
	if _aura_light == null:
		return
	match p_phase:
		2:
			_aura_light.light_color = Color(1.0, 0.45, 0.1)
			_aura_light.light_energy = 3.8
		3:
			_aura_light.light_color = Color(1.0, 0.15, 0.35)
			_aura_light.light_energy = 4.6
		_:
			_aura_light.light_color = Color(0.45, 0.85, 1.0)
			_aura_light.light_energy = 2.0


func _get_phase_trail_color(p_phase: int) -> Color:
	match p_phase:
		2:
			return PHASE_2_TRAIL
		3:
			return PHASE_3_TRAIL
		_:
			return PHASE_1_TRAIL


func _phase_element() -> String:
	match phase:
		2:
			return "fire"
		3:
			return "eclipse"
		_:
			return "frost"


func _emit_stats() -> void:
	GameBus.boss_stats_updated.emit(hp, max_hp, posture, max_posture, phase, is_staggered)


func _point_to_segment_distance(pt: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var ab_len_sq := ab.length_squared()
	if ab_len_sq < 0.0001:
		return pt.distance_to(a)
	var t := clampf((pt - a).dot(ab) / ab_len_sq, 0.0, 1.0)
	return pt.distance_to(a + ab * t)
