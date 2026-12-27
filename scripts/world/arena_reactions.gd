class_name ArenaReactions
extends Node3D
## Makes the yard answer the fight. Heavy blows run through the ground as a wave:
## garlands and lanterns swing, snow slides off trees and poles, fires gutter,
## strings of lights snap, and props near the blow break and stay broken.

const WAVE_SPEED := 34.0 # m/s, how fast a blow travels to distant props
const MAX_MARKS := 20
const MARK_LIFE := 45.0
const MAX_SNAPPED := 4
const POWDER_POOL := 12
const KICK_RADIUS := 0.75
const MARKS := {
	"coal_explosion": ["scorch", 2.3, 2.2],
	"judgement_pillar": ["scorch", 2.0, 3.0],
	"flame_wave": ["scorch", 1.5, 1.4],
	"frost_nova": ["frost", 3.4, 0.0],
	"sky_dive_impact": ["impact", 5.2, 4.0],
	"phase2_burst": ["impact", 6.0, 6.0],
	"phase3_eclipse": ["impact", 7.0, 5.0],
}
# [kind, angle in degrees, distance from the centre]
const PROPS: Array = [
	["snowman", 12.0, 20.3], ["gifts", 40.0, 20.8], ["gifts", 57.0, 21.3], ["snowman", 122.0, 20.6],
	["gifts", 140.0, 20.9], ["snowman", 176.0, 20.6], ["gifts", 192.0, 21.2], ["gifts", 222.0, 20.0],
	["snowman", 318.0, 20.2], ["gifts", 350.0, 21.2],
]

var yard: YuletideWorld
var braziers: Array[Dictionary] = [] # node, flame, level, out_until, topple
var tracks: SnowTracks

var _time := 0.0
var _wave := Vector4(0, 0, 0, 99.0) # x, z, strength, age
var _calls: Array[Dictionary] = []
var _marks: Array[Decal] = []
var _mark_next := 0
var _tex: Dictionary = {}
var _powder: Array[GPUParticles3D] = []
var _powder_next := 0
var _spots: Array[Vector3] = []
var _props: Array[Dictionary] = []
var _pieces: Array[Dictionary] = []
var _snapped := 0
var _window_dip := 0.0
var _tree_snow := 0.75


func _ready() -> void:
	name = "ArenaReactions"
	add_to_group("arena_reactions")
	for kind in ["impact", "scorch", "frost"]:
		_tex[kind] = {
			"albedo": _load("%s_albedo" % kind),
			"normal": _load("%s_normal" % kind),
			"emission": _load("%s_emission" % kind),
		}
	_build_powder()
	_build_props()
	for i in range(18):
		var a := float(i) / 18.0 * TAU
		_spots.append(Vector3(cos(a) * 25.0, 6.4, sin(a) * 25.0))
	for i in range(14):
		var a := float(i) / 14.0 * TAU + 0.2
		if absf(cos(a) * 31.0) > 22.0:
			_spots.append(Vector3(cos(a) * 32.0, 9.0, sin(a) * 32.0))
	GameBus.ground_shock.connect(shock)
	GameBus.camera_juice_requested.connect(_on_juice)
	GameBus.vfx_requested.connect(_on_vfx)
	GameBus.sfx_requested.connect(_on_sfx)


func _load(file: String) -> Texture2D:
	var path := "res://assets/textures/decals/%s.png" % file
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


# ---------------------------------------------------------------------------
# What the fight reports
# ---------------------------------------------------------------------------
func _on_juice(trauma: float, _stop: float, wave: float, _chroma: float, at: Vector3) -> void:
	if trauma >= 0.4:
		shock(at, trauma + wave * 0.45)


