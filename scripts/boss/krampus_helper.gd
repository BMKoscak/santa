class_name KrampusHelper
extends CharacterBody3D

## Perchten Bell-Fiend helper minion for Act II: Krampus.
## Fights in coordinated packs during Stage 1 & Stage 2 (max 2 concurrent attackers).
## In Stage 3 (the last stage), withdraws to the arena perimeter and watches the 1v1
## duel against Krampus — swaying, rattling bells on slams, and flinching on parries/ripostes.

const TRAIL_SCRIPT := preload("res://scripts/vfx/weapon_trail_3d.gd")

const HELPER_BASE_HP := 240.0
const HELPER_VANGUARD_HP := 220.0
const HELPER_MAX_POSTURE := 56.0
const ARENA_LEASH := 21.8

enum State {
	DORMANT,
	ACTIVE_COMBAT,
	ATTACK,
	STAGGERED,
	DEAD_WAITING_RALLY,
	RETREATING_TO_WATCH,
	SPECTATING,
	FLEEING_DISSOLVE,
}

var helper_index: int = 0
var hp: float = HELPER_BASE_HP
var max_hp: float = HELPER_BASE_HP
var posture: float = 0.0
var max_posture: float = HELPER_MAX_POSTURE
var is_vanguard: bool = false
var is_staggered: bool = false
var is_dead: bool = false

var _state: State = State.DORMANT
var _state_time: float = 0.0
var _attack_time: float = 0.0
var _current_attack: String = ""
var _attack_hit_done: Dictionary = {}
var _attack_cooldown: float = 1.4
var _orbit_dir: float = 1.0
var _orbit_timer: float = 2.0
var _watch_pos: Vector3 = Vector3.ZERO
var _focus_pos_cb: Callable = Callable()
var _coordinator: Node = null
var _player: Node3D = null
var _flinch_timer: float = 0.0
var _cheer_timer: float = 0.0
var _idle_clock: float = 0.0
var _time_since_posture: float = 0.0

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
var _body_col: CollisionShape3D = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = CombatTypes.LAYER_WORLD
	_build_collision()
	_build_visual()
	visible = false
	GameBus.player_parried.connect(_on_duel_shock)
	GameBus.boss_riposted.connect(_on_riposte_shock)


func _exit_tree() -> void:
	_focus_pos_cb = Callable()
	_coordinator = null
	if GameBus.player_parried.is_connected(_on_duel_shock):
		GameBus.player_parried.disconnect(_on_duel_shock)
	if GameBus.boss_riposted.is_connected(_on_riposte_shock):
		GameBus.boss_riposted.disconnect(_on_riposte_shock)


func setup(idx: int, coordinator: Node) -> void:
	helper_index = idx
	_coordinator = coordinator
	_orbit_dir = -1.0 if (idx % 2 == 0) else 1.0
	_idle_clock = float(idx) * 1.37
	if _visual_root == null:
		_build_visual()


func _build_collision() -> void:
	_body_col = CollisionShape3D.new()
	_body_col.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.55
	_body_col.shape = cap
	_body_col.position = Vector3(0.0, 0.78, 0.0)
	add_child(_body_col)

	_hurtbox = Area3D.new()
	_hurtbox.name = "Hurtbox"
	_hurtbox.collision_layer = 0
	_hurtbox.collision_mask = 0
	_hurtbox.monitoring = false
	_hurtbox.monitorable = false
	var h_col := CollisionShape3D.new()
	var h_cap := CapsuleShape3D.new()
	h_cap.radius = 0.56
	h_cap.height = 1.72
	h_col.shape = h_cap
	h_col.position = Vector3(0.0, 0.86, 0.0)
	_hurtbox.add_child(h_col)
	add_child(_hurtbox)


func _build_visual() -> void:
	_visual_root = ModelFactory.build_krampus_helper_visual(helper_index)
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
			trail.name = "HelperTrail"
			add_child(trail)
			trail.call("setup", _weapon_socket, _weapon_tip, Color(1.0, 0.52, 0.14))
			trail.call("set_emitting", false)
			_weapon_trail = trail


