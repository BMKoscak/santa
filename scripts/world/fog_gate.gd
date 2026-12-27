class_name FogGate
extends Node3D

## Cathedral portal mist barrier spanning the grand archway at Z = 25.0.
## Unlocked before boss fight (prompting traversal); solid and stormier when locked.

const GATE_WIDTH: float = 6.5
const GATE_HEIGHT: float = 9.5

var _locked: bool = false
var _barrier_body: StaticBody3D
var _barrier_shape: CollisionShape3D
var _veil_mesh: MeshInstance3D
var _secondary_veil: MeshInstance3D
var _veil_shader_mat: ShaderMaterial
var _shader_has_locked_tint: bool = false
var _shader_has_time_override: bool = false
var _veil_fallback_mat: StandardMaterial3D
var _portal_light: OmniLight3D
var _mist_particles: GPUParticles3D
var _interact_area: Area3D
var _player_ref: Node3D
var _prompt_showing: bool = false
var _time: float = 0.0
var _locked_tint_current: float = 0.0
var _locked_tint_target: float = 0.0


func _ready() -> void:
	add_to_group("fog_gate")
	_build_visuals()
	_build_barrier()
	_build_interact_area()
	set_locked(false)


func _process(delta: float) -> void:
	_time += delta
	_locked_tint_current = lerpf(_locked_tint_current, _locked_tint_target, minf(1.0, delta * 3.5))

	if _veil_shader_mat:
		if _shader_has_locked_tint:
			_veil_shader_mat.set_shader_parameter("locked_tint", _locked_tint_current)
		if _shader_has_time_override:
			_veil_shader_mat.set_shader_parameter("time_override", _time)
	if _veil_fallback_mat:
		var unlocked_col := Color(0.72, 0.90, 1.0, 0.56)
		var locked_col := Color(0.32, 0.14, 0.18, 0.78)
		_veil_fallback_mat.albedo_color = unlocked_col.lerp(locked_col, _locked_tint_current)
		var unlocked_em := Color(0.45, 0.78, 1.0)
		var locked_em := Color(0.55, 0.12, 0.16)
		_veil_fallback_mat.emission = unlocked_em.lerp(locked_em, _locked_tint_current)
		_veil_fallback_mat.emission_energy_multiplier = lerpf(1.45, 1.05, _locked_tint_current) + sin(_time * 2.2) * 0.18
		_veil_fallback_mat.uv1_offset.y = -_time * (0.14 if not _locked else 0.34)
		_veil_fallback_mat.uv1_offset.x = sin(_time * 0.45) * 0.08

	if _portal_light:
		var base_col: Color = Color(0.52, 0.80, 1.0).lerp(Color(0.85, 0.20, 0.22), _locked_tint_current)
		_portal_light.light_color = base_col
		_portal_light.light_energy = (2.8 if not _locked else 2.2) + sin(_time * 2.8) * 0.35

	var should_prompt: bool = _should_show_prompt()
	if should_prompt != _prompt_showing:
		_set_prompt_visible(should_prompt)


func _unhandled_input(event: InputEvent) -> void:
	if not _should_show_prompt():
		return
	if GameBus.is_input_locked():
		return
	if event.is_action_pressed("interact"):
		traverse()
		get_viewport().set_input_as_handled()


func set_locked(locked: bool) -> void:
	_locked = locked
	_locked_tint_target = 1.0 if locked else 0.0
	if _barrier_body:
		_barrier_body.collision_layer = CombatTypes.LAYER_WORLD if locked else 0
	if _barrier_shape:
		_barrier_shape.set_deferred("disabled", not locked)
	if _locked and _prompt_showing:
		_set_prompt_visible(false)


func is_locked() -> bool:
	return _locked


