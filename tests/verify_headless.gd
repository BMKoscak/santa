extends SceneTree

# Headless verification suite for "Saint Nicholas, Lord of Ash & Frost"
# Run with:
#   Godot_v4.8-stable_win64.exe --headless --path . --script res://tests/verify_headless.gd

const EXPECTED_GLBS := [
	"res://assets/models/santa_boss.glb",
	"res://assets/models/santa_halberd.glb",
	"res://assets/models/player_knight.glb",
	"res://assets/models/player_greatsword.glb",
	"res://assets/models/sleigh_throne.glb",
	"res://assets/models/gothic_brazier.glb",
	"res://assets/models/cathedral_gargoyle.glb",
	"res://assets/models/coiled_hearth_sword.glb",
	"res://assets/models/krampus_boss.glb",
	"res://assets/models/krampus_helper.glb",
	"res://assets/models/krampus_chain_hook.glb",
	"res://assets/models/helper_birch_cleaver.glb",
	"res://assets/models/binding_shackle_pillar.glb",
]

const REQUIRED_SYSTEMS := [
	"ArenaBuilder",
	"EnvironmentController",
	"VfxManager",
	"AudioManager",
	"PlayerController",
	"CameraRig",
	"SantaBoss",
	"KrampusBoss",
	"SoulsHud",
	"PracticeMenu",
	"PauseMenu",
]

var _passed: int = 0
var _failed: int = 0
var _warned: int = 0
var _failures: Array[String] = []
var _game_bus: Node = null
var _combat_types: Script = null
var _main_scene: Node = null
var _running: bool = false


func _initialize() -> void:
	call_deferred("_run_all")


func _pass(label: String, detail: String = "") -> void:
	_passed += 1
	if detail.is_empty():
		print("[PASS] %s" % label)
	else:
		print("[PASS] %s -- %s" % [label, detail])


func _fail(label: String, detail: String = "") -> void:
	_failed += 1
	var msg := "%s: %s" % [label, detail] if not detail.is_empty() else label
	_failures.append(msg)
	printerr("[FAIL] %s" % msg)


func _warn(label: String, detail: String = "") -> void:
	_warned += 1
	if detail.is_empty():
		print("[WARN] %s" % label)
	else:
		print("[WARN] %s -- %s" % [label, detail])


func _check(cond: bool, label: String, detail: String = "") -> bool:
	if cond:
		_pass(label, detail)
	else:
		_fail(label, detail)
	return cond


func _await_frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _await_real_seconds(seconds: float) -> void:
	var start_us := Time.get_ticks_usec()
	var target_us := int(seconds * 1_000_000.0)
	var max_frames := 10000
	var frames := 0
	while Time.get_ticks_usec() - start_us < target_us and frames < max_frames:
		await process_frame
		frames += 1


func _await_until(pred: Callable, timeout_sec: float, poll_frames: int = 1) -> bool:
	var start_us := Time.get_ticks_usec()
	var target_us := int(timeout_sec * 1_000_000.0)
	while true:
		if pred.call():
			return true
		if Time.get_ticks_usec() - start_us >= target_us:
			return pred.call()
		await _await_frames(poll_frames)
	return false


func _make_hit(
	damage: float,
	posture_damage: float,
	hit_pos: Vector3,
	hit_dir: Vector3,
	attacker: Node3D = null,
	can_be_parried: bool = true,
	is_heavy: bool = false,
	is_riposte: bool = false,
	element: String = "physical"
) -> Dictionary:
	if _combat_types != null and _combat_types.has_method("make_hit"):
		return _combat_types.call("make_hit", damage, posture_damage, hit_pos, hit_dir, attacker, can_be_parried, is_heavy, is_riposte, element)
	return {
		"damage": damage,
		"posture_damage": posture_damage,
		"hit_pos": hit_pos,
		"hit_dir": hit_dir,
		"attacker": attacker,
		"can_be_parried": can_be_parried,
		"is_heavy": is_heavy,
		"is_riposte": is_riposte,
		"element": element,
	}


func _find_system(node_name: String, class_hint: String = "") -> Node:
	if _main_scene == null:
		return null
	var n := _main_scene.find_child(node_name, true, false)
	if n != null:
		return n
	for child in _main_scene.get_children():
		if child.name == node_name:
			return child
		if not class_hint.is_empty():
			var scr: Script = child.get_script()
			if scr != null and scr.resource_path.to_lower().ends_with(class_hint.to_lower()):
				return child
	return null