func activate_combat(spawn_pos: Vector3, player: Node3D, vanguard: bool) -> void:
	_player = player
	is_vanguard = vanguard
	max_hp = HELPER_VANGUARD_HP if vanguard else HELPER_BASE_HP
	hp = max_hp
	posture = 0.0
	is_staggered = false
	is_dead = false
	_state = State.ACTIVE_COMBAT
	_state_time = 0.0
	_attack_cooldown = 0.65 + float(helper_index) * 0.35
	_current_attack = ""
	global_position = spawn_pos
	velocity = Vector3.ZERO
	visible = true
	scale = Vector3.ONE
	collision_layer = CombatTypes.LAYER_BOSS
	collision_mask = CombatTypes.LAYER_WORLD | CombatTypes.LAYER_DESTRUCTIBLE
	if _hurtbox != null:
		_hurtbox.collision_layer = CombatTypes.LAYER_BOSS_HURTBOX
		_hurtbox.monitorable = true
	if not is_in_group("boss"):
		add_to_group("boss")
	ModelFactory.set_helper_vanguard_visuals(_visual_root, vanguard)
	_set_trail(false, vanguard)
	GameBus.vfx_requested.emit("dodge_snow", spawn_pos + Vector3(0.0, 0.25, 0.0), Vector3.UP, 1.35)


func enter_spectator_mode(watch_pos: Vector3, focus_pos_cb: Callable, instant: bool = false) -> void:
	_watch_pos = watch_pos
	_focus_pos_cb = focus_pos_cb
	is_dead = false
	is_staggered = false
	_current_attack = ""
	_attack_hit_done.clear()
	_set_trail(false, false)
	if is_in_group("boss"):
		remove_from_group("boss")
	collision_layer = 0
	collision_mask = CombatTypes.LAYER_WORLD
	if _hurtbox != null:
		_hurtbox.collision_layer = 0
		_hurtbox.monitorable = false
	visible = true
	scale = Vector3.ONE
	ModelFactory.set_helper_vanguard_visuals(_visual_root, false)
	if instant:
		global_position = watch_pos
		_state = State.SPECTATING
		_state_time = 0.0
	else:
		_state = State.RETREATING_TO_WATCH
		_state_time = 0.0


func scatter_on_krampus_death() -> void:
	if _state == State.DORMANT or _state == State.FLEEING_DISSOLVE:
		return
	if is_in_group("boss"):
		remove_from_group("boss")
	collision_layer = 0
	if _hurtbox != null:
		_hurtbox.collision_layer = 0
		_hurtbox.monitorable = false
	_set_trail(false, false)
	_state = State.FLEEING_DISSOLVE
	_state_time = 0.0
	GameBus.vfx_requested.emit("boss_dissolve", global_position + Vector3(0.0, 0.85, 0.0), Vector3.UP, 0.85)


func set_dormant() -> void:
	_state = State.DORMANT
	_state_time = 0.0
	is_dead = false
	is_staggered = false
	hp = max_hp
	posture = 0.0
	_current_attack = ""
	_set_trail(false, false)
	if is_in_group("boss"):
		remove_from_group("boss")
	collision_layer = 0
	if _hurtbox != null:
		_hurtbox.collision_layer = 0
		_hurtbox.monitorable = false
	visible = false
	scale = Vector3.ONE


func is_spectating() -> bool:
	return _state == State.SPECTATING or _state == State.RETREATING_TO_WATCH


func is_alive_combatant() -> bool:
	return _state in [State.ACTIVE_COMBAT, State.ATTACK, State.STAGGERED] and not is_dead and hp > 0.0


func get_hp() -> float:
	return hp


func get_max_hp() -> float:
	return max_hp


func get_posture() -> float:
	return posture


func get_lock_on_point() -> Vector3:
	return global_position + Vector3(0.0, 1.05, 0.0)


func can_be_riposted() -> bool:
	return is_staggered and not is_dead and _state == State.STAGGERED


