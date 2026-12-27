extends SceneTree
## Films the trailer inside the game, sound included:
##   godot --path . --fixed-fps 30 --write-movie trailer.avi --script res://tools/trailer.gd

const FPS := 30.0

var main: Node3D
var cam: Camera3D
var knight: CharacterBody3D
var santa: CharacterBody3D
var bus: Node
var hud: CanvasLayer
var black: ColorRect
var card_label: Label
var small_label: Label
var sub_label: Label
var bars: Array[ColorRect] = []
var music_db := 0.0


func _init() -> void:
	call_deferred("go")


func font(weight: int, italic := false, spacing := 0) -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Times New Roman", "Serif"])
	f.font_weight = weight
	f.font_italic = italic
	var v := FontVariation.new()
	v.base_font = f
	v.spacing_glyph = spacing
	return v


func label(parent: Node, size: int, color: Color, face: Font) -> Label:
	var l := Label.new()
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", face)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	for top: bool in [true, false]:
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		r.offset_top = 0.0 if top else -96.0
		r.offset_bottom = 96.0 if top else 0.0
		layer.add_child(r)
		bars.append(r)
	sub_label = label(layer, 42, Color(0.96, 0.93, 0.86), font(500))
	sub_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	sub_label.offset_bottom = -116
	sub_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	sub_label.add_theme_constant_override("outline_size", 8)
	black = ColorRect.new()
	black.color = Color(0.012, 0.012, 0.018)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	card_label = label(black, 68, Color(0.95, 0.91, 0.82), font(600, false, 1))
	small_label = label(black, 30, Color(0.80, 0.60, 0.28), font(500, true, 1))
	small_label.offset_top = 170


func hold(seconds: float) -> void:
	for i in range(roundi(seconds * FPS)):
		await process_frame


func music(on: bool) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), music_db if on else -60.0)


## Black title card. The music stops dead, which is most of the joke.
func card(text: String, seconds: float, small := "") -> void:
	music(false)
	sub_label.text = ""
	card_label.text = text
	small_label.text = small
	black.visible = true
	await hold(seconds)


func action() -> void:
	black.visible = false
	music(true)


## Moves the camera while the scene plays. Positions are relative to `who` when given.
func shoot(seconds: float, from: Vector3, to: Vector3, look: Vector3, look_to: Vector3, fov: float, who: Node3D = null) -> void:
	var n := roundi(seconds * FPS)
	for i in range(n):
		var u := smoothstep(0.0, 1.0, float(i) / n)
		var base := Vector3(who.global_position.x, 0, who.global_position.z) if who else Vector3.ZERO
		cam.fov = fov
		cam.global_position = base + from.lerp(to, u)
		cam.look_at(base + look.lerp(look_to, u))
		await process_frame


func place(who: Node3D, at: Vector3, toward: Vector3) -> void:
	who.global_position = at
	who.rotation.y = atan2(at.x - toward.x, at.z - toward.z)
	who.velocity = Vector3.ZERO


func say(voice: String, text: String) -> void:
	bus.voice_requested.emit(voice)
	sub_label.text = text


func tap(act: String, frames := 2) -> void:
	Input.action_press(act)
	for i in range(frames):
		await process_frame
	Input.action_release(act)


func go() -> void:
	bus = root.get_node("GameBus")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	build_overlay()
	await process_frame
	music_db = AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	knight = main.get_player()
	santa = main.get_boss()
	hud = main.get_hud()
	hud.visible = false
	cam = Camera3D.new()
	cam.far = 260.0
	root.add_child(cam)
	cam.make_current()
	bus.practice_god_mode = true
	bus.practice_infinite_stamina = true
	bus.practice_freeze_boss_ai = true
	music(false)
	await hold(0.5)
	# Two halves, joined on a silent card, so they can be filmed side by side
	if OS.get_environment("TRAILER_PART") != "2":
		await first_half()
	if OS.get_environment("TRAILER_PART") != "1":
		await second_half()
	quit()