func _run_all() -> void:
	if _running:
		return
	_running = true
	print("=== VERIFY HEADLESS START ===")

	_check_project_config()
	_check_glb_models()

	_game_bus = root.get_node_or_null("GameBus")
	_check(_game_bus != null, "GameBus autoload present")

	if ResourceLoader.exists("res://scripts/core/combat_types.gd"):
		_combat_types = load("res://scripts/core/combat_types.gd")
		_check(_combat_types != null, "CombatTypes script loaded")
	else:
		_fail("CombatTypes script missing", "res://scripts/core/combat_types.gd")

	var main_packed: PackedScene = load("res://scenes/main.tscn")
	if not _check(main_packed != null, "Load res://scenes/main.tscn"):
		_finish()
		return

	_main_scene = main_packed.instantiate()
	if not _check(_main_scene != null, "Instantiate main.tscn"):
		_finish()
		return

	root.add_child(_main_scene)
	await _await_frames(8)

	_check_systems()
	_check_aaa_assets()
	_check_audio()
	await _check_encounter_flow()
	await _check_player_combat()
	await _check_boss_and_arena()
	await _check_act_two_krampus()

	# Clean state before exiting
	Engine.time_scale = 1.0
	if _game_bus != null:
		_game_bus.set("practice_god_mode", false)
		_game_bus.set("practice_infinite_stamina", false)
		_game_bus.set("practice_freeze_boss_ai", false)
		_game_bus.set("practice_show_hitboxes", false)

	_finish()


func _check_project_config() -> void:
	var main_scene_setting := str(ProjectSettings.get_setting("application/run/main_scene", ""))
	_check(main_scene_setting == "res://scenes/main.tscn", "project.godot main_scene", main_scene_setting)


func _check_glb_models() -> void:
	print("--- 1. GLB Models Check ---")
	for path in EXPECTED_GLBS:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var f := FileAccess.open(abs_path, FileAccess.READ)
			if f == null:
				_fail("GLB readable: " + path, "cannot open file")
				continue
			var byte_len := f.get_length()
			var magic := f.get_buffer(4).get_string_from_ascii()
			f.close()
			if magic != "glTF" or byte_len < 1024:
				_fail("GLB header valid: " + path, "magic=%s bytes=%d" % [magic, byte_len])
				continue
			var res := ResourceLoader.load(path)
			if res is PackedScene:
				_pass("GLB imported cleanly: " + path, "%d bytes (PackedScene)" % byte_len)
			else:
				_fail("GLB import failed: " + path, "ResourceLoader returned %s" % str(res))
		else:
			_warn("GLB absent (procedural fallback expected): " + path)


func _check_systems() -> void:
	print("--- 2. Core Systems Presence ---")
	var script_hints := {
		"ArenaBuilder": "arena_builder.gd",
		"EnvironmentController": "environment_controller.gd",
		"VfxManager": "vfx_manager.gd",
		"AudioManager": "audio_manager.gd",
		"PlayerController": "player_controller.gd",
		"CameraRig": "camera_rig.gd",
		"SantaBoss": "santa_boss.gd",
		"SoulsHud": "souls_hud.gd",
		"PracticeMenu": "practice_menu.gd",
	}
	for sys_name in REQUIRED_SYSTEMS:
		var node := _find_system(sys_name, script_hints.get(sys_name, ""))
		_check(node != null, "System present: " + sys_name, str(node.get_path()) if node != null else "MISSING")

	# Verify player & boss visual pivot contracts
	var player := _find_system("PlayerController", "player_controller.gd")
	if player != null:
		for pivot in ["BodyPivot", "TorsoPivot", "HeadPivot", "RightArmPivot", "LeftArmPivot", "WeaponSocket", "WeaponTip", "CloakPivot", "WinterCloak"]:
			_check(player.find_child(pivot, true, false) != null, "Player pivot: " + pivot)

	var boss := _find_system("SantaBoss", "santa_boss.gd")
	if boss != null:
		for pivot in ["BodyPivot", "TorsoPivot", "HeadPivot", "RightArmPivot", "LeftArmPivot", "WeaponSocket", "WeaponTip", "FurnaceMantleSocket", "CrownSocket", "LanternPivot"]:
			_check(boss.find_child(pivot, true, false) != null, "Boss pivot: " + pivot)