func execute_riposte(damage: float) -> void:
	if is_dead:
		return
	posture = 0.0
	is_staggered = false
	hp = maxf(0.0, hp - damage)
	ModelFactory.flash_damage(_visual_root, Color(1.0, 0.85, 0.3), 0.18)
	GameBus.boss_damaged.emit(damage, 0.0, global_position + Vector3(0.0, 1.1, 0.0), true)
	if hp <= 0.0:
		_die_waiting_rally()
	else:
		_state = State.ACTIVE_COMBAT
		_state_time = 0.0
		_attack_cooldown = 1.2
	_notify_coordinator()


func take_hit(hit_data: Dictionary) -> Dictionary:
	if _state not in [State.ACTIVE_COMBAT, State.ATTACK, State.STAGGERED] or is_dead:
		return CombatTypes.make_result("immune", 0.0)
	var dmg: float = float(hit_data.get("damage", 0.0))
	var p_dmg: float = float(hit_data.get("posture_damage", 0.0))
	var is_heavy: bool = bool(hit_data.get("is_heavy", false))
	hp = maxf(0.0, hp - dmg)
	posture = minf(max_posture, posture + p_dmg)
	_time_since_posture = 0.0
	ModelFactory.flash_damage(_visual_root, Color(1.0, 0.45, 0.25), 0.12)
	GameBus.boss_damaged.emit(dmg, p_dmg, global_position + Vector3(0.0, 1.05, 0.0), is_heavy)
	if hp <= 0.0:
		_die_waiting_rally()
	elif posture >= max_posture and not is_staggered:
		is_staggered = true
		_state = State.STAGGERED
		_state_time = 0.0
		_current_attack = ""
		_set_trail(false, is_vanguard)
		GameBus.sfx_requested.emit("posture_break", global_position, 1.25, -1.0)
		GameBus.vfx_requested.emit("posture_break", global_position + Vector3(0.0, 1.1, 0.0), Vector3.UP, 0.8)
	_notify_coordinator()
	return CombatTypes.make_result("hit", dmg)


func cheer_slam() -> void:
	if _state == State.SPECTATING:
		_cheer_timer = 0.9


func _on_duel_shock(_clash_pos: Vector3, _perfect: bool) -> void:
	if _state == State.SPECTATING:
		_flinch_timer = 0.65


func _on_riposte_shock(_hit_pos: Vector3) -> void:
	if _state == State.SPECTATING:
		_flinch_timer = 1.1


func _die_waiting_rally() -> void:
	is_dead = true
	is_staggered = false
	_state = State.DEAD_WAITING_RALLY
	_state_time = 0.0
	_current_attack = ""
	_set_trail(false, false)
	if is_in_group("boss"):
		remove_from_group("boss")
	collision_layer = 0
	if _hurtbox != null:
		_hurtbox.collision_layer = 0
		_hurtbox.monitorable = false
	GameBus.vfx_requested.emit("boss_dissolve", global_position + Vector3(0.0, 0.85, 0.0), Vector3.UP, 0.9)
	GameBus.sfx_requested.emit("sleigh_bells", global_position, 0.65, -2.0)
	_notify_coordinator()


func _notify_coordinator() -> void:
	if _coordinator != null and _coordinator.has_method("on_helper_changed"):
		_coordinator.call("on_helper_changed")


