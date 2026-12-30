class_name KrampusBoss
extends CharacterBody3D

## Act II Boss: Krampus, Lord of Chains & Birch (plus his 4 Perchten Helpers).
##   Stage 1: Pack Assault — Krampus watches beside chained Nicholas while 4 Helpers attack.
##   Stage 2: Iron-Bell Vanguard — Helpers rally with ember fury; Krampus weaves chain lash lanes.
##   Stage 3: The Last Stage — Helpers sprint back to the stone perimeter ring and WATCH
##            while you duel Krampus 1v1 (8 attacks + 50% HP Hellbell Enrage).

const BOSS_NAME := "KRAMPUS"
const BOSS_TITLE := "LORD OF CHAINS & BIRCH"
const HELPER_SCRIPT := preload("res://scripts/boss/krampus_helper.gd")
const TRAIL_SCRIPT := preload("res://scripts/vfx/weapon_trail_3d.gd")
const ARENA_LEASH := 21.8

const DAIS_STAGE_1 := Vector3(0.0, 0.0, -13.6)
const DAIS_STAGE_2 := Vector3(0.0, 0.0, -10.5)
const DUEL_CENTER := Vector3(0.0, 0.0, -3.5)

const HELPER_SPAWNS: Array[Vector3] = [
	Vector3(-7.5, 0.0, -6.5),
	Vector3(7.5, 0.0, -6.5),
	Vector3(-9.5, 0.0, 2.5),
	Vector3(9.5, 0.0, 2.5),
]

const SPECTATOR_SPOTS: Array[Vector3] = [
	Vector3(-14.2, 0.0, -7.2),
	Vector3(14.2, 0.0, -7.2),
	Vector3(-14.8, 0.0, 4.5),
	Vector3(14.8, 0.0, 4.5),
]

const UNBLOCKABLE_ATTACKS: Array[String] = ["cloven_thunder_stomp", "hellbell_toll_nova", "basket_snatch_leap"]

enum State {
	DORMANT,
	OVERSEER,
	TRANSITION,
	NEUTRAL,
	ATTACK,
	STAGGERED,
	PARRY_RECOIL,
	DEAD,
}

var max_hp: float = 1950.0
var hp: float = 1950.0
var max_posture: float = 135.0
var posture: float = 0.0
var stage: int = 0 # 0=dormant, 1=pack, 2=vanguard, 3=1v1 duel
var is_active: bool = false
var is_staggered: bool = false
var is_dead: bool = false
var is_enraged: bool = false

var _state: State = State.DORMANT
var _state_time: float = 0.0
var _player: Node3D = null
var _helpers: Array[KrampusHelper] = []
var _attack_tokens: Dictionary = {}
var _overseer_timer: float = 5.5
var _attack_cooldown: float = 1.1
var _attack_time: float = 0.0
var _current_attack: String = ""
var _last_attack: String = ""
var _hit_flags: Dictionary = {}
var _strafe_dir: float = 1.0
var _strafe_timer: float = 2.2
var _time_since_posture: float = 0.0
var _cutscene_pose: String = ""
var _idle_clock: float = 0.0
var _rush_dir: Vector3 = Vector3.BACK
var _leap_start: Vector3 = Vector3.ZERO
var _leap_target: Vector3 = Vector3.ZERO
var _stage_two_triggered: bool = false
var _duel_cutscene_cb: Callable = Callable()

var _visual_root: Node3D = null
var _body_pivot: Node3D = null
var _torso_pivot: Node3D = null
var _head_pivot: Node3D = null
var _r_arm: Node3D = null
var _l_arm: Node3D = null
var _weapon_socket: Node3D = null
var _weapon_tip: Node3D = null
var _weapon_trail: Node3D = null
var _hurtbox: Area3D = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = CombatTypes.LAYER_WORLD
	_build_collision()
	_build_visual()
	_spawn_helpers()
	visible = false
	GameBus.player_flask_started.connect(_on_player_flask)


func _exit_tree() -> void:
	_duel_cutscene_cb = Callable()
	_helpers.clear()
	if GameBus.player_flask_started.is_connected(_on_player_flask):
		GameBus.player_flask_started.disconnect(_on_player_flask)


func set_duel_cutscene_callback(cb: Callable) -> void:
	_duel_cutscene_cb = cb


