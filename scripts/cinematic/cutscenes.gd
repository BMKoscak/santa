extends Node

## The game's cutscenes, shot by shot. Each one plays in full once per session;
## later attempts use the short in-game versions so retries stay quick.
## Practice Menu can also replay any cutscene on demand via play_replay().

const ARENA_LIMIT := 22.0

var _director: CutsceneDirector
var _player: Node3D
var _boss: Node3D
var _krampus: Node3D
var _hud: CanvasLayer
var _story: StoryOverlay
var _seen: Dictionary = {}


func setup(player: Node3D, boss: Node3D, hud: CanvasLayer, krampus: Node3D = null) -> void:
	_player = player
	_boss = boss
	_krampus = krampus
	_hud = hud
	_story = hud.call("get_story")
	_director = CutsceneDirector.new()
	_director.name = "CutsceneDirector"
	add_child(_director)
	if GameBus.cinematics_enabled:
		_story.title_dismissed.connect(play_prologue)


func set_krampus(krampus: Node3D) -> void:
	_krampus = krampus


func get_director() -> CutsceneDirector:
	return _director


## True if this cutscene should play now. Asking marks it as seen.
func wants(id: String) -> bool:
	if not GameBus.cinematics_enabled or GameBus.practice_menu_open or _seen.has(id):
		return false
	if id != "ending": # the ending is earned every time
		_seen[id] = true
	return true


func _set_player_pose(pose: String) -> void:
	if is_instance_valid(_player) and _player.has_method("set_cutscene_pose"):
		_player.call("set_cutscene_pose", pose)


func _set_boss_pose(pose: String) -> void:
	if is_instance_valid(_boss) and _boss.has_method("set_cutscene_pose"):
		_boss.call("set_cutscene_pose", pose)


func _clear_poses() -> void:
	_set_player_pose("")
	_set_boss_pose("")
	_set_krampus_pose("")


func _set_krampus_pose(pose: String) -> void:
	if is_instance_valid(_krampus) and _krampus.has_method("set_cutscene_pose"):
		_krampus.call("set_cutscene_pose", pose)


func _krampus_pose(pose: String) -> Callable:
	return func() -> void: _set_krampus_pose(pose)


func _line(voice: String, text: String, seconds: float, speaker: String = "") -> Callable:
	return func() -> void:
		GameBus.voice_requested.emit(voice)
		_director.say(text, seconds, speaker)


func _sub(text: String, seconds: float, speaker: String = "") -> Callable:
	return func() -> void: _director.say(text, seconds, speaker)


func _boss_pose(pose: String) -> Callable:
	return func() -> void: _set_boss_pose(pose)


func _player_pose(pose: String) -> Callable:
	return func() -> void: _set_player_pose(pose)


# --- Replay from Practice Menu ------------------------------------------------

func play_replay(id: String, dawn_cb: Callable = Callable()) -> void:
	match id:
		"prologue":
			play_prologue()
		"boss_intro":
			play_boss_intro(func() -> void: _clear_poses())
		"phase_2":
			_set_boss_pose("furnace_roar")
			play_phase(2)
		"phase_3":
			_set_boss_pose("eclipse_summon")
			play_phase(3)
		"ending":
			play_ending(dawn_cb, func() -> void: _clear_poses())
		"krampus_intro":
			if is_instance_valid(_krampus):
				_krampus.call("show_for_cutscene")
			if is_instance_valid(_boss):
				_boss.call("enter_chained_state", Vector3(0.0, 0.0, -16.2))
			play_krampus_intro(func() -> void: _clear_poses())
		"krampus_duel":
			if is_instance_valid(_krampus):
				_krampus.call("show_for_cutscene", Vector3(0.0, 0.0, -3.5))
			play_krampus_duel(func() -> void: _clear_poses())
		"krampus_ending":
			play_krampus_ending(dawn_cb, func() -> void: _clear_poses())


# --- Title and prologue -------------------------------------------------------