func _physics_process(delta: float) -> void:
	_idle_clock += delta
	_state_time += delta
	if _flinch_timer > 0.0:
		_flinch_timer = maxf(0.0, _flinch_timer - delta)
	if _cheer_timer > 0.0:
		_cheer_timer = maxf(0.0, _cheer_timer - delta)

	match _state:
		State.DORMANT:
			return
		State.DEAD_WAITING_RALLY:
			var t := clampf(_state_time / 0.55, 0.0, 1.0)
			if _body_pivot != null:
				_body_pivot.rotation.x = lerpf(0.0, -1.45, t)
				_body_pivot.position.y = lerpf(0.0, -0.35, t)
			if _state_time >= 0.9:
				visible = false
			return
		State.FLEEING_DISSOLVE:
			var away := Vector3(global_position.x, 0.0, global_position.z)
			if away.length_squared() < 0.01:
				away = Vector3(1.0, 0.0, 0.0)
			away = away.normalized()
			global_position += away * 8.5 * delta
			var fade := clampf(1.0 - _state_time / 0.85, 0.0, 1.0)
			scale = Vector3.ONE * maxf(0.01, fade)
			if _state_time >= 0.85:
				set_dormant()
			return
		State.RETREATING_TO_WATCH:
			var to_w := _watch_pos - global_position
			to_w.y = 0.0
			if to_w.length() <= 0.65 or _state_time > 3.6:
				global_position = _watch_pos
				velocity = Vector3.ZERO
				_state = State.SPECTATING
				_state_time = 0.0
			else:
				var dir := to_w.normalized()
				rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 11.0 * delta))
				velocity = dir * 10.5
				move_and_slide()
			_animate_spectate(delta, _state == State.RETREATING_TO_WATCH)
			return
		State.SPECTATING:
			var focus_pt := Vector3(0.0, 0.0, -2.0)
			if _focus_pos_cb.is_valid():
				focus_pt = _focus_pos_cb.call()
			var to_f := focus_pt - global_position
			to_f.y = 0.0
			if to_f.length_squared() > 0.01:
				rotation.y = lerp_angle(rotation.y, atan2(-to_f.x, -to_f.z), minf(1.0, 8.0 * delta))
			_animate_spectate(delta, false)
			return
		State.STAGGERED:
			velocity = Vector3.ZERO
			if _body_pivot != null:
				_body_pivot.position.y = lerpf(_body_pivot.position.y, -0.22, minf(1.0, 9.0 * delta))
				_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.35, minf(1.0, 9.0 * delta))
			if _state_time >= 2.6:
				is_staggered = false
				posture = 0.0
				_state = State.ACTIVE_COMBAT
				_state_time = 0.0
			return
		State.ACTIVE_COMBAT:
			if GameBus.practice_freeze_boss_ai or GameBus.cinematic_active:
				velocity = Vector3.ZERO
				_animate_combat_idle(delta, 0.0)
				return
			_time_since_posture += delta
			if _time_since_posture > 3.5:
				posture = maxf(0.0, posture - 12.0 * delta)
			_tick_combat(delta)
		State.ATTACK:
			if GameBus.practice_freeze_boss_ai or GameBus.cinematic_active:
				velocity = Vector3.ZERO
				_set_trail(false, is_vanguard)
				return
			_tick_attack(delta)


func _tick_combat(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	var to_p := _player.global_position - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	var dir := to_p.normalized() if dist > 0.01 else Vector3.FORWARD
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 9.5 * delta))

	_orbit_timer -= delta
	if _orbit_timer <= 0.0:
		_orbit_timer = randf_range(1.6, 3.2)
		_orbit_dir = -_orbit_dir

	var desired_dist := 3.1 if _has_attack_token() else 7.2
	var speed := 5.6 if is_vanguard else 4.6
	var move_vec := Vector3.ZERO
	if dist > desired_dist + 1.0:
		move_vec += dir * speed
	elif dist < desired_dist - 1.2:
		move_vec -= dir * speed * 0.6
	var tangent := Vector3(-dir.z, 0.0, dir.x) * _orbit_dir
	move_vec += tangent * (2.6 if not _has_attack_token() else 1.4)

	# Keep separated from sibling helpers
	if _coordinator != null and _coordinator.has_method("get_helpers"):
		for other in _coordinator.call("get_helpers"):
			var other_h := other as KrampusHelper
			if other_h == null or other_h == self or not is_instance_valid(other_h) or not other_h.is_alive_combatant():
				continue
			var away: Vector3 = global_position - other_h.global_position
			away.y = 0.0
			var d: float = away.length()
			if d > 0.01 and d < 2.3:
				move_vec += away.normalized() * (2.3 - d) * 3.5

	velocity.x = lerpf(velocity.x, move_vec.x, minf(1.0, 8.0 * delta))
	velocity.z = lerpf(velocity.z, move_vec.z, minf(1.0, 8.0 * delta))
	move_and_slide()
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > ARENA_LEASH:
		flat = flat.limit_length(ARENA_LEASH)
		global_position.x = flat.x
		global_position.z = flat.y
	_animate_combat_idle(delta, Vector2(velocity.x, velocity.z).length())

	_attack_cooldown -= delta
	if _attack_cooldown <= 0.0 and dist <= 6.2 and _request_attack_token():
		_start_attack(dist)


