class_name WeaponTrail3D
extends MeshInstance3D

const TRAIL_SHADER_PATH := "res://shaders/weapon_trail.gdshader"

@export var trail_lifetime: float = 0.24
@export var max_samples: int = 44
@export var min_sample_dist: float = 0.025
@export var subdivisions_per_segment: int = 2

var _base_node: Node3D = null
var _tip_node: Node3D = null
var _emitting: bool = false
var _trail_color: Color = Color(0.55, 0.85, 1.0, 1.0)
var _intensity: float = 2.4

var _imm_mesh: ImmediateMesh = null
var _material: Material = null
var _is_shader_mat: bool = false

# Ring of dicts: { "base": Vector3, "tip": Vector3, "time": float }
var _samples: Array[Dictionary] = []
var _clock: float = 0.0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED

	_imm_mesh = ImmediateMesh.new()
	mesh = _imm_mesh
	_init_material()
	set_process(true)


func _init_material() -> void:
	if ResourceLoader.exists(TRAIL_SHADER_PATH):
		var sh: Shader = load(TRAIL_SHADER_PATH)
		if sh != null:
			var sm := ShaderMaterial.new()
			sm.shader = sh
			sm.set_shader_parameter("trail_color", _trail_color)
			sm.set_shader_parameter("intensity", _intensity)
			sm.set_shader_parameter("noise_scale", 6.5)
			sm.set_shader_parameter("breakup_strength", 0.42)
			_material = sm
			_is_shader_mat = true
			material_override = sm
			return

	var fallback := StandardMaterial3D.new()
	fallback.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fallback.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fallback.cull_mode = BaseMaterial3D.CULL_DISABLED
	fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fallback.vertex_color_use_as_albedo = true
	fallback.no_depth_test = false
	fallback.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	fallback.albedo_color = Color(_trail_color.r * _intensity, _trail_color.g * _intensity, _trail_color.b * _intensity, 0.9)
	_material = fallback
	_is_shader_mat = false
	material_override = fallback


func setup(base_node: Node3D, tip_node: Node3D, color: Color = Color(0.55, 0.85, 1.0)) -> void:
	_base_node = base_node
	_tip_node = tip_node
	_samples.clear()
	set_color(color, _intensity)


func set_emitting(active: bool) -> void:
	if active and not _emitting:
		_samples.clear()
		_emitting = true
		_try_record_sample(true)
	else:
		_emitting = active


func set_color(color: Color, intensity: float = 2.4) -> void:
	_trail_color = color
	_intensity = maxf(0.0, intensity)
	if _material == null:
		return
	if _is_shader_mat:
		var sm := _material as ShaderMaterial
		sm.set_shader_parameter("trail_color", _trail_color)
		sm.set_shader_parameter("intensity", _intensity)
	else:
		var fm := _material as StandardMaterial3D
		fm.albedo_color = Color(_trail_color.r * _intensity, _trail_color.g * _intensity, _trail_color.b * _intensity, 0.9)


func clear_trail() -> void:
	_samples.clear()
	if _imm_mesh != null:
		_imm_mesh.clear_surfaces()


func _process(delta: float) -> void:
	if _imm_mesh == null:
		return
	global_transform = Transform3D.IDENTITY
	_clock += delta

	# Prune expired samples first
	var cutoff := _clock - trail_lifetime
	while _samples.size() > 0 and float(_samples[0]["time"]) < cutoff:
		_samples.remove_at(0)

	if _emitting:
		_try_record_sample(false)

	_rebuild_mesh()


func _try_record_sample(force: bool) -> void:
	if not is_instance_valid(_base_node) or not is_instance_valid(_tip_node):
		return
	if not _base_node.is_inside_tree() or not _tip_node.is_inside_tree():
		return

	var bp: Vector3 = _base_node.global_position
	var tp: Vector3 = _tip_node.global_position
	if (tp - bp).length_squared() < 0.0025:
		return

	if not force and _samples.size() > 0:
		var last: Dictionary = _samples[_samples.size() - 1]
		var tip_jump: float = tp.distance_to(last["tip"])
		var dt_gap: float = _clock - float(last["time"])
		if tip_jump > 3.2 or dt_gap > 0.09:
			_samples.clear()
		else:
			var moved_sq := maxf(bp.distance_squared_to(last["base"]), tip_jump * tip_jump)
			if moved_sq < min_sample_dist * min_sample_dist:
				# Refresh timestamp of latest edge so live blade stays attached smoothly
				last["base"] = bp
				last["tip"] = tp
				last["time"] = _clock
				return

	_samples.append({
		"base": bp,
		"tip": tp,
		"time": _clock,
	})
	while _samples.size() > max_samples:
		_samples.remove_at(0)


func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


func _rebuild_mesh() -> void:
	_imm_mesh.clear_surfaces()
	var n := _samples.size()
	if n < 2:
		return

	var safe_life := maxf(trail_lifetime, 0.01)
	var sub := maxi(1, subdivisions_per_segment)

	var bases: PackedVector3Array = PackedVector3Array()
	var tips: PackedVector3Array = PackedVector3Array()
	var vs: PackedFloat32Array = PackedFloat32Array()

	for i in range(n - 1):
		var s0: Dictionary = _samples[maxi(0, i - 1)]
		var s1: Dictionary = _samples[i]
		var s2: Dictionary = _samples[i + 1]
		var s3: Dictionary = _samples[mini(n - 1, i + 2)]

		var steps := sub if i < n - 2 else sub + 1
		for k in range(steps):
			var t := float(k) / float(sub)
			var b := _catmull(s0["base"], s1["base"], s2["base"], s3["base"], t)
			var tp := _catmull(s0["tip"], s1["tip"], s2["tip"], s3["tip"], t)
			var st := lerpf(float(s1["time"]), float(s2["time"]), t)
			var age_v := clampf(1.0 - (_clock - st) / safe_life, 0.0, 1.0)
			bases.append(b)
			tips.append(tp)
			vs.append(age_v)

	if bases.size() < 2:
		return

	_imm_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _material)
	for i in range(bases.size()):
		var v := vs[i]
		var col := Color(1.0, 1.0, 1.0, 1.0 if _is_shader_mat else v)
		# V=1 at blade edge (newest), V=0 at tail (oldest); U=0 base, U=1 tip
		_imm_mesh.surface_set_color(col)
		_imm_mesh.surface_set_uv(Vector2(0.0, v))
		_imm_mesh.surface_add_vertex(bases[i])

		_imm_mesh.surface_set_color(col)
		_imm_mesh.surface_set_uv(Vector2(1.0, v))
		_imm_mesh.surface_add_vertex(tips[i])
	_imm_mesh.surface_end()