func traverse() -> void:
	if _locked:
		return
	_set_prompt_visible(false)
	GameBus.sfx_requested.emit("fog_traverse", global_position + Vector3(0, 2.0, 0), 1.0, 0.0)
	GameBus.vfx_requested.emit("dodge_snow", global_position + Vector3(0, 1.4, 0.6), Vector3(0, 0, -1), 1.8)
	GameBus.fog_gate_traversed.emit()


func _should_show_prompt() -> bool:
	if _locked or _player_ref == null or not is_instance_valid(_player_ref):
		return false
	if GameBus.encounter_state == "FIGHTING" or GameBus.encounter_state == "BOSS_INTRO" or GameBus.encounter_state == "FOG_TRAVERSING":
		return false
	# Prompt only on bridge side (Z > 25.0)
	return _player_ref.global_position.z > global_position.z - 0.15


func _set_prompt_visible(visible_state: bool) -> void:
	_prompt_showing = visible_state
	if visible_state:
		GameBus.interact_prompt_changed.emit(true, "[E] Traverse the Mist")
	else:
		GameBus.interact_prompt_changed.emit(false, "")


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_ref = body
		if _should_show_prompt():
			_set_prompt_visible(true)


func _on_body_exited(body: Node3D) -> void:
	if body == _player_ref:
		_player_ref = null
		if _prompt_showing:
			_set_prompt_visible(false)


func _build_visuals() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(GATE_WIDTH, GATE_HEIGHT)
	plane.orientation = PlaneMesh.FACE_Z

	_veil_mesh = MeshInstance3D.new()
	_veil_mesh.name = "MistVeil"
	_veil_mesh.mesh = plane
	_veil_mesh.position = Vector3(0, GATE_HEIGHT * 0.5, 0)
	_veil_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var shader_path: String = "res://shaders/fog_gate.gdshader"
	if ResourceLoader.exists(shader_path):
		var sh: Shader = load(shader_path) as Shader
		if sh:
			_veil_shader_mat = ShaderMaterial.new()
			_veil_shader_mat.shader = sh
			_shader_has_locked_tint = _has_shader_uniform(sh, "locked_tint")
			_shader_has_time_override = _has_shader_uniform(sh, "time_override")
			if _shader_has_locked_tint:
				_veil_shader_mat.set_shader_parameter("locked_tint", 0.0)
			_veil_mesh.material_override = _veil_shader_mat

	if _veil_shader_mat == null:
		_veil_fallback_mat = _create_fallback_veil_material()
		_veil_mesh.material_override = _veil_fallback_mat

	add_child(_veil_mesh)

	# Secondary faint backlit swirl layer for depth
	_secondary_veil = MeshInstance3D.new()
	_secondary_veil.name = "MistVeilBack"
	var plane2 := PlaneMesh.new()
	plane2.size = Vector2(GATE_WIDTH * 0.96, GATE_HEIGHT * 0.98)
	plane2.orientation = PlaneMesh.FACE_Z
	_secondary_veil.mesh = plane2
	_secondary_veil.position = Vector3(0, GATE_HEIGHT * 0.5, -0.35)
	_secondary_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var back_mat := _create_fallback_veil_material()
	back_mat.albedo_color = Color(0.65, 0.86, 1.0, 0.24)
	back_mat.emission_energy_multiplier = 0.85
	_fade_near_camera(back_mat)
	_secondary_veil.material_override = back_mat
	add_child(_secondary_veil)

	# Soft portal glow light
	_portal_light = OmniLight3D.new()
	_portal_light.position = Vector3(0, 3.8, 1.6)
	_portal_light.light_color = Color(0.52, 0.80, 1.0)
	_portal_light.light_energy = 2.8
	_portal_light.omni_range = 13.5
	_portal_light.omni_attenuation = 1.3
	_portal_light.shadow_enabled = false
	add_child(_portal_light)

	# Drifting mist wisps
	_mist_particles = GPUParticles3D.new()
	_mist_particles.position = Vector3(0, 4.2, 0.15)
	_mist_particles.amount = 42
	_mist_particles.lifetime = 3.2
	_mist_particles.preprocess = 1.8

	var p_mat := ParticleProcessMaterial.new()
	p_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p_mat.emission_box_extents = Vector3(GATE_WIDTH * 0.45, GATE_HEIGHT * 0.42, 0.3)
	p_mat.direction = Vector3(0.0, -0.5, 0.35)
	p_mat.spread = 35.0
	p_mat.initial_velocity_min = 0.35
	p_mat.initial_velocity_max = 0.95
	p_mat.gravity = Vector3(0, -0.15, 0)
	p_mat.scale_min = 0.8
	p_mat.scale_max = 1.8
	var grad := Gradient.new()
	grad.set_color(0, Color(0.75, 0.92, 1.0, 0.0))
	grad.set_color(1, Color(0.65, 0.82, 1.0, 0.0))
	grad.add_point(0.3, Color(0.75, 0.92, 1.0, 0.28))
	grad.add_point(0.75, Color(0.70, 0.86, 1.0, 0.20))
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	p_mat.color_ramp = ramp
	_mist_particles.process_material = p_mat

	var q_mesh := QuadMesh.new()
	q_mesh.size = Vector2(1.4, 1.4)
	var q_mat := StandardMaterial3D.new()
	q_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q_mat.vertex_color_use_as_albedo = true
	q_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q_mat.albedo_texture = _make_radial_mist_texture()
	_fade_near_camera(q_mat)
	q_mesh.material = q_mat
	_mist_particles.draw_pass_1 = q_mesh
	add_child(_mist_particles)