func _on_vfx(id: String, at: Vector3, _dir: Vector3, size: float) -> void:
	if not MARKS.has(id) or size < 0.6 or at.z > 24.0 or at.y > 4.0:
		return
	var m: Array = MARKS[id]
	_mark(m[0], at, float(m[1]) * clampf(size, 0.7, 1.4), float(m[2]))
	match str(m[0]):
		"frost":
			_chill(at, 5.5)
		"scorch":
			_break_near(at, 2.4, at)
	if m[0] == "impact" and tracks != null:
		tracks.crater(at, 1.8)


func _on_sfx(id: String, at: Vector3, _pitch: float, _db: float) -> void:
	if at.z > 24.0:
		return
	if id == "boss_slam":
		_mark("impact", at, 2.9, 0.0)
		if tracks != null:
			tracks.crater(at, 1.3)
	elif id == "boss_swing":
		# The wind of the blade lifts loose snow and leans the nearest flames.
		_puff(at + Vector3(0, 0.4, 0), 0.7)
		_gust(at, 7.0, 0.35)


## A blow at `at`. 0.12 is a heavy footstep, 1.5 a meteor.
func shock(at: Vector3, strength: float) -> void:
	if at.z > 26.0:
		return
	if strength > 0.3 and strength >= _wave.z * exp(-_wave.w * 1.6):
		_wave = Vector4(at.x, at.z, minf(strength, 1.4), 0.0)
	if yard != null:
		for s in yard.swings:
			var p: Vector3 = s["at"]
			var d := Vector2(p.x - at.x, p.z - at.z).length()
			var push := strength * 2.6 / (1.0 + d * 0.06)
			_later(d / WAVE_SPEED, _swing.bind(s, Vector3(p.x - at.x, 0, p.z - at.z).normalized() * push))
	if strength < 0.45:
		return
	_gust(at, 9.0 + strength * 10.0, strength * 0.75)
	_break_near(at, 1.2 + strength * 2.6, at)
	_window_dip = maxf(_window_dip, strength)
	_tree_snow = maxf(0.30, _tree_snow - strength * 0.05)
	for node in get_tree().get_nodes_in_group("destructible_pillar"):
		var pillar := node as DestructiblePillar
		if pillar != null and not pillar.is_destroyed():
			var d := pillar.global_position.distance_to(at)
			if d < 7.0 + strength * 14.0:
				_later(d / WAVE_SPEED, pillar.jolt.bind(strength / (1.0 + d * 0.07)))
	for p in _spots:
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if randf() < strength * 0.8 - d * 0.012:
			_later(d / WAVE_SPEED + randf() * 0.25, _puff.bind(p, 1.2 + strength))
	if strength > 0.85:
		_snap_nearest(at)


## The knight's blade passing through the props in front of him.
func strike(origin: Vector3, forward: Vector3, reach: float) -> void:
	for prop in _props:
		if prop["broken"]:
			continue
		var to: Vector3 = prop["at"] - origin
		to.y = 0.0
		if to.length() < reach + 0.5 and (to.length() < 1.2 or to.normalized().dot(forward) > 0.2):
			_break(prop, origin)


func reset() -> void:
	_calls.clear()
	_wave.w = 99.0
	_window_dip = 0.0
	_tree_snow = 0.75
	_snapped = 0
	for d in _marks:
		d.visible = false
	for prop in _props:
		prop["broken"] = false
		for part: Dictionary in prop["parts"]:
			(part["node"] as Node3D).transform = part["home"]
	_pieces.clear()
	for b in braziers:
		b["out_until"] = 0.0
		b["level"] = 1.0
	if yard != null:
		for s in yard.swings:
			s["ang"] = Vector2.ZERO
			s["vel"] = Vector2.ZERO
			s["drop"] = 0.0
			s["drop_vel"] = 0.0
			s["snapped"] = false
			s["flicker"] = 0.0
			(s["node"] as Node3D).basis = s["rest"]
			if s["mat"] != null:
				(s["mat"] as ShaderMaterial).set_shader_parameter("dim", 1.0)


# ---------------------------------------------------------------------------
# Per frame
# ---------------------------------------------------------------------------
func _later(delay: float, what: Callable) -> void:
	_calls.append({"at": _time + delay, "do": what})


