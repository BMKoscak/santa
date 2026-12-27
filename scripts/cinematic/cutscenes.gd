extends Node

## The game's cutscenes, shot by shot. Each one plays in full once per session;
## later attempts use the short in-game versions so retries stay quick.

const ARENA_LIMIT := 22.0

var _director: CinematicDirector
var _player: Node3D
var _boss: Node3D
var _hud: CanvasLayer
var _story: StoryOverlay
var _seen: Dictionary = {}


func setup(player: Node3D, boss: Node3D, hud: CanvasLayer) -> void:
	_player = player
	_boss = boss
	_hud = hud
	_story = hud.call("get_story")
	_director = CinematicDirector.new()
	_director.name = "CinematicDirector"
	add_child(_director)
	if GameBus.cinematics_enabled:
		_story.title_dismissed.connect(play_prologue)


func get_director() -> CinematicDirector:
	return _director


## True if this cutscene should play now. Asking marks it as seen.
func wants(id: String) -> bool:
	if not GameBus.cinematics_enabled or GameBus.practice_menu_open or _seen.has(id):
		return false
	if id != "ending": # the ending is earned every time
		_seen[id] = true
	return true


func _line(voice: String, text: String, seconds: float) -> Callable:
	return func() -> void:
		GameBus.voice_requested.emit(voice)
		_director.say(text, seconds)


func _sub(text: String, seconds: float) -> Callable:
	return func() -> void: _director.say(text, seconds)


# --- Title and prologue -------------------------------------------------------

func play_title() -> void:
	_director.play([
		{"dur": 26.0, "from": Vector3(-4.5, 1.8, 20.5), "to": Vector3(4.5, 3.0, 18.0),
			"look": Vector3(0.0, 6.5, -20.0), "look_to": Vector3(0.0, 7.0, -20.0), "fov": 52.0},
		{"dur": 20.0, "from": Vector3(5.5, 1.2, -5.5), "to": Vector3(-3.5, 1.7, -4.5),
			"look": Vector3(0.0, 2.3, -14.0), "fov": 46.0},
	], Callable(), Callable(), true)
	_director.fade_from_black(2.0)
	_hud.call("show_title_overlay")


func play_prologue() -> void:
	GameBus.music_state_requested.emit("INTRO")
	_director.play([
		{"dur": 6.4, "from": Vector3(17.0, 12.0, 14.0), "to": Vector3(9.0, 8.0, 9.0),
			"look": Vector3(0.0, 8.0, -20.0), "look_to": Vector3(0.0, 6.0, -20.0), "fov": 50.0,
			"events": [
				[1.2, _line("narr_1", "On the longest night of the year...", 2.7)],
				[3.9, _sub("...the bells did not ring.", 2.2)]]},
		{"dur": 8.6, "from": Vector3(-7.0, 1.4, -2.0), "to": Vector3(-3.4, 2.0, -7.6),
			"look": Vector3(0.0, 2.4, -14.0), "fov": 42.0,
			"events": [
				[0.5, _line("narr_2", "He had carried every child's wish, and every child's sin...", 4.9)],
				[5.6, _sub("...until the weight of them burned him hollow.", 2.8)]]},
		{"dur": 4.6, "from": Vector3(1.6, 1.7, -10.4), "to": Vector3(0.9, 1.9, -11.0),
			"look": Vector3(0.0, 2.1, -14.0), "fov": 34.0,
			"events": [[0.4, _line("narr_3", "Now Saint Nicholas keeps only the List.", 3.9)]]},
		{"dur": 4.8, "from": Vector3(2.6, 1.0, 51.4), "to": Vector3(1.8, 1.5, 52.2),
			"look": Vector3(0.0, 1.3, 55.0), "fov": 40.0,
			"events": [[0.0, _sub("And your name... is on it.", 3.0)]]},
	], func() -> void: GameBus.music_state_requested.emit("AMBIENT"))


# --- Meeting him --------------------------------------------------------------

func play_boss_intro(on_done: Callable) -> void:
	var roar := func() -> void:
		var at := _boss.global_position
		GameBus.sfx_requested.emit("phase_roar", at, 0.95, 1.0)
		GameBus.vfx_requested.emit("frost_nova", at + Vector3(0, 0.6, 0), Vector3.UP, 1.35)
	var title := func() -> void:
		GameBus.music_state_requested.emit("PHASE_1")
		GameBus.banner_requested.emit("boss_intro", "SAINT NICHOLAS", "LORD OF ASH & FROST")
	var rise := func() -> void: _boss.call("activate_boss", _player)
	_director.play([
		{"dur": 4.3, "from": Vector3(1.9, 1.1, 23.6), "to": Vector3(1.3, 1.7, 23.0),
			"look": Vector3(0.0, 2.0, -14.0), "fov": 40.0, "fov_to": 34.0,
			"events": [
				[0.4, _line("santa_intro", "Another little cinder...", 2.1)],
				[2.6, _sub("Come in from the cold.", 1.7)]]},
		{"dur": 3.6, "from": Vector3(2.6, 1.0, -9.6), "to": Vector3(1.6, 1.3, -10.2),
			"look": Vector3(0.0, 2.0, -14.0), "look_to": Vector3(0.0, 2.7, -14.0), "fov": 42.0,
			"events": [
				[0.6, _sub("Let me see. Ah.", 2.0)],
				[2.9, _sub("Yes.", 0.9)],
				[2.9, rise]]},
		{"dur": 3.5, "from": Vector3(-2.2, 0.6, -8.8), "to": Vector3(-2.7, 0.7, -8.0),
			"look": Vector3(0.0, 1.9, -14.0), "look_to": Vector3(0.0, 2.9, -14.0), "fov": 48.0,
			"events": [[0.3, _sub("You... are on the list.", 3.0)]]},
		{"dur": 3.0, "from": Vector3(0.6, 1.5, -4.6), "to": Vector3(0.3, 1.7, -2.4),
			"look": Vector3(0.0, 1.9, -14.0), "fov": 46.0, "events": [[0.0, title], [0.1, roar]]},
	], on_done, func() -> void:
		rise.call()
		title.call())


