class_name EnvironmentController
extends Node3D

## AAA Forward+ lighting & post-processing:
## Real-time aurora/blood-eclipse sky shader, SDFGI, SSR, SSIL, SSAO, ACES + color grading,
## Rose Window volumetric God-Ray SpotLight3D, and subtle distant horizon DOF.

## Direction to the moon; the key light and the sky disc share it.
const MOON_DIR := Vector3(0.50, 0.46, -0.74)

var _world_env: WorldEnvironment
var _env: Environment
var _sky_shader_mat: ShaderMaterial
var _sky_fallback_mat: ProceduralSkyMaterial
var _moon_light: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _rose_godray_spot: SpotLight3D
var _cam_attrs: CameraAttributesPractical
var _eclipse_group: Node3D
var _eclipse_disc_mat: StandardMaterial3D
var _eclipse_halo_mat: StandardMaterial3D
var _eclipse_core_mat: StandardMaterial3D
var _current_phase: int = 1
var _tween: Tween

const PHASE_PRESETS: Dictionary = {
	1: {
		"sky_state": 0.0,
		"sky_top": Color(0.03, 0.055, 0.12),
		"sky_horizon": Color(0.09, 0.19, 0.29),
		"ground_horizon": Color(0.06, 0.11, 0.18),
		"ground_bottom": Color(0.02, 0.035, 0.06),
		"ambient_energy": 0.68,
		"moon_color": Color(0.62, 0.77, 1.0),
		"moon_energy": 1.9,
		"fill_color": Color(0.30, 0.66, 0.78),
		"fill_energy": 0.58,
		"godray_color": Color(1.0, 0.56, 0.24),
		"godray_energy": 6.0,
		"fog_color": Color(0.055, 0.095, 0.19),
		"fog_density": 0.0045,
		"vol_fog_albedo": Color(0.42, 0.54, 0.80),
		"vol_fog_density": 0.0058,
		"glow_bloom": 0.04,
		"glow_intensity": 0.7,
		"disc_color": Color(0.88, 0.94, 1.0),
		"disc_emission": 2.2,
		"halo_color": Color(0.42, 0.85, 0.96, 0.38),
		"core_alpha": 0.0,
	},
	2: {
		"sky_state": 1.0,
		"sky_top": Color(0.10, 0.07, 0.10),
		"sky_horizon": Color(0.52, 0.24, 0.10),
		"ground_horizon": Color(0.24, 0.12, 0.08),
		"ground_bottom": Color(0.06, 0.03, 0.03),
		"ambient_energy": 0.46,
		"moon_color": Color(1.0, 0.76, 0.62),
		"moon_energy": 1.15,
		"fill_color": Color(0.40, 0.42, 0.66),
		"fill_energy": 0.38,
		"godray_color": Color(1.0, 0.30, 0.14),
		"godray_energy": 6.0,
		"fog_color": Color(0.085, 0.040, 0.040),
		"fog_density": 0.0055,
		"vol_fog_albedo": Color(0.56, 0.40, 0.38),
		"vol_fog_density": 0.008,
		"glow_bloom": 0.04,
		"glow_intensity": 0.7,
		"disc_color": Color(1.0, 0.58, 0.22),
		"disc_emission": 2.6,
		"halo_color": Color(1.0, 0.40, 0.10, 0.48),
		"core_alpha": 0.52,
	},
	3: {
		"sky_state": 2.0,
		"sky_top": Color(0.08, 0.02, 0.05),
		"sky_horizon": Color(0.50, 0.09, 0.13),
		"ground_horizon": Color(0.20, 0.05, 0.07),
		"ground_bottom": Color(0.04, 0.02, 0.02),
		"ambient_energy": 0.34,
		"moon_color": Color(1.0, 0.60, 0.50),
		"moon_energy": 0.75,
		"fill_color": Color(0.34, 0.38, 0.60),
		"fill_energy": 0.42,
		"godray_color": Color(1.0, 0.12, 0.06),
		"godray_energy": 2.0,
		"fog_color": Color(0.040, 0.008, 0.010),
		"fog_density": 0.009,
		"vol_fog_albedo": Color(0.40, 0.18, 0.16),
		"vol_fog_density": 0.009,
		"glow_bloom": 0.05,
		"glow_intensity": 0.85,
		"disc_color": Color(1.0, 0.20, 0.22),
		"disc_emission": 3.4,
		"halo_color": Color(1.0, 0.12, 0.16, 0.64),
		"core_alpha": 0.98,
	},
	4: {
		"sky_state": 2.0,
		"sky_top": Color(0.05, 0.015, 0.065),
		"sky_horizon": Color(0.34, 0.075, 0.16),
		"ground_horizon": Color(0.16, 0.04, 0.09),
		"ground_bottom": Color(0.03, 0.015, 0.03),
		"ambient_energy": 0.42,
		"moon_color": Color(1.0, 0.48, 0.42),
		"moon_energy": 1.05,
		"fill_color": Color(0.48, 0.30, 0.68),
		"fill_energy": 0.56,
		"godray_color": Color(1.0, 0.22, 0.08),
		"godray_energy": 5.5,
		"fog_color": Color(0.065, 0.018, 0.042),
		"fog_density": 0.0072,
		"vol_fog_albedo": Color(0.48, 0.20, 0.30),
		"vol_fog_density": 0.0085,
		"glow_bloom": 0.055,
		"glow_intensity": 0.90,
		"disc_color": Color(1.0, 0.24, 0.14),
		"disc_emission": 3.8,
		"halo_color": Color(1.0, 0.16, 0.28, 0.72),
		"core_alpha": 1.0,
	},
}


