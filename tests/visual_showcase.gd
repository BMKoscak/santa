extends SceneTree
## Windowed D3D12 Forward+ visual showcase capture script for
## "Saint Nicholas, Lord of Ash & Frost".
## Run WITHOUT --headless at 1600x900 so full lighting, PBR GLBs, shaders,
## bloom, volumetric fog, GPU particles, post-FX shockwaves, and HUD render.

const OUT_DIR := "C:/Users/kBen/.gemini/antigravity/brain/1b855c82-0151-4b08-a76b-edd31e202660"
const MAIN_SCENE_PATH := "res://scenes/main.tscn"

var main_node: Node3D
var player: Node3D
var boss: Node3D
var camera_rig: Node3D
var env_ctrl: Node3D
var vfx_mgr: Node3D
var arena: Node3D
var practice_menu: Node
var souls_hud: Node
var game_bus: Node

var failed := false


func _init() -> void:
	call_deferred("_run_showcase")


func _wait_frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _wait_physics_and_frames(frames: int) -> void:
	for i in range(frames):
		await physics_frame
		await process_frame


func _log(msg: String) -> void:
	print("[VISUAL_SHOWCASE] %s" % msg)


func _err(msg: String) -> void:
	printerr("[VISUAL_SHOWCASE][ERROR] %s" % msg)
	failed = true


func _capture(filename: String, settle_frames: int = 16) -> void:
	await _wait_frames(settle_frames)
	var vp := root.get_viewport()
	if vp == null:
		_err("Viewport is null for %s" % filename)
		return
	var tex := vp.get_texture()
	if tex == null:
		_err("Viewport texture is null for %s" % filename)
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		_err("Captured image is empty for %s" % filename)
		return
	var full_path := OUT_DIR.path_join(filename)
	var save_err := img.save_png(full_path)
	if save_err != OK:
		_err("Failed to save PNG %s (err=%d)" % [full_path, save_err])
		return
	# Basic sanity check: mean brightness not totally black
	var w := img.get_width()
	var h := img.get_height()
	var lum_sum := 0.0
	var samples := 0
	var step_x := maxi(1, w / 32)
	var step_y := maxi(1, h / 18)
	for y in range(0, h, step_y):
		for x in range(0, w, step_x):
			var c := img.get_pixel(x, y)
			lum_sum += c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			samples += 1
	var avg_lum := lum_sum / maxf(1.0, float(samples))
	_log("Saved %s (%dx%d, avg_lum=%.3f)" % [full_path, w, h, avg_lum])


func _find_refs() -> void:
	game_bus = root.get_node_or_null("GameBus")
	player = main_node.find_child("PlayerController", true, false) as Node3D
	if player == null:
		var players := get_nodes_in_group("player")
		if players.size() > 0:
			player = players[0] as Node3D
	boss = main_node.find_child("SantaBoss", true, false) as Node3D
	if boss == null:
		var bosses := get_nodes_in_group("boss")
		if bosses.size() > 0:
			boss = bosses[0] as Node3D
	camera_rig = main_node.find_child("CameraRig", true, false) as Node3D
	env_ctrl = main_node.find_child("EnvironmentController", true, false) as Node3D
	vfx_mgr = main_node.find_child("VfxManager", true, false) as Node3D
	arena = main_node.find_child("ArenaBuilder", true, false) as Node3D
	practice_menu = main_node.find_child("PracticeMenu", true, false)
	souls_hud = main_node.find_child("SoulsHud", true, false)

	_log("Refs: player=%s boss=%s cam=%s env=%s vfx=%s arena=%s ui=%s practice=%s bus=%s" % [
		str(player != null), str(boss != null), str(camera_rig != null),
		str(env_ctrl != null), str(vfx_mgr != null), str(arena != null),
		str(souls_hud != null), str(practice_menu != null), str(game_bus != null)
	])