func _build_collision() -> void:
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.95
	cap.height = 3.85
	col.shape = cap
	col.position = Vector3(0.0, 1.92, 0.0)
	add_child(col)

	_hurtbox = Area3D.new()
	_hurtbox.name = "Hurtbox"
	_hurtbox.collision_layer = 0
	_hurtbox.collision_mask = 0
	_hurtbox.monitoring = false
	_hurtbox.monitorable = false
	var h_col := CollisionShape3D.new()
	var h_cap := CapsuleShape3D.new()
	h_cap.radius = 1.25
	h_cap.height = 4.0
	h_col.shape = h_cap
	h_col.position = Vector3(0.0, 2.0, 0.0)
	_hurtbox.add_child(h_col)
	add_child(_hurtbox)


func _build_visual() -> void:
	_visual_root = ModelFactory.build_krampus_visual()
	add_child(_visual_root)
	_body_pivot = _visual_root.find_child("BodyPivot", true, false) as Node3D
	_torso_pivot = _visual_root.find_child("TorsoPivot", true, false) as Node3D
	_head_pivot = _visual_root.find_child("HeadPivot", true, false) as Node3D
	_r_arm = _visual_root.find_child("RightArmPivot", true, false) as Node3D
	_l_arm = _visual_root.find_child("LeftArmPivot", true, false) as Node3D
	_weapon_socket = _visual_root.find_child("WeaponSocket", true, false) as Node3D
	_weapon_tip = _visual_root.find_child("WeaponTip", true, false) as Node3D

	if _weapon_socket != null and _weapon_tip != null and TRAIL_SCRIPT != null:
		var trail := TRAIL_SCRIPT.new() as Node3D
		if trail != null:
			trail.name = "KrampusWeaponTrail"
			add_child(trail)
			trail.call("setup", _weapon_socket, _weapon_tip, Color(1.0, 0.28, 0.08))
			trail.call("set_emitting", false)
			_weapon_trail = trail


func _spawn_helpers() -> void:
	_helpers.clear()
	var parent_node := get_parent() if get_parent() != null else self
	for i in range(4):
		var h := HELPER_SCRIPT.new() as KrampusHelper
		h.name = "KrampusHelper_%d" % i
		parent_node.call_deferred("add_child", h)
		h.setup(i, self)
		_helpers.append(h)


func get_helpers() -> Array[KrampusHelper]:
	return _helpers


func are_helpers_spectating() -> bool:
	if _helpers.is_empty():
		return false
	for h in _helpers:
		if not is_instance_valid(h) or not h.is_spectating():
			return false
	return true


func get_stage() -> int:
	return stage


func get_phase() -> int:
	return maxi(1, stage)


func get_hp() -> float:
	if stage == 1 or stage == 2:
		return _compute_pack_hp()
	return hp


func get_max_hp() -> float:
	if stage == 1:
		return 960.0
	if stage == 2:
		return 880.0
	return max_hp


func get_posture() -> float:
	return posture


func get_lock_on_point() -> Vector3:
	return global_position + Vector3(0.0, 2.35, 0.0)


func can_be_riposted() -> bool:
	return stage == 3 and is_staggered and not is_dead and _state == State.STAGGERED


func set_cutscene_pose(pose_id: String) -> void:
	_cutscene_pose = pose_id


# ==============================================================================
# STAGE ACTIVATION, TRANSITIONS & RESET
# ==============================================================================

func reset_krampus() -> void:
	stage = 0
	is_active = false
	is_staggered = false
	is_dead = false
	is_enraged = false
	_stage_two_triggered = false
	hp = max_hp
	posture = 0.0
	_state = State.DORMANT
	_state_time = 0.0
	_current_attack = ""
	_hit_flags.clear()
	_attack_tokens.clear()
	_cutscene_pose = ""
	_set_trail(false, false)
	if is_in_group("boss"):
		remove_from_group("boss")
	collision_layer = 0
	if _hurtbox != null:
		_hurtbox.collision_layer = 0
		_hurtbox.monitorable = false
	ModelFactory.apply_krampus_enrage_visuals(_visual_root, false)
	visible = false
	global_position = DAIS_STAGE_1
	rotation = Vector3(0.0, PI, 0.0)
	for h in _helpers:
		if is_instance_valid(h):
			h.set_dormant()


func show_for_cutscene(pos: Vector3 = DAIS_STAGE_1) -> void:
	visible = true
	global_position = pos
	rotation = Vector3(0.0, PI, 0.0)
	_state = State.OVERSEER
	_set_trail(false, false)