func play_title() -> void:
	_set_boss_pose("throne_brood")
	_set_player_pose("bonfire_kneel")
	_director.play([
		{"dur": 22.0, "from": Vector3(-5.8, 2.2, 20.8), "via": Vector3(0.0, 4.6, 17.5), "to": Vector3(5.6, 3.2, 18.2),
			"look": Vector3(0.0, 7.2, -20.0), "look_to": Vector3(0.0, 8.2, -22.0), "fov": 52.0, "fov_to": 48.0},
		{"dur": 16.0, "from": Vector3(5.8, 1.5, -5.2), "via": Vector3(1.2, 2.4, -4.0), "to": Vector3(-4.2, 1.8, -5.0),
			"look": Vector3(0.0, 2.4, -14.0), "look_to": Vector3(0.0, 3.0, -18.5), "fov": 44.0},
		{"dur": 14.0, "from": Vector3(4.2, 1.8, 53.6), "via": Vector3(0.0, 2.4, 58.2), "to": Vector3(-4.0, 1.6, 52.8),
			"look": Vector3(0.0, 1.1, 50.0), "fov": 46.0},
	], _clear_poses, _clear_poses, true)
	_director.fade_from_black(2.0)
	_hud.call("show_title_overlay")


func play_prologue() -> void:
	GameBus.music_state_requested.emit("INTRO")
	_set_boss_pose("throne_brood")
	_set_player_pose("bonfire_kneel")
	var done := func() -> void:
		_clear_poses()
		GameBus.music_state_requested.emit("AMBIENT")
	_director.play([
		{"dur": 6.4, "from": Vector3(19.0, 20.0, 25.0), "via": Vector3(12.0, 14.0, 16.0), "to": Vector3(7.5, 9.2, 8.0),
			"look": Vector3(0.0, 14.0, -28.0), "look_to": Vector3(0.0, 7.2, -20.0), "fov": 58.0, "fov_to": 46.0,
			"focus": 48.0, "focus_to": 18.0, "focus_span": 9.0, "dof_amount": 0.16,
			"events": [
				[1.0, _line("narr_1", "On the longest night of the year...", 2.8)],
				[3.9, _sub("...the bells did not ring.", 2.2)]]},
		{"dur": 8.6, "from": Vector3(-7.4, 1.6, -2.0), "via": Vector3(-5.8, 2.4, -5.8), "to": Vector3(-3.2, 2.0, -7.8),
			"look": Vector3(0.0, 2.6, -15.5), "look_to": Vector3(0.0, 2.4, -14.0), "fov": 44.0, "fov_to": 38.0,
			"focus": 14.0, "focus_to": 7.0, "dof_amount": 0.12,
			"events": [
				[0.4, _line("narr_2", "He had carried every child's wish, and every child's sin...", 4.8)],
				[5.3, _boss_pose("inspect_list")],
				[5.5, _sub("...until the weight of them burned him hollow.", 2.9)]]},
		{"dur": 4.6, "from": Vector3(1.8, 1.8, -10.2), "via": Vector3(1.2, 2.1, -10.8), "to": Vector3(0.8, 2.0, -11.2),
			"look": Vector3(0.0, 2.3, -14.0), "fov": 34.0, "focus": 5.5, "focus_to": 3.8, "focus_span": 1.6, "dof_amount": 0.18,
			"events": [[0.4, _line("narr_3", "Now Saint Nicholas keeps only the List.", 3.9)]]},
		{"dur": 5.2, "from": Vector3(2.8, 0.9, 51.0), "via": Vector3(2.4, 1.3, 52.8), "to": Vector3(1.6, 1.5, 52.4),
			"look": Vector3(0.0, 1.2, 55.0), "fov": 42.0, "fov_to": 38.0, "focus": 5.0, "dof_amount": 0.14,
			"events": [
				[0.2, _sub("And your name... is on it.", 3.2)],
				[2.4, _player_pose("ready_greatsword")],
				[2.6, func() -> void: GameBus.sfx_requested.emit("sword_heavy", _player.global_position, 0.92, -3.0)]]},
	], done, done)


# --- Meeting him --------------------------------------------------------------