func _check_aaa_assets() -> void:
	print("--- 2b. AAA Shaders & Assets Check ---")
	for sh in [
		"res://shaders/night_aurora_sky.gdshader",
		"res://shaders/volumetric_fire.gdshader",
		"res://shaders/judgement_lightning.gdshader",
		"res://shaders/frost_ash_surface.gdshader",
		"res://shaders/post_fx_impact.gdshader",
		"res://shaders/fur_shell.gdshader",
		"res://shaders/beard_strand.gdshader",
		"res://shaders/telegraph_glint.gdshader",
	]:
		_check(ResourceLoader.exists(sh), "Shader exists: " + sh)

	var vfx := _find_system("VfxManager", "vfx_manager.gd")
	if vfx != null:
		_check(vfx.has_method("clear_all_vfx"), "VfxManager exposes clear_all_vfx()")
		if vfx.has_method("clear_all_vfx"):
			# Spawn a VFX burst then clear immediately to exercise weakref cleanup safety
			_game_bus.emit_signal("vfx_requested", "parry_flash", Vector3(0, 1.5, 0), Vector3(0, 0, 1), 1.0)
			_game_bus.emit_signal("vfx_requested", "judgement_pillar", Vector3(2, 0, 0), Vector3(0, 1, 0), 1.0)
			vfx.call("clear_all_vfx")
			_pass("VfxManager.clear_all_vfx() executes cleanly")

	var hud := _find_system("SoulsHud", "souls_hud.gd")
	if hud != null:
		_check(hud.has_method("clear_banner"), "SoulsHud exposes clear_banner()")
		if hud.has_method("clear_banner"):
			hud.call("clear_banner")
			_pass("SoulsHud.clear_banner() executes cleanly")
		_check(hud.has_method("show_title_overlay"), "SoulsHud exposes show_title_overlay()")
		_check(hud.has_method("dismiss_title_overlay"), "SoulsHud exposes dismiss_title_overlay()")
		_check(hud.has_method("set_his_list_open"), "SoulsHud exposes set_his_list_open()")
		if hud.has_method("show_title_overlay") and hud.has_method("dismiss_title_overlay"):
			hud.call("show_title_overlay")
			hud.call("dismiss_title_overlay")
			_pass("SoulsHud title overlay toggle executes cleanly")
		if hud.has_method("set_his_list_open"):
			hud.call("set_his_list_open", true)
			hud.call("set_his_list_open", false)
			_pass("SoulsHud His List ledger toggle executes cleanly")

	# Exercise new Longest Night VFX IDs
	if vfx != null:
		for vid in ["parry_star_glint", "perilous_cross_glint", "beard_sever", "ice_geyser"]:
			_game_bus.emit_signal("vfx_requested", vid, Vector3(0, 1.8, -10), Vector3(0, 0, 1), 1.0)
		if vfx.has_method("clear_all_vfx"):
			vfx.call("clear_all_vfx")
		_pass("Longest Night VFX IDs dispatched cleanly")

	# Verify footprint texture bound on arena floor shader material
	var arena := _find_system("ArenaBuilder", "arena_builder.gd")
	var found_footprint_tex := false
	if arena != null:
		for mi in arena.find_children("*", "MeshInstance3D", true, false):
			var mesh_node := mi as MeshInstance3D
			var mat: Material = mesh_node.material_override
			if mat == null and mesh_node.mesh != null and mesh_node.mesh.get_surface_count() > 0:
				mat = mesh_node.get_active_material(0)
			if mat is ShaderMaterial:
				var smat := mat as ShaderMaterial
				var sh := smat.shader
				if sh != null and sh.resource_path.ends_with("frost_ash_surface.gdshader"):
					var has_fp := float(smat.get_shader_parameter("has_footprint_tex"))
					var fp_tex = smat.get_shader_parameter("snow_footprint_tex")
					if has_fp >= 0.5 and fp_tex is Texture2D:
						found_footprint_tex = true
						break
	_check(found_footprint_tex, "Arena floor binds snow_footprint_tex (has_footprint_tex=1)")

	# Verify Santa beard severing API
	var mf: Script = load("res://scripts/visuals/model_factory.gd")
	var boss := _find_system("SantaBoss", "santa_boss.gd") as Node3D
	if mf != null and boss != null:
		var vis := boss.find_child("VisualRoot", true, false) as Node3D
		if vis == null:
			for c in boss.get_children():
				if c is Node3D and c.find_child("BeardMultiMesh", true, false) != null:
					vis = c as Node3D
					break
		if vis == null:
			vis = boss
		var has_beard_mm := boss.find_child("BeardMultiMesh", true, false) != null
		_check(has_beard_mm, "SantaBoss has BeardMultiMesh (420 sliceable strands)")
		if mf.has_method("sever_santa_beard_locks"):
			var cut_count := int(mf.call("sever_santa_beard_locks", vis, boss.global_position + Vector3(0, 2.7, 0.5), 10))
			_check(cut_count > 0, "ModelFactory.sever_santa_beard_locks() cuts locks", "cut=%d" % cut_count)
			if mf.has_method("get_severed_beard_count"):
				var total_cut := int(mf.call("get_severed_beard_count", vis))
				_check(total_cut >= cut_count, "ModelFactory.get_severed_beard_count() tracks cuts", "total=%d" % total_cut)
			if mf.has_method("reset_santa_beard"):
				mf.call("reset_santa_beard", vis)
				if mf.has_method("get_severed_beard_count"):
					_check(int(mf.call("get_severed_beard_count", vis)) == 0, "ModelFactory.reset_santa_beard() resets count to 0")

	# Verify SantaBoss His List 24-habit report contract
	if boss != null:
		if _check(boss.has_method("get_naughty_list_report"), "SantaBoss exposes get_naughty_list_report()"):
			var report: Dictionary = boss.call("get_naughty_list_report")
			var has_keys := report.has("entries") and report.has("habit_count") and report.has("beard_locks_cut") and report.has("verdict") and report.has("gift_name") and report.has("gift_desc")
			_check(has_keys, "get_naughty_list_report() has all required keys", str(report.keys()))

	var char_tex_dir := ProjectSettings.globalize_path("res://assets/textures/characters/")
	if DirAccess.dir_exists_absolute(char_tex_dir):
		var files := DirAccess.get_files_at(char_tex_dir)
		_check(files.size() >= 15, "Character PBR textures generated", "files=%d" % files.size())
	else:
		_warn("assets/textures/characters/ missing")

	var world_pbr_dir := ProjectSettings.globalize_path("res://assets/pbr/world/")
	if DirAccess.dir_exists_absolute(world_pbr_dir):
		var dirs := DirAccess.get_directories_at(world_pbr_dir)
		var fcount := DirAccess.get_files_at(world_pbr_dir).size()
		_check(dirs.size() >= 1 or fcount >= 4, "World PBR assets present", "dirs=%d files=%d" % [dirs.size(), fcount])
	else:
		_warn("assets/pbr/world/ missing")

	var props_dir := ProjectSettings.globalize_path("res://assets/props/")
	if DirAccess.dir_exists_absolute(props_dir):
		var pdirs := DirAccess.get_directories_at(props_dir)
		var pfiles := DirAccess.get_files_at(props_dir).size()
		_check(pdirs.size() >= 1 or pfiles >= 1, "Props assets present", "dirs=%d files=%d" % [pdirs.size(), pfiles])
	else:
		_warn("assets/props/ missing")

	# Verify EnvironmentController dawn & phase reset API
	var env := _find_system("EnvironmentController", "environment_controller.gd")
	if env != null and _check(env.has_method("set_dawn"), "EnvironmentController exposes set_dawn()"):
		env.call("set_dawn", true)
		env.call("set_phase", 1, true)
		_pass("EnvironmentController set_dawn(true) and set_phase(1, true) execute cleanly")

	# Verify upgraded CutsceneDirector API (Bezier via, roll, shake, flash, speaker)
	var cutscenes := _find_system("Cutscenes", "cutscenes.gd")
	if cutscenes != null and _check(cutscenes.has_method("get_director"), "Cutscenes exposes get_director()"):
		var dir: Node = cutscenes.call("get_director")
		if _check(dir != null and dir.has_method("shake") and dir.has_method("flash"), "CutsceneDirector exposes shake() & flash()"):
			dir.call("play", [
				{"dur": 0.4, "from": Vector3(0, 3, 10), "via": Vector3(3, 4, 8), "to": Vector3(0, 3, 6),
					"look": Vector3(0, 1, 0), "roll": -3.0, "roll_to": 0.0, "ease": "ease_out"}
			], Callable())
			dir.call("say", "Test line", 0.3, "SAINT NICHOLAS")
			dir.call("shake", 0.4)
			dir.call("flash", Color(1, 0.9, 0.7, 0.4), 0.15)
			dir.call("stop", false)
			_pass("CutsceneDirector curved shot, shake, flash, speaker, stop executed cleanly")