func _place_player(pos: Vector3, yaw_deg: float) -> void:
	if player == null:
		return
	player.global_position = pos
	player.rotation = Vector3(0.0, deg_to_rad(yaw_deg), 0.0)
	if "velocity" in player:
		player.velocity = Vector3.ZERO


func _place_boss(pos: Vector3, yaw_deg: float) -> void:
	if boss == null:
		return
	boss.global_position = pos
	boss.rotation = Vector3(0.0, deg_to_rad(yaw_deg), 0.0)
	if "velocity" in boss:
		boss.velocity = Vector3.ZERO


func _set_camera_angles(yaw_deg: float, pitch_deg: float) -> void:
	if camera_rig == null:
		return
	if camera_rig.has_method("set_camera_angles"):
		camera_rig.set_camera_angles(deg_to_rad(yaw_deg), deg_to_rad(pitch_deg))


func _clear_transient_fx() -> void:
	if vfx_mgr and vfx_mgr.has_method("clear_all_vfx"):
		vfx_mgr.clear_all_vfx()
	if souls_hud and souls_hud.has_method("clear_banner"):
		souls_hud.clear_banner()
	Engine.time_scale = 1.0


func _aim_camera_at(target_world: Vector3) -> void:
	if camera_rig == null or player == null:
		return
	var origin := player.global_position + Vector3(0.0, 1.8, 0.0)
	var delta := target_world - origin
	var horiz := Vector2(delta.x, delta.z).length()
	var yaw := atan2(-delta.x, -delta.z)
	var pitch := atan2(delta.y, maxf(0.01, horiz))
	if camera_rig.has_method("set_camera_angles"):
		camera_rig.set_camera_angles(yaw, clampf(pitch, deg_to_rad(-28.0), deg_to_rad(25.0)))