func _ready() -> void:
	_build_environment()
	_build_lights()
	_build_eclipse_moon()
	set_phase(1, true)
	if GameBus and not GameBus.boss_phase_changed.is_connected(_on_boss_phase_changed):
		GameBus.boss_phase_changed.connect(_on_boss_phase_changed)


func _on_boss_phase_changed(new_phase: int) -> void:
	set_phase(new_phase, false)


func get_current_phase() -> int:
	return _current_phase


func set_phase(phase: int, instant: bool = false) -> void:
	var target_phase: int = clampi(phase, 1, 4)
	_current_phase = target_phase
	var p: Dictionary = PHASE_PRESETS[target_phase]

	if _tween and _tween.is_valid():
		_tween.kill()

	if instant:
		_apply_preset_instant(p)
		return

	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var dur: float = 1.65

	if _sky_shader_mat:
		_tween.tween_method(func(v: float) -> void:
			WorldAssets.set_uniform_safe(_sky_shader_mat, "phase_state", v),
			float(_sky_shader_mat.get_shader_parameter("phase_state") if _sky_shader_mat.get_shader_parameter("phase_state") != null else 0.0),
			float(p["sky_state"]),
			dur
		)
		_tween.tween_method(func(v: float) -> void:
			WorldAssets.set_uniform_safe(_sky_shader_mat, "dawn_mix", v),
			float(_sky_shader_mat.get_shader_parameter("dawn_mix") if _sky_shader_mat.get_shader_parameter("dawn_mix") != null else 0.0),
			0.0,
			dur
		)
	if _sky_fallback_mat:
		_tween.tween_property(_sky_fallback_mat, "sky_top_color", p["sky_top"], dur)
		_tween.tween_property(_sky_fallback_mat, "sky_horizon_color", p["sky_horizon"], dur)
		_tween.tween_property(_sky_fallback_mat, "ground_horizon_color", p["ground_horizon"], dur)
		_tween.tween_property(_sky_fallback_mat, "ground_bottom_color", p["ground_bottom"], dur)
	if _env:
		_tween.tween_property(_env, "ambient_light_energy", p["ambient_energy"], dur)
		_tween.tween_property(_env, "fog_light_color", p["fog_color"], dur)
		_tween.tween_property(_env, "fog_density", p["fog_density"], dur)
		_tween.tween_property(_env, "volumetric_fog_albedo", p["vol_fog_albedo"], dur)
		_tween.tween_property(_env, "volumetric_fog_density", p["vol_fog_density"], dur)
		_tween.tween_property(_env, "glow_bloom", p["glow_bloom"], dur)
		_tween.tween_property(_env, "glow_intensity", p["glow_intensity"], dur)
	if _moon_light:
		_tween.tween_property(_moon_light, "light_color", p["moon_color"], dur)
		_tween.tween_property(_moon_light, "light_energy", p["moon_energy"], dur)
	if _fill_light:
		_tween.tween_property(_fill_light, "light_color", p["fill_color"], dur)
		_tween.tween_property(_fill_light, "light_energy", p["fill_energy"], dur)
	if _rose_godray_spot:
		_tween.tween_property(_rose_godray_spot, "light_color", p["godray_color"], dur)
		_tween.tween_property(_rose_godray_spot, "light_energy", p["godray_energy"], dur)
	if _eclipse_disc_mat:
		_tween.tween_property(_eclipse_disc_mat, "albedo_color", p["disc_color"], dur)
		_tween.tween_property(_eclipse_disc_mat, "emission", p["disc_color"], dur)
		_tween.tween_property(_eclipse_disc_mat, "emission_energy_multiplier", p["disc_emission"], dur)
	if _eclipse_halo_mat:
		_tween.tween_property(_eclipse_halo_mat, "albedo_color", p["halo_color"], dur)
	if _eclipse_core_mat:
		var c: Color = _eclipse_core_mat.albedo_color
		c.a = float(p["core_alpha"])
		_tween.tween_property(_eclipse_core_mat, "albedo_color", c, dur)