func _check_audio() -> void:
	print("--- 3. Audio Verification ---")
	var audio := _find_system("AudioManager", "audio_manager.gd")
	if not _check(audio != null, "AudioManager node"):
		return
	var valid_audio := bool(audio.call("has_valid_audio")) if audio.has_method("has_valid_audio") else false
	var sfx_count := int(audio.call("get_sfx_count")) if audio.has_method("get_sfx_count") else 0
	_check(valid_audio, "AudioManager.has_valid_audio()")
	_check(sfx_count >= 25, "AudioManager.get_sfx_count() >= 25", "count=%d" % sfx_count)

	var conductor := audio.find_child("MusicConductor", true, false)
	if conductor == null:
		for child in audio.get_children():
			if child.has_method("has_valid_streams"):
				conductor = child
				break
	if _check(conductor != null, "MusicConductor present"):
		var valid_streams := bool(conductor.call("has_valid_streams")) if conductor.has_method("has_valid_streams") else false
		_check(valid_streams, "MusicConductor.has_valid_streams()")


func _check_encounter_flow() -> void:
	print("--- 4. Encounter Flow (Bonfire -> Fog Gate -> BOSS_INTRO -> FIGHTING) ---")
	if _game_bus == null:
		_fail("Encounter flow skipped", "GameBus missing")
		return

	_check(str(_game_bus.get("encounter_state")) == "BONFIRE", "Initial encounter state == BONFIRE", str(_game_bus.get("encounter_state")))

	var banner_seen := {"bonfire": false, "boss_intro": false}
	var on_banner := func(btype: String, _title: String, _sub: String):
		if banner_seen.has(btype):
			banner_seen[btype] = true
	_game_bus.connect("banner_requested", on_banner)

	_game_bus.emit_signal("bonfire_rested")
	await _await_frames(4)
	_check(banner_seen["bonfire"], "bonfire_rested emits bonfire banner")
	_check(str(_game_bus.get("encounter_state")) == "BONFIRE", "State remains BONFIRE after resting")

	_game_bus.emit_signal("fog_gate_traversed")
	await _await_frames(4)
	var after_fog := str(_game_bus.get("encounter_state"))
	_check(after_fog == "BOSS_INTRO" or after_fog == "FIGHTING", "fog_gate_traversed enters BOSS_INTRO", after_fog)
	_check(banner_seen["boss_intro"], "fog_gate_traversed emits boss_intro banner")

	var player := _find_system("PlayerController", "player_controller.gd") as Node3D
	if player != null:
		_check(player.global_position.z <= 23.1, "Player moved inside arena after fog gate", "z=%.2f" % player.global_position.z)

	var reached_fighting := await _await_until(func(): return str(_game_bus.get("encounter_state")) == "FIGHTING", 2.8, 2)
	_check(reached_fighting, "Encounter transitions to FIGHTING after intro timer", str(_game_bus.get("encounter_state")))

	_game_bus.disconnect("banner_requested", on_banner)