func first_half() -> void:
	bus.music_state_requested.emit("INTRO")
	await hold(0.5)

	# 1. Very serious opening
	action()
	say("narr_1", "On the longest night of the year...")
	await shoot(2.6, Vector3(15, 10, 13), Vector3(12, 8.6, 11), Vector3(0, 8, -20), Vector3(0, 7.4, -20), 50)
	sub_label.text = "...the bells did not ring."
	await shoot(2.4, Vector3(12, 8.6, 11), Vector3(10, 7.8, 9.5), Vector3(0, 7.4, -20), Vector3(0, 7, -20), 50)
	await card("Because somebody forgot\nto leave out the cookies.", 2.1)

	# 2. Meet the customer service department
	action()
	say("santa_intro", "Another little cinder...")
	await shoot(2.5, Vector3(3.0, 1.2, -8.6), Vector3(2.4, 1.4, -9.4), Vector3(0, 2.0, -14), Vector3(0, 2.1, -14), 40)
	sub_label.text = "Come in from the cold."
	await shoot(1.9, Vector3(2.4, 1.4, -9.4), Vector3(2.1, 1.5, -9.8), Vector3(0, 2.1, -14), Vector3(0, 2.2, -14), 38)

	# 3. Pony
	await card("You asked for a pony.", 1.7)
	bus.voice_requested.emit("")
	santa.activate_boss(knight)
	place(knight, Vector3(0, 0.1, -1.2), Vector3(0, 0, -8))
	santa.global_position = Vector3(0, 0, -8)
	await hold(0.4)
	bus.music_state_requested.emit("PHASE_1")
	santa.trigger_attack_for_showcase("glacial_sweep")
	await hold(0.4)
	action()
	await shoot(1.5, Vector3(4.6, 2.2, 7.4), Vector3(3.8, 2.0, 6.6), Vector3(0, 1.9, 0), Vector3(0, 1.9, 0), 46, santa)
	santa.trigger_attack_for_showcase("permafrost_guillotine")
	await shoot(2.4, Vector3(7.6, 1.2, 4.6), Vector3(6.6, 1.0, 5.4), Vector3(0, 2.2, 1.4), Vector3(0, 1.6, 1.8), 50, santa)
	await card("This is not a pony.", 1.5)

	# 4. The list
	action()
	hud.visible = true
	var naughty: Array = []
	for line: String in ["Drank right in front of him", "Got greedy", "Cut an old man's beard", "Kept cutting", "Never did learn"]:
		naughty.append({"text": line, "nice": false})
		hud.get_story().set_list_open(true, {"entries": naughty, "habit_count": 24})
		bus.sfx_requested.emit("guard_block", cam.global_position, 1.5, -8.0)
		await shoot(0.62, Vector3(3, 2, 7), Vector3(3, 2, 7), Vector3(0, 2, 0), Vector3(0, 2, 0), 46, santa)
	await shoot(1.0, Vector3(3, 2, 7), Vector3(3, 2, 7), Vector3(0, 2, 0), Vector3(0, 2, 0), 46, santa)
	hud.get_story().set_list_open(false, {})
	hud.visible = false



