extends Node3D

const BOSS_INTRO_DURATION: float = 1.8
const PLAYER_RESPAWN_DELAY: float = 3.2
const PAUSE_MENU := preload("res://scripts/ui/pause_menu.gd")
const CUTSCENES := preload("res://scripts/cinematic/cutscenes.gd")
const HITBOX_REFRESH_INTERVAL: float = 0.25

var arena_builder: Node3D = null
var env_controller: Node3D = null
var vfx_manager: Node3D = null
var audio_manager: Node = null
var player: Node3D = null
var camera_rig: Node3D = null
var boss: Node3D = null
var krampus: Node3D = null
var souls_hud: CanvasLayer = null
var practice_menu: CanvasLayer = null
var cutscenes: Node = null
var pause_menu: CanvasLayer = null

var _current_act: int = 1
var _act_two_checkpoint: bool = false
var _intro_token: int = 0
var _respawn_token: int = 0
var _hitbox_refresh_timer: float = 0.0
var _hitbox_meshes_active: bool = false


func _ready() -> void:
	if GameBus.cinematics_enabled: # tests and the trailer always run on the defaults
		GameSettings.load_file()
	InputConfig.ensure_actions()
	_instantiate_subsystems()
	GameSettings.apply_volume()
	GameSettings.apply_window(get_window())
	_connect_bus_signals()
	_enter_initial_state()


func _process(delta: float) -> void:
	if GameBus.practice_show_hitboxes:
		_hitbox_refresh_timer -= delta
		if _hitbox_refresh_timer <= 0.0 or not _hitbox_meshes_active:
			_hitbox_refresh_timer = HITBOX_REFRESH_INTERVAL
			_update_hitbox_debug(true)
	elif _hitbox_meshes_active:
		_update_hitbox_debug(false)


func _instantiate_subsystems() -> void:
	arena_builder = _spawn_script("res://scripts/world/arena_builder.gd", "ArenaBuilder") as Node3D
	env_controller = _spawn_script("res://scripts/world/environment_controller.gd", "EnvironmentController") as Node3D
	vfx_manager = _spawn_script("res://scripts/vfx/vfx_manager.gd", "VfxManager") as Node3D
	audio_manager = _spawn_script("res://scripts/audio/audio_manager.gd", "AudioManager")

	player = _spawn_script("res://scripts/player/player_controller.gd", "PlayerController") as Node3D
	if player != null:
		player.global_position = CombatTypes.BONFIRE_PLAYER_SPAWN
		player.rotation = Vector3(0.0, 0.0, 0.0)

	camera_rig = _spawn_script("res://scripts/player/camera_rig.gd", "CameraRig") as Node3D
	if camera_rig != null and player != null:
		if camera_rig.has_method("setup"):
			camera_rig.call("setup", player)
		if player.has_method("set_camera_rig"):
			player.call("set_camera_rig", camera_rig)

	boss = _spawn_script("res://scripts/boss/santa_boss.gd", "SantaBoss") as Node3D
	if boss != null:
		boss.global_position = CombatTypes.BOSS_SPAWN_POS
		boss.rotation = Vector3(0.0, PI, 0.0)

	krampus = _spawn_script("res://scripts/boss/krampus_boss.gd", "KrampusBoss") as Node3D
	if krampus != null:
		krampus.global_position = Vector3(0.0, 0.0, -13.6)
		krampus.rotation = Vector3(0.0, PI, 0.0)

	souls_hud = _spawn_script("res://scripts/ui/souls_hud.gd", "SoulsHud") as CanvasLayer
	practice_menu = _spawn_script("res://scripts/ui/practice_menu.gd", "PracticeMenu") as CanvasLayer
	cutscenes = CUTSCENES.new()
	cutscenes.name = "Cutscenes"
	add_child(cutscenes)
	cutscenes.call("setup", player, boss, souls_hud, krampus)
	if krampus != null and krampus.has_method("set_duel_cutscene_callback"):
		krampus.call("set_duel_cutscene_callback", func(done_cb: Callable) -> void:
			if cutscenes.call("wants", "krampus_duel"):
				cutscenes.call("play_krampus_duel", done_cb)
			else:
				GameBus.banner_requested.emit("boss_intro", "KRAMPUS", "LORD OF CHAINS & BIRCH")
				if done_cb.is_valid():
					done_cb.call()
		)
	pause_menu = PAUSE_MENU.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	pause_menu.call("setup", souls_hud, practice_menu)