func _fade_near_camera(mat: StandardMaterial3D) -> void:
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 1.5
	mat.distance_fade_max_distance = 6.0


func _build_barrier() -> void:
	_barrier_body = StaticBody3D.new()
	_barrier_body.name = "FogBarrierBody"
	_barrier_body.collision_layer = 0
	_barrier_body.collision_mask = 0

	_barrier_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(GATE_WIDTH + 0.4, GATE_HEIGHT, 0.85)
	_barrier_shape.shape = box
	_barrier_shape.position = Vector3(0, GATE_HEIGHT * 0.5, 0)
	_barrier_shape.disabled = true
	_barrier_body.add_child(_barrier_shape)
	add_child(_barrier_body)


func _build_interact_area() -> void:
	_interact_area = Area3D.new()
	_interact_area.name = "InteractArea"
	_interact_area.collision_layer = CombatTypes.LAYER_INTERACTABLE
	_interact_area.collision_mask = CombatTypes.LAYER_PLAYER
	_interact_area.monitoring = true
	_interact_area.monitorable = true

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(GATE_WIDTH + 0.4, 4.5, 4.2)
	col.shape = box
	col.position = Vector3(0, 2.2, 2.15)
	_interact_area.add_child(col)

	_interact_area.body_entered.connect(_on_body_entered)
	_interact_area.body_exited.connect(_on_body_exited)
	add_child(_interact_area)


func _create_fallback_veil_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = Color(0.72, 0.90, 1.0, 0.56)
	mat.emission_enabled = true
	mat.emission = Color(0.45, 0.78, 1.0)
	mat.emission_energy_multiplier = 1.45

	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.025
	noise.fractal_octaves = 3
	var ntex := NoiseTexture2D.new()
	ntex.width = 128
	ntex.height = 128
	ntex.seamless = true
	ntex.noise = noise
	mat.albedo_texture = ntex
	return mat


func _make_radial_mist_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.85))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	grad.add_point(0.5, Color(1, 1, 1, 0.35))
	var tex := GradientTexture2D.new()
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = grad
	return tex


func _has_shader_uniform(sh: Shader, uniform_name: String) -> bool:
	if sh == null:
		return false
	var ulist: Array = sh.get_shader_uniform_list()
	for u in ulist:
		if u is Dictionary and u.get("name", "") == uniform_name:
			return true
	return false
