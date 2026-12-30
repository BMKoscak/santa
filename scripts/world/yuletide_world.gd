class_name YuletideWorld
extends Node3D

## Moonlit cathedral yard around the boss arena: candle-lit giant fir, snow-laden
## forest, candy-cane fence with garlands, gothic facade with the midnight clock,
## rolling snowfield and mountains. Everything is decorative except the invisible
## boundary wall; repeated objects are MultiMeshes to keep draw calls low.

const FENCE_R := 25.2
const POLES := 14
const TREE_POS := Vector3(-24.5, 0.0, -23.5)
const TREE_HEIGHT := 24.0
const FACADE_Z := -33.0
const CLOCK_POS := Vector3(0.0, 15.2, -32.3)
const NUMERALS: Array[String] = ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]

var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _stone: ShaderMaterial
var _iron: StandardMaterial3D
var _gold: StandardMaterial3D
var _wax: StandardMaterial3D
var _snow: ShaderMaterial
var _soft_snow: ShaderMaterial
var _pine: ShaderMaterial
## Hanging things that ArenaReactions swings: spans of garland and lanterns.
var swings: Array[Dictionary] = []
## Materials with a `shock` uniform.
var shaken_mats: Array[ShaderMaterial] = []
var window_dim := 1.0
var _clock_mat: ShaderMaterial
var _clock_light: OmniLight3D
var _window_mat: StandardMaterial3D
var _minute_hand: Node3D
var _hour_hand: Node3D
var _warm_lights: Array[OmniLight3D] = []
var _warm_base: Array[float] = []
var _glow_mats: Array[ShaderMaterial] = []
var _time := 0.0
var _minutes_to_midnight := 12.0
var _minutes_target := 12.0


func _ready() -> void:
	_rng.seed = 1225
	_noise.seed = 24
	_noise.frequency = 0.018
	_noise.fractal_octaves = 4
	_init_materials()
	_build_snowfield()
	_build_mountains()
	_build_boundary()
	_build_candy_poles()
	_build_hero_tree()
	_build_forest()
	_build_cathedral()
	_build_dressing()


func _process(delta: float) -> void:
	_time += delta
	for i in range(_warm_lights.size()):
		_warm_lights[i].light_energy = _warm_base[i] * (1.0 + sin(_time * 6.1 + float(i) * 2.3) * 0.07 + sin(_time * 13.7 + float(i)) * 0.04)
	_window_mat.emission_energy_multiplier = 1.7 * window_dim
	if absf(_minutes_to_midnight - _minutes_target) > 0.01:
		_minutes_to_midnight = lerpf(_minutes_to_midnight, _minutes_target, 1.0 - exp(-delta * 0.8))
		_set_clock(_minutes_to_midnight)


func set_tree_snow(amount: float) -> void:
	_pine.set_shader_parameter("snow_amount", amount)


func _add_swing(node: Node3D, at: Vector3, freq: float, mat: ShaderMaterial, span := false, can_snap := false, drop_to := 0.0) -> void:
	swings.append({"node": node, "rest": node.basis, "at": at, "freq": freq, "mat": mat, "span": span, "can_snap": can_snap, "drop_to": drop_to,
		"ang": Vector2.ZERO, "vel": Vector2.ZERO, "drop": 0.0, "drop_vel": 0.0, "snapped": false, "flicker": 0.0})


func set_phase(phase: int) -> void:
	_minutes_target = [12.0, 5.0, 0.0][phase - 1]
	_clock_mat.set_shader_parameter("glow_a", [Color(1.0, 0.42, 0.10), Color(1.0, 0.20, 0.06), Color(0.85, 0.03, 0.03)][phase - 1])
	_clock_mat.set_shader_parameter("glow_b", [Color(1.0, 0.76, 0.34), Color(1.0, 0.48, 0.16), Color(1.0, 0.18, 0.08)][phase - 1])
	_clock_light.light_color = [Color(1.0, 0.56, 0.22), Color(1.0, 0.30, 0.12), Color(1.0, 0.10, 0.08)][phase - 1]
	_window_mat.emission = [Color(1.0, 0.62, 0.28), Color(1.0, 0.36, 0.14), Color(0.8, 0.07, 0.04)][phase - 1]
	for m in _glow_mats:
		m.set_shader_parameter("energy", [3.0, 2.6, 1.5][phase - 1])
	for i in range(_warm_base.size()):
		_warm_base[i] = float(_warm_lights[i].get_meta("base")) * [1.0, 0.9, 0.5][phase - 1]


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
func _init_materials() -> void:
	_stone = ShaderMaterial.new()
	_stone.shader = preload("res://shaders/stone_snow.gdshader")
	_stone.set_shader_parameter("albedo_tex", WorldAssets.load_tex("res://assets/pbr/world/castle_brick_broken_06/albedo.png", true))
	_stone.set_shader_parameter("normal_tex", WorldAssets.load_tex("res://assets/pbr/world/castle_brick_broken_06/normal.png", false))
	_iron = _std(Color(0.035, 0.037, 0.045), 0.75, 0.45)
	_gold = _std(Color(0.75, 0.50, 0.17), 0.9, 0.3)
	_wax = _std(Color(0.80, 0.74, 0.62), 0.0, 0.5)
	_wax.emission_enabled = true
	_wax.emission = Color(1.0, 0.45, 0.14)
	_wax.emission_energy_multiplier = 0.22
	_snow = ShaderMaterial.new()
	_snow.shader = preload("res://shaders/snow_rock.gdshader")
	_soft_snow = WorldAssets.make_soft_snow()
	_pine = ShaderMaterial.new()
	_pine.shader = preload("res://shaders/pine.gdshader")
	shaken_mats.append(_pine)