func _start_attack(dist: float) -> void:
	_state = State.ATTACK
	_state_time = 0.0
	_attack_time = 0.0
	_attack_hit_done.clear()
	if dist > 4.2:
		_current_attack = "basket_bell_slam"
		GameBus.vfx_requested.emit("perilous_cross_glint", global_position + Vector3(0.0, 2.0, 0.0), Vector3.UP, 0.72)
		if is_instance_valid(_player):
			GameBus.telegraph_requested.emit("circle", _player.global_position + Vector3(0.0, 0.05, 0.0), Vector3.FORWARD, 2.8, 0.0, 0.65, 2)
	elif is_vanguard and randf() < 0.45:
		_current_attack = "double_switch_flurry"
	else:
		_current_attack = "birch_lunge_slash"


func _tick_attack(delta: float) -> void:
	_attack_time += delta
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD

	match _current_attack:
		"birch_lunge_slash":
			if _attack_time < 0.44:
				velocity = Vector3.ZERO
				if is_instance_valid(_player):
					var to_p := _player.global_position - global_position
					rotation.y = lerp_angle(rotation.y, atan2(-to_p.x, -to_p.z), minf(1.0, 9.0 * delta))
				if _attack_time > 0.30 and not _attack_hit_done.has("glint"):
					_attack_hit_done["glint"] = true
					GameBus.vfx_requested.emit("parry_star_glint", global_position + Vector3(0.0, 1.4, 0.0) + fwd * 0.7, Vector3.UP, 0.75)
			elif _attack_time < 0.68:
				_set_trail(true, is_vanguard)
				velocity = fwd * 7.8
				move_and_slide()
				if not _attack_hit_done.has("hit1"):
					_attack_hit_done["hit1"] = true
					_check_melee_hit(14.0 if is_vanguard else 11.0, 2.7, true)
			else:
				_set_trail(false, is_vanguard)
				velocity = Vector3.ZERO
			if _attack_time >= 1.05:
				_end_attack(1.45 if is_vanguard else 1.85)
		"double_switch_flurry":
			if _attack_time < 0.34:
				velocity = Vector3.ZERO
			elif _attack_time < 0.52:
				_set_trail(true, true)
				velocity = fwd * 6.5
				move_and_slide()
				if not _attack_hit_done.has("hit1"):
					_attack_hit_done["hit1"] = true
					_check_melee_hit(10.0, 2.6, true)
			elif _attack_time < 0.80:
				_set_trail(true, true)
				velocity = fwd * 7.4
				move_and_slide()
				if not _attack_hit_done.has("hit2"):
					_attack_hit_done["hit2"] = true
					_check_melee_hit(14.0, 2.8, true)
			else:
				_set_trail(false, true)
				velocity = Vector3.ZERO
			if _attack_time >= 1.15:
				_end_attack(1.35)
		"basket_bell_slam":
			if _attack_time < 0.62:
				var u := _attack_time / 0.62
				velocity = fwd * 5.2
				move_and_slide()
				if _body_pivot != null:
					_body_pivot.position.y = sin(u * PI) * 1.65
			else:
				if _body_pivot != null:
					_body_pivot.position.y = 0.0
				velocity = Vector3.ZERO
				if not _attack_hit_done.has("slam"):
					_attack_hit_done["slam"] = true
					GameBus.sfx_requested.emit("boss_slam", global_position, 1.35, -3.0)
					GameBus.sfx_requested.emit("sleigh_bells", global_position, 1.15, -1.5)
					GameBus.vfx_requested.emit("coal_explosion", global_position + Vector3(0.0, 0.25, 0.0), Vector3.UP, 0.85)
					_check_melee_hit(17.0 if is_vanguard else 14.0, 3.0, false)
			if _attack_time >= 1.05:
				_end_attack(1.75 if is_vanguard else 2.2)

	if _r_arm != null:
		var swing := sin(clampf(_attack_time / 0.9, 0.0, 1.0) * PI * 2.0)
		_r_arm.rotation.x = lerpf(_r_arm.rotation.x, -1.35 * swing, minf(1.0, 16.0 * delta))