func play_boss_intro(on_done: Callable) -> void:
	var roar := func() -> void:
		var at := _boss.global_position
		_set_boss_pose("crook_slam")
		GameBus.sfx_requested.emit("boss_slam", at, 0.92, 1.5)
		GameBus.sfx_requested.emit("phase_roar", at, 0.95, 1.0)
		GameBus.ground_shock.emit(at, 0.95)
		GameBus.vfx_requested.emit("frost_nova", at + Vector3(0, 0.6, 0), Vector3.UP, 1.45)
		_director.shake(0.55)
		_director.flash(Color(0.68, 0.92, 1.0, 0.42), 0.34)
	var title := func() -> void:
		GameBus.music_state_requested.emit("PHASE_1")
		GameBus.banner_requested.emit("boss_intro", "SAINT NICHOLAS", "LORD OF ASH & FROST")
	var rise := func() -> void:
		_set_boss_pose("inspect_list")
		_boss.call("activate_boss", _player)
	var finish := func() -> void:
		_clear_poses()
		if on_done.is_valid():
			on_done.call()
	_set_player_pose("ready_greatsword")
	_set_boss_pose("throne_brood")
	_director.play([
		{"dur": 2.4, "from": Vector3(-2.6, 1.6, 24.4), "via": Vector3(-1.4, 1.7, 23.0), "to": Vector3(0.4, 1.5, 22.8),
			"look": Vector3(0.0, 1.2, 19.2), "fov": 48.0, "fov_to": 44.0, "focus": 4.2, "dof_amount": 0.14,
			"events": [
				[0.15, func() -> void: GameBus.vfx_requested.emit("dodge_snow", _player.global_position, Vector3.FORWARD, 1.4)],
				[0.6, func() -> void: GameBus.sfx_requested.emit("sword_heavy", _player.global_position, 1.0, -2.5)]]},
		{"dur": 3.8, "from": Vector3(0.6, 6.2, 23.8), "via": Vector3(0.4, 5.2, 19.5), "to": Vector3(0.8, 4.4, 16.0),
			"look": Vector3(0.0, 2.2, -14.0), "fov": 42.0, "fov_to": 35.0,
			"focus": 38.0, "focus_to": 19.0, "focus_span": 8.0, "dof_amount": 0.13,
			"events": [
				[0.2, _line("santa_intro", "Another little cinder...", 2.1, "SAINT NICHOLAS")],
				[2.3, _sub("Come in from the cold.", 1.5, "SAINT NICHOLAS")]]},
		{"dur": 3.4, "from": Vector3(2.8, 1.0, -9.4), "to": Vector3(1.6, 1.3, -10.2),
			"look": Vector3(0.0, 2.0, -14.0), "look_to": Vector3(0.0, 2.8, -14.0), "fov": 42.0,
			"focus": 6.0, "focus_to": 4.4, "focus_span": 1.6, "dof_amount": 0.18,
			"events": [
				[0.4, _sub("Let me see. Ah.", 1.8, "SAINT NICHOLAS")],
				[2.5, _sub("Yes.", 0.9, "SAINT NICHOLAS")],
				[2.5, rise]]},
		{"dur": 3.0, "from": Vector3(-2.3, 0.7, -8.6), "to": Vector3(-2.9, 0.8, -7.8),
			"look": Vector3(0.0, 2.0, -14.0), "look_to": Vector3(0.0, 3.0, -14.0), "fov": 48.0, "roll": -3.5, "roll_to": 0.0,
			"focus": 5.0, "focus_to": 3.4, "focus_span": 1.4, "dof_amount": 0.16,
			"events": [
				[0.2, _sub("You... are on the list.", 2.6, "SAINT NICHOLAS")],
				[1.3, roar]]},
		{"dur": 2.8, "from": Vector3(1.8, 1.4, 17.5), "to": Vector3(0.9, 1.6, 19.2),
			"look": Vector3(0.0, 1.6, -4.0), "fov": 48.0, "focus": 4.2, "focus_span": 2.4, "dof_amount": 0.12,
			"events": [
				[0.0, _player_pose("brace_wind")],
				[0.0, title]]},
	], finish, func() -> void:
		rise.call()
		title.call())