func _check_player_combat() -> void:
	print("--- 5. Player Combat Contract ---")
	var player := _find_system("PlayerController", "player_controller.gd") as Node3D
	var boss := _find_system("SantaBoss", "santa_boss.gd") as Node3D
	if not _check(player != null and boss != null, "Player & Boss present for combat tests"):
		return

	# Freeze boss AI so tests are deterministic
	_game_bus.set("practice_freeze_boss_ai", true)
	_game_bus.set("practice_god_mode", false)
	_game_bus.set("practice_infinite_stamina", false)
	if player.has_method("refill_all"):
		player.call("refill_all")
	await _await_frames(3)

	# 5a. Dodge roll i-frames
	if player.has_method("force_state_for_test"):
		player.call("force_state_for_test", "DODGE_ROLL")
	else:
		Input.action_press("dodge")
		await _await_frames(2)
		Input.action_release("dodge")
	await _await_real_seconds(0.11)
	var dodge_hit := _make_hit(35.0, 10.0, player.global_position, Vector3(0, 0, 1), boss, true, false, false, "physical")
	var dodge_res: Dictionary = player.call("take_hit", dodge_hit)
	_check(str(dodge_res.get("result", "")) == "dodged", "Dodge roll i-frames return 'dodged'", str(dodge_res))
	_check(float(dodge_res.get("damage_taken", -1.0)) == 0.0, "Dodge roll takes 0 damage", str(dodge_res))

	# 5b. Parry window (0.22s)
	if player.has_method("refill_all"):
		player.call("refill_all")
	if player.has_method("force_state_for_test"):
		player.call("force_state_for_test", "LOCOMOTION")
	await _await_frames(3)

	var parry_fired := {"ok": false}
	var on_parry := func(_pos: Vector3, _perfect: bool):
		parry_fired["ok"] = true
	_game_bus.connect("player_parried", on_parry)

	if player.has_method("force_state_for_test"):
		player.call("force_state_for_test", "PARRY_GUARD")
	else:
		Input.action_press("parry_guard")
		await _await_frames(2)
		Input.action_release("parry_guard")
	await _await_frames(1)

	var parry_hit := _make_hit(40.0, 15.0, player.global_position, Vector3(0, 0, 1), boss, true, false, false, "physical")
	var parry_res: Dictionary = player.call("take_hit", parry_hit)
	await _await_frames(2)
	_check(str(parry_res.get("result", "")) == "parried", "Parry window returns 'parried'", str(parry_res))
	_check(parry_fired["ok"], "Parry emits GameBus.player_parried")
	_game_bus.disconnect("player_parried", on_parry)

	# 5c. Hitstop safety: Engine.time_scale must return to 1.0
	_game_bus.emit_signal("camera_juice_requested", 0.7, 0.14, 0.9, 0.7, player.global_position)
	await _await_frames(1)
	var during_ts := Engine.time_scale
	await _await_real_seconds(0.32)
	await _await_frames(3)
	_check(is_equal_approx(Engine.time_scale, 1.0), "Hitstop restores Engine.time_scale to 1.0", "during=%.3f after=%.3f" % [during_ts, Engine.time_scale])

	# 5d. Light / Heavy / Weapon Art & Hearth Flask heal logic
	if player.has_method("force_state_for_test"):
		player.call("force_state_for_test", "LOCOMOTION")
	if player.has_method("refill_all"):
		player.call("refill_all")
	await _await_frames(3)

	var last_stats := {"hp": -1.0, "max_hp": -1.0, "stamina": -1.0, "focus": -1.0, "flasks": -1}
	var on_stats := func(hp: float, max_hp: float, stamina: float, _max_stam: float, focus: float, _max_foc: float, flasks: int, _max_fl: int):
		last_stats["hp"] = hp
		last_stats["max_hp"] = max_hp
		last_stats["stamina"] = stamina
		last_stats["focus"] = focus
		last_stats["flasks"] = flasks
	_game_bus.connect("player_stats_updated", on_stats)

	# Damage player down to test flask heal
	var hurt_res: Dictionary = player.call("take_hit", _make_hit(45.0, 10.0, player.global_position, Vector3(0, 0, 1), boss, false, false, false, "physical"))
	await _await_frames(3)
	var hp_after_hit := float(last_stats["hp"])
	_check(str(hurt_res.get("result", "")) == "hit", "Unparryable hit lands on LOCOMOTION player", str(hurt_res))

	# Wait out any hitstun
	await _await_real_seconds(0.45)
	if player.has_method("force_state_for_test"):
		player.call("force_state_for_test", "LOCOMOTION")
	await _await_frames(2)

	var flasks_before := int(last_stats["flasks"])
	Input.action_press("heal_flask")
	await _await_frames(2)
	Input.action_release("heal_flask")
	await _await_real_seconds(0.75)
	await _await_frames(4)
	_check(float(last_stats["hp"]) > hp_after_hit, "Hearth Flask restores HP", "before=%.1f after=%.1f" % [hp_after_hit, float(last_stats["hp"])])
	_check(int(last_stats["flasks"]) < flasks_before or flasks_before == -1, "Hearth Flask decrements count", "before=%d after=%d" % [flasks_before, int(last_stats["flasks"])])

	# Wait out flask recovery
	await _await_real_seconds(0.4)
	if player.has_method("refill_all"):
		player.call("refill_all")
	if player.has_method("force_state_for_test"):
		player.call("force_state_for_test", "LOCOMOTION")
	await _await_frames(2)

	# Light attack state check
	Input.action_press("light_attack")
	await _await_frames(3)
	Input.action_release("light_attack")
	var light_state := str(player.call("get_state_name")) if player.has_method("get_state_name") else ""
	_check(light_state.contains("LIGHT") or light_state.contains("ATTACK") or light_state.contains("RIPOSTE"), "Light attack enters attack state", "state=%s" % light_state)

	# Heavy attack check
	if player.has_method("force_state_for_test"):
		player.call("force_state_for_test", "LOCOMOTION")
	await _await_frames(2)
	Input.action_press("heavy_attack")
	await _await_frames(3)
	Input.action_release("heavy_attack")
	var heavy_state := str(player.call("get_state_name")) if player.has_method("get_state_name") else ""
	_check(heavy_state.contains("HEAVY"), "Heavy attack enters heavy state", "state=%s" % heavy_state)

	# Weapon art check
	if player.has_method("refill_all"):
		player.call("refill_all")
	if player.has_method("force_state_for_test"):
		player.call("force_state_for_test", "LOCOMOTION")
	await _await_frames(2)
	Input.action_press("weapon_art")
	await _await_frames(3)
	Input.action_release("weapon_art")
	var wa_state := str(player.call("get_state_name")) if player.has_method("get_state_name") else ""
	_check(wa_state.contains("WEAPON") or wa_state.contains("ART") or wa_state.contains("CLEAVE"), "Weapon Art enters weapon art state", "state=%s" % wa_state)

	_game_bus.disconnect("player_stats_updated", on_stats)