func _spawn_script(path: String, node_name: String) -> Node:
	if not ResourceLoader.exists(path):
		push_warning("Main: Script not found at '%s' (%s)." % [path, node_name])
		return null
	var res: Resource = load(path)
	if res == null or not (res is Script):
		push_warning("Main: Failed to load script '%s' (%s)." % [path, node_name])
		return null
	var script_res := res as Script
	if not script_res.can_instantiate():
		push_warning("Main: Script '%s' cannot be instantiated (%s)." % [path, node_name])
		return null
	var instance: Variant = script_res.new()
	if not (instance is Node):
		push_warning("Main: Script '%s' does not extend Node (%s)." % [path, node_name])
		return null
	var node := instance as Node
	node.name = node_name
	add_child(node)
	return node


func _connect_bus_signals() -> void:
	if not GameBus.bonfire_rested.is_connected(_on_bonfire_rested):
		GameBus.bonfire_rested.connect(_on_bonfire_rested)
	if not GameBus.fog_gate_traversed.is_connected(_on_fog_gate_traversed):
		GameBus.fog_gate_traversed.connect(_on_fog_gate_traversed)
	if not GameBus.player_died.is_connected(_on_player_died):
		GameBus.player_died.connect(_on_player_died)
	if not GameBus.boss_defeated.is_connected(_on_boss_defeated):
		GameBus.boss_defeated.connect(_on_boss_defeated)
	if not GameBus.boss_phase_changed.is_connected(_on_boss_phase_changed):
		GameBus.boss_phase_changed.connect(_on_boss_phase_changed)
	if not GameBus.practice_setting_changed.is_connected(_on_practice_setting_changed):
		GameBus.practice_setting_changed.connect(_on_practice_setting_changed)
	if not GameBus.practice_command_requested.is_connected(_on_practice_command_requested):
		GameBus.practice_command_requested.connect(_on_practice_command_requested)


func _enter_initial_state() -> void:
	_set_fog_gate_locked(false)
	_set_arena_phase_visuals(1)
	_set_environment_phase(1, true)
	GameBus.encounter_state = "BONFIRE"
	GameBus.encounter_state_changed.emit("BONFIRE")
	GameBus.music_state_requested.emit("AMBIENT")
	GameBus.interact_prompt_changed.emit(false, "")
	if GameBus.practice_show_hitboxes:
		_update_hitbox_debug(true)
	if GameBus.cinematics_enabled:
		cutscenes.call("play_title")