# --- Phase changes, defeat, and the dawn ending -------------------------------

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
	var finish := func() -> void:
		_clear_poses()
		_boss.call("finish_transition")
	var shots: Array
	var impact := func() -> void: _director.impact_slowmo(0.34, 0.22)
	if phase == 2:
		_set_boss_pose("furnace_roar")
		_set_player_pose("brace_wind")
		shots = [
			{"dur": 2.4, "from": _around(42, 5.6, 1.8), "via": _around(34, 5.2, 2.0), "to": _around(28, 4.6, 1.9),
				"look": b + Vector3(0, 2.7, 0), "fov": 40.0, "fov_to": 36.0,
				"focus": 8.0, "focus_to": 5.0, "focus_span": 1.8, "dof_amount": 0.15,
				"events": [[0.1, _line("santa_phase2", "Ho... ho... HO!", 2.2, "SAINT NICHOLAS")]]},
			{"dur": 2.2, "from": _around(-58, 5.8, 0.9), "via": _around(-42, 5.2, 1.2), "to": _around(-32, 5.4, 0.9),
				"look": b + Vector3(0, 2.6, 0), "fov": 44.0, "roll": 3.0, "roll_to": 0.0,
				"focus": 6.5, "focus_to": 4.2, "focus_span": 1.5, "dof_amount": 0.17,
				"events": [[0.2, _sub("The coal... still BURNS!", 2.4, "SAINT NICHOLAS")]]},
			{"dur": 2.8, "from": _around(14, 8.8, 1.2), "to": _around(6, 10.2, 1.8),
				"look": b + Vector3(0, 2.5, 0), "fov": 48.0, "roll": -2.5, "roll_to": 0.0,
				"focus": 14.0, "focus_to": 20.0, "focus_span": 7.0, "dof_amount": 0.12,
				"events": [
					[0.14, impact],
					[0.14, func() -> void:
						_director.shake(0.75)
						_director.flash(Color(1.0, 0.54, 0.16, 0.58), 0.36)],
					[0.5, banner]]},
		]
	else:
		_set_boss_pose("eclipse_summon")
		_set_player_pose("brace_wind")
		shots = [
			{"dur": 2.1, "from": Vector3(0.0, 4.5, -14.0), "to": Vector3(0.0, 7.2, -16.5),
				"look": Vector3(0.0, 16.5, -32.0), "fov": 46.0, "fov_to": 40.0,
				"focus": 20.0, "focus_span": 8.0, "dof_amount": 0.10,
				"events": [
					[0.1, func() -> void: GameBus.sfx_requested.emit("sleigh_bells", b, 0.78, 1.2)],
					[0.2, _line("santa_phase3", "No more names. No more gifts.", 3.0, "SAINT NICHOLAS")]]},
			{"dur": 2.2, "from": _around(28, 5.8, 4.2), "via": _around(22, 4.8, 3.2), "to": _around(16, 4.2, 2.6),
				"look": b + Vector3(0, 2.3, 0), "fov": 40.0, "focus": 9.0, "focus_to": 5.0, "focus_span": 1.7, "dof_amount": 0.16},
			{"dur": 1.9, "from": Vector3(-0.2, 16.5, 6.8), "to": Vector3(0.4, 10.6, 2.2),
				"look": b + Vector3(0, 0.4, 0), "fov": 52.0, "roll": 2.0, "roll_to": 0.0,
				"focus": 17.0, "focus_to": 9.0, "focus_span": 5.0, "dof_amount": 0.13,
				"events": [
					[0.1, _sub("JUDGEMENT... upon the naughty!", 2.6, "SAINT NICHOLAS")],
					[0.16, impact],
					[0.16, func() -> void:
						_director.shake(0.85)
						_director.flash(Color(1.0, 0.12, 0.22, 0.56), 0.38)
						GameBus.vfx_requested.emit("judgement_pillar", b + Vector3(-2.4, 0.0, 0.0), Vector3.UP, 1.0)
						GameBus.vfx_requested.emit("judgement_pillar", b + Vector3(2.4, 0.0, 0.0), Vector3.UP, 1.0)],
					[0.35, banner]]},
			{"dur": 1.5, "from": Vector3(0.0, 13.0, -10.5), "to": Vector3(0.0, 3.2, -4.5),
				"look": b + Vector3(0, 2.0, 0), "fov": 48.0, "fov_to": 40.0,
				"focus": 22.0, "focus_to": 7.0, "focus_span": 6.0, "dof_amount": 0.15},
		]
	_director.play(shots, finish, banner)