func activate_stage(stage_num: int, player: Node3D, instant_watchers: bool = false) -> void:
	_player = player if player != null else get_tree().get_first_node_in_group("player") as Node3D
	visible = true
	is_active = true
	is_dead = false
	is_staggered = false
	_attack_tokens.clear()
	var clamped := clampi(stage_num, 1, 3)
	stage = clamped

	if clamped == 1:
		_stage_two_triggered = false
		_state = State.OVERSEER
		_state_time = 0.0
		_overseer_timer = 6.0
		global_position = DAIS_STAGE_1
		rotation = Vector3(0.0, PI, 0.0)
		_disable_self_combat_hit()
		for i in range(_helpers.size()):
			if is_instance_valid(_helpers[i]):
				_helpers[i].activate_combat(HELPER_SPAWNS[i], _player, false)
		GameBus.boss_activated.emit(self, "PERCHTEN OF KRAMPUS", "HERALDS OF BIRCH & BELL")
		GameBus.music_state_requested.emit("KRAMPUS_PACK")
		GameBus.voice_requested.emit("krampus_helpers_taunt")
		_emit_stats()
	elif clamped == 2:
		_stage_two_triggered = true
		_state = State.OVERSEER
		_state_time = 0.0
		_overseer_timer = 4.6
		global_position = DAIS_STAGE_2
		rotation = Vector3(0.0, PI, 0.0)
		_disable_self_combat_hit()
		for i in range(_helpers.size()):
			if is_instance_valid(_helpers[i]):
				_helpers[i].activate_combat(HELPER_SPAWNS[i], _player, true)
		GameBus.boss_activated.emit(self, "IRON-BELL VANGUARD", "SCOURGE OF THE LONGEST NIGHT")
		GameBus.boss_phase_changed.emit(2)
		GameBus.banner_requested.emit("phase", "IRON-BELL VANGUARD", "SCOURGE OF THE LONGEST NIGHT")
		GameBus.music_state_requested.emit("KRAMPUS_PACK")
		GameBus.sfx_requested.emit("sleigh_bells", global_position, 0.72, 2.0)
		_emit_stats()
	else:
		_enter_duel_stage(instant_watchers)


func force_stage(stage_num: int) -> void:
	activate_stage(stage_num, _player, true)


func _enter_duel_stage(instant_watchers: bool = false) -> void:
	stage = 3
	is_enraged = false
	hp = max_hp
	posture = 0.0
	is_staggered = false
	_attack_tokens.clear()
	_current_attack = ""
	_attack_cooldown = 1.15
	global_position = DUEL_CENTER
	rotation = Vector3(0.0, PI, 0.0)
	collision_layer = CombatTypes.LAYER_BOSS
	collision_mask = CombatTypes.LAYER_WORLD | CombatTypes.LAYER_DESTRUCTIBLE
	if _hurtbox != null:
		_hurtbox.collision_layer = CombatTypes.LAYER_BOSS_HURTBOX
		_hurtbox.monitorable = true
	if not is_in_group("boss"):
		add_to_group("boss")
	ModelFactory.apply_krampus_enrage_visuals(_visual_root, false)

	var focus_cb := func() -> Vector3:
		if is_instance_valid(_player):
			return (global_position + _player.global_position) * 0.5
		return global_position

	for i in range(_helpers.size()):
		if is_instance_valid(_helpers[i]):
			_helpers[i].enter_spectator_mode(SPECTATOR_SPOTS[i], focus_cb, instant_watchers)

	GameBus.boss_activated.emit(self, BOSS_NAME, BOSS_TITLE)
	GameBus.boss_phase_changed.emit(3)
	GameBus.music_state_requested.emit("KRAMPUS_DUEL")

	if not instant_watchers and _duel_cutscene_cb.is_valid():
		_state = State.TRANSITION
		_state_time = 0.0
		_duel_cutscene_cb.call(func() -> void:
			_state = State.NEUTRAL
			_state_time = 0.0
			_emit_stats()
		)
	else:
		_state = State.NEUTRAL
		_state_time = 0.0
		GameBus.banner_requested.emit("boss_intro", BOSS_NAME, BOSS_TITLE)
		_emit_stats()


func _disable_self_combat_hit() -> void:
	if is_in_group("boss"):
		remove_from_group("boss")
	collision_layer = 0
	if _hurtbox != null:
		_hurtbox.collision_layer = 0
		_hurtbox.monitorable = false


# ==============================================================================
# PACK COORDINATOR API (called by KrampusHelper)
# ==============================================================================

func on_helper_changed() -> void:
	if stage == 1:
		var pack_hp := _compute_pack_hp()
		var dead_count := _count_dead_helpers()
		_emit_stats()
		if not _stage_two_triggered and (pack_hp <= 240.0 or dead_count >= 3):
			activate_stage(2, _player)
	elif stage == 2:
		var vanguard_hp := _compute_pack_hp()
		_emit_stats()
		if vanguard_hp <= 0.0 or _count_dead_helpers() >= _helpers.size():
			_enter_duel_stage(false)


func has_helper_token(helper: Node) -> bool:
	return _attack_tokens.has(helper.get_instance_id())