func _on_fog_gate_traversed() -> void:
	if GameBus.encounter_state in ["FOG_TRAVERSING", "BOSS_INTRO", "FIGHTING"]:
		return
	_intro_token += 1
	_respawn_token += 1
	var my_token: int = _intro_token

	GameBus.set_encounter_state("FOG_TRAVERSING")
	GameBus.interact_prompt_changed.emit(false, "")
	_set_fog_gate_locked(true)

	if player != null and player.global_position.z > 23.0:
		_move_node_flat(player, CombatTypes.ARENA_ENTRY_POS, 0.0)
	if camera_rig != null and camera_rig.has_method("set_camera_angles"):
		camera_rig.call("set_camera_angles", 0.0, -0.18)

	# Act II checkpoint resume if player died fighting Krampus or his helpers
	if _act_two_checkpoint and krampus != null:
		_current_act = 2
		_set_environment_phase(4, false)
		if boss != null and boss.has_method("enter_chained_state"):
			boss.call("enter_chained_state", Vector3(0.0, 0.0, -16.2))
		GameBus.set_encounter_state("FIGHTING")
		krampus.call("activate_stage", 1, player, false)
		return

	if boss != null and GameBus.encounter_state != "BOSS_INTRO":
		if boss.has_method("get_hp") and float(boss.call("get_hp")) <= 0.0 and boss.has_method("reset_boss"):
			boss.call("reset_boss")

	GameBus.set_encounter_state("BOSS_INTRO")
	if cutscenes.call("wants", "boss_intro"):
		cutscenes.call("play_boss_intro", func() -> void:
			if my_token == _intro_token:
				GameBus.set_encounter_state("FIGHTING"))
		return

	GameBus.banner_requested.emit("boss_intro", "SAINT NICHOLAS", "LORD OF ASH & FROST")
	GameBus.music_state_requested.emit("PHASE_1")

	if boss != null and boss.has_method("activate_boss"):
		boss.call("activate_boss", player)

	get_tree().create_timer(BOSS_INTRO_DURATION, false).timeout.connect(func() -> void:
		if not is_inside_tree():
			return
		if my_token != _intro_token:
			return
		if GameBus.encounter_state == "BOSS_INTRO":
			GameBus.set_encounter_state("FIGHTING")
	)


func _on_bonfire_rested() -> void:
	if player != null:
		if player.has_method("refill_all"):
			player.call("refill_all")
		elif player.has_method("reset_for_respawn"):
			player.call("reset_for_respawn", player.global_position, player.rotation.y)

	if GameBus.encounter_state not in ["FIGHTING", "BOSS_INTRO"]:
		_reset_pillars()
		if GameBus.encounter_state == "BOSS_DEFEATED":
			_current_act = 1
			_act_two_checkpoint = false
			if boss != null and boss.has_method("reset_boss"):
				boss.call("reset_boss")
			if krampus != null and krampus.has_method("reset_krampus"):
				krampus.call("reset_krampus")
			_set_arena_phase_visuals(1)
			_set_environment_phase(1, true)
			_set_fog_gate_locked(false)
			GameBus.set_encounter_state("BONFIRE")
			GameBus.music_state_requested.emit("AMBIENT")

	GameBus.banner_requested.emit("bonfire", "HEARTH REKINDLED", "")


func _on_player_died() -> void:
	if GameBus.encounter_state == "PLAYER_DEAD":
		return
	_intro_token += 1
	_respawn_token += 1
	var my_token: int = _respawn_token

	GameBus.set_encounter_state("PLAYER_DEAD")
	GameBus.music_state_requested.emit("DEATH")
	GameBus.banner_requested.emit("death", "YOU DIED", "")
	if GameBus.cinematics_enabled and not GameBus.practice_menu_open:
		cutscenes.call("play_player_death")
	else:
		get_tree().create_timer(0.9, false).timeout.connect(func() -> void: GameBus.voice_requested.emit("santa_naughty"))
	GameBus.interact_prompt_changed.emit(false, "")
	_clear_lock_on()

	get_tree().create_timer(PLAYER_RESPAWN_DELAY, false).timeout.connect(func() -> void:
		if not is_inside_tree():
			return
		if my_token != _respawn_token:
			return
		_reset_to_bonfire()
	)