func set_dawn(instant: bool = false) -> void:
	var dawn_preset: Dictionary = {
		"sky_state": 0.0,
		"sky_top": Color(0.11, 0.22, 0.44),
		"sky_horizon": Color(0.96, 0.58, 0.32),
		"ground_horizon": Color(0.72, 0.52, 0.40),
		"ground_bottom": Color(0.18, 0.20, 0.28),
		"ambient_energy": 0.88,
		"moon_color": Color(1.0, 0.80, 0.56),
		"moon_energy": 2.35,
		"fill_color": Color(0.56, 0.72, 0.96),
		"fill_energy": 0.74,
		"godray_color": Color(1.0, 0.78, 0.44),
		"godray_energy": 8.5,
		"fog_color": Color(0.56, 0.46, 0.44),
		"fog_density": 0.0034,
		"vol_fog_albedo": Color(0.86, 0.72, 0.58),
		"vol_fog_density": 0.0046,
		"glow_bloom": 0.06,
		"glow_intensity": 0.75,
		"disc_color": Color(1.0, 0.86, 0.62),
		"disc_emission": 3.0,
		"halo_color": Color(1.0, 0.74, 0.38, 0.52),
		"core_alpha": 0.0,
	}
	if _tween and _tween.is_valid():
		_tween.kill()
	if instant:
		_apply_preset_instant(dawn_preset, 1.0)
		return
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var dur: float = 3.2
	if _sky_shader_mat:
		_tween.tween_method(func(v: float) -> void:
			WorldAssets.set_uniform_safe(_sky_shader_mat, "dawn_mix", v),
			float(_sky_shader_mat.get_shader_parameter("dawn_mix") if _sky_shader_mat.get_shader_parameter("dawn_mix") != null else 0.0),
			1.0,
			dur
		)
	if _sky_fallback_mat:
		_tween.tween_property(_sky_fallback_mat, "sky_top_color", dawn_preset["sky_top"], dur)
		_tween.tween_property(_sky_fallback_mat, "sky_horizon_color", dawn_preset["sky_horizon"], dur)
		_tween.tween_property(_sky_fallback_mat, "ground_horizon_color", dawn_preset["ground_horizon"], dur)
		_tween.tween_property(_sky_fallback_mat, "ground_bottom_color", dawn_preset["ground_bottom"], dur)
	if _env:
		_tween.tween_property(_env, "ambient_light_energy", dawn_preset["ambient_energy"], dur)
		_tween.tween_property(_env, "fog_light_color", dawn_preset["fog_color"], dur)
		_tween.tween_property(_env, "fog_density", dawn_preset["fog_density"], dur)
		_tween.tween_property(_env, "volumetric_fog_albedo", dawn_preset["vol_fog_albedo"], dur)
		_tween.tween_property(_env, "volumetric_fog_density", dawn_preset["vol_fog_density"], dur)
		_tween.tween_property(_env, "glow_bloom", dawn_preset["glow_bloom"], dur)
		_tween.tween_property(_env, "glow_intensity", dawn_preset["glow_intensity"], dur)
	if _moon_light:
		_tween.tween_property(_moon_light, "light_color", dawn_preset["moon_color"], dur)
		_tween.tween_property(_moon_light, "light_energy", dawn_preset["moon_energy"], dur)
	if _fill_light:
		_tween.tween_property(_fill_light, "light_color", dawn_preset["fill_color"], dur)
		_tween.tween_property(_fill_light, "light_energy", dawn_preset["fill_energy"], dur)
	if _rose_godray_spot:
		_tween.tween_property(_rose_godray_spot, "light_color", dawn_preset["godray_color"], dur)
		_tween.tween_property(_rose_godray_spot, "light_energy", dawn_preset["godray_energy"], dur)