func second_half() -> void:
	if not santa.is_active:
		santa.activate_boss(knight)

	# 5. Snowman
	await card("Fight with honour.", 1.4)
	var victim := Vector3(19.86, 0, 4.22)
	santa.global_position = Vector3(-8, 0, -14)
	place(knight, victim * 0.905 + Vector3(0, 0.1, 0), victim)
	await hold(0.3)
	action()
	music(false) # just the wind
	await shoot(1.3, Vector3(16.6, 1.5, 8.6), Vector3(16.9, 1.5, 8.2), Vector3(19.1, 1.1, 4.1), Vector3(19.1, 1.1, 4.1), 40)
	tap("heavy_attack", 14)
	await shoot(2.4, Vector3(16.9, 1.5, 8.2), Vector3(16.9, 1.6, 8.9), Vector3(19.1, 1.1, 4.1), Vector3(20.2, 0.9, 4.0), 46)
	await card("He had a family.", 1.6)

	# 6. Coal
	place(knight, Vector3(0, 0.1, 1.5), Vector3(0, 0, -8))
	santa.global_position = Vector3(0, 0, -8)
	santa.rotation.y = PI
	bus.practice_freeze_boss_ai = false
	santa.force_phase(2)
	bus.music_state_requested.emit("PHASE_2")
	action()
	say("santa_phase2", "Ho... ho... HO!")
	await shoot(2.6, Vector3(3.4, 1.4, 5.2), Vector3(2.4, 1.2, 6.4), Vector3(0, 2.5, 0), Vector3(0, 2.6, 0), 46, santa)
	sub_label.text = "The coal... still BURNS!"
	await shoot(2.0, Vector3(-3.2, 1.0, 6.0), Vector3(-2.2, 1.0, 7.4), Vector3(0, 2.6, 0), Vector3(0, 2.6, 0), 50, santa)
	sub_label.text = ""
	bus.practice_freeze_boss_ai = true
	santa.trigger_attack_for_showcase("coal_bomb_scatter")
	await shoot(2.6, Vector3(7, 3.4, 9), Vector3(5, 3.0, 11), Vector3(0, 2, 2), Vector3(0, 1.4, 4), 58, santa)
	await card("Delivery times may vary.", 1.5)

	# 7. Everything at once
	santa.force_phase(3)
	await hold(0.2)
	bus.music_state_requested.emit("PHASE_3")
	santa.finish_transition()
	santa.global_position = Vector3(0, 0, -8)
	place(knight, Vector3(0, 0.1, 0), Vector3(0, 0, -8))
	santa.trigger_attack_for_showcase("execution_flurry")
	action()
	await shoot(1.5, Vector3(4.4, 2.0, 7.0), Vector3(3.4, 1.7, 6.2), Vector3(0, 1.9, 0), Vector3(0, 1.9, 0), 48, santa)
	santa.global_position = Vector3(0, 0, -8)
	place(knight, Vector3(0, 0.1, 0), Vector3(0, 0, -8))
	santa.trigger_attack_for_showcase("sleigh_sky_dive")
	await shoot(3.0, Vector3(1.4, 1.7, 11.5), Vector3(0.6, 2.4, 11), Vector3(0, 3.6, -4), Vector3(0, 2.4, -2), 60)
	santa.trigger_attack_for_showcase("naughty_list_pillars")
	await shoot(2.0, Vector3(1.5, 8.0, 14), Vector3(0.5, 7.0, 13), Vector3(0, 1.5, 0), Vector3(0, 1.0, 1), 60, santa)

	# 8. You
	black.visible = true
	card_label.text = ""
	santa._clear_active_hazards()
	santa.global_position = Vector3(0, 0, -14)
	place(knight, Vector3(3, 0.1, 12), Vector3(0, 0, -8))
	main._set_arena_phase_visuals(1)
	main._set_environment_phase(1, true)
	await hold(0.5)
	black.visible = false
	bus.practice_god_mode = false
	bus.set_encounter_state("FIGHTING")
	hud.visible = true
	knight.take_hit({"damage": 9999.0, "posture_damage": 0.0, "hit_pos": knight.global_position, "hit_dir": Vector3.BACK, "attacker": santa, "can_be_parried": false})
	await shoot(2.9, Vector3(-2.6, 2.3, 3.4), Vector3(-2.4, 2.2, 3.1), Vector3(0, 1.95, 0), Vector3(0, 1.9, 0), 52, knight)
	hud.visible = false

	# 9. Title
	bus.voice_requested.emit("")
	await card("SAINT NICHOLAS", 1.9, "Lord of Ash & Frost")
	bus.sfx_requested.emit("sleigh_bells", cam.global_position, 1.0, 0.0)
	await card("Free. Unwrapped. Slightly cursed.", 1.8, "github.com/BMKoscak/santa")
	await card("Leave out the cookies.", 1.9, "github.com/BMKoscak/santa")