func _on_boss_defeated(_boss_pos: Vector3) -> void:
	_intro_token += 1
	_respawn_token += 1
	_clear_lock_on()

	# Act I -> Act II twist: Krampus usurps his brother and chains Saint Nicholas!
	if _current_act == 1 and GameBus.act_two_enabled and krampus != null:
		_start_krampus_act()
		return

	var was_act_two := (_current_act == 2)
	_act_two_checkpoint = false
	GameBus.set_encounter_state("BOSS_DEFEATED")
	GameBus.music_state_requested.emit("VICTORY")
	_set_fog_gate_locked(false)

	if was_act_two:
		if boss != null and boss.has_method("break_chains_for_dawn"):
			boss.call("break_chains_for_dawn")
		if cutscenes.call("wants", "krampus_ending"):
			cutscenes.call("play_krampus_ending", _bring_dawn, _show_rematch_prompt)
			return
		_bring_dawn()
		GameBus.banner_requested.emit("victory", "CHAINS OF THE LONGEST NIGHT SHATTERED", "DAWN RETURNS TO SAINT NICHOLAS")
		_show_rematch_prompt()
		return

	if cutscenes.call("wants", "ending"):
		cutscenes.call("play_ending", _bring_dawn, _show_rematch_prompt)
		return
	GameBus.banner_requested.emit("victory", "LORD OF ASH & FROST FELLED", "THE LONG WINTER BREAKS")
	_show_rematch_prompt()


func _start_krampus_act() -> void:
	_current_act = 2
	_act_two_checkpoint = true
	var my_token: int = _intro_token
	_set_fog_gate_locked(true)
	_set_environment_phase(4, false)
	if player != null and player.has_method("get_state_name"):
		var cur_flasks := int(player.get("flasks"))
		var max_fl := int(player.get("max_flasks"))
		if cur_flasks < max_fl:
			player.set("flasks", mini(max_fl, cur_flasks + 2))
			player.set("_stats_dirty", true)
	if boss != null and boss.has_method("enter_chained_state"):
		boss.call("enter_chained_state", Vector3(0.0, 0.0, -16.2))
	if krampus != null and krampus.has_method("show_for_cutscene"):
		krampus.call("show_for_cutscene", Vector3(0.0, 0.0, -13.6))

	GameBus.set_encounter_state("BOSS_INTRO")
	if cutscenes.call("wants", "krampus_intro"):
		cutscenes.call("play_krampus_intro", func() -> void:
			if my_token != _intro_token:
				return
			GameBus.set_encounter_state("FIGHTING")
			if krampus != null:
				krampus.call("activate_stage", 1, player, false)
		)
		return
	GameBus.set_encounter_state("FIGHTING")
	if krampus != null:
		krampus.call("activate_stage", 1, player, false)


func _bring_dawn() -> void:
	_set_arena_phase_visuals(1)
	if env_controller != null and env_controller.has_method("set_dawn"):
		env_controller.call("set_dawn", false)
	else:
		_set_environment_phase(1, false)


func _show_rematch_prompt() -> void:
	if GameBus.encounter_state != "BOSS_DEFEATED":
		return
	GameBus.interact_prompt_changed.emit(true, "Rest at Hearth Bonfire or press [F1] to Reset for Rematch")


func _on_boss_phase_changed(new_phase: int) -> void:
	_set_arena_phase_visuals(new_phase)
	if new_phase > 1 and GameBus.encounter_state == "FIGHTING" and cutscenes.call("wants", "phase_%d" % new_phase):
		cutscenes.call("play_phase", new_phase)


func _reset_to_bonfire() -> void:
	_intro_token += 1
	_respawn_token += 1
	_clear_lock_on()

	if player != null:
		if player.has_method("reset_for_respawn"):
			player.call("reset_for_respawn", CombatTypes.BONFIRE_PLAYER_SPAWN, 0.0)
		else:
			_move_node_flat(player, CombatTypes.BONFIRE_PLAYER_SPAWN, 0.0)
			if player.has_method("refill_all"):
				player.call("refill_all")

	if camera_rig != null and camera_rig.has_method("set_camera_angles"):
		camera_rig.call("set_camera_angles", 0.0, -0.18)

	_set_fog_gate_locked(false)
	if _act_two_checkpoint:
		if boss != null and boss.has_method("enter_chained_state"):
			boss.call("enter_chained_state", Vector3(0.0, 0.0, -16.2))
		if krampus != null and krampus.has_method("reset_krampus"):
			krampus.call("reset_krampus")
		_set_environment_phase(4, true)
	else:
		_current_act = 1
		if boss != null and boss.has_method("reset_boss"):
			boss.call("reset_boss")
		if krampus != null and krampus.has_method("reset_krampus"):
			krampus.call("reset_krampus")
		_set_arena_phase_visuals(1)
		_set_environment_phase(1, true)
	_reset_pillars()

	GameBus.set_encounter_state("BONFIRE")
	GameBus.music_state_requested.emit("AMBIENT")
	GameBus.interact_prompt_changed.emit(false, "")