func _check_boss_and_arena() -> void:
	print("--- 6. Boss 3-Phase, Riposte, Pillars, Practice Menu & Victory ---")
	var boss := _find_system("SantaBoss", "santa_boss.gd") as Node3D
	var player := _find_system("PlayerController", "player_controller.gd") as Node3D
	if not _check(boss != null and player != null, "Boss & Player available"):
		return

	_game_bus.set("practice_freeze_boss_ai", true)
	_game_bus.set("practice_god_mode", true)

	# Ensure active Phase 1
	_game_bus.emit_signal("practice_command_requested", "force_phase_1")
	await _await_real_seconds(0.25)
	await _await_frames(4)
	_check(int(boss.call("get_phase")) == 1, "Boss starts/resets in Phase 1", "phase=%d" % int(boss.call("get_phase")))

	var max_hp := float(boss.call("get_max_hp"))
	# Drive HP across 65% threshold
	var hp_p1 := float(boss.call("get_hp"))
	var dmg_to_p2 := maxf(10.0, hp_p1 - max_hp * 0.60)
	boss.call("take_hit", _make_hit(dmg_to_p2, 20.0, boss.global_position, Vector3(0, 0, -1), player, false, true, false, "physical"))
	await _await_frames(4)
	var entered_p2 := await _await_until(func(): return int(boss.call("get_phase")) == 2, 1.5, 1)
	_check(entered_p2, "Driving HP across 65% triggers Phase 2", "phase=%d hp=%.1f/%.1f" % [int(boss.call("get_phase")), float(boss.call("get_hp")), max_hp])

	# Wait out any transition invulnerability (up to 2.5s) then drive across 30%
	await _await_real_seconds(2.2)
	var hp_p2 := float(boss.call("get_hp"))
	var dmg_to_p3 := maxf(10.0, hp_p2 - max_hp * 0.24)
	boss.call("take_hit", _make_hit(dmg_to_p3, 20.0, boss.global_position, Vector3(0, 0, -1), player, false, true, false, "physical"))
	await _await_frames(4)
	var entered_p3 := await _await_until(func(): return int(boss.call("get_phase")) == 3, 1.5, 1)
	if not entered_p3:
		# Retry once in case transition invulnerability ran slightly longer than 2.2s
		await _await_real_seconds(1.2)
		hp_p2 = float(boss.call("get_hp"))
		dmg_to_p3 = maxf(10.0, hp_p2 - max_hp * 0.24)
		boss.call("take_hit", _make_hit(dmg_to_p3, 20.0, boss.global_position, Vector3(0, 0, -1), player, false, true, false, "physical"))
		entered_p3 = await _await_until(func(): return int(boss.call("get_phase")) == 3, 1.5, 1)
	_check(entered_p3, "Driving HP across 30% triggers Phase 3", "phase=%d hp=%.1f/%.1f" % [int(boss.call("get_phase")), float(boss.call("get_hp")), max_hp])

	# Wait out Phase 3 transition invulnerability
	await _await_real_seconds(2.6)

	# Posture break & riposte
	boss.call("force_posture_break")
	await _await_frames(4)
	var can_riposte := bool(boss.call("can_be_riposted"))
	_check(can_riposte, "Posture break sets boss.can_be_riposted() == true")

	var hp_before_riposte := float(boss.call("get_hp"))
	boss.call("execute_riposte", 360.0)
	await _await_frames(4)
	var hp_after_riposte := float(boss.call("get_hp"))
	var posture_after_riposte := float(boss.call("get_posture"))
	_check(hp_after_riposte < hp_before_riposte, "Riposte deals critical damage", "before=%.1f after=%.1f" % [hp_before_riposte, hp_after_riposte])
	_check(posture_after_riposte <= 1.0, "Riposte resets boss posture", "posture=%.1f" % posture_after_riposte)

	# Destructible pillar shatters on heavy hit
	var pillars := get_nodes_in_group("destructible_pillar")
	if _check(pillars.size() > 0, "Destructible pillars present", "count=%d" % pillars.size()):
		var pillar := pillars[0] as Node3D
		var p_hit := _make_hit(100.0, 40.0, pillar.global_position, Vector3(0, 0, -1), player, false, true, false, "physical")
		pillar.call("take_hit", p_hit)
		await _await_frames(4)
		var shattered := false
		if pillar.has_method("is_destroyed"):
			shattered = bool(pillar.call("is_destroyed"))
		elif pillar.has_method("is_shattered"):
			shattered = bool(pillar.call("is_shattered"))
		elif pillar is StaticBody3D:
			shattered = (pillar as StaticBody3D).collision_layer == 0
		_check(shattered, "Destructible pillar shatters on heavy hit", str(pillar.name))

	# Practice Menu commands
	var practice_menu := _find_system("PracticeMenu", "practice_menu.gd")
	_check(practice_menu != null and practice_menu.has_method("set_open"), "PracticeMenu exposes set_open()")
	_game_bus.set("practice_show_hitboxes", true)
	_game_bus.emit_signal("practice_setting_changed", "show_hitboxes", true)
	await _await_frames(4)
	_check(bool(_game_bus.get("practice_show_hitboxes")) == true, "practice_show_hitboxes flag enabled")
	var hitbox_nodes := get_nodes_in_group("hitbox_debug")
	_check(hitbox_nodes.size() > 0, "hitbox_debug group populated", "count=%d" % hitbox_nodes.size())
	_game_bus.set("practice_show_hitboxes", false)
	_game_bus.emit_signal("practice_setting_changed", "show_hitboxes", false)
	await _await_frames(2)

	_game_bus.emit_signal("practice_command_requested", "heal_full")
	await _await_frames(2)
	_pass("Practice command heal_full dispatched cleanly")

	_game_bus.emit_signal("practice_command_requested", "force_phase_2")
	await _await_real_seconds(0.3)
	await _await_frames(4)
	_check(int(boss.call("get_phase")) == 2, "Practice command force_phase_2 sets Phase 2", "phase=%d" % int(boss.call("get_phase")))

	_game_bus.emit_signal("practice_command_requested", "break_boss_posture")
	await _await_frames(4)
	_check(bool(boss.call("can_be_riposted")), "Practice command break_boss_posture makes boss ripostable")

	_game_bus.emit_signal("practice_command_requested", "reset_fight")
	await _await_frames(6)
	_check(int(boss.call("get_phase")) == 1, "Practice command reset_fight resets boss to Phase 1", "phase=%d" % int(boss.call("get_phase")))
	_check(is_equal_approx(float(boss.call("get_hp")), max_hp), "Practice command reset_fight restores boss HP", "hp=%.1f/%.1f" % [float(boss.call("get_hp")), max_hp])

	# Drive boss HP to 0 -> BOSS_DEFEATED
	_game_bus.emit_signal("fog_gate_traversed")
	await _await_real_seconds(2.0)
	# Drive through phases cleanly to ensure no invuln blocks death
	boss.call("force_phase", 3)
	await _await_real_seconds(2.6)
	var remaining := float(boss.call("get_hp"))
	boss.call("take_hit", _make_hit(remaining + 500.0, 200.0, boss.global_position, Vector3(0, 0, -1), player, false, true, true, "physical"))
	var defeated := await _await_until(func(): return str(_game_bus.get("encounter_state")) == "BOSS_DEFEATED", 2.0, 2)
	if not defeated:
		await _await_real_seconds(1.5)
		remaining = float(boss.call("get_hp"))
		boss.call("take_hit", _make_hit(remaining + 500.0, 200.0, boss.global_position, Vector3(0, 0, -1), player, false, true, true, "physical"))
		defeated = await _await_until(func(): return str(_game_bus.get("encounter_state")) == "BOSS_DEFEATED", 2.0, 2)
	_check(defeated, "Driving boss HP to 0 triggers BOSS_DEFEATED", "state=%s hp=%.1f" % [str(_game_bus.get("encounter_state")), float(boss.call("get_hp"))])