func _apply_preset_instant(p: Dictionary, dawn_val: float = 0.0) -> void:
	if _sky_shader_mat:
		WorldAssets.set_uniform_safe(_sky_shader_mat, "phase_state", float(p["sky_state"]))
		WorldAssets.set_uniform_safe(_sky_shader_mat, "dawn_mix", dawn_val)
	if _sky_fallback_mat:
		_sky_fallback_mat.sky_top_color = p["sky_top"]
		_sky_fallback_mat.sky_horizon_color = p["sky_horizon"]
		_sky_fallback_mat.ground_horizon_color = p["ground_horizon"]
		_sky_fallback_mat.ground_bottom_color = p["ground_bottom"]
	if _env:
		_env.ambient_light_energy = p["ambient_energy"]
		_env.fog_light_color = p["fog_color"]
		_env.fog_density = p["fog_density"]
		_env.volumetric_fog_albedo = p["vol_fog_albedo"]
		_env.volumetric_fog_density = p["vol_fog_density"]
		_env.glow_bloom = p["glow_bloom"]
		_env.glow_intensity = p["glow_intensity"]
	if _moon_light:
		_moon_light.light_color = p["moon_color"]
		_moon_light.light_energy = p["moon_energy"]
	if _fill_light:
		_fill_light.light_color = p["fill_color"]
		_fill_light.light_energy = p["fill_energy"]
	if _rose_godray_spot:
		_rose_godray_spot.light_color = p["godray_color"]
		_rose_godray_spot.light_energy = p["godray_energy"]
	if _eclipse_disc_mat:
		_eclipse_disc_mat.albedo_color = p["disc_color"]
		_eclipse_disc_mat.emission = p["disc_color"]
		_eclipse_disc_mat.emission_energy_multiplier = p["disc_emission"]
	if _eclipse_halo_mat:
		_eclipse_halo_mat.albedo_color = p["halo_color"]
	if _eclipse_core_mat:
		var c: Color = _eclipse_core_mat.albedo_color
		c.a = float(p["core_alpha"])
		_eclipse_core_mat.albedo_color = c