func _process(delta: float) -> void:
	_time += delta
	var due: Array[Callable] = []
	for i in range(_calls.size() - 1, -1, -1):
		if float(_calls[i]["at"]) <= _time:
			due.append(_calls[i]["do"])
			_calls.remove_at(i)
	for c in due:
		c.call()

	_wave.w += delta
	if yard != null:
		if _wave.w < 6.0 or _wave.w > 90.0:
			for m in yard.shaken_mats:
				m.set_shader_parameter("shock", Vector4(_wave.x, _wave.y, _wave.z, _wave.w))
		yard.set_tree_snow(_tree_snow)
		_window_dip = maxf(0.0, _window_dip - delta * 1.3)
		yard.window_dim = 1.0 - minf(0.75, _window_dip) * (0.55 + 0.45 * sin(_time * 41.0) * sin(_time * 23.0))
		_update_swings(delta)
	_update_braziers(delta)
	_update_marks(delta)
	_update_pieces(minf(delta, 0.033))
	_touch_props()


func _swing(s: Dictionary, push: Vector3) -> void:
	var local := (s["rest"] as Basis).inverse() * push
	s["vel"] = (s["vel"] as Vector2) + Vector2(-local.z, local.x)
	if push.length() > 0.8:
		s["flicker"] = 1.2


func _update_swings(delta: float) -> void:
	for s in yard.swings:
		var ang: Vector2 = s["ang"]
		var vel: Vector2 = s["vel"]
		var drop: float = s["drop"]
		var target: float = s["drop_to"] if s["snapped"] else 0.0
		var flick: float = s["flicker"]
		if ang.length_squared() + vel.length_squared() < 0.00001 and absf(drop - target) < 0.001 and flick <= 0.0:
			continue
		var f: float = s["freq"]
		vel += (-ang * f * f - vel * 0.55) * delta
		ang = (ang + vel * delta).limit_length(1.1)
		s["ang"] = ang
		s["vel"] = vel
		var dv: float = float(s["drop_vel"]) + ((target - drop) * 26.0 - float(s["drop_vel"]) * 2.6) * delta
		s["drop_vel"] = dv
		s["drop"] = drop + dv * delta
		var span: bool = s["span"]
		var turn := Basis.from_euler(Vector3(ang.x, 0.0, s["drop"] if span else ang.y))
		(s["node"] as Node3D).basis = (s["rest"] as Basis) * turn
		if s["mat"] != null:
			flick = maxf(0.0, flick - delta)
			s["flicker"] = flick
			var dim := 0.02 if s["snapped"] and flick <= 0.0 else (1.0 if flick <= 0.0 or sin(_time * 47.0 + f * 9.0) > -0.1 else 0.12)
			(s["mat"] as ShaderMaterial).set_shader_parameter("dim", dim)


func _snap_nearest(at: Vector3) -> void:
	if _snapped >= MAX_SNAPPED or yard == null:
		return
	var best: Dictionary = {}
	var best_d := 16.0
	for s in yard.swings:
		if not s["span"] or s["snapped"] or not s["can_snap"]:
			continue
		var p: Vector3 = s["at"]
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d < best_d:
			best_d = d
			best = s
	if best.is_empty():
		return
	_snapped += 1
	best["snapped"] = true
	best["flicker"] = 1.6
	GameBus.sfx_requested.emit("ice_shatter", best["at"], 1.3, -4.0)
	_puff(best["at"], 1.5)


# ---------------------------------------------------------------------------
# Fires
# ---------------------------------------------------------------------------
func _gust(at: Vector3, reach: float, amount: float) -> void:
	for b in braziers:
		var d := (b["node"] as Node3D).global_position.distance_to(at)
		if d < reach:
			b["level"] = maxf(0.12, float(b["level"]) - amount * (1.0 - d / reach))