func play_player_death() -> void:
	if not GameBus.cinematics_enabled or GameBus.practice_menu_open:
		return
	var p := Vector3(_player.global_position.x, 0.0, _player.global_position.z)
	var b := Vector3(_boss.global_position.x, 0.0, _boss.global_position.z)
	var away := (p - b).normalized()
	if away.length_squared() < 0.01:
		away = Vector3.BACK
	_director.play([
		{"dur": 2.9, "from": p + away * 3.8 + Vector3(1.2, 1.4, 0.0), "via": p + away * 3.2 + Vector3(0.0, 1.9, 0.0), "to": p + away * 2.8 + Vector3(-1.4, 1.2, 0.0),
			"look": p + Vector3(0.0, 0.5, 0.0), "look_to": p.lerp(b, 0.25) + Vector3(0.0, 0.9, 0.0), "fov": 48.0, "fov_to": 44.0,
			"focus": 4.0, "focus_span": 2.2, "dof_amount": 0.16,
			"events": [[0.85, _line("santa_naughty", "Naughty.", 1.9, "SAINT NICHOLAS")]]},
	], _clear_poses, _clear_poses)


func play_ending(dawn: Callable, on_done: Callable) -> void:
	var b := Vector3(_boss.global_position.x, 0.0, _boss.global_position.z)
	var front := -_boss.global_basis.z
	_set_boss_pose("dawn_kneel")
	_set_player_pose("watch_dawn")
	var release := func() -> void:
		if dawn.is_valid():
			dawn.call()
		GameBus.banner_requested.emit("victory", "LORD OF ASH & FROST FELLED", "THE LONG WINTER BREAKS")
	_director.play([
		{"dur": 7.0, "from": _around(32, 6.8, 1.1), "via": _around(26, 6.1, 0.95), "to": _around(20, 5.6, 0.8),
			"look": b + front * 0.9 + Vector3(0, 2.0, 0), "look_to": b + front * 0.9 + Vector3(0, 1.7, 0), "fov": 42.0,
			"focus": 7.0, "focus_to": 4.0, "focus_span": 1.6, "dof_amount": 0.18,
			"events": [
				[1.0, _line("santa_death", "Is it... morning?", 2.4, "SAINT NICHOLAS")],
				[3.7, _sub("I only... wanted them... to be good.", 3.2, "SAINT NICHOLAS")]]},
		{"dur": 5.8, "from": _around(16, 8.2, 2.4), "via": _around(12, 11.2, 4.8), "to": _around(8, 13.8, 7.6),
			"look": b + Vector3(0, 1.4, 0), "look_to": Vector3(0.0, 8.5, -24.0), "fov": 46.0, "fov_to": 52.0,
			"focus": 12.0, "focus_to": 34.0, "focus_span": 10.0, "dof_amount": 0.09,
			"events": [
				[0.35, release],
				[0.35, func() -> void: _director.flash(Color(1.0, 0.86, 0.62, 0.35), 0.75)]]},
	], _show_gift.bind(b, on_done), release)


func _show_gift(b: Vector3, on_done: Callable) -> void:
	_hud.call("clear_banner")
	var finish := func() -> void:
		_clear_poses()
		if on_done.is_valid():
			on_done.call()
	_director.play([
		{"dur": 24.0, "from": _around(8, 9.0, 3.0), "via": _around(-12, 9.4, 3.2), "to": _around(-30, 9.0, 3.4),
			"look": b + Vector3(0, 1.6, 0), "fov": 46.0},
	], finish, finish, true)
	GameBus.voice_requested.emit("narr_gift")
	_story.show_gift(_boss.call("get_naughty_list_report"))
	_story.gift_closed.connect(func() -> void: _director.stop(), CONNECT_ONE_SHOT)


# --- Act II: Krampus, Chained Nicholas, Watchers & Epic Unchaining Dawn -------