func request_helper_token(helper: Node) -> bool:
	var id := helper.get_instance_id()
	if _attack_tokens.has(id):
		return true
	if _attack_tokens.size() >= 2:
		return false
	_attack_tokens[id] = true
	return true


func release_helper_token(helper: Node) -> void:
	_attack_tokens.erase(helper.get_instance_id())


func _compute_pack_hp() -> float:
	var total := 0.0
	for h in _helpers:
		if is_instance_valid(h) and h.is_alive_combatant():
			total += h.hp
	return total


func _count_dead_helpers() -> int:
	var n := 0
	for h in _helpers:
		if is_instance_valid(h) and h.is_dead:
			n += 1
	return n


func _cheer_watchers() -> void:
	for h in _helpers:
		if is_instance_valid(h):
			h.cheer_slam()


# ==============================================================================
# DAMAGE, POSTURE BREAK & RIPOSTE (Stage 3 Duel)
# ==============================================================================

func force_posture_break() -> void:
	if stage != 3 or is_dead:
		return
	posture = max_posture
	_enter_staggered()


func take_hit(hit_data: Dictionary) -> Dictionary:
	if stage != 3 or is_dead or _state in [State.DORMANT, State.OVERSEER, State.TRANSITION]:
		return CombatTypes.make_result("immune", 0.0)
	var dmg: float = float(hit_data.get("damage", 0.0))
	var p_dmg: float = float(hit_data.get("posture_damage", 0.0))
	var is_heavy: bool = bool(hit_data.get("is_heavy", false))

	hp = maxf(0.0, hp - dmg)
	posture = minf(max_posture, posture + p_dmg)
	_time_since_posture = 0.0
	ModelFactory.flash_damage(_visual_root, Color(1.0, 0.35, 0.16), 0.14)
	GameBus.boss_damaged.emit(dmg, p_dmg, global_position + Vector3(0.0, 2.2, 0.0), is_heavy)

	if hp <= 0.0:
		_enter_dead()
	else:
		if not is_enraged and hp <= max_hp * 0.5:
			is_enraged = true
			ModelFactory.apply_krampus_enrage_visuals(_visual_root, true)
			GameBus.voice_requested.emit("krampus_enrage")
			GameBus.boss_taunt.emit("Your sins belong to the dark! Kneel before the Longest Night!", 3)
			GameBus.vfx_requested.emit("phase2_burst", global_position + Vector3(0.0, 2.0, 0.0), Vector3.UP, 1.55)
			GameBus.sfx_requested.emit("phase_roar", global_position, 0.85, 2.0)
			_cheer_watchers()
		if posture >= max_posture and not is_staggered:
			_enter_staggered()
	_emit_stats()
	return CombatTypes.make_result("hit", dmg)


func execute_riposte(damage: float) -> void:
	if stage != 3 or is_dead:
		return
	posture = 0.0
	is_staggered = false
	hp = maxf(0.0, hp - damage)
	ModelFactory.flash_damage(_visual_root, Color(1.0, 0.85, 0.35), 0.22)
	GameBus.boss_riposted.emit(global_position + Vector3(0.0, 2.2, 0.0))
	GameBus.boss_damaged.emit(damage, 0.0, global_position + Vector3(0.0, 2.2, 0.0), true)
	if hp <= 0.0:
		_enter_dead()
	else:
		_state = State.NEUTRAL
		_state_time = 0.0
		_attack_cooldown = 0.9
	_emit_stats()


func _enter_staggered() -> void:
	is_staggered = true
	_state = State.STAGGERED
	_state_time = 0.0
	_current_attack = ""
	_set_trail(false, is_enraged)
	GameBus.boss_posture_broken.emit(global_position + Vector3(0.0, 2.1, 0.0))
	GameBus.sfx_requested.emit("posture_break", global_position, 0.92, 1.5)
	GameBus.vfx_requested.emit("posture_break", global_position + Vector3(0.0, 2.1, 0.0), Vector3.UP, 1.35)
	_emit_stats()


func _enter_dead() -> void:
	is_dead = true
	is_staggered = false
	_state = State.DEAD
	_state_time = 0.0
	_current_attack = ""
	_set_trail(false, false)
	_disable_self_combat_hit()
	for h in _helpers:
		if is_instance_valid(h):
			h.scatter_on_krampus_death()
	GameBus.vfx_requested.emit("boss_dissolve", global_position + Vector3(0.0, 2.0, 0.0), Vector3.UP, 1.8)
	GameBus.sfx_requested.emit("boss_death", global_position, 0.78, 2.5)
	GameBus.boss_defeated.emit(global_position)
	_emit_stats()