func _build_environment() -> void:
	var sky := Sky.new()
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	var sky_sh_path: String = "res://shaders/night_aurora_sky.gdshader"
	if ResourceLoader.exists(sky_sh_path):
		var sh := ResourceLoader.load(sky_sh_path) as Shader
		if sh:
			_sky_shader_mat = ShaderMaterial.new()
			_sky_shader_mat.shader = sh
			WorldAssets.set_uniform_safe(_sky_shader_mat, "phase_state", 0.0)
			WorldAssets.set_uniform_safe(_sky_shader_mat, "dawn_mix", 0.0)
			WorldAssets.set_uniform_safe(_sky_shader_mat, "moon_dir", MOON_DIR.normalized())
			sky.sky_material = _sky_shader_mat

	if _sky_shader_mat == null:
		_sky_fallback_mat = ProceduralSkyMaterial.new()
		_sky_fallback_mat.sky_curve = 0.22
		_sky_fallback_mat.ground_curve = 0.12
		_sky_fallback_mat.energy_multiplier = 1.15
		_sky_fallback_mat.sun_angle_max = 18.0
		sky.sky_material = _sky_fallback_mat

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky

	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 0.76
	_env.ambient_light_energy = 0.56

	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.12

	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.10
	_env.adjustment_saturation = 1.06

	_env.glow_enabled = true
	_env.glow_normalized = true
	_env.glow_intensity = 0.55
	_env.glow_strength = 0.95
	_env.glow_bloom = 0.10
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_env.glow_hdr_threshold = 1.1

	# Real-time Forward+ GI, Reflections, and Contact Occlusion
	_env.sdfgi_enabled = false # open night yard: sky ambient + SSIL reads better and is far cheaper
	_env.sdfgi_use_occlusion = true
	_env.sdfgi_read_sky_light = true
	_env.sdfgi_cascades = 4
	_env.sdfgi_min_cell_size = 0.4
	_env.sdfgi_energy = 0.85

	_env.ssr_enabled = true
	_env.ssr_max_steps = 48
	_env.ssr_fade_in = 0.15
	_env.ssr_fade_out = 2.0

	_env.ssil_enabled = true
	_env.ssil_radius = 3.5
	_env.ssil_intensity = 0.85

	_env.ssao_enabled = true
	_env.ssao_radius = 1.1
	_env.ssao_intensity = 1.8
	_env.ssao_detail = 0.5

	_env.fog_enabled = true
	_env.fog_density = 0.0058
	_env.fog_aerial_perspective = 0.15
	_env.fog_light_color = Color(0.08, 0.13, 0.21)
	_env.fog_sky_affect = 0.20

	_env.volumetric_fog_enabled = true
	_env.volumetric_fog_density = 0.0068
	_env.volumetric_fog_anisotropy = 0.48
	_env.volumetric_fog_length = 72.0
	_env.volumetric_fog_albedo = Color(0.24, 0.46, 0.55)

	_cam_attrs = CameraAttributesPractical.new()
	_cam_attrs.dof_blur_far_enabled = true
	_cam_attrs.dof_blur_far_distance = 72.0
	_cam_attrs.dof_blur_far_transition = 45.0
	_cam_attrs.dof_blur_amount = 0.035

	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnvironment"
	_world_env.environment = _env
	_world_env.camera_attributes = _cam_attrs
	add_child(_world_env)