func _run_showcase() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	Engine.time_scale = 1.0

	var packed := ResourceLoader.load(MAIN_SCENE_PATH) as PackedScene
	if packed == null:
		_err("Could not load %s" % MAIN_SCENE_PATH)
		quit(1)
		return

	main_node = packed.instantiate() as Node3D
	root.add_child(main_node)
	current_scene = main_node

	# Let initial SDFGI, SSR, TAA, volumetric god-rays, shaders, and particles converge.
	await _wait_physics_and_frames(42)
	_find_refs()

	if game_bus:
		game_bus.practice_god_mode = true
		game_bus.practice_infinite_stamina = true
		game_bus.practice_freeze_boss_ai = true

	# Release mouse capture so showcase runs cleanly in windowed mode.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# =========================================================================
	# SHOT 1: Hearth Bonfire courtyard & snowy gothic bridge -> glowing Fog Gate
	# =========================================================================
	_log("Staging Shot 1: 01_bonfire_bridge_aaa.png")
	_clear_transient_fx()
	if env_ctrl and env_ctrl.has_method("set_phase"):
		env_ctrl.set_phase(1, true)
	if arena and arena.has_method("set_phase_visuals"):
		arena.set_phase_visuals(1)
	if arena and arena.has_method("set_fog_gate_locked"):
		arena.set_fog_gate_locked(false)
	_place_player(Vector3(-0.75, 0.1, 53.8), -7.0)
	_set_camera_angles(-7.0, -5.0)
	if game_bus:
		game_bus.interact_prompt_changed.emit(true, "[E] Rest at Hearth Bonfire")
		game_bus.vfx_requested.emit("bonfire_kindle", Vector3(0.0, 0.5, 50.0), Vector3.UP, 0.85)
	await _capture("01_bonfire_bridge_aaa.png", 36)

	# =========================================================================
	# Enter Cathedral Boss Arena cleanly for Shots 2-6
	# =========================================================================
	if game_bus:
		game_bus.interact_prompt_changed.emit(false, "")
		game_bus.fog_gate_traversed.emit()
	await _wait_physics_and_frames(10)

	if boss and boss.has_method("activate_boss"):
		boss.activate_boss(player)
	if game_bus:
		game_bus.set_encounter_state("FIGHTING")
	if arena and arena.has_method("set_fog_gate_locked"):
		arena.set_fog_gate_locked(true)
	await _wait_physics_and_frames(10)
	_clear_transient_fx()

	# =========================================================================
	# SHOT 2: Third-person locked-on combat vs colossal Saint Nicholas (Phase 1)
	# =========================================================================
	_log("Staging Shot 2: 02_phase1_frost_combat_aaa.png")
	if boss and boss.has_method("force_phase"):
		boss.force_phase(1)
	if env_ctrl and env_ctrl.has_method("set_phase"):
		env_ctrl.set_phase(1, true)
	if arena and arena.has_method("set_phase_visuals"):
		arena.set_phase_visuals(1)
	_clear_transient_fx()
	if game_bus:
		game_bus.practice_freeze_boss_ai = true
		game_bus.boss_taunt.emit("Kneel, pilgrim. The hearth grows cold.", 1)
	_place_player(Vector3(-1.35, 0.1, 6.2), 11.0)
	_place_boss(Vector3(0.3, 0.0, -3.4), 174.0)
	if camera_rig and camera_rig.has_method("set_lock_target"):
		camera_rig.set_lock_target(boss)
	if game_bus:
		game_bus.lock_on_changed.emit(true, boss)
	_aim_camera_at(Vector3(0.3, 2.5, -3.4))
	# Warm up SDFGI/SSR/TAA/god-rays before spawning brief frost burst
	await _wait_physics_and_frames(32)
	if game_bus:
		game_bus.vfx_requested.emit("frost_nova", Vector3(0.3, 0.2, -3.4), Vector3.UP, 0.72)
	if boss and boss.has_method("trigger_attack_for_showcase"):
		boss.trigger_attack_for_showcase("glacial_sweep")
	await _wait_physics_and_frames(8)
	_place_player(Vector3(-1.35, 0.1, 6.2), 11.0)
	_place_boss(Vector3(0.3, 0.0, -3.4), 174.0)
	if boss and boss.has_method("get_max_hp") and game_bus:
		game_bus.boss_stats_updated.emit(boss.get_max_hp() * 0.88, boss.get_max_hp(), 42.0, 140.0, 1, false)
	await _capture("02_phase1_frost_combat_aaa.png", 6)

	# =========================================================================
	# SHOT 3: Dramatic Parry clash with micro-sparks, shockwave & weapon trail
	# =========================================================================
	_log("Staging Shot 3: 03_parry_shockwave_aaa.png")
	_clear_transient_fx()
	_place_player(Vector3(-0.75, 0.1, 2.2), 16.0)
	_place_boss(Vector3(0.4, 0.0, -1.7), 165.0)
	var clash_pos := Vector3(0.0, 1.95, 0.15)
	if player and player.has_method("force_state_for_test"):
		player.force_state_for_test("PARRY_GUARD")
	if player and player.has_method("set_visual_weapon_trail"):
		player.set_visual_weapon_trail(true, Color(1.0, 0.82, 0.35))
	if camera_rig and camera_rig.has_method("set_lock_target"):
		camera_rig.set_lock_target(boss)
	_set_camera_angles(24.0, -3.0)
	# Settle lighting/TAA before triggering peak clash sparks & shockwave
	await _wait_physics_and_frames(30)
	if game_bus:
		game_bus.player_parried.emit(clash_pos, true)
		game_bus.vfx_requested.emit("parry_flash", clash_pos, Vector3(0.0, 0.3, 1.0), 1.35)
		game_bus.vfx_requested.emit("heavy_spark", clash_pos, Vector3(1.0, 0.5, 0.4), 1.15)
		game_bus.boss_damaged.emit(0.0, 38.0, clash_pos, true)
		game_bus.boss_stats_updated.emit(boss.get_max_hp() * 0.82, boss.get_max_hp(), 88.0, 140.0, 1, false)
	if vfx_mgr and vfx_mgr.has_method("trigger_test_shockwave"):
		vfx_mgr.trigger_test_shockwave(clash_pos, 1.0)
	elif game_bus:
		game_bus.camera_juice_requested.emit(0.35, 0.0, 1.0, 0.9, clash_pos)
	Engine.time_scale = 1.0
	await _capture("03_parry_shockwave_aaa.png", 5)

	# =========================================================================
	# SHOT 4: Phase 2 Blazing Coal — furnace glow, ember storm & ground runes
	# =========================================================================
	_log("Staging Shot 4: 04_phase2_blazing_coal_aaa.png")
	_clear_transient_fx()
	if player and player.has_method("set_visual_weapon_trail"):
		player.set_visual_weapon_trail(true, Color(1.0, 0.52, 0.14))
	if boss and boss.has_method("force_phase"):
		boss.force_phase(2)
	if env_ctrl and env_ctrl.has_method("set_phase"):
		env_ctrl.set_phase(2, true)
	if arena and arena.has_method("set_phase_visuals"):
		arena.set_phase_visuals(2)
	_clear_transient_fx()
	_place_player(Vector3(-2.4, 0.1, 8.6), -14.0)
	_place_boss(Vector3(0.4, 0.0, -3.2), 166.0)
	if camera_rig and camera_rig.has_method("set_lock_target"):
		camera_rig.set_lock_target(boss)
	_aim_camera_at(Vector3(0.4, 2.4, -3.2))
	# Warm up SDFGI, SSR, TAA, sky, and ember storm before burst & telegraphs
	await _wait_physics_and_frames(34)
	if game_bus:
		game_bus.boss_taunt.emit("HO... HO... THE COAL STILL BURNS!", 2)
		game_bus.vfx_requested.emit("phase2_burst", Vector3(0.4, 0.8, -3.2), Vector3.UP, 1.0)
		game_bus.vfx_requested.emit("coal_explosion", Vector3(-3.6, 0.2, 1.4), Vector3.UP, 0.95)
		game_bus.vfx_requested.emit("coal_explosion", Vector3(4.2, 0.2, 0.8), Vector3.UP, 0.85)
		game_bus.vfx_requested.emit("flame_wave", Vector3(0.4, 1.0, -1.2), Vector3(0.0, 0.0, 1.0), 1.0)
		game_bus.telegraph_requested.emit("circle", Vector3(0.4, 0.06, -3.2), Vector3.FORWARD, 5.8, 0.0, 2.4, 2)
		game_bus.telegraph_requested.emit("circle", Vector3(-3.8, 0.06, 2.2), Vector3.FORWARD, 2.6, 0.0, 2.4, 2)
		game_bus.telegraph_requested.emit("circle", Vector3(4.2, 0.06, 1.8), Vector3.FORWARD, 2.6, 0.0, 2.4, 2)
		game_bus.telegraph_requested.emit("line", Vector3(0.4, 0.06, -3.2), Vector3(0.0, 0.0, 1.0), 2.2, 11.5, 2.4, 2)
		game_bus.boss_stats_updated.emit(boss.get_max_hp() * 0.58, boss.get_max_hp(), 64.0, 140.0, 2, false)
	await _capture("04_phase2_blazing_coal_aaa.png", 8)

	# =========================================================================
	# SHOT 5: Phase 3 "Naughty List Judgement" — crimson eclipse & lightning pillars
	# =========================================================================
	_log("Staging Shot 5: 05_phase3_judgement_aaa.png")
	_clear_transient_fx()
	if boss and boss.has_method("force_phase"):
		boss.force_phase(3)
	if env_ctrl and env_ctrl.has_method("set_phase"):
		env_ctrl.set_phase(3, true)
	if arena and arena.has_method("set_phase_visuals"):
		arena.set_phase_visuals(3)
	_clear_transient_fx()
	_place_player(Vector3(-3.2, 0.1, 10.6), -18.0)
	_place_boss(Vector3(0.0, 0.0, -3.8), 172.0)
	if camera_rig and camera_rig.has_method("set_lock_target"):
		camera_rig.set_lock_target(boss)
	_aim_camera_at(Vector3(0.0, 3.2, -3.8))
	await _wait_physics_and_frames(34)
	if game_bus:
		game_bus.boss_taunt.emit("JUDGEMENT UPON THE NAUGHTY!", 3)
		game_bus.vfx_requested.emit("phase3_eclipse", Vector3(0.0, 1.2, -3.8), Vector3.UP, 0.95)
		game_bus.vfx_requested.emit("sky_dive_impact", Vector3(0.0, 0.1, -0.6), Vector3.UP, 0.95)
		game_bus.vfx_requested.emit("judgement_pillar", Vector3(-6.2, 0.0, -1.8), Vector3.UP, 1.05)
		game_bus.vfx_requested.emit("judgement_pillar", Vector3(6.2, 0.0, -2.5), Vector3.UP, 1.05)
		game_bus.vfx_requested.emit("judgement_pillar", Vector3(-4.2, 0.0, -9.8), Vector3.UP, 1.15)
		game_bus.vfx_requested.emit("judgement_pillar", Vector3(5.0, 0.0, -9.0), Vector3.UP, 1.10)
		game_bus.vfx_requested.emit("judgement_pillar", Vector3(-9.2, 0.0, -5.0), Vector3.UP, 1.0)
		game_bus.telegraph_requested.emit("circle", Vector3(-6.2, 0.06, -1.8), Vector3.FORWARD, 2.4, 0.0, 2.6, 3)
		game_bus.telegraph_requested.emit("circle", Vector3(6.2, 0.06, -2.5), Vector3.FORWARD, 2.4, 0.0, 2.6, 3)
		game_bus.telegraph_requested.emit("ring", Vector3(0.0, 0.06, -3.8), Vector3.FORWARD, 8.2, 0.0, 2.6, 3)
		game_bus.boss_stats_updated.emit(boss.get_max_hp() * 0.24, boss.get_max_hp(), 110.0, 140.0, 3, false)
	await _capture("05_phase3_judgement_aaa.png", 7)

	# =========================================================================
	# SHOT 6: F1 Practice Menu open alongside visible 3D hitbox/hurtbox wireframes
	# =========================================================================
	_log("Staging Shot 6: 06_practice_menu_hitboxes_aaa.png")
	_clear_transient_fx()
	if env_ctrl and env_ctrl.has_method("set_phase"):
		env_ctrl.set_phase(1, true)
	if arena and arena.has_method("set_phase_visuals"):
		arena.set_phase_visuals(1)
	if boss and boss.has_method("force_phase"):
		boss.force_phase(1)
	_clear_transient_fx()
	_place_player(Vector3(-2.0, 0.1, 6.2), 4.0)
	_place_boss(Vector3(-1.2, 0.0, -3.2), 174.0)
	if camera_rig and camera_rig.has_method("set_lock_target"):
		camera_rig.set_lock_target(null)
	_set_camera_angles(-12.0, -5.0)
	if game_bus:
		game_bus.lock_on_changed.emit(false, null)
		game_bus.practice_show_hitboxes = true
		game_bus.practice_setting_changed.emit("show_hitboxes", true)
		game_bus.practice_god_mode = true
		game_bus.practice_infinite_stamina = true
		game_bus.practice_freeze_boss_ai = true
		game_bus.boss_stats_updated.emit(boss.get_max_hp(), boss.get_max_hp(), 0.0, 140.0, 1, false)
	if practice_menu and practice_menu.has_method("set_open"):
		practice_menu.set_open(true)
	await _capture("06_practice_menu_hitboxes_aaa.png", 34)

	Engine.time_scale = 1.0
	if failed:
		_err("Visual showcase finished with errors.")
		quit(1)
	else:
		_log("ALL 6 screenshots captured successfully!")
		quit(0)