# --- Phase changes and the end ------------------------------------------------

## A camera spot around him, `angle` degrees off his front, kept inside the yard.
func _around(angle: float, distance: float, height: float) -> Vector3:
	var front := -_boss.global_basis.z
	var p := _boss.global_position + front.rotated(Vector3.UP, deg_to_rad(angle)) * distance
	var flat := Vector2(p.x, p.z).limit_length(ARENA_LIMIT)
	return Vector3(flat.x, height, flat.y)


func play_phase(phase: int) -> void:
	var b := Vector3(_boss.global_position.x, 0.0, _boss.global_position.z)
	var banner := func() -> void:
		GameBus.music_state_requested.emit("PHASE_%d" % phase)
		if phase == 2:
			GameBus.banner_requested.emit("phase", "WARLORD OF BLAZING COAL", "THE FURNACE AWAKENS")
		else:
			GameBus.banner_requested.emit("phase", "THE NAUGHTY LIST JUDGEMENT", "ECLIPSE OF ASH & CRIMSON")
	var shots: Array
	if phase == 2:
		shots = [
			{"dur": 2.5, "from": _around(38, 5.4, 1.7), "to": _around(30, 4.8, 1.9), "look": b + Vector3(0, 2.7, 0), "fov": 38.0,
				"events": [[0.1, _line("santa_phase2", "Ho... ho... HO!", 2.4)]]},
			{"dur": 2.3, "from": _around(-55, 6.4, 0.7), "to": _around(-35, 6.0, 0.8), "look": b + Vector3(0, 2.6, 0), "fov": 46.0,
				"events": [[0.3, _sub("The coal... still BURNS!", 4.0)]]},
			{"dur": 2.8, "from": _around(12, 8.6, 1.3), "to": _around(6, 9.6, 1.6), "look": b + Vector3(0, 2.5, 0), "fov": 48.0,
				"events": [[0.5, banner]]},
		]
	else:
		shots = [
			{"dur": 3.3, "from": _around(28, 5.4, 3.6), "to": _around(18, 4.0, 2.6), "look": b + Vector3(0, 2.3, 0), "fov": 40.0,
				"events": [[0.1, _line("santa_phase3", "No more names. No more gifts.", 3.1)]]},
			{"dur": 3.1, "from": _around(-20, 7.8, 0.7), "to": _around(-8, 9.6, 1.2), "look": b + Vector3(0, 2.5, 0), "fov": 50.0,
				"events": [[0.1, _sub("JUDGEMENT... upon the naughty!", 2.9)], [0.6, banner]]},
		]
	_director.play(shots, func() -> void: _boss.call("finish_transition"), banner)


func play_ending(dawn: Callable, on_done: Callable) -> void:
	var b := Vector3(_boss.global_position.x, 0.0, _boss.global_position.z)
	var front := -_boss.global_basis.z
	var release := func() -> void:
		dawn.call()
		GameBus.banner_requested.emit("victory", "LORD OF ASH & FROST FELLED", "THE LONG WINTER BREAKS")
	_director.play([
		{"dur": 7.0, "from": _around(30, 6.6, 1.0), "to": _around(20, 5.8, 0.8), "look": b + front * 0.9 + Vector3(0, 2.0, 0), "look_to": b + front * 0.9 + Vector3(0, 1.7, 0), "fov": 42.0,
			"events": [
				[1.0, _line("santa_death", "Is it... morning?", 2.4)],
				[3.7, _sub("I only... wanted them... to be good.", 3.2)]]},
		{"dur": 5.4, "from": _around(16, 8.0, 2.4), "to": _around(8, 13.0, 7.0), "look": b + Vector3(0, 1.0, 0), "look_to": b + Vector3(0, 3.0, 0), "fov": 46.0,
			"events": [[0.4, release]]},
	], _show_gift.bind(b, on_done), release)


func _show_gift(b: Vector3, on_done: Callable) -> void:
	_hud.call("clear_banner")
	_director.play([
		{"dur": 24.0, "from": _around(8, 9.0, 3.0), "to": _around(-30, 9.0, 3.4), "look": b + Vector3(0, 1.6, 0), "fov": 46.0},
	], on_done, Callable(), true)
	GameBus.voice_requested.emit("narr_gift")
	_story.show_gift(_boss.call("get_naughty_list_report"))
	_story.gift_closed.connect(func() -> void: _director.stop(), CONNECT_ONE_SHOT)