func _teleport_to_arena() -> void:
	_intro_token += 1
	_respawn_token += 1
	GameBus.interact_prompt_changed.emit(false, "")
	_set_fog_gate_locked(true)

	if player != null:
		if player.has_method("get_state_name") and String(player.call("get_state_name")) == "DEAD":
			if player.has_method("reset_for_respawn"):
				player.call("reset_for_respawn", CombatTypes.ARENA_ENTRY_POS, 0.0)
		else:
			_move_node_flat(player, CombatTypes.ARENA_ENTRY_POS, 0.0)

	if camera_rig != null and camera_rig.has_method("set_camera_angles"):
		camera_rig.call("set_camera_angles", 0.0, -0.18)

	if boss != null:
		if boss.has_method("get_hp") and float(boss.call("get_hp")) <= 0.0 and boss.has_method("reset_boss"):
			boss.call("reset_boss")
		if boss.has_method("activate_boss"):
			boss.call("activate_boss", player)
		var phase: int = int(boss.call("get_phase")) if boss.has_method("get_phase") else 1
		GameBus.music_state_requested.emit("PHASE_%d" % clampi(phase, 1, 3))
	else:
		GameBus.music_state_requested.emit("PHASE_1")

	GameBus.set_encounter_state("FIGHTING")


func _on_practice_setting_changed(setting_name: String, enabled: bool) -> void:
	match setting_name:
		"god_mode", "practice_god_mode":
			GameBus.practice_god_mode = enabled
		"infinite_stamina", "practice_infinite_stamina":
			GameBus.practice_infinite_stamina = enabled
		"show_hitboxes", "practice_show_hitboxes":
			GameBus.practice_show_hitboxes = enabled
			_update_hitbox_debug(enabled)
		"freeze_boss_ai", "practice_freeze_boss_ai":
			GameBus.practice_freeze_boss_ai = enabled
		"menu_open", "practice_menu_open":
			GameBus.practice_menu_open = enabled


func _on_practice_command_requested(command: String) -> void:
	match command:
		"reset_fight":
			_current_act = 1
			_act_two_checkpoint = false
			_reset_to_bonfire()
		"teleport_arena":
			_teleport_to_arena()
		"force_phase_1":
			_force_boss_phase(1)
		"force_phase_2":
			_force_boss_phase(2)
		"force_phase_3":
			_force_boss_phase(3)
		"force_krampus_1":
			_force_krampus_stage(1)
		"force_krampus_3":
			_force_krampus_stage(3)
		"break_boss_posture":
			if _current_act == 2 and krampus != null and krampus.has_method("force_posture_break"):
				krampus.call("force_posture_break")
			elif boss != null and boss.has_method("force_posture_break"):
				boss.call("force_posture_break")
		"heal_full":
			if player != null and player.has_method("refill_all"):
				player.call("refill_all")
		"replay_prologue":
			cutscenes.call("play_replay", "prologue")
		"replay_boss_intro":
			cutscenes.call("play_replay", "boss_intro")
		"replay_phase_2":
			cutscenes.call("play_replay", "phase_2")
		"replay_phase_3":
			cutscenes.call("play_replay", "phase_3")
		"replay_ending":
			cutscenes.call("play_replay", "ending", _bring_dawn)
		"replay_krampus_intro":
			cutscenes.call("play_replay", "krampus_intro")
		"replay_krampus_duel":
			cutscenes.call("play_replay", "krampus_duel")
		"replay_krampus_ending":
			cutscenes.call("play_replay", "krampus_ending", _bring_dawn)