# ==============================================================================
# MAIN LOOP & 1v1 DUEL AI (8 ATTACKS)
# ==============================================================================

func _physics_process(delta: float) -> void:
	_idle_clock += delta
	_state_time += delta
	if _apply_cutscene_pose(delta):
		return

	match _state:
		State.DORMANT:
			return
		State.OVERSEER:
			velocity = Vector3.ZERO
			_animate_idle(delta, 0.0)
			if not GameBus.cinematic_active and not GameBus.practice_freeze_boss_ai and (stage == 1 or stage == 2):
				_tick_overseer(delta)
		State.TRANSITION:
			velocity = Vector3.ZERO
			_animate_idle(delta, 0.0)
		State.DEAD:
			velocity = Vector3.ZERO
			if _body_pivot != null:
				_body_pivot.position.y = lerpf(_body_pivot.position.y, -1.05, minf(1.0, 4.0 * delta))
				_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.42, minf(1.0, 4.0 * delta))
		State.STAGGERED:
			velocity = Vector3.ZERO
			if _body_pivot != null:
				_body_pivot.position.y = lerpf(_body_pivot.position.y, -0.58, minf(1.0, 7.0 * delta))
				_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.28, minf(1.0, 7.0 * delta))
			if _state_time >= 3.0:
				is_staggered = false
				posture = 0.0
				_state = State.NEUTRAL
				_state_time = 0.0
		State.PARRY_RECOIL:
			velocity = Vector3.ZERO
			if _body_pivot != null:
				_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, 0.28, minf(1.0, 11.0 * delta))
			if _state_time >= 0.62:
				_state = State.NEUTRAL
				_state_time = 0.0
		State.NEUTRAL:
			if GameBus.practice_freeze_boss_ai or GameBus.cinematic_active:
				velocity = Vector3.ZERO
				_animate_idle(delta, 0.0)
				return
			_time_since_posture += delta
			if _time_since_posture > 4.0:
				posture = maxf(0.0, posture - 14.0 * delta)
			_tick_neutral(delta)
		State.ATTACK:
			if GameBus.practice_freeze_boss_ai or GameBus.cinematic_active:
				velocity = Vector3.ZERO
				_set_trail(false, is_enraged)
				return
			_tick_attack(delta)


func _tick_overseer(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	var to_p := _player.global_position - global_position
	rotation.y = lerp_angle(rotation.y, atan2(-to_p.x, -to_p.z), minf(1.0, 4.0 * delta))

	_overseer_timer -= delta
	if _overseer_timer <= 0.0:
		_overseer_timer = 5.4 if stage == 2 else 7.4
		var target_pos := _player.global_position
		GameBus.sfx_requested.emit("sleigh_bells", global_position, 0.65, 1.5)
		GameBus.telegraph_requested.emit("circle", target_pos + Vector3(0.0, 0.05, 0.0), Vector3.FORWARD, 3.8, 0.0, 1.05, 3)
		get_tree().create_timer(1.05, false).timeout.connect(func() -> void:
			if not is_inside_tree() or stage not in [1, 2]:
				return
			GameBus.vfx_requested.emit("coal_explosion", target_pos + Vector3(0.0, 0.4, 0.0), Vector3.UP, 1.35)
			GameBus.sfx_requested.emit("coal_explode", target_pos, 0.85, 0.5)
			if is_instance_valid(_player) and Vector2(_player.global_position.x - target_pos.x, _player.global_position.z - target_pos.z).length() <= 3.8:
				_player.call("take_hit", CombatTypes.make_hit(16.0, 12.0, _player.global_position + Vector3(0, 1.1, 0), Vector3.UP, self, false, true, false, "fire"))
		)


func _tick_neutral(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	var to_p := _player.global_position - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	var dir := to_p.normalized() if dist > 0.01 else Vector3.FORWARD
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 7.5 * delta))

	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		_strafe_timer = randf_range(1.8, 3.0)
		_strafe_dir = -_strafe_dir

	var spd := 5.6 if is_enraged else 4.7
	var move := Vector3.ZERO
	if dist > 6.2:
		move += dir * spd
	elif dist < 3.4:
		move -= dir * spd * 0.45
	move += Vector3(-dir.z, 0.0, dir.x) * _strafe_dir * 2.2
	velocity.x = lerpf(velocity.x, move.x, minf(1.0, 7.0 * delta))
	velocity.z = lerpf(velocity.z, move.z, minf(1.0, 7.0 * delta))
	move_and_slide()
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > ARENA_LEASH:
		flat = flat.limit_length(ARENA_LEASH)
		global_position.x = flat.x
		global_position.z = flat.y
	_animate_idle(delta, Vector2(velocity.x, velocity.z).length())

	_attack_cooldown -= delta
	if _attack_cooldown <= 0.0:
		_choose_and_start_attack(dist)