func _end_attack(cooldown: float) -> void:
	_set_trail(false, is_vanguard)
	_release_attack_token()
	_current_attack = ""
	_state = State.ACTIVE_COMBAT
	_state_time = 0.0
	_attack_cooldown = cooldown * randf_range(0.85, 1.2)


func _check_melee_hit(dmg: float, reach: float, parryable: bool) -> void:
	if not is_instance_valid(_player) or not _player.has_method("take_hit"):
		return
	var dist := Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()
	if dist <= reach:
		var dir := (_player.global_position - global_position).normalized()
		var res: Dictionary = _player.call("take_hit", CombatTypes.make_hit(dmg, dmg * 0.6, _player.global_position + Vector3(0, 1.1, 0), dir, self, parryable, not parryable, false, "fire" if is_vanguard else "physical"))
		if str(res.get("result", "")) == "parried":
			posture = minf(max_posture, posture + 26.0)
			if posture >= max_posture:
				is_staggered = true
				_state = State.STAGGERED
				_state_time = 0.0
				_release_attack_token()
				_set_trail(false, false)


func _animate_combat_idle(delta: float, speed: float) -> void:
	if _body_pivot == null:
		return
	var bob := sin(_idle_clock * (10.0 if speed > 1.0 else 3.2)) * (0.08 if speed > 1.0 else 0.03)
	_body_pivot.position.y = lerpf(_body_pivot.position.y, bob, minf(1.0, 10.0 * delta))
	_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.14 if speed > 1.0 else -0.05, minf(1.0, 8.0 * delta))
	if _r_arm != null:
		_r_arm.rotation.x = lerpf(_r_arm.rotation.x, 0.28 + sin(_idle_clock * 4.0) * 0.14, minf(1.0, 8.0 * delta))


func _animate_spectate(delta: float, running: bool) -> void:
	if _body_pivot == null:
		return
	var hop := 0.0
	var tilt := -0.18
	if running:
		hop = absf(sin(_idle_clock * 14.0)) * 0.16
		tilt = -0.32
	elif _flinch_timer > 0.0:
		hop = -0.12
		tilt = 0.34 # recoil back in shock when player parries or ripostes Krampus!
	elif _cheer_timer > 0.0:
		hop = absf(sin(_idle_clock * 18.0)) * 0.28 # jump & rattle bells when Krampus slams!
		tilt = -0.10
	else:
		hop = sin(_idle_clock * 3.4 + float(helper_index)) * 0.04
	_body_pivot.position.y = lerpf(_body_pivot.position.y, hop, minf(1.0, 12.0 * delta))
	_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, tilt, minf(1.0, 10.0 * delta))
	if _l_arm != null:
		var shake := sin(_idle_clock * 22.0) * 0.65 if _cheer_timer > 0.0 else sin(_idle_clock * 2.5) * 0.12
		_l_arm.rotation.x = lerpf(_l_arm.rotation.x, (1.35 + shake) if _cheer_timer > 0.0 else 0.18, minf(1.0, 10.0 * delta))
	if _r_arm != null:
		_r_arm.rotation.x = lerpf(_r_arm.rotation.x, -0.45 if _flinch_timer > 0.0 else 0.25, minf(1.0, 10.0 * delta))


func _set_trail(enabled: bool, vanguard: bool) -> void:
	if _weapon_trail == null:
		return
	_weapon_trail.call("set_color", Color(1.0, 0.32, 0.08) if vanguard else Color(0.95, 0.65, 0.24), 2.2)
	_weapon_trail.call("set_emitting", enabled)


func _has_attack_token() -> bool:
	if _coordinator != null and _coordinator.has_method("has_helper_token"):
		return bool(_coordinator.call("has_helper_token", self))
	return true


func _request_attack_token() -> bool:
	if _coordinator != null and _coordinator.has_method("request_helper_token"):
		return bool(_coordinator.call("request_helper_token", self))
	return true


func _release_attack_token() -> void:
	if _coordinator != null and _coordinator.has_method("release_helper_token"):
		_coordinator.call("release_helper_token", self)