func _check_act_two_krampus() -> void:
	print("--- 7. Act II: Krampus, Chained Nicholas & Watching Helpers ---")
	for v_id: String in [
		"krampus_usurp_1",
		"krampus_usurp_2",
		"krampus_helpers_taunt",
		"krampus_spectate_order",
		"krampus_enrage",
		"krampus_death",
		"santa_chained",
		"santa_freed_dawn",
	]:
		var vp := "res://assets/audio/voice/" + v_id + ".ogg"
		_check(ResourceLoader.exists(vp), "Act II voice loaded: " + v_id)

	var boss := _find_system("SantaBoss", "santa_boss.gd") as Node3D
	var krampus := _find_system("KrampusBoss", "krampus_boss.gd") as Node3D
	var player := _find_system("PlayerController", "player_controller.gd") as Node3D
	if not _check(boss != null and krampus != null and player != null, "Act II systems available"):
		return

	# Check MusicConductor tracks
	var audio := _find_system("AudioManager", "audio_manager.gd")
	var conductor := audio.find_child("MusicConductor", true, false) if audio != null else null
	if conductor != null and conductor.has_method("get_stream"):
		_check(conductor.call("get_stream", "KRAMPUS_PACK") != null, "MusicConductor has KRAMPUS_PACK")
		_check(conductor.call("get_stream", "KRAMPUS_DUEL") != null, "MusicConductor has KRAMPUS_DUEL")

	# Full reset then enable Act II and defeat Saint Nicholas
	_game_bus.emit_signal("practice_command_requested", "reset_fight")
	await _await_frames(4)
	_game_bus.set("act_two_enabled", true)
	_game_bus.set("practice_freeze_boss_ai", true)
	_game_bus.set("practice_god_mode", true)

	_game_bus.emit_signal("practice_command_requested", "force_phase_3")
	await _await_real_seconds(2.6)
	var remaining := float(boss.call("get_hp"))
	boss.call("take_hit", _make_hit(remaining + 500.0, 200.0, boss.global_position, Vector3(0, 0, -1), player, false, true, true, "physical"))
	await _await_frames(8)

	_check(bool(boss.call("is_chained")), "Nicholas enters chained state on Act I defeat")
	_check(not boss.is_in_group("boss"), "Chained Nicholas removed from 'boss' group")
	_check(int(krampus.call("get_stage")) == 1, "Krampus enters Stage 1 (Perchten Pack)", "stage=%d" % int(krampus.call("get_stage")))

	var helpers: Array = krampus.call("get_helpers")
	_check(helpers.size() == 4, "Krampus spawned 4 Perchten Helpers", "count=%d" % helpers.size())
	var active_in_group := 0
	for h in helpers:
		if is_instance_valid(h) and h.is_in_group("boss"):
			active_in_group += 1
	_check(active_in_group == 4, "All 4 Helpers join 'boss' group in Stage 1", "in_group=%d" % active_in_group)

	# Transition to Stage 3 (Helpers retreat & watch 1v1 duel)
	_game_bus.emit_signal("practice_command_requested", "force_krampus_3")
	await _await_frames(6)
	_check(int(krampus.call("get_stage")) == 3, "Krampus enters Stage 3 (1v1 Duel)", "stage=%d" % int(krampus.call("get_stage")))
	_check(krampus.is_in_group("boss"), "Krampus joins 'boss' group in Stage 3")
	_check(bool(krampus.call("are_helpers_spectating")), "All 4 Helpers switch to spectator mode in Stage 3")
	var helpers_out_of_boss_group := true
	var helpers_on_perimeter := true
	for h in helpers:
		if h.is_in_group("boss"):
			helpers_out_of_boss_group = false
		if Vector2(h.global_position.x, h.global_position.z).length() < 15.0:
			helpers_on_perimeter = false
	_check(helpers_out_of_boss_group, "Spectating Helpers removed from 'boss' group")
	_check(helpers_on_perimeter, "Spectating Helpers positioned on arena perimeter (>= 15m)")

	# Posture break & riposte on Krampus
	krampus.call("force_posture_break")
	await _await_frames(2)
	_check(bool(krampus.call("can_be_riposted")), "Krampus can be riposted after posture break")
	var k_before := float(krampus.call("get_hp"))
	krampus.call("execute_riposte", 360.0)
	await _await_frames(2)
	_check(float(krampus.call("get_hp")) < k_before, "Riposte damages Krampus", "before=%.1f after=%.1f" % [k_before, float(krampus.call("get_hp"))])

	# Defeat Krampus -> Nicholas chains shatter -> BOSS_DEFEATED
	var k_rem := float(krampus.call("get_hp"))
	krampus.call("take_hit", _make_hit(k_rem + 500.0, 200.0, krampus.global_position, Vector3(0, 0, -1), player, false, true, true, "physical"))
	var won := await _await_until(func(): return str(_game_bus.get("encounter_state")) == "BOSS_DEFEATED", 2.0, 2)
	_check(won, "Defeating Krampus reaches BOSS_DEFEATED", str(_game_bus.get("encounter_state")))
	_check(not bool(boss.call("is_chained")), "Defeating Krampus shatters Nicholas's chains")

	# Clean reset back to Act I
	_game_bus.set("act_two_enabled", false)
	_game_bus.emit_signal("practice_command_requested", "reset_fight")
	await _await_frames(4)
	_check(boss.is_in_group("boss"), "Full reset restores Nicholas to 'boss' group")


func _finish() -> void:
	Engine.time_scale = 1.0
	print("=== VERIFY HEADLESS SUMMARY ===")
	print("PASSED: %d | FAILED: %d | WARNED: %d" % [_passed, _failed, _warned])
	if _failed > 0:
		printerr("FAILURES:")
		for f in _failures:
			printerr("  - " + f)
		quit(1)
	else:
		print("ALL CHECKS PASSED")
		quit(0)