func play_krampus_intro(on_done: Callable) -> void:
	var finish := func() -> void:
		_clear_poses()
		if on_done.is_valid():
			on_done.call()
	_set_boss_pose("chained_throne")
	_set_krampus_pose("overseer_brood")
	_set_player_pose("brace_wind")
	var chain_slam := func() -> void:
		GameBus.sfx_requested.emit("parry_clang", Vector3(0.0, 1.8, -16.2), 0.72, 2.5)
		GameBus.sfx_requested.emit("boss_slam", Vector3(0.0, 0.0, -16.2), 0.80, 1.5)
		GameBus.vfx_requested.emit("posture_break", Vector3(0.0, 1.8, -16.2), Vector3.UP, 1.3)
		_director.shake(0.55)
		_director.flash(Color(1.0, 0.30, 0.12, 0.44), 0.35)
	var summon_pack := func() -> void:
		_set_krampus_pose("command_pack")
		GameBus.sfx_requested.emit("sleigh_bells", Vector3(0.0, 1.5, -13.6), 0.65, 2.5)
		GameBus.vfx_requested.emit("phase2_burst", Vector3(0.0, 1.5, -13.6), Vector3.UP, 1.5)
		_director.shake(0.65)
		GameBus.banner_requested.emit("boss_intro", "PERCHTEN OF KRAMPUS", "HERALDS OF BIRCH & BELL")
	_director.play([
		{"dur": 2.8, "from": Vector3(4.2, 1.3, -10.5), "via": Vector3(1.8, 1.5, -11.4), "to": Vector3(-2.6, 1.2, -11.8),
			"look": Vector3(0.0, 1.5, -16.2), "fov": 44.0, "focus": 5.8, "dof_amount": 0.14,
			"events": [[0.65, chain_slam]]},
		{"dur": 4.8, "from": Vector3(-4.2, 1.6, -7.8), "via": Vector3(-2.4, 2.3, -8.5), "to": Vector3(2.2, 2.1, -8.2),
			"look": Vector3(0.0, 2.4, -13.6), "fov": 46.0, "fov_to": 40.0,
			"focus": 7.4, "dof_amount": 0.13,
			"events": [[0.2, _line("krampus_usurp_1", "Enough mercy, brother. Give me the ledger... and take the chains.", 4.4, "KRAMPUS")]]},
		{"dur": 4.0, "from": Vector3(2.0, 1.3, -13.0), "to": Vector3(1.3, 1.5, -13.6),
			"look": Vector3(0.0, 1.6, -16.2), "fov": 38.0, "focus": 3.4, "dof_amount": 0.18,
			"events": [[0.2, _line("santa_chained", "Run, little cinder... my brother does not forgive.", 3.6, "SAINT NICHOLAS")]]},
		{"dur": 4.9, "from": Vector3(0.0, 3.8, -5.8), "via": Vector3(3.2, 3.2, -4.6), "to": Vector3(-3.0, 2.8, -4.0),
			"look": Vector3(0.0, 2.0, -13.6), "fov": 50.0, "roll": -2.5, "roll_to": 0.0,
			"events": [
				[0.15, _line("krampus_usurp_2", "Ring the bells, my little Perchten. Drag this knight into the basket.", 4.5, "KRAMPUS")],
				[1.2, summon_pack]]},
	], finish, finish)


func play_krampus_duel(on_done: Callable) -> void:
	var finish := func() -> void:
		_clear_poses()
		if on_done.is_valid():
			on_done.call()
	_set_krampus_pose("command_watch")
	_set_player_pose("ready_greatsword")
	var banner := func() -> void:
		GameBus.banner_requested.emit("boss_intro", "KRAMPUS", "LORD OF CHAINS & BIRCH")
	_director.play([
		{"dur": 3.6, "from": Vector3(5.2, 1.4, 3.8), "via": Vector3(1.8, 2.6, 5.2), "to": Vector3(-4.8, 2.2, 3.2),
			"look": Vector3(0.0, 2.2, -3.5), "fov": 44.0, "roll": 2.5, "roll_to": 0.0,
			"events": [
				[0.15, _line("krampus_spectate_order", "Back! To the walls, all of you! Watch how the old horn breaks bone!", 4.4, "KRAMPUS")],
				[0.4, func() -> void:
					GameBus.sfx_requested.emit("phase_roar", Vector3(0, 1.5, -3.5), 0.78, 2.5)
					_director.shake(0.72)
					_director.flash(Color(1.0, 0.25, 0.08, 0.48), 0.36)]]},
		{"dur": 3.4, "from": Vector3(0.0, 11.5, 14.5), "via": Vector3(9.5, 9.2, 8.2), "to": Vector3(1.8, 2.4, 6.2),
			"look": Vector3(0.0, 1.4, -3.5), "fov": 56.0, "fov_to": 48.0,
			"events": [[0.4, banner]]},
	], finish, func() -> void:
		banner.call()
		finish.call())


