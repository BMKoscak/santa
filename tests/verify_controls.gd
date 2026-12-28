extends SceneTree
## Plays the game with one hand's keys and nothing else, through real key events:
##   LAYOUT=left_hand godot --headless --fixed-fps 60 --path . --script tests/verify_controls.gd
## LAYOUT is standard, left_hand or right_hand. Never touches the player's saved settings.

## Physical keys each hand can cover without leaving its home position.
const REACH := {
	"left_hand": [KEY_TAB, KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_A, KEY_S, KEY_D, KEY_F, KEY_G,
		KEY_Z, KEY_X, KEY_C, KEY_V, KEY_SPACE, KEY_ESCAPE],
	"right_hand": [KEY_Y, KEY_U, KEY_I, KEY_O, KEY_P, KEY_H, KEY_J, KEY_K, KEY_L, KEY_SEMICOLON,
		KEY_B, KEY_N, KEY_M, KEY_COMMA, KEY_PERIOD, KEY_SPACE, KEY_BACKSPACE],
}

var passed := 0
var failed := 0
var main: Node
var bus: Node
var cfg: GDScript
var opt: GDScript
var knight: CharacterBody3D
var santa: CharacterBody3D


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("[PASS] ", what)
	else:
		failed += 1
		printerr("[FAIL] ", what)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func press(code: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code as Key
	ev.keycode = code as Key
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func key(action: String) -> int:
	return cfg.current_keys()[action]


func tap(action: String, hold := 3) -> void:
	press(key(action), true)
	await frames(hold)
	press(key(action), false)
	await frames(1)


func settle() -> void:
	for i in 200:
		if knight.get_state_name() == "LOCOMOTION":
			return
		await frames(1)


func run() -> void:
	var layout := OS.get_environment("LAYOUT")
	if layout == "":
		layout = "left_hand"
	bus = root.get_node("/root/GameBus")
	cfg = load("res://scripts/core/input_config.gd")
	opt = load("res://scripts/core/game_settings.gd")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(20)
	knight = main.player
	santa = main.boss

	for id: String in cfg.LAYOUTS:
		var used: Array = cfg.LAYOUTS[id].values()
		var unique := {}
		for code: int in used:
			unique[code] = true
		check(unique.size() == used.size() and used.size() == cfg.ACTION_NAMES.size(), id + " has one key for each action")
	if REACH.has(layout):
		check(cfg.LAYOUTS[layout].values().all(func(c: int) -> bool: return REACH[layout].has(c)), "every key is in reach of one hand")

	await check_menu(layout)
	await check_actions(layout)
	await check_fight()
	print("%s: PASSED %d | FAILED %d" % [layout, passed, failed])
	quit(1 if failed else 0)


func check_menu(layout: String) -> void:
	var menu: CanvasLayer = main.pause_menu
	await tap("pause_menu")
	check(menu.is_open() and paused, "menu key pauses the game")
	await tap("move_back")
	for i in 3:
		if opt.layout != layout:
			await tap("move_right")
	check(opt.layout == layout, "layout chosen from the menu with the move keys: " + layout)
	check(opt.camera_help == (layout != "standard"), "camera help follows the layout")
	await tap("move_back")
	press(KEY_SPACE, true)
	await frames(2)
	press(KEY_SPACE, false)
	await frames(2)
	var old_art := key("weapon_art")
	var old_flask := key("heal_flask")
	menu._start_capture("weapon_art")
	press(old_flask, true)
	press(old_flask, false)
	await frames(1)
	check(key("weapon_art") == old_flask and key("heal_flask") == old_art, "rebinding onto a used key swaps the two")
	opt.key_overrides.clear()
	cfg.apply_layout()
	await tap("pause_menu")
	check(menu.is_open(), "menu key steps back from the keys page")
	await tap("pause_menu")
	check(not menu.is_open() and not paused, "menu key resumes the game")


func check_actions(layout: String) -> void:
	bus.practice_god_mode = true
	press(key("move_forward"), true)
	for i in 600:
		await frames(1)
		if knight.global_position.z < 27.5:
			break
	press(key("move_forward"), false)
	await frames(5)
	await tap("interact")
	check(bus.encounter_state != "BONFIRE", "walked to the fog gate and went through (z %.1f)" % knight.global_position.z)
	bus.practice_freeze_boss_ai = true
	for i in 300:
		if bus.encounter_state == "FIGHTING":
			break
		await frames(1)
	await frames(5)
	check((knight.get_lock_target() != null) == (layout != "standard"), "auto lock-on only with camera help")
	if layout != "standard":
		await tap("lock_on")
		await frames(10)
		check(knight.get_lock_target() == null, "letting go of the lock by hand is respected")
		var yaw: float = main.camera_rig.get_yaw()
		press(key("move_left"), true)
		await frames(30)
		press(key("move_left"), false)
		check(absf(main.camera_rig.get_yaw() - yaw) > 0.3, "sidestepping turns the camera")
	await tap("lock_on")
	check(knight.get_lock_target() != null, "lock-on key")
	knight.max_focus = 100.0
	knight.focus = 100.0
	for pair: Array in [["light_attack", "LIGHT_COMBO"], ["heavy_attack", "HEAVY_ATTACK"], ["parry_guard", "PARRY_GUARD"],
			["dodge", "DODGE_ROLL"], ["weapon_art", "WEAPON_ART"], ["heal_flask", "HEAL_FLASK"]]:
		await settle()
		knight.stamina = 100.0
		await tap(pair[0])
		check(knight.get_state_name() == pair[1], "%s key (%s)" % [pair[0], knight.get_state_name()])
	await settle()
	opt.guard_toggle = true
	await tap("parry_guard")
	await frames(60)
	check(knight.get_state_name() == "PARRY_GUARD", "tapped guard stays up")
	await tap("parry_guard")
	await frames(5)
	check(knight.get_state_name() == "LOCOMOTION", "second tap lowers it")
	opt.guard_toggle = false
	await tap("his_list")
	check(main.souls_hud.get_story().is_list_open(), "list key")
	await tap("his_list")
	opt.game_speed = 0.6
	await frames(3)
	check(is_equal_approx(Engine.time_scale, 0.6), "game speed slows the fight")
	opt.game_speed = 1.0
	await frames(3)
	check(is_equal_approx(Engine.time_scale, 1.0), "and returns to normal")


## Not a skill test: god mode is on. It proves the keys alone can finish the game.
func check_fight() -> void:
	bus.practice_freeze_boss_ai = false
	bus.practice_infinite_stamina = true
	var phases := {}
	var held := false
	var n := 0
	while n < 60 * 240 and bus.encounter_state == "FIGHTING":
		phases[santa.get_phase()] = true
		var gap := Vector2(santa.global_position.x - knight.global_position.x, santa.global_position.z - knight.global_position.z).length()
		var far := gap > 2.9
		if far != held:
			press(key("move_forward"), far)
			held = far
		if not far and n % 24 == 0:
			await tap("light_attack")
			n += 4
		await frames(1)
		n += 1
	press(key("move_forward"), false)
	check(phases.size() == 3 and bus.encounter_state == "BOSS_DEFEATED",
		"beat Santa with those keys alone: phases %s in %d s" % [phases.keys(), n / 60])