func _chill(at: Vector3, reach: float) -> void:
	for b in braziers:
		var node := b["node"] as Node3D
		if node.global_position.distance_to(at) < reach:
			b["out_until"] = _time + 9.0
			_puff(node.global_position + Vector3(0, 1.6, 0), 0.8)


func _update_braziers(delta: float) -> void:
	for b in braziers:
		var out: bool = float(b["out_until"]) > _time
		var level: float = lerpf(float(b["level"]), 0.0 if out else 1.0, 1.0 - exp(-delta * (6.0 if out else 1.6)))
		b["level"] = level
		(b["flame"] as Node3D).scale = Vector3(0.45 + 0.55 * level, maxf(0.01, level), 0.45 + 0.55 * level)


# ---------------------------------------------------------------------------
# Marks on the ground
# ---------------------------------------------------------------------------
func _mark(kind: String, at: Vector3, radius: float, heat: float) -> void:
	var tex: Dictionary = _tex[kind]
	if tex["albedo"] == null or Vector2(at.x, at.z).length() > 24.5:
		return
	# A blow that sends both an effect and a sound leaves one mark.
	for old in _marks:
		if old.visible and old.get_meta("kind") == kind and float(old.get_meta("age")) < 0.4 and old.position.distance_to(Vector3(at.x, 0, at.z)) < 1.5:
			return
	var d: Decal
	if _marks.size() < MAX_MARKS:
		d = Decal.new()
		d.upper_fade = 0.6
		d.lower_fade = 0.3
		add_child(d)
		_marks.append(d)
	else:
		d = _marks[_mark_next]
		_mark_next = (_mark_next + 1) % MAX_MARKS
	d.texture_albedo = tex["albedo"]
	d.texture_normal = tex["normal"]
	d.texture_emission = tex["emission"]
	d.size = Vector3(radius * 2.0, 0.5, radius * 2.0)
	d.position = Vector3(at.x, 0.0, at.z)
	d.rotation.y = randf() * TAU
	d.set_meta("kind", kind)
	d.set_meta("age", 0.0)
	d.set_meta("heat", heat)
	d.visible = true


func _update_marks(delta: float) -> void:
	for d in _marks:
		if not d.visible:
			continue
		var age := float(d.get_meta("age")) + delta
		d.set_meta("age", age)
		d.modulate.a = smoothstep(0.0, 0.12, age) * (1.0 - smoothstep(MARK_LIFE * 0.7, MARK_LIFE, age))
		d.emission_energy = float(d.get_meta("heat")) * exp(-age * 0.45)
		if age > MARK_LIFE:
			d.visible = false


# ---------------------------------------------------------------------------
# Powder snow
# ---------------------------------------------------------------------------
func _build_powder() -> void:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var soft := GradientTexture2D.new()
	soft.gradient = grad
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 64
	soft.height = 64
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = soft
	mat.albedo_color = Color(0.80, 0.88, 1.0)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.roughness = 1.0
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 0.5
	var quad := QuadMesh.new()
	quad.material = mat
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.6
	proc.direction = Vector3.UP
	proc.spread = 75.0
	proc.initial_velocity_min = 0.3
	proc.initial_velocity_max = 1.9
	proc.gravity = Vector3(-0.4, -3.4, 0.2)
	proc.damping_min = 0.6
	proc.damping_max = 1.4
	proc.scale_min = 0.25
	proc.scale_max = 1.1
	proc.scale_curve = grow_tex
	proc.color_ramp = ramp
	for i in range(POWDER_POOL):
		var p := GPUParticles3D.new()
		p.amount = 34
		p.lifetime = 1.9
		p.one_shot = true
		p.explosiveness = 0.86
		p.emitting = false
		p.process_material = proc
		p.draw_pass_1 = quad
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3(-5, -8, -5), Vector3(10, 12, 10))
		add_child(p)
		_powder.append(p)


func _puff(at: Vector3, size: float) -> void:
	var p := _powder[_powder_next]
	_powder_next = (_powder_next + 1) % POWDER_POOL
	p.global_position = at
	p.scale = Vector3.ONE * size
	p.restart()
	p.emitting = true