func _on_player_flask(_p: Vector3) -> void:
	if stage == 3 and _state == State.NEUTRAL and not is_dead and not GameBus.practice_freeze_boss_ai:
		_start_attack("flask_punish_hook")


func _choose_and_start_attack(dist: float) -> void:
	var pool: Array[String] = []
	if dist > 11.0:
		pool = ["alpine_horn_gore_charge", "basket_snatch_leap", "iron_chain_lash"]
	elif dist > 5.8:
		pool = ["punisher_double_reap", "iron_chain_lash", "basket_snatch_leap", "alpine_horn_gore_charge"]
	else:
		pool = ["punisher_double_reap", "cloven_thunder_stomp", "birch_frenzy_combo", "hellbell_toll_nova"]
	var filtered: Array[String] = []
	for a in pool:
		if a != _last_attack:
			filtered.append(a)
	if filtered.is_empty():
		filtered = pool
	var pick := filtered[randi() % filtered.size()]
	_last_attack = pick
	_start_attack(pick)


func _start_attack(attack_id: String) -> void:
	_state = State.ATTACK
	_state_time = 0.0
	_attack_time = 0.0
	_current_attack = attack_id
	_hit_flags.clear()
	_set_trail(false, is_enraged)
	var target_pos := _player.global_position if is_instance_valid(_player) else global_position + Vector3(0, 0, 8)
	var flat_dir := Vector3(target_pos.x - global_position.x, 0.0, target_pos.z - global_position.z)
	flat_dir = flat_dir.normalized() if flat_dir.length_squared() > 0.01 else Vector3.BACK
	rotation.y = atan2(-flat_dir.x, -flat_dir.z)
	_rush_dir = flat_dir
	_leap_start = global_position
	_leap_target = target_pos

	if attack_id in UNBLOCKABLE_ATTACKS:
		GameBus.vfx_requested.emit("perilous_cross_glint", global_position + Vector3(0.0, 4.3, 0.0), Vector3.UP, 1.15)
	match attack_id:
		"cloven_thunder_stomp":
			GameBus.telegraph_requested.emit("circle", global_position + Vector3(0, 0.05, 0), Vector3.FORWARD, 6.6, 0.0, 0.85, 3)
		"hellbell_toll_nova":
			GameBus.telegraph_requested.emit("circle", global_position + Vector3(0, 0.05, 0), Vector3.FORWARD, 7.8, 0.0, 1.0, 3)
			GameBus.sfx_requested.emit("sleigh_bells", global_position, 0.58, 2.5)
		"iron_chain_lash":
			GameBus.telegraph_requested.emit("line", global_position + Vector3(0, 0.05, 0), _rush_dir, 2.8, 16.0, 0.65, 3)
		"alpine_horn_gore_charge":
			GameBus.telegraph_requested.emit("line", global_position + Vector3(0, 0.05, 0), _rush_dir, 3.0, 20.0, 0.72, 3)
			GameBus.sfx_requested.emit("phase_roar", global_position, 0.82, 1.5)
		"basket_snatch_leap":
			GameBus.telegraph_requested.emit("circle", _leap_target + Vector3(0, 0.05, 0), Vector3.FORWARD, 4.8, 0.0, 0.82, 3)