func _force_krampus_stage(stage_num: int) -> void:
	_intro_token += 1
	_respawn_token += 1
	_current_act = 2
	_act_two_checkpoint = true
	_set_fog_gate_locked(true)
	_set_environment_phase(4, false)
	if player != null:
		_move_node_flat(player, CombatTypes.ARENA_ENTRY_POS, 0.0)
	if camera_rig != null and camera_rig.has_method("set_camera_angles"):
		camera_rig.call("set_camera_angles", 0.0, -0.18)
	if boss != null and boss.has_method("enter_chained_state"):
		boss.call("enter_chained_state", Vector3(0.0, 0.0, -16.2))
	if krampus != null:
		krampus.call("activate_stage", clampi(stage_num, 1, 3), player, true)
	GameBus.set_encounter_state("FIGHTING")


func _force_boss_phase(phase: int) -> void:
	var clamped: int = clampi(phase, 1, 3)
	if GameBus.encounter_state in ["BONFIRE", "BOSS_DEFEATED"]:
		_teleport_to_arena()
	if boss != null:
		if boss.has_method("activate_boss"):
			boss.call("activate_boss", player)
		if boss.has_method("force_phase"):
			boss.call("force_phase", clamped)
	_set_arena_phase_visuals(clamped)
	_set_environment_phase(clamped, false)
	GameBus.music_state_requested.emit("PHASE_%d" % clamped)
	GameBus.set_encounter_state("FIGHTING")


func _update_hitbox_debug(enabled: bool) -> void:
	if not enabled:
		for node in get_tree().get_nodes_in_group("__hitbox_debug_visual"):
			if is_instance_valid(node):
				node.queue_free()
		_hitbox_meshes_active = false
		return

	_hitbox_meshes_active = true
	var seen_shapes: Dictionary = {}
	var target_roots: Array[Node] = []

	for grp in ["player", "boss", "destructible_pillar", "hitbox_debug"]:
		for n in get_tree().get_nodes_in_group(grp):
			if n is Node and not target_roots.has(n):
				target_roots.append(n)
	if player != null and not target_roots.has(player):
		target_roots.append(player)
	if boss != null and not target_roots.has(boss):
		target_roots.append(boss)

	for root in target_roots:
		if not is_instance_valid(root):
			continue
		var shapes: Array[CollisionShape3D] = []
		if root is CollisionShape3D:
			shapes.append(root as CollisionShape3D)
		_collect_collision_shapes(root, shapes)
		var debug_color: Color = _pick_hitbox_color(root)
		for col in shapes:
			if col == null or not is_instance_valid(col) or col.shape == null:
				continue
			if seen_shapes.has(col.get_instance_id()):
				continue
			seen_shapes[col.get_instance_id()] = true
			_ensure_hitbox_mesh(col, debug_color)


func _collect_collision_shapes(node: Node, out_shapes: Array[CollisionShape3D]) -> void:
	for child in node.get_children():
		if child is CollisionShape3D:
			out_shapes.append(child as CollisionShape3D)
		elif child.get_child_count() > 0:
			_collect_collision_shapes(child, out_shapes)


func _pick_hitbox_color(node: Node) -> Color:
	if node.is_in_group("player") or node.name.to_lower().contains("player"):
		return Color(0.2, 0.95, 0.65, 0.18)
	if node.is_in_group("boss") or node.name.to_lower().contains("boss") or node.name.to_lower().contains("santa"):
		return Color(1.0, 0.25, 0.2, 0.18)
	if node.is_in_group("destructible_pillar"):
		return Color(0.35, 0.78, 1.0, 0.15)
	return Color(1.0, 0.85, 0.2, 0.18)