# ---------------------------------------------------------------------------
# Snowmen and stacks of presents
# ---------------------------------------------------------------------------
func _std(c: Color, metal := 0.0, rough := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m


func _build_props() -> void:
	var snow := WorldAssets.make_soft_snow()
	var coal := _std(Color(0.012, 0.012, 0.014), 0.1, 0.5)
	var carrot := _std(Color(0.75, 0.22, 0.03))
	var gold := _std(Color(0.75, 0.50, 0.17), 0.85, 0.32)
	var papers: Array[StandardMaterial3D] = [_std(Color(0.34, 0.02, 0.03), 0.0, 0.45), _std(Color(0.03, 0.14, 0.09), 0.0, 0.45), _std(Color(0.55, 0.52, 0.45), 0.0, 0.5)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 612
	for spec: Array in PROPS:
		var a := deg_to_rad(float(spec[1]))
		var at := Vector3(cos(a), 0.0, sin(a)) * float(spec[2])
		var prop := {"kind": spec[0], "at": at, "broken": false, "parts": [] as Array[Dictionary]}
		var face := Basis(Vector3.UP, atan2(at.x, at.z) + rng.randf_range(-0.4, 0.4))
		if spec[0] == "snowman":
			for b: Array in [[0.40, 0.52], [1.08, 0.39], [1.62, 0.27]]:
				_part(prop, _ball(b[1]), snow, at + Vector3(0, b[0], 0), face)
			_part(prop, _cone(0.045, 0.34), carrot, at + face * Vector3(0, 1.63, -0.40), face * Basis(Vector3.RIGHT, -PI * 0.5))
			var hat := _part(prop, _tube(0.36, 0.05), coal, at + Vector3(0, 1.83, 0), face)
			_child(hat, _tube(0.22, 0.34), coal, Vector3(0, 0.18, 0))
			for side: float in [-1.0, 1.0]:
				_part(prop, _cone(0.03, 0.85), coal, at + face * Vector3(side * 0.66, 1.18, 0), face * Basis(Vector3.BACK, -side * 1.05))
				_part(prop, _ball(0.035), coal, at + face * Vector3(side * 0.09, 1.70, -0.245), face)
		else:
			var base := 0.0
			for k in range(rng.randi_range(2, 4)):
				var size := Vector3(rng.randf_range(0.55, 0.95), rng.randf_range(0.38, 0.62), rng.randf_range(0.55, 0.9)) * (1.0 - 0.17 * k)
				var spin := Basis(Vector3.UP, rng.randf() * TAU)
				var off := Vector3.ZERO if k < 2 else Vector3(rng.randf_range(0.75, 0.95), 0, rng.randf_range(-0.4, 0.4))
				if k == 2:
					base = 0.0
				var box := _part(prop, _box(size), papers[(k + int(spec[1])) % 3], at + off + Vector3(0, base + size.y * 0.5, 0), spin)
				_child(box, _box(Vector3(size.x * 0.15, size.y * 1.015, size.z * 1.015)), gold, Vector3.ZERO)
				_child(box, _box(Vector3(size.x * 1.015, size.y * 1.015, size.z * 0.15)), gold, Vector3.ZERO)
				var cap := _child(box, _ball(1.0), snow, Vector3(0, size.y * 0.5, 0))
				cap.scale = Vector3(size.x * 0.46, 0.07, size.z * 0.46)
				base += size.y
		_props.append(prop)


func _part(prop: Dictionary, mesh: Mesh, mat: Material, at: Vector3, turn: Basis) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = Transform3D(turn, at)
	add_child(mi)
	(prop["parts"] as Array[Dictionary]).append({"node": mi, "home": mi.transform, "low": mesh.get_aabb().size[mesh.get_aabb().get_shortest_axis_index()] * 0.5})
	return mi


func _child(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


func _ball(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 20
	m.rings = 10
	return m


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _tube(r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 16
	return m


func _cone(r: float, h: float) -> CylinderMesh:
	var m := _tube(r, h)
	m.top_radius = 0.004
	m.radial_segments = 7
	return m


func _break_near(at: Vector3, reach: float, from: Vector3) -> void:
	for prop in _props:
		if not prop["broken"] and Vector2(prop["at"].x - at.x, prop["at"].z - at.z).length() < reach:
			_break(prop, from)


func _break(prop: Dictionary, from: Vector3) -> void:
	prop["broken"] = true
	var at: Vector3 = prop["at"]
	var away := Vector3(at.x - from.x, 0, at.z - from.z).normalized()
	for part: Dictionary in prop["parts"]:
		var out := (away + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8))).normalized()
		_pieces.append({
			"node": part["node"], "low": part["low"], "rest": false,
			"vel": out * randf_range(2.0, 5.5) + Vector3.UP * randf_range(2.0, 5.0),
			"spin": Vector3(randf_range(-7, 7), randf_range(-5, 5), randf_range(-7, 7)),
		})
	_puff(at + Vector3(0, 0.8, 0), 1.1)
	GameBus.sfx_requested.emit("dodge_roll" if prop["kind"] == "snowman" else "guard_block", at, 0.8, -5.0)


## Rolling knights and wading saints knock props over.
func _touch_props() -> void:
	for node in get_tree().get_nodes_in_group("boss"):
		var boss := node as Node3D
		if boss != null and boss.global_position.y < 1.5:
			_break_near(boss.global_position, 1.75, boss.global_position)
	for node in get_tree().get_nodes_in_group("player"):
		var player := node as CharacterBody3D
		if player != null and Vector2(player.velocity.x, player.velocity.z).length() > 7.0:
			_break_near(player.global_position, 1.0, player.global_position)


func _update_pieces(delta: float) -> void:
	if _pieces.is_empty():
		return
	var walkers: Array[CharacterBody3D] = []
	for group in ["player", "boss"]:
		for node in get_tree().get_nodes_in_group(group):
			if node is CharacterBody3D:
				walkers.append(node)
	for piece in _pieces:
		var node := piece["node"] as Node3D
		if piece["rest"]:
			for w in walkers:
				var to := node.global_position - w.global_position
				to.y = 0.0
				if to.length() < KICK_RADIUS and w.velocity.length() > 1.5:
					piece["rest"] = false
					piece["vel"] = (to.normalized() + w.velocity.normalized()) * minf(w.velocity.length(), 7.0) * 0.4 + Vector3.UP * 1.4
					piece["spin"] = Vector3(randf_range(-5, 5), randf_range(-4, 4), randf_range(-5, 5))
			continue
		var vel: Vector3 = piece["vel"]
		vel.y -= 17.0 * delta
		node.position += vel * delta
		var spin: Vector3 = piece["spin"]
		if spin.length() > 0.05:
			node.basis = Basis(spin.normalized(), spin.length() * delta) * node.basis
		var flat := Vector2(node.position.x, node.position.z)
		if flat.length() > 24.2:
			flat = flat.normalized() * 24.2
			node.position.x = flat.x
			node.position.z = flat.y
			vel.x *= -0.3
			vel.z *= -0.3
		var low: float = piece["low"]
		if node.position.y < low:
			node.position.y = low
			if vel.y < -2.0:
				vel = Vector3(vel.x * 0.6, -vel.y * 0.28, vel.z * 0.6)
				piece["spin"] = spin * 0.55
			else:
				vel = Vector3(vel.x, 0, vel.z).move_toward(Vector3.ZERO, 9.0 * delta)
				piece["spin"] = spin.move_toward(Vector3.ZERO, 16.0 * delta)
				if vel.length() < 0.1 and (piece["spin"] as Vector3).length() < 0.3:
					piece["rest"] = true
		piece["vel"] = vel