func _std(c: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m


func _glow(c: Color, hot: Color, flicker: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/glow_point.gdshader")
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("hot_color", hot)
	m.set_shader_parameter("flicker", flicker)
	_glow_mats.append(m)
	return m


func _add(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _multi(parent: Node3D, mesh: Mesh, mat: Material, xf: Array[Transform3D], shadows := false) -> MultiMeshInstance3D:
	return HairBuilder.commit(parent, "Batch", xf, mesh, mat, shadows, _rng)


func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


func _cyl(top: float, bottom: float, height: float, seg := 8) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = seg
	c.rings = 1
	return c


func _ball(r: float, seg := 10) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = seg / 2
	return s


func _lathe(profile: Array, seg := 16) -> ArrayMesh:
	var p: Array[Vector2] = []
	p.assign(profile)
	return ModelFactory._build_lathe_mesh(p, seg)


func _warm_light(pos: Vector3, energy: float, radius: float, color := Color(1.0, 0.60, 0.26)) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = radius
	l.omni_attenuation = 1.3
	l.set_meta("base", energy)
	add_child(l)
	_warm_lights.append(l)
	_warm_base.append(energy)
	return l


func _polar(angle: float, r: float, y := 0.0) -> Vector3:
	return Vector3(cos(angle) * r, y, sin(angle) * r)


func _in_ravine(x: float, z: float) -> float:
	return smoothstep(21.0, 13.0, absf(x)) * smoothstep(25.0, 29.0, z)


func _ground_height(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var h := -0.12 + smoothstep(27.0, 90.0, r) * 7.0
	h += _noise.get_noise_2d(x * 2.2, z * 2.2) * 2.4 * smoothstep(26.5, 40.0, r)
	return lerpf(h, -17.0, _in_ravine(x, z))


# ---------------------------------------------------------------------------
# Terrain
# ---------------------------------------------------------------------------
func _polar_mesh(radii: Array[float], segs: int, height: Callable) -> ArrayMesh:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for r in radii:
		for i in range(segs):
			var a := float(i) / float(segs) * TAU
			var x := cos(a) * r
			var z := sin(a) * r
			v.append(Vector3(x, height.call(x, z), z))
	var n := PackedVector3Array()
	n.resize(v.size())
	for ri in range(radii.size() - 1):
		for i in range(segs):
			var a := ri * segs + i
			var b := ri * segs + (i + 1) % segs
			var c := a + segs
			var d := b + segs
			for tri: Array in [[a, b, c], [b, d, c]]:
				var fn := (v[tri[2]] - v[tri[0]]).cross(v[tri[1]] - v[tri[0]])
				if fn.y < 0.0:
					fn = -fn
				for k: int in tri:
					n[k] += fn
			idx.append_array(PackedInt32Array([a, b, c, b, d, c]))
	for i in range(n.size()):
		n[i] = n[i].normalized()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _build_snowfield() -> void:
	var radii: Array[float] = []
	for i in range(56):
		radii.append(25.0 + pow(float(i) / 55.0, 1.5) * 85.0)
	var mi := _add(self, _polar_mesh(radii, 200, _ground_height), _snow, Vector3.ZERO)
	mi.name = "Snowfield"


func _build_mountains() -> void:
	var ridge := FastNoiseLite.new()
	ridge.seed = 7
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge.fractal_octaves = 5
	ridge.frequency = 0.0085
	var height := func(x: float, z: float) -> float:
		var r := Vector2(x, z).length()
		var env := smoothstep(98.0, 158.0, r)
		return 2.0 + env * (14.0 + 58.0 * pow(maxf(0.0, ridge.get_noise_2d(x, z) * 0.5 + 0.5), 1.7))
	var radii: Array[float] = []
	for i in range(34):
		radii.append(lerpf(98.0, 205.0, float(i) / 33.0))
	var mat := _snow.duplicate() as ShaderMaterial
	mat.set_shader_parameter("detail_scale", 0.07)
	mat.set_shader_parameter("slope_start", 0.52)
	mat.set_shader_parameter("slope_end", 0.86)
	var mi := _add(self, _polar_mesh(radii, 260, height), mat, Vector3.ZERO)
	mi.name = "Mountains"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------------------
# Boundary: low wall, iron fence and an invisible collision ring
# ---------------------------------------------------------------------------
func _build_boundary() -> void:
	var body := StaticBody3D.new()
	body.name = "ArenaBoundary"
	body.collision_layer = CombatTypes.LAYER_WORLD
	body.collision_mask = 0
	add_child(body)
	var n := 56
	var seg_len := TAU * FENCE_R / float(n)
	var walls: Array[Transform3D] = []
	var caps: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	var bars: Array[Transform3D] = []
	var spikes: Array[Transform3D] = []
	for i in range(n):
		var a := (float(i) + 0.5) / float(n) * TAU
		var p := _polar(a, FENCE_R)
		if p.z > 20.0 and absf(p.x) < 5.6:
			continue
		var b := Basis(Vector3.UP, -a + PI * 0.5)
		var shape := BoxShape3D.new()
		shape.size = Vector3(seg_len + 0.3, 8.0, 1.0)
		var col := CollisionShape3D.new()
		col.shape = shape
		col.transform = Transform3D(b, p + Vector3(0, 4.0, 0))
		body.add_child(col)
		walls.append(Transform3D(b, p + Vector3(0, 0.38, 0)))
		caps.append(Transform3D(b.scaled_local(Vector3(seg_len * 0.80, 0.15 + _rng.randf() * 0.04, 0.50)), p + Vector3(0, 0.76, 0)))
		rails.append(Transform3D(b, p + Vector3(0, 1.25, 0)))
		rails.append(Transform3D(b, p + Vector3(0, 2.35, 0)))
		for k in range(6):
			var off := (float(k) + 0.5) / 6.0 - 0.5
			var q := p + b.x * off * seg_len
			bars.append(Transform3D(b, q + Vector3(0, 1.65, 0)))
			spikes.append(Transform3D(b, q + Vector3(0, 2.72, 0)))
	_multi(self, _box(Vector3(seg_len + 0.12, 0.8, 0.75)), _stone, walls, true)
	_multi(self, _ball(1.0, 14), _soft_snow, caps)
	_multi(self, _box(Vector3(seg_len + 0.05, 0.055, 0.055)), _iron, rails)
	_multi(self, _cyl(0.022, 0.022, 1.9, 5), _iron, bars, true)
	_multi(self, _lathe([Vector2(0.01, -0.14), Vector2(0.055, 0.0), Vector2(0.003, 0.22)], 5), _iron, spikes)


# ---------------------------------------------------------------------------
# Candy-cane poles, garlands and string lights
# ---------------------------------------------------------------------------
func _build_candy_poles() -> void:
	var candy := ShaderMaterial.new()
	candy.shader = preload("res://shaders/candy_stripe.gdshader")
	candy.set_shader_parameter("pitch", 9.0)
	shaken_mats.append(candy)
	candy.set_shader_parameter("snow_amount", 0.75)
	var path: Array[Vector3] = [Vector3(0, -0.2, 0), Vector3(0, 1.8, 0), Vector3(0, 3.7, 0), Vector3(0, 5.4, 0)]
	for i in range(1, 13):
		var a := float(i) / 12.0 * PI * 1.12
		path.append(Vector3(0, 5.6 + sin(a) * 1.05, 0.85 - cos(a) * 0.85))
	var pole := ModelFactory._build_tube_along_curve(path, ModelFactory._linear_radii(0.24, 0.17, path.size() - 1), 16)
	var hook: Vector3 = path[path.size() - 1]
	var poles: Array[Transform3D] = []
	var drifts: Array[Transform3D] = []
	var caps: Array[Transform3D] = []
	var tops: Array[Vector3] = []
	for i in range(POLES):
		var a := PI * 0.5 + (float(i) + 0.5) / float(POLES) * TAU
		var p := _polar(a, FENCE_R + 0.1)
		# Local +Z leans the hook inward over the arena
		var b := Basis(Vector3.UP, -a - PI * 0.5)
		if i == 0 or i == POLES - 1:
			# The gatehouse stands here, so the garland is tied to its wall instead.
			tops.append(Vector3(11.3 * signf(p.x), 5.4, 23.5))
			continue
		poles.append(Transform3D(b, p))
		drifts.append(Transform3D(b.scaled_local(Vector3(1.0, 0.55, 0.9)), p))
		caps.append(Transform3D(b.scaled_local(Vector3(0.21, 0.13, 0.55)), p + b * Vector3(0, 6.80, 0.85)))
		tops.append(p + Vector3(0, 5.3, 0))
		_build_lantern(p + b * hook, i % 2 == 0)
	_multi(self, pole, candy, poles, true)
	_multi(self, _ball(1.0, 16), _soft_snow, drifts)
	_multi(self, _ball(1.0, 12), _soft_snow, caps)

	var needle := HairBuilder.make_material(Color(0.010, 0.030, 0.022), Color(0.075, 0.16, 0.105), 0.02)
	needle.set_shader_parameter("backlight_amount", 0.05)
	var ball_red := _std(Color(0.45, 0.015, 0.02), 0.55, 0.16)
	var core := _std(Color(0.015, 0.03, 0.022), 0.0, 1.0)
	for i in range(POLES - 1):
		# Each span hangs from its own frame: x runs pole to pole, so it swings about x and drops about z.
		var chord := tops[i + 1] - tops[i]
		var x := chord.normalized()
		var z := x.cross(Vector3.UP).normalized()
		var span := Node3D.new()
		span.name = "GarlandSpan_%d" % i
		span.transform = Transform3D(Basis(x, z.cross(x), z), tops[i])
		add_child(span)
		var reach := chord.length()
		var pts: Array[Vector3] = []
		for k in range(17):
			var t := float(k) / 16.0
			pts.append(Vector3(reach * t, -1.7 * 4.0 * t * (1.0 - t), 0))
		_add(span, ModelFactory._build_tube_along_curve(pts, ModelFactory._linear_radii(0.09, 0.09, 16), 7), core, Vector3.ZERO)
		HairBuilder.fur_on_path(span, "Garland", pts, 0.07, 1300, 0.26, 0.022, needle, 0.35, 100 + i)
		var bulbs: Array[Transform3D] = []
		var balls_red: Array[Transform3D] = []
		var balls_gold: Array[Transform3D] = []
		for k in range(26):
			var f := (float(k) + 0.5) / 26.0 * 16.0
			var q := pts[int(f)].lerp(pts[int(f) + 1], fmod(f, 1.0))
			bulbs.append(Transform3D(Basis(), q + Vector3(_rng.randf_range(-0.16, 0.16), _rng.randf_range(-0.24, 0.05), _rng.randf_range(-0.16, 0.16))))
		for k in range(2, 16, 2):
			var target := balls_red if k % 4 == 0 else balls_gold
			target.append(Transform3D(Basis().scaled(Vector3.ONE * _rng.randf_range(0.8, 1.25)), pts[k] - Vector3(0, 0.28, 0)))
		var glow := _glow(Color(1.0, 0.55, 0.16), Color(1.0, 0.78, 0.40), 0.15)
		_multi(span, _ball(0.045, 8), glow, bulbs)
		_multi(span, _ball(0.13, 16), ball_red, balls_red)
		_multi(span, _ball(0.12, 16), _gold, balls_gold)
		_add_swing(span, (tops[i] + tops[i + 1]) * 0.5, 2.7, glow, true, i > 0 and i < POLES - 2, -asin(clampf(4.9 / reach, 0.0, 0.9)))


func _build_lantern(pos: Vector3, lit: bool) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	_add(root, _cyl(0.012, 0.012, 0.35, 5), _iron, Vector3(0, -0.15, 0))
	_add(root, _lathe([Vector2(0.24, -0.38), Vector2(0.15, -0.26), Vector2(0.03, -0.18)], 6), _iron, Vector3.ZERO)
	_add(root, _lathe([Vector2(0.17, -0.86), Vector2(0.20, -0.80)], 6), _iron, Vector3.ZERO)
	for i in range(6):
		var a := float(i) / 6.0 * TAU
		_add(root, _cyl(0.013, 0.013, 0.46, 4), _iron, Vector3(cos(a) * 0.17, -0.6, sin(a) * 0.17))
	var one: Array[Transform3D] = [Transform3D(Basis(), Vector3(0, -0.70, 0))]
	_multi(root, _flame_mesh(0.07, 0.28), _glow(Color(1.0, 0.45, 0.10), Color(1.0, 0.82, 0.45), 0.4), one)
	if lit:
		_warm_light(pos + Vector3(0, -0.7, 0), 3.2, 12.0)
	_add_swing(root, pos, 3.6, null)


func _flame_mesh(r: float, h: float) -> ArrayMesh:
	return _lathe([Vector2(0.004, 0.0), Vector2(r, h * 0.26), Vector2(r * 0.72, h * 0.52), Vector2(0.002, h)], 7)


# ---------------------------------------------------------------------------
# Firs
# ---------------------------------------------------------------------------
## Appends one bough of tapered blades. +dir is outward.
func _bough(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, c: PackedColorArray, origin: Vector3, dir: Vector3, length: float, blades: int, width: float) -> void:
	var side := dir.cross(Vector3.UP).normalized()
	for i in range(blades):
		var t := _rng.randf()
		var s := -1.0 if i % 2 == 0 else 1.0
		var sag := Vector3.DOWN * t * t * length * 0.22
		var base := origin + dir * length * t + sag
		var l := length * lerpf(0.46, 0.16, t) * _rng.randf_range(0.7, 1.2)
		var up_blade := _rng.randf() < 0.45
		var d := (dir * _rng.randf_range(0.5, 1.0) + side * s * _rng.randf_range(0.2, 1.0) + Vector3.UP * (0.12 if up_blade else -_rng.randf_range(0.15, 0.75))).normalized()
		var w := d.cross(Vector3.UP).normalized() * width * l
		var nn := (Vector3.UP * (1.0 if up_blade else 0.35) + dir * 0.5 + side * s * 0.35).normalized()
		var snow := _rng.randf_range(0.45, 1.0) if up_blade else _rng.randf_range(0.0, 0.42)
		var rnd := _rng.randf()
		for vert: Array in [[base - w, 0.0], [base + w, 0.0], [base + d * l, 1.0]]:
			v.append(vert[0])
			n.append(nn)
			uv.append(Vector2(0.0, vert[1]))
			c.append(Color(snow, rnd, 0.0))


func _commit_soup(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, c: PackedColorArray) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Unit-height fir (1 m tall) for the forest.
func _fir_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	for k in range(6):
		var a0 := float(k) / 6.0 * TAU
		var a1 := float(k + 1) / 6.0 * TAU
		for p: Vector3 in [_polar(a0, 0.022), _polar(a1, 0.022), Vector3(0, 0.9, 0)]:
			v.append(p)
			n.append(_polar((a0 + a1) * 0.5, 1.0))
			uv.append(Vector2.ZERO)
			c.append(Color(0, 0.5, 1))
	var tiers := 17
	for t in range(tiers):
		var f := float(t) / float(tiers - 1)
		var y := lerpf(0.10, 0.93, pow(f, 0.9))
		var reach := lerpf(0.235, 0.035, f) * _rng.randf_range(0.88, 1.12)
		var count := int(lerpf(12.0, 6.0, f))
		var phase := _rng.randf() * TAU
		for b in range(count):
			var a := phase + float(b) / float(count) * TAU + _rng.randf_range(-0.15, 0.15)
			var dir := Vector3(cos(a), lerpf(-0.42, 0.25, f), sin(a)).normalized()
			_bough(v, n, uv, c, Vector3(0, y, 0), dir, reach * _rng.randf_range(0.85, 1.15), 26, 0.26)
	return _commit_soup(v, n, uv, c)


func _build_forest() -> void:
	var meshes: Array[ArrayMesh] = [_fir_mesh(), _fir_mesh(), _fir_mesh()]
	# One MultiMesh per sector and variant so off-screen sectors are culled.
	var buckets: Dictionary = {}
	var placed := 0
	var tries := 0
	while placed < 430 and tries < 6000:
		tries += 1
		var a := _rng.randf() * TAU
		var r := 31.0 + pow(_rng.randf(), 0.8) * 62.0
		var p := _polar(a, r)
		if absf(p.x) < 22.0 and p.z > 22.0:
			continue
		if absf(p.x) < 25.0 and p.z < -24.0 and p.z > -74.0:
			continue
		if Vector2(p.x - TREE_POS.x, p.z - TREE_POS.z).length() < 12.0:
			continue
		p.y = _ground_height(p.x, p.z) - 0.4
		var h := _rng.randf_range(8.0, 17.0) * lerpf(0.75, 1.15, (r - 31.0) / 62.0)
		var key := "%d_%d" % [int(a / TAU * 8.0), placed % 3]
		if not buckets.has(key):
			buckets[key] = [] as Array[Transform3D]
		(buckets[key] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(h * _rng.randf_range(0.85, 1.2), h, h)), p))
		placed += 1
	for key: String in buckets:
		_multi(self, meshes[int(key.get_slice("_", 1))], _pine, buckets[key])


func _build_hero_tree() -> void:
	var root := Node3D.new()
	root.name = "CandleTree"
	root.position = TREE_POS
	add_child(root)
	_add(root, _cyl(0.08, 0.75, TREE_HEIGHT, 12), _std(Color(0.05, 0.033, 0.024), 0.0, 0.95), Vector3(0, TREE_HEIGHT * 0.5, 0))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	_bough(v, n, uv, c, Vector3.ZERO, Vector3(0, 0, 1), 1.0, 170, 0.12)
	var bough := _commit_soup(v, n, uv, c)
	var boughs: Array[Transform3D] = []
	var candles: Array[Transform3D] = []
	var flames: Array[Transform3D] = []
	var red: Array[Transform3D] = []
	var gold: Array[Transform3D] = []
	var tiers := 34
	for t in range(tiers):
		var f := float(t) / float(tiers - 1)
		var y := lerpf(1.7, TREE_HEIGHT - 0.5, pow(f, 0.92))
		var reach := lerpf(7.8, 0.7, pow(f, 0.88))
		var count := int(lerpf(30.0, 7.0, f))
		var phase := float(t) * 0.7
		for b in range(count):
			var a := phase + float(b) / float(count) * TAU + _rng.randf_range(-0.08, 0.08)
			var l := reach * _rng.randf_range(0.82, 1.12)
			var dir := Vector3(sin(a), lerpf(-0.30, 0.35, f), cos(a)).normalized()
			var x := Vector3.UP.cross(dir).normalized()
			var basis := Basis(x, dir.cross(x), dir)
			boughs.append(Transform3D(basis.scaled_local(Vector3.ONE * l), Vector3(0, y, 0)))
			var tip := Vector3(0, y, 0) + dir * l * 0.90 + Vector3(0, -0.19 * l, 0)
			if b % 2 == t % 2:
				candles.append(Transform3D(Basis(), tip + Vector3(0, 0.16, 0)))
				flames.append(Transform3D(Basis(), tip + Vector3(0, 0.31, 0)))
			elif _rng.randf() < 0.6:
				(red if _rng.randf() < 0.55 else gold).append(Transform3D(Basis().scaled(Vector3.ONE * _rng.randf_range(0.8, 1.5)), tip - Vector3(0, 0.25, 0)))
	var needles := _pine.duplicate() as ShaderMaterial
	needles.set_shader_parameter("snow_amount", 0.55)
	needles.set_shader_parameter("sway", 0.01)
	needles.set_shader_parameter("bough", 1.0)
	shaken_mats.append(needles)
	_multi(root, bough, needles, boughs)
	# Ring of votive candles in the snow round the trunk
	for i in range(120):
		var p := _polar(_rng.randf() * TAU, _rng.randf_range(5.8, 9.4))
		if (p + TREE_POS).length() < FENCE_R + 1.2:
			continue
		var s := _rng.randf_range(1.0, 2.4)
		p.y = _ground_height(p.x + TREE_POS.x, p.z + TREE_POS.z) + 0.15 * s
		candles.append(Transform3D(Basis().scaled(Vector3(1.8, s, 1.8)), p))
		flames.append(Transform3D(Basis().scaled(Vector3.ONE * 1.3), p + Vector3(0, 0.15 * s, 0)))
	_multi(root, _cyl(0.035, 0.04, 0.30, 7), _wax, candles)
	_multi(root, _flame_mesh(0.055, 0.24), _glow(Color(1.0, 0.45, 0.10), Color(1.0, 0.80, 0.42), 0.45), flames)
	_multi(root, _ball(0.15, 14), _std(Color(0.45, 0.012, 0.02), 0.55, 0.16), red)
	_multi(root, _ball(0.14, 14), _gold, gold)
	# Star
	var star_mat := _std(Color(1.0, 0.75, 0.3), 0.6, 0.3)
	star_mat.emission_enabled = true
	star_mat.emission = Color(1.0, 0.68, 0.28)
	star_mat.emission_energy_multiplier = 3.0
	for i in range(4):
		_add(root, _lathe([Vector2(0.01, -1.1), Vector2(0.16, 0.0), Vector2(0.01, 1.1)], 4), star_mat, Vector3(0, TREE_HEIGHT + 0.7, 0), Vector3(0, PI * 0.25, float(i) * PI * 0.25), Vector3.ONE * (1.0 if i % 2 == 0 else 0.55))
	var inward := -TREE_POS.normalized()
	_warm_light(TREE_POS + inward * 8.0 + Vector3(0, 4.0, 0), 7.0, 24.0)
	_warm_light(TREE_POS + inward * 5.5 + Vector3(0, 12.0, 0), 5.0, 20.0)


# ---------------------------------------------------------------------------
# Cathedral
# ---------------------------------------------------------------------------
func _gable(width: float, height: float, depth: float) -> PrismMesh:
	var p := PrismMesh.new()
	p.size = Vector3(width, height, depth)
	return p


func _build_cathedral() -> void:
	var root := Node3D.new()
	root.name = "Cathedral"
	add_child(root)
	var stone := _stone.duplicate() as ShaderMaterial
	stone.set_shader_parameter("scale", 0.14)
	_window_mat = _std(Color(0.0, 0.0, 0.0), 0.0, 0.4)
	_window_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_window_mat.albedo_texture = WorldAssets.make_elf_lancet_window_texture()
	_window_mat.albedo_color = Color(0.25, 0.22, 0.2)
	_window_mat.emission_enabled = true
	_window_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_window_mat.emission_texture = _window_mat.albedo_texture
	_window_mat.emission = Color(1.0, 0.62, 0.28)
	_window_mat.emission_energy_multiplier = 1.7
	_window_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Nave, front gable and roof
	_add(root, _box(Vector3(19.0, 24.0, 34.0)), stone, Vector3(0, 11.0, FACADE_Z - 17.6))
	_add(root, _gable(21.0, 13.0, 36.0), stone, Vector3(0, 29.5, FACADE_Z - 17.0))
	for y: float in [1.2, 7.6, 22.8]:
		_add(root, _box(Vector3(19.6, 0.55, 1.6)), stone, Vector3(0, y, FACADE_Z + 0.1))
	# Portal arches
	for i in range(3):
		var arch := WorldAssets.build_pointed_gothic_arch_mesh(5.4 - float(i) * 0.9, 3.0, 6.6 - float(i) * 0.6, 0.5, 0.9, 12)
		_add(root, arch, stone, Vector3(0, 0.6, FACADE_Z + 0.9 - float(i) * 0.35))
	var door := _std(Color(0.05, 0.028, 0.018), 0.0, 0.7)
	_add(root, _box(Vector3(3.2, 5.0, 0.3)), door, Vector3(0, 2.8, FACADE_Z + 0.05))
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	for side: float in [-1.0, 1.0]:
		_add(root, quad, _window_mat, Vector3(side * 6.4, 13.5, FACADE_Z + 0.65), Vector3.ZERO, Vector3(1.9, 8.5, 1.0))
		_add(root, quad, _window_mat, Vector3(side * 5.6, 4.2, FACADE_Z + 0.65), Vector3.ZERO, Vector3(1.6, 5.0, 1.0))
		# 3D Gothic lancet stone arch surrounds + stepped flying buttresses
		_add(root, WorldAssets.build_pointed_gothic_arch_mesh(2.1, 0.0, 8.8, 0.36, 0.62, 10), stone, Vector3(side * 6.4, 9.2, FACADE_Z + 0.72))
		_add(root, WorldAssets.build_pointed_gothic_arch_mesh(1.8, 0.0, 5.2, 0.30, 0.56, 10), stone, Vector3(side * 5.6, 1.7, FACADE_Z + 0.72))
		for bz_f: float in [-8.0, -16.0, -24.0]:
			_add(root, _box(Vector3(1.4, 14.0, 1.4)), stone, Vector3(side * 12.2, 7.0, FACADE_Z + bz_f))
			_add(root, _box(Vector3(4.6, 0.9, 1.0)), stone, Vector3(side * 10.2, 13.5, FACADE_Z + bz_f), Vector3(0.0, 0.0, side * 0.42))
	_add(root, quad, _window_mat, Vector3(0, 28.0, FACADE_Z + 1.1), Vector3.ZERO, Vector3(1.7, 5.0, 1.0))
	_add(root, WorldAssets.build_pointed_gothic_arch_mesh(2.0, 0.0, 5.3, 0.34, 0.6, 10), stone, Vector3(0, 25.4, FACADE_Z + 1.16))

	# Twin towers with buttresses, belfries and snow-dusted spires
	for side: float in [-1.0, 1.0]:
		var cx := side * 13.6
		_add(root, _box(Vector3(8.0, 33.0, 8.0)), stone, Vector3(cx, 15.5, FACADE_Z - 3.0))
		for bx: float in [-4.0, 4.0]:
			_add(root, _box(Vector3(1.3, 26.0, 1.3)), stone, Vector3(cx + bx, 12.0, FACADE_Z + 1.2))
			_add(root, _gable(1.5, 3.4, 1.5), stone, Vector3(cx + bx, 26.6, FACADE_Z + 1.2))
			for bz: float in [-7.0, 1.0]:
				_add(root, _cyl(0.02, 0.75, 6.0, 4), stone, Vector3(cx + bx * 0.92, 35.0, FACADE_Z + bz), Vector3(0, PI * 0.25, 0))
		for y: float in [8.0, 18.5, 31.8]:
			_add(root, _box(Vector3(8.8, 0.6, 8.8)), stone, Vector3(cx, y, FACADE_Z - 3.0))
		_add(root, _cyl(0.05, 5.2, 21.0, 8), stone, Vector3(cx, 42.4, FACADE_Z - 3.0), Vector3(0, PI * 0.125, 0))
		_add(root, _lathe([Vector2(0.02, 0.0), Vector2(0.10, 0.2), Vector2(0.02, 2.4)], 4), _gold, Vector3(cx, 52.4, FACADE_Z - 3.0))
		for wx: float in [-1.5, 1.5]:
			for wy: Array in [[4.0, 5.2], [13.2, 7.0], [25.2, 9.0]]:
				_add(root, quad, _window_mat, Vector3(cx + wx, wy[0], FACADE_Z + 1.04), Vector3.ZERO, Vector3(1.7, wy[1], 1.0))
		# Blender horned gargoyle sentinel overlooking the yard from each tower balcony
		var garg := WorldAssets.load_model_glb("cathedral_gargoyle")
		if garg != null:
			WorldAssets.normalize_prop_to_height(garg, 2.8, true)
			garg.position = Vector3(cx, 18.8, FACADE_Z + 1.65)
			garg.rotation.y = PI
			for mi in garg.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = stone
			root.add_child(garg)
		# Poly Haven Gothic Chandeliers flanking the cathedral porch
		var ch := WorldAssets.load_prop("Chandelier_03")
		if ch != null:
			var cp := Node3D.new()
			cp.position = Vector3(side * 7.4, 8.8, FACADE_Z + 3.2)
			root.add_child(cp)
			WorldAssets.normalize_prop_to_height(ch, 2.4, false)
			ch.position.y -= 1.2
			cp.add_child(ch)
			_warm_light(Vector3(side * 7.4, 6.8, FACADE_Z + 3.2), 3.6, 15.0)
			_add_swing(cp, cp.position, 2.1, null)
	# Central fleche
	_add(root, _cyl(0.05, 2.0, 18.0, 8), stone, Vector3(0, 43.0, FACADE_Z - 14.0))

	_build_clock(root, stone)
	_warm_light(Vector3(0, 4.0, FACADE_Z + 4.0), 4.5, 15.0)
	for side: float in [-1.0, 1.0]:
		_warm_light(Vector3(side * 13.0, 12.0, FACADE_Z + 5.0), 3.2, 16.0)


func _build_clock(root: Node3D, stone: Material) -> void:
	var clock := Node3D.new()
	clock.name = "MidnightClock"
	clock.position = CLOCK_POS
	root.add_child(clock)
	var radius := 5.0
	_clock_mat = ShaderMaterial.new()
	_clock_mat.shader = preload("res://shaders/rose_clock.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	_add(clock, quad, _clock_mat, Vector3(0, 0, 0.05)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for spec: Array in [[radius - 0.05, radius + 0.75, stone], [radius - 0.12, radius + 0.10, _gold]]:
		var ring := TorusMesh.new()
		ring.inner_radius = spec[0]
		ring.outer_radius = spec[1]
		ring.rings = 72
		ring.ring_segments = 10
		_add(clock, ring, spec[2], Vector3(0, 0, 0.15), Vector3(PI * 0.5, 0, 0))
	# Carved gothic stone hood-mould arching over the midnight clock
	_add(clock, WorldAssets.build_pointed_gothic_arch_mesh(radius * 2.38, 0.0, radius * 1.38, 0.52, 0.85, 16), stone, Vector3(0, 0.0, 0.24))
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "Times New Roman", "serif"])
	serif.font_weight = 700
	for i in range(12):
		var a := float(i) / 12.0 * TAU
		var l := Label3D.new()
		l.text = NUMERALS[i]
		l.font = serif
		l.font_size = 120
		l.pixel_size = 0.0068
		l.modulate = Color(1.5, 1.05, 0.46)
		l.outline_size = 0
		l.position = Vector3(sin(a), cos(a), 0.0) * radius * 0.835 + Vector3(0, 0, 0.14)
		l.rotation.z = -a
		clock.add_child(l)
	_hour_hand = Node3D.new()
	_minute_hand = Node3D.new()
	clock.add_child(_hour_hand)
	clock.add_child(_minute_hand)
	var hand_mat := _std(Color(0.02, 0.015, 0.015), 0.6, 0.4)
	_add(_hour_hand, _lathe([Vector2(0.10, -0.5), Vector2(0.22, 1.6), Vector2(0.02, 2.6)], 4), hand_mat, Vector3(0, 0, 0.28), Vector3.ZERO, Vector3(1, 1, 0.3))
	_add(_minute_hand, _lathe([Vector2(0.08, -0.7), Vector2(0.15, 2.4), Vector2(0.02, 3.7)], 4), hand_mat, Vector3(0, 0, 0.36), Vector3.ZERO, Vector3(1, 1, 0.3))
	_add(clock, _ball(0.28, 14), _gold, Vector3(0, 0, 0.34))
	_clock_light = OmniLight3D.new()
	_clock_light.position = Vector3(0, -1.0, 6.0)
	_clock_light.light_color = Color(1.0, 0.56, 0.22)
	_clock_light.light_energy = 5.0
	_clock_light.omni_range = 26.0
	clock.add_child(_clock_light)
	_set_clock(_minutes_to_midnight)


func _set_clock(minutes_left: float) -> void:
	_minute_hand.rotation.z = minutes_left / 60.0 * TAU
	_hour_hand.rotation.z = minutes_left / 720.0 * TAU


# ---------------------------------------------------------------------------
# Lamp posts, gifts, gravestones and a snowman beyond the fence
# ---------------------------------------------------------------------------
func _build_dressing() -> void:
	for deg: float in [18.0, 162.0, 205.0, 335.0]:
		var p := _polar(deg_to_rad(deg), 28.4)
		p.y = _ground_height(p.x, p.z)
		_add(self, _lathe([Vector2(0.30, 0.0), Vector2(0.24, 0.35), Vector2(0.08, 0.6), Vector2(0.06, 3.9), Vector2(0.13, 4.1), Vector2(0.06, 4.3)], 10), _iron, p)
		_build_lantern(p + Vector3(0, 5.15, 0), true)

	var cube := _box(Vector3.ONE)
	var wraps: Array[StandardMaterial3D] = [_std(Color(0.34, 0.02, 0.03), 0.1, 0.45), _std(Color(0.03, 0.14, 0.09), 0.1, 0.45), _std(Color(0.62, 0.58, 0.50), 0.1, 0.5)]
	for i in range(34):
		var near_tree := i < 24
		var p: Vector3
		if near_tree:
			p = TREE_POS + _polar(_rng.randf_range(-0.6, 1.9), _rng.randf_range(4.0, 7.5))
		else:
			p = _polar(_rng.randf_range(-0.5, 0.6), _rng.randf_range(27.0, 30.0))
		if p.length() < FENCE_R + 1.2:
			continue
		var s := Vector3(_rng.randf_range(0.6, 1.4), _rng.randf_range(0.45, 1.1), _rng.randf_range(0.6, 1.4))
		p.y = _ground_height(p.x, p.z) + s.y * 0.45
		var g := Node3D.new()
		g.position = p
		g.rotation.y = _rng.randf() * TAU
		add_child(g)
		_add(g, cube, wraps[i % 3], Vector3.ZERO, Vector3.ZERO, s)
		var ribbon := _gold if i % 3 != 2 else wraps[0]
		_add(g, cube, ribbon, Vector3.ZERO, Vector3.ZERO, Vector3(s.x * 0.16, s.y * 1.02, s.z * 1.02))
		_add(g, cube, ribbon, Vector3.ZERO, Vector3.ZERO, Vector3(s.x * 1.02, s.y * 1.02, s.z * 0.16))
		_add(g, _ball(1.0, 12), _soft_snow, Vector3(0, s.y * 0.5, 0), Vector3.ZERO, Vector3(s.x * 0.5, 0.10, s.z * 0.5))

	var stones: Array[Transform3D] = []
	var mounds: Array[Transform3D] = []
	for i in range(26):
		var p := _polar(_rng.randf_range(2.75, 3.65) if i % 2 == 0 else _rng.randf_range(-0.55, 0.45), _rng.randf_range(27.6, 36.0))
		p.y = _ground_height(p.x, p.z)
		var b := Basis(Vector3.UP, _rng.randf_range(-0.5, 0.5) + (PI * 0.5 if p.x > 0.0 else -PI * 0.5)) * Basis(Vector3.FORWARD, _rng.randf_range(-0.16, 0.16))
		stones.append(Transform3D(b.scaled_local(Vector3(1, 1, 0.28)), p + Vector3(0, 0.5, 0)))
		mounds.append(Transform3D(Basis().scaled(Vector3(0.9, 0.32, 0.9)), p))
	var slab := CapsuleMesh.new()
	slab.radius = 0.45
	slab.height = 1.9
	_multi(self, slab, _stone, stones)
	_multi(self, _ball(1.0, 12), _soft_snow, mounds)

	# Snowman, watching
	var sm := Node3D.new()
	var sp := _polar(deg_to_rad(-22.0), 28.2)
	sm.position = Vector3(sp.x, _ground_height(sp.x, sp.z), sp.z)
	add_child(sm)
	sm.look_at_from_position(sm.position, Vector3(0, sm.position.y, 0), Vector3.UP)
	var coal := _std(Color(0.01, 0.01, 0.012), 0.1, 0.5)
	for b: Array in [[0.62, 0.95], [1.62, 0.70], [2.45, 0.48]]:
		_add(sm, _ball(b[1], 24), _soft_snow, Vector3(0, b[0], 0))
	for side: float in [-1.0, 1.0]:
		_add(sm, _ball(0.06, 8), coal, Vector3(side * 0.17, 2.56, -0.43))
		_add(sm, _cyl(0.02, 0.045, 1.5, 6), coal, Vector3(side * 1.05, 1.95, 0), Vector3(0, 0, -side * 1.05))
	_add(sm, _cyl(0.005, 0.07, 0.55, 8), _std(Color(0.75, 0.22, 0.03), 0.0, 0.6), Vector3(0, 2.44, -0.68), Vector3(-PI * 0.5, 0, 0))
	_add(sm, _cyl(0.33, 0.35, 0.55, 16), coal, Vector3(0, 3.12, 0))
	_add(sm, _cyl(0.56, 0.56, 0.05, 20), coal, Vector3(0, 2.84, 0))