func _ensure_hitbox_mesh(col: CollisionShape3D, color: Color) -> void:
	var existing: Node = col.get_node_or_null("__HitboxDebugMesh")
	if existing is MeshInstance3D:
		(existing as MeshInstance3D).visible = not col.disabled
		return

	var mesh: Mesh = _build_debug_mesh_for_shape(col.shape)
	if mesh == null:
		return

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.no_depth_test = false

	var mi := MeshInstance3D.new()
	mi.name = "__HitboxDebugMesh"
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = not col.disabled
	mi.add_to_group("__hitbox_debug_visual")
	col.add_child(mi)


func _build_debug_mesh_for_shape(shape: Shape3D) -> Mesh:
	if shape is BoxShape3D:
		var m := BoxMesh.new()
		m.size = (shape as BoxShape3D).size
		return m
	if shape is SphereShape3D:
		var m := SphereMesh.new()
		var r: float = (shape as SphereShape3D).radius
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = 12
		m.rings = 8
		return m
	if shape is CapsuleShape3D:
		var m := CapsuleMesh.new()
		var c := shape as CapsuleShape3D
		m.radius = c.radius
		m.height = c.height
		m.radial_segments = 12
		m.rings = 4
		return m
	if shape is CylinderShape3D:
		var m := CylinderMesh.new()
		var cyl := shape as CylinderShape3D
		m.top_radius = cyl.radius
		m.bottom_radius = cyl.radius
		m.height = cyl.height
		m.radial_segments = 14
		return m
	return null


func _move_node_flat(node: Node3D, pos: Vector3, yaw: float) -> void:
	node.global_position = pos
	node.rotation = Vector3(0.0, yaw, 0.0)
	if node is CharacterBody3D:
		(node as CharacterBody3D).velocity = Vector3.ZERO


func _clear_lock_on() -> void:
	if camera_rig != null and camera_rig.has_method("set_lock_target"):
		camera_rig.call("set_lock_target", null)
	if player != null and player.has_method("get_lock_target") and player.call("get_lock_target") != null:
		if player.has_method("toggle_lock_on"):
			player.call("toggle_lock_on")
	GameBus.lock_on_changed.emit(false, null)


func _set_fog_gate_locked(locked: bool) -> void:
	if arena_builder == null:
		return
	if arena_builder.has_method("set_fog_gate_locked"):
		arena_builder.call("set_fog_gate_locked", locked)
		return
	if arena_builder.has_method("get_fog_gate"):
		var gate: Node = arena_builder.call("get_fog_gate") as Node
		if gate != null and gate.has_method("set_locked"):
			gate.call("set_locked", locked)


func _reset_pillars() -> void:
	if arena_builder != null and arena_builder.has_method("reset_pillars"):
		arena_builder.call("reset_pillars")


func _set_arena_phase_visuals(phase: int) -> void:
	if arena_builder != null and arena_builder.has_method("set_phase_visuals"):
		arena_builder.call("set_phase_visuals", phase)


func _set_environment_phase(phase: int, instant: bool) -> void:
	if env_controller != null and env_controller.has_method("set_phase"):
		env_controller.call("set_phase", phase, instant)


func get_player() -> Node3D:
	return player


func get_boss() -> Node3D:
	return boss


func get_krampus() -> Node3D:
	return krampus


func get_arena() -> Node3D:
	return arena_builder


func get_environment_controller() -> Node3D:
	return env_controller


func get_vfx_manager() -> Node3D:
	return vfx_manager


func get_audio_manager() -> Node:
	return audio_manager


func get_camera_rig() -> Node3D:
	return camera_rig


func get_hud() -> CanvasLayer:
	return souls_hud


func get_practice_menu() -> CanvasLayer:
	return practice_menu