func _tick_attack(delta: float) -> void:
	_attack_time += delta
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.BACK

	match _current_attack:
		"punisher_double_reap":
			if _attack_time > 0.42 and not _hit_flags.has("g1"):
				_hit_flags["g1"] = true
				GameBus.vfx_requested.emit("parry_star_glint", global_position + Vector3(0, 2.5, 0) + fwd * 1.4, Vector3.UP, 1.0)
			if _attack_time >= 0.58 and _attack_time <= 0.82:
				_set_trail(true, is_enraged)
				velocity = fwd * 5.8
				move_and_slide()
				if not _hit_flags.has("h1"):
					_hit_flags["h1"] = true
					_check_hit(24.0, 5.2, true)
			elif _attack_time >= 1.08 and _attack_time <= 1.32:
				_set_trail(true, is_enraged)
				velocity = fwd * 6.2
				move_and_slide()
				if not _hit_flags.has("h2"):
					_hit_flags["h2"] = true
					_check_hit(28.0, 5.4, true)
			else:
				_set_trail(false, is_enraged)
				velocity = Vector3.ZERO
			if _attack_time >= 1.65:
				_end_attack(1.05)
		"birch_frenzy_combo":
			if _attack_time >= 0.40 and _attack_time <= 1.30:
				_set_trail(true, true)
				velocity = fwd * 5.0
				move_and_slide()
				if _attack_time >= 0.44 and not _hit_flags.has("h1"):
					_hit_flags["h1"] = true
					_check_hit(18.0, 5.0, true)
				if _attack_time >= 0.78 and not _hit_flags.has("h2"):
					_hit_flags["h2"] = true
					_check_hit(20.0, 5.1, true)
				if _attack_time >= 1.12 and not _hit_flags.has("h3"):
					_hit_flags["h3"] = true
					_check_hit(26.0, 5.4, true)
			else:
				_set_trail(false, is_enraged)
				velocity = Vector3.ZERO
			if _attack_time >= 1.62:
				_end_attack(1.15)
		"cloven_thunder_stomp":
			if _attack_time >= 0.85 and not _hit_flags.has("stomp"):
				_hit_flags["stomp"] = true
				GameBus.sfx_requested.emit("boss_slam", global_position, 0.78, 3.0)
				GameBus.ground_shock.emit(global_position, 1.3)
				GameBus.vfx_requested.emit("coal_explosion", global_position + Vector3(0, 0.5, 0), Vector3.UP, 1.85)
				GameBus.camera_juice_requested.emit(0.75, 0.05, 0.75, 0.5, global_position)
				_cheer_watchers()
				_check_hit(30.0, 6.6, false)
			if _attack_time >= 1.38:
				_end_attack(1.1)
		"hellbell_toll_nova":
			if _attack_time >= 1.0 and not _hit_flags.has("nova"):
				_hit_flags["nova"] = true
				GameBus.sfx_requested.emit("judgement_lightning", global_position, 0.85, 2.5)
				GameBus.vfx_requested.emit("phase3_eclipse", global_position + Vector3(0, 1.6, 0), Vector3.UP, 1.7)
				GameBus.camera_juice_requested.emit(0.85, 0.07, 0.9, 0.65, global_position)
				_cheer_watchers()
				_check_hit(34.0, 7.8, false)
			if _attack_time >= 1.55:
				_end_attack(1.25)
		"iron_chain_lash":
			if _attack_time >= 0.65 and not _hit_flags.has("lash"):
				_hit_flags["lash"] = true
				_set_trail(true, true)
				GameBus.sfx_requested.emit("boss_swing", global_position, 0.72, 2.0)
				GameBus.vfx_requested.emit("judgement_pillar", global_position + _rush_dir * 8.0, Vector3.UP, 1.0)
				_check_line_hit(_rush_dir, 16.0, 2.6, 26.0, true)
			if _attack_time >= 1.25:
				_end_attack(1.0)
		"alpine_horn_gore_charge":
			if _attack_time >= 0.72 and _attack_time <= 1.36:
				_set_trail(true, true)
				velocity = _rush_dir * 18.5
				move_and_slide()
				if not _hit_flags.has("gore"):
					if _check_hit(32.0, 3.8, true):
						_hit_flags["gore"] = true
			else:
				velocity = Vector3.ZERO
			if _attack_time >= 1.68:
				_end_attack(1.1)
		"basket_snatch_leap":
			if _attack_time < 0.82:
				var u := _attack_time / 0.82
				var pos := _leap_start.lerp(_leap_target, u)
				pos.y = sin(u * PI) * 4.8
				global_position = pos
			else:
				global_position.y = 0.0
				if not _hit_flags.has("land"):
					_hit_flags["land"] = true
					GameBus.sfx_requested.emit("boss_slam", global_position, 0.74, 3.5)
					GameBus.vfx_requested.emit("coal_explosion", global_position + Vector3(0, 0.4, 0), Vector3.UP, 1.95)
					GameBus.ground_shock.emit(global_position, 1.4)
					_cheer_watchers()
					_check_hit(34.0, 4.9, false)
			if _attack_time >= 1.32:
				_end_attack(1.2)
		"flask_punish_hook":
			if _attack_time >= 0.36 and _attack_time <= 0.68:
				_set_trail(true, true)
				velocity = _rush_dir * 15.0
				move_and_slide()
				if not _hit_flags.has("fp"):
					if _check_hit(24.0, 4.5, true):
						_hit_flags["fp"] = true
			else:
				velocity = Vector3.ZERO
			if _attack_time >= 0.96:
				_end_attack(0.9)

	if _r_arm != null:
		var s := sin(clampf(_attack_time / 1.2, 0.0, 1.0) * PI * 2.0)
		_r_arm.rotation.x = lerpf(_r_arm.rotation.x, -1.25 * s, minf(1.0, 14.0 * delta))