func play_krampus_ending(dawn: Callable, on_done: Callable) -> void:
	var release := func() -> void:
		if dawn.is_valid():
			dawn.call()
		GameBus.banner_requested.emit("victory", "CHAINS OF THE LONGEST NIGHT SHATTERED", "DAWN RETURNS TO SAINT NICHOLAS")
	var shatter := func() -> void:
		if is_instance_valid(_boss) and _boss.has_method("break_chains_for_dawn"):
			_boss.call("break_chains_for_dawn")
		_set_boss_pose("freed_kneel")
		_director.shake(0.70)
		_director.flash(Color(1.0, 0.90, 0.64, 0.56), 0.50)
	_set_krampus_pose("death_kneel")
	_set_boss_pose("chained_throne")
	_set_player_pose("watch_dawn")
	_director.play([
		{"dur": 4.4, "from": Vector3(4.5, 1.5, 2.2), "via": Vector3(2.8, 1.8, 1.4), "to": Vector3(-2.6, 1.4, 2.0),
			"look": Vector3(0.0, 1.5, -3.5), "fov": 44.0,
			"events": [[0.2, _line("krampus_death", "The chains... are broken... brother...", 3.9, "KRAMPUS")]]},
		{"dur": 3.4, "from": Vector3(2.6, 1.4, -12.2), "via": Vector3(0.0, 1.8, -11.4), "to": Vector3(-2.6, 1.5, -12.0),
			"look": Vector3(0.0, 1.8, -16.2), "fov": 42.0,
			"events": [[0.55, shatter]]},
		{"dur": 5.8, "from": Vector3(-2.2, 1.6, -12.0), "to": Vector3(1.6, 2.1, -11.6),
			"look": Vector3(0.0, 2.2, -16.2), "fov": 42.0, "fov_to": 38.0,
			"events": [
				[0.1, _boss_pose("freed_stand")],
				[0.2, _line("santa_freed_dawn", "Thirty winters in his iron shadow... Thank you, little knight. Look... the sun.", 5.4, "SAINT NICHOLAS")]]},
		{"dur": 5.6, "from": Vector3(0.8, 2.8, -6.5), "via": Vector3(4.2, 5.8, 2.0), "to": Vector3(-1.5, 8.8, 9.5),
			"look": Vector3(0.0, 2.0, -16.2), "look_to": Vector3(0.0, 10.5, -28.0), "fov": 48.0, "fov_to": 54.0,
			"events": [
				[0.25, release],
				[0.25, func() -> void: _director.flash(Color(1.0, 0.88, 0.62, 0.36), 0.85)]]},
	], _show_gift_freed.bind(on_done), release)


func _show_gift_freed(on_done: Callable) -> void:
	_hud.call("clear_banner")
	var finish := func() -> void:
		_clear_poses()
		if on_done.is_valid():
			on_done.call()
	_director.play([
		{"dur": 24.0, "from": Vector3(5.5, 3.2, -6.5), "via": Vector3(0.0, 3.6, -5.0), "to": Vector3(-5.5, 3.4, -6.5),
			"look": Vector3(0.0, 2.0, -16.2), "fov": 46.0},
	], finish, finish, true)
	GameBus.voice_requested.emit("narr_gift")
	var report: Dictionary = _boss.call("get_naughty_list_report")
	report["freed_nicholas"] = true
	_story.show_gift(report)
	_story.gift_closed.connect(func() -> void: _director.stop(), CONNECT_ONE_SHOT)