func _build_lights() -> void:
	_moon_light = DirectionalLight3D.new()
	_moon_light.name = "MoonLight"
	_moon_light.look_at_from_position(MOON_DIR, Vector3.ZERO, Vector3.UP)
	_moon_light.light_color = Color(0.76, 0.88, 1.0)
	_moon_light.light_energy = 2.45
	_moon_light.light_volumetric_fog_energy = 0.30
	_moon_light.shadow_enabled = true
	_moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_moon_light.directional_shadow_max_distance = 120.0
	_moon_light.shadow_bias = 0.035
	_moon_light.shadow_normal_bias = 1.35
	add_child(_moon_light)

	# Cool fill/rim directional so dark armor faces stay sculptural & readable
	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "RimFillLight"
	_fill_light.rotation_degrees = Vector3(-28.0, 24.0, 0.0)
	_fill_light.light_color = Color(0.30, 0.56, 0.72)
	_fill_light.light_energy = 1.05
	_fill_light.shadow_enabled = false
	add_child(_fill_light)

	# Volumetric Rose Window God-Ray SpotLight3D projecting through the north apse stained glass!
	_rose_godray_spot = SpotLight3D.new()
	_rose_godray_spot.name = "RoseWindowGodRay"
	_rose_godray_spot.position = Vector3(0.0, 15.2, -31.0)
	_rose_godray_spot.look_at_from_position(Vector3(0.0, 15.2, -31.0), Vector3(0.0, 0.0, -6.0), Vector3.UP)
	_rose_godray_spot.spot_range = 48.0
	_rose_godray_spot.spot_angle = 28.0
	_rose_godray_spot.spot_attenuation = 1.05
	_rose_godray_spot.light_color = Color(0.54, 0.84, 1.0)
	_rose_godray_spot.light_energy = 10.5
	_rose_godray_spot.light_volumetric_fog_energy = 2.2
	_rose_godray_spot.shadow_enabled = true
	_rose_godray_spot.shadow_bias = 0.04
	add_child(_rose_godray_spot)


func _build_eclipse_moon() -> void:
	# Hide 3D mesh moon when sky shader already renders the aligned lunar disc/eclipse corona
	_eclipse_group = Node3D.new()
	_eclipse_group.name = "CelestialMoon"
	_eclipse_group.position = Vector3(0, 31.0, -92.0)
	_eclipse_group.visible = (_sky_shader_mat == null)
	add_child(_eclipse_group)

	var disc := MeshInstance3D.new()
	var d_mesh := SphereMesh.new()
	d_mesh.radius = 9.5
	d_mesh.height = 19.0
	d_mesh.radial_segments = 24
	d_mesh.rings = 16
	disc.mesh = d_mesh
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eclipse_disc_mat = StandardMaterial3D.new()
	_eclipse_disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_eclipse_disc_mat.albedo_color = Color(0.90, 0.95, 1.0)
	_eclipse_disc_mat.emission_enabled = true
	_eclipse_disc_mat.emission = Color(0.90, 0.95, 1.0)
	_eclipse_disc_mat.emission_energy_multiplier = 2.2
	disc.material_override = _eclipse_disc_mat
	_eclipse_group.add_child(disc)

	var halo := MeshInstance3D.new()
	var h_mesh := PlaneMesh.new()
	h_mesh.size = Vector2(46.0, 46.0)
	h_mesh.orientation = PlaneMesh.FACE_Z
	halo.mesh = h_mesh
	halo.position = Vector3(0, 0, -1.5)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eclipse_halo_mat = StandardMaterial3D.new()
	_eclipse_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_eclipse_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_eclipse_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_eclipse_halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_eclipse_halo_mat.albedo_color = Color(0.42, 0.85, 0.96, 0.38)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1.0))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	grad.add_point(0.35, Color(1, 1, 1, 0.45))
	var gtex := GradientTexture2D.new()
	gtex.width = 128
	gtex.height = 128
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(0.5, 0.0)
	gtex.gradient = grad
	_eclipse_halo_mat.albedo_texture = gtex
	halo.material_override = _eclipse_halo_mat
	_eclipse_group.add_child(halo)

	var core := MeshInstance3D.new()
	var c_mesh := SphereMesh.new()
	c_mesh.radius = 8.4
	c_mesh.height = 16.8
	c_mesh.radial_segments = 24
	c_mesh.rings = 16
	core.mesh = c_mesh
	core.position = Vector3(0, 0, 2.2)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eclipse_core_mat = StandardMaterial3D.new()
	_eclipse_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_eclipse_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_eclipse_core_mat.albedo_color = Color(0.03, 0.01, 0.02, 0.0)
	core.material_override = _eclipse_core_mat
	_eclipse_group.add_child(core)