func _end_attack(cd: float) -> void:
	_set_trail(false, is_enraged)
	_current_attack = ""
	_state = State.NEUTRAL
	_state_time = 0.0
	_attack_cooldown = cd * (0.80 if is_enraged else 1.0)


func _check_hit(dmg: float, radius: float, parryable: bool) -> bool:
	if not is_instance_valid(_player) or not _player.has_method("take_hit"):
		return false
	var d := Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()
	if d > radius:
		return false
	var dir := (_player.global_position - global_position).normalized()
	var res: Dictionary = _player.call("take_hit", CombatTypes.make_hit(dmg, dmg * 0.7, _player.global_position + Vector3(0, 1.2, 0), dir, self, parryable, not parryable, false, "fire"))
	if str(res.get("result", "")) == "parried":
		posture = minf(max_posture, posture + 36.0)
		_set_trail(false, false)
		if posture >= max_posture:
			_enter_staggered()
		else:
			_state = State.PARRY_RECOIL
			_state_time = 0.0
		_emit_stats()
	return true


func _check_line_hit(dir: Vector3, length: float, half_w: float, dmg: float, parryable: bool) -> void:
	if not is_instance_valid(_player):
		return
	var rel := _player.global_position - global_position
	rel.y = 0.0
	var proj := rel.dot(dir)
	var perp := (rel - dir * proj).length()
	if proj >= 0.0 and proj <= length and perp <= half_w:
		_check_hit(dmg, length + 1.0, parryable)


func _apply_cutscene_pose(delta: float) -> bool:
	if not GameBus.cinematic_active or _cutscene_pose.is_empty() or _body_pivot == null:
		return false
	var b := sin(_idle_clock * 2.2) * 0.05
	match _cutscene_pose:
		"overseer_brood":
			_body_pivot.position.y = lerpf(_body_pivot.position.y, b, minf(1.0, 6.0 * delta))
			_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.06, minf(1.0, 6.0 * delta))
			if _r_arm != null: _r_arm.rotation.x = lerpf(_r_arm.rotation.x, 0.22, minf(1.0, 6.0 * delta))
			if _l_arm != null: _l_arm.rotation.x = lerpf(_l_arm.rotation.x, 0.14, minf(1.0, 6.0 * delta))
		"command_pack":
			_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.10, minf(1.0, 6.0 * delta))
			_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, 0.14, minf(1.0, 6.0 * delta))
			if _r_arm != null: _r_arm.rotation.x = lerpf(_r_arm.rotation.x, -1.65, minf(1.0, 6.0 * delta))
			if _l_arm != null: _l_arm.rotation.x = lerpf(_l_arm.rotation.x, -0.85, minf(1.0, 6.0 * delta))
		"command_watch":
			_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.16, minf(1.0, 6.0 * delta))
			_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, 0.18, minf(1.0, 6.0 * delta))
			if _r_arm != null: _r_arm.rotation.x = lerpf(_r_arm.rotation.x, -1.2, minf(1.0, 6.0 * delta))
			if _l_arm != null: _l_arm.rotation.x = lerpf(_l_arm.rotation.x, -1.2, minf(1.0, 6.0 * delta))
		"death_kneel":
			_body_pivot.position.y = lerpf(_body_pivot.position.y, -1.05, minf(1.0, 5.0 * delta))
			_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.45, minf(1.0, 5.0 * delta))
		_:
			return false
	return true


func _animate_idle(delta: float, speed: float) -> void:
	if _body_pivot == null:
		return
	var bob := sin(_idle_clock * (6.5 if speed > 1.0 else 2.2)) * (0.10 if speed > 1.0 else 0.04)
	_body_pivot.position.y = lerpf(_body_pivot.position.y, bob, minf(1.0, 8.0 * delta))
	_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.08 if speed > 1.0 else 0.0, minf(1.0, 6.0 * delta))
	if _r_arm != null:
		_r_arm.rotation.x = lerpf(_r_arm.rotation.x, 0.18 + sin(_idle_clock * 2.0) * 0.06, minf(1.0, 6.0 * delta))
	if _l_arm != null:
		_l_arm.rotation.x = lerpf(_l_arm.rotation.x, 0.12 - sin(_idle_clock * 2.0) * 0.06, minf(1.0, 6.0 * delta))


func _set_trail(enabled: bool, fiery: bool) -> void:
	if _weapon_trail == null:
		return
	_weapon_trail.call("set_color", Color(1.0, 0.16, 0.06) if fiery else Color(1.0, 0.42, 0.12), 3.0)
	_weapon_trail.call("set_emitting", enabled)


func _emit_stats() -> void:
	GameBus.boss_stats_updated.emit(get_hp(), get_max_hp(), posture, max_posture, maxi(1, stage), is_staggered)
