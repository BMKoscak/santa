class_name BonfireStation
extends Node3D

## Hearth Bonfire sanctuary station with stone ring, ash mound, coiled sword,
## flickering warm light, rising embers, and interactable rest trigger.

const INTERACT_RADIUS: float = 3.6
const BASE_LIGHT_ENERGY: float = 3.6
const FLARE_LIGHT_ENERGY: float = 8.8

var _interact_area: Area3D
var _main_light: OmniLight3D
var _bounce_light: OmniLight3D
var _ember_particles: GPUParticles3D
var _flame_particles: GPUParticles3D
var _coal_mat: StandardMaterial3D
var _rune_mat: StandardMaterial3D
var _player_in_range: bool = false
var _prompt_showing: bool = false
var _flicker_time: float = 0.0
var _flare_boost: float = 0.0
var _current_phase: int = 1
var _rest_cooldown: float = 0.0


func _ready() -> void:
	add_to_group("bonfire")
	_build_structure()
	_build_particles()
	_build_lights()
	_build_interact_area()


func _process(delta: float) -> void:
	_flicker_time += delta
	if _rest_cooldown > 0.0:
		_rest_cooldown = maxf(0.0, _rest_cooldown - delta)
	if _flare_boost > 0.0:
		_flare_boost = maxf(0.0, _flare_boost - delta * 2.4)

	var pulse: float = (
		sin(_flicker_time * 9.3) * 0.14
		+ sin(_flicker_time * 17.1) * 0.08
		+ sin(_flicker_time * 4.2) * 0.10
	)
	var phase_mult: float = 1.0 if _current_phase == 1 else (1.18 if _current_phase == 2 else 0.85)
	if _main_light:
		_main_light.light_energy = (BASE_LIGHT_ENERGY * phase_mult + pulse * 1.4) + _flare_boost * (FLARE_LIGHT_ENERGY - BASE_LIGHT_ENERGY)
		_main_light.position.x = sin(_flicker_time * 6.5) * 0.04
		_main_light.position.z = cos(_flicker_time * 7.8) * 0.04
	if _bounce_light:
		_bounce_light.light_energy = 1.35 * phase_mult + pulse * 0.35 + _flare_boost * 1.8
	if _coal_mat:
		_coal_mat.emission_energy_multiplier = 1.9 + pulse * 0.5 + _flare_boost * 1.8
	if _rune_mat:
		_rune_mat.emission_energy_multiplier = 1.65 + sin(_flicker_time * 3.4) * 0.3 + _flare_boost * 1.6

	if _player_in_range:
		var can_prompt: bool = _can_interact_now()
		if can_prompt != _prompt_showing:
			_set_prompt_visible(can_prompt)


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range or _rest_cooldown > 0.0:
		return
	if GameBus.is_input_locked():
		return
	if not _can_interact_now():
		return
	if event.is_action_pressed("interact"):
		trigger_rest()
		get_viewport().set_input_as_handled()


func trigger_rest() -> void:
	_rest_cooldown = 0.65
	_flare_boost = 1.0
	if _ember_particles:
		_ember_particles.restart()
	GameBus.sfx_requested.emit("bonfire_kindle", global_position + Vector3(0, 0.8, 0), 1.0, 0.0)
	GameBus.vfx_requested.emit("bonfire_kindle", global_position + Vector3(0, 0.5, 0), Vector3.UP, 1.3)
	GameBus.vfx_requested.emit("heal_aura", global_position + Vector3(0, 0.1, 0), Vector3.UP, 1.0)
	GameBus.bonfire_rested.emit()


func set_phase_mood(phase: int) -> void:
	_current_phase = clampi(phase, 1, 3)


func _can_interact_now() -> bool:
	var st: String = GameBus.encounter_state
	return st == "BONFIRE" or st == "BOSS_DEFEATED" or st == "PLAYER_DEAD"


func _set_prompt_visible(visible_state: bool) -> void:
	_prompt_showing = visible_state
	if visible_state:
		GameBus.interact_prompt_changed.emit(true, "[E] Rest at Hearth Bonfire")
	else:
		GameBus.interact_prompt_changed.emit(false, "")


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = true
		if _can_interact_now():
			_set_prompt_visible(true)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
		if _prompt_showing:
			_set_prompt_visible(false)


func _build_structure() -> void:
	var stone_mat := WorldAssets.make_winter_stone(Color(0.36, 0.37, 0.42), 0.5, 0.35)
	var ash_mat := StandardMaterial3D.new()
	ash_mat.albedo_color = Color(0.11, 0.10, 0.11)
	ash_mat.roughness = 0.96

	var char_wood_mat := StandardMaterial3D.new()
	char_wood_mat.albedo_color = Color(0.09, 0.07, 0.06)
	char_wood_mat.roughness = 0.92

	_coal_mat = StandardMaterial3D.new()
	_coal_mat.albedo_color = Color(0.28, 0.09, 0.03)
	_coal_mat.roughness = 0.75
	_coal_mat.emission_enabled = true
	_coal_mat.emission = Color(1.0, 0.36, 0.06)
	_coal_mat.emission_energy_multiplier = 2.0

	var iron_mat: StandardMaterial3D = WorldAssets.make_pbr_material(
		"rusty_metal_02", Color(0.56, 0.56, 0.60), Vector3(0.85, 0.85, 0.85), true, 0.95, 0.55, 0.88, 0.70
	)

	_rune_mat = StandardMaterial3D.new()
	_rune_mat.albedo_color = Color(1.0, 0.75, 0.35)
	_rune_mat.emission_enabled = true
	_rune_mat.emission = Color(1.0, 0.55, 0.16)
	_rune_mat.emission_energy_multiplier = 2.2

	# Stone hearth plinth slab
	var plinth := MeshInstance3D.new()
	var plinth_mesh := CylinderMesh.new()
	plinth_mesh.top_radius = 1.65
	plinth_mesh.bottom_radius = 1.85
	plinth_mesh.height = 0.14
	plinth_mesh.radial_segments = 12
	plinth.mesh = plinth_mesh
	plinth.position = Vector3(0, 0.07, 0)
	plinth.material_override = stone_mat
	add_child(plinth)

	# Flattened ash & ember mound
	var ash := MeshInstance3D.new()
	var ash_mesh := SphereMesh.new()
	ash_mesh.radius = 1.15
	ash_mesh.height = 0.75
	ash_mesh.radial_segments = 16
	ash_mesh.rings = 8
	ash.mesh = ash_mesh
	ash.position = Vector3(0, 0.08, 0)
	ash.scale = Vector3(1.0, 0.55, 1.0)
	ash.material_override = ash_mat
	add_child(ash)

	# Glowing coal bed
	for i in range(9):
		var coal := MeshInstance3D.new()
		var cmesh := BoxMesh.new()
		var s: float = 0.22 + fmod(float(i) * 0.13, 0.16)
		cmesh.size = Vector3(s * 1.2, s * 0.65, s)
		coal.mesh = cmesh
		var angle: float = float(i) * 2.39996
		var dist: float = 0.16 + float(i % 3) * 0.22
		coal.position = Vector3(cos(angle) * dist, 0.24 + (0.06 if i < 3 else 0.0), sin(angle) * dist)
		coal.rotation = Vector3(float(i) * 0.4, angle, float(i) * 0.25)
		coal.material_override = _coal_mat
		add_child(coal)

	# Outer hearth stone ring (12 weathered blocks)
	for i in range(12):
		var angle: float = float(i) * (TAU / 12.0)
		var r: float = 1.28 + sin(float(i) * 2.7) * 0.07
		var block := MeshInstance3D.new()
		block.mesh = WorldAssets.build_boulder_mesh(i + 40)
		block.position = Vector3(cos(angle) * r, 0.16, sin(angle) * r)
		block.rotation.y = float(i) * 1.9
		block.scale = Vector3(0.66, 0.52 + fmod(float(i) * 0.09, 0.16), 0.56)
		block.material_override = stone_mat
		add_child(block)

	# Charred logs leaning inward
	for i in range(5):
		var angle: float = float(i) * (TAU / 5.0) + 0.3
		var log_mesh_inst := MeshInstance3D.new()
		var lmesh := CylinderMesh.new()
		lmesh.top_radius = 0.075
		lmesh.bottom_radius = 0.10
		lmesh.height = 1.05
		lmesh.radial_segments = 7
		log_mesh_inst.mesh = lmesh
		log_mesh_inst.position = Vector3(cos(angle) * 0.52, 0.36, sin(angle) * 0.52)
		log_mesh_inst.rotation = Vector3(sin(angle) * 0.72, 0.0, -cos(angle) * 0.72)
		log_mesh_inst.material_override = char_wood_mat
		add_child(log_mesh_inst)

	# Coiled Hearthfire Sword embedded diagonally in the ash mound
	var sword_root := Node3D.new()
	sword_root.position = Vector3(0.05, 0.20, 0.0)
	sword_root.rotation_degrees = Vector3(14.0, -22.0, -17.0)
	add_child(sword_root)

	var glb_sword := WorldAssets.load_model_glb("coiled_hearth_sword")
	if glb_sword != null:
		WorldAssets.normalize_prop_to_height(glb_sword, 1.95, true)
		for mi in glb_sword.find_children("*", "MeshInstance3D", true, false):
			var mesh_i := mi as MeshInstance3D
			var mn := String(mesh_i.name)
			if mn == "EmberCore" or mn == "RingPommel":
				mesh_i.material_override = _rune_mat
			else:
				mesh_i.material_override = iron_mat
		sword_root.add_child(glb_sword)
	else:
		# Slightly twisted coiled segments forming blade spine
		for i in range(6):
			var seg := MeshInstance3D.new()
			var seg_mesh := BoxMesh.new()
			var frac: float = float(i) / 5.0
			seg_mesh.size = Vector3(lerpf(0.095, 0.13, frac), 0.26, 0.032)
			seg.mesh = seg_mesh
			seg.position = Vector3(sin(frac * PI * 1.4) * 0.03, 0.14 + float(i) * 0.22, 0.0)
			seg.rotation.y = frac * 0.65
			seg.material_override = iron_mat
			sword_root.add_child(seg)

		# Glowing ember fuller core running up blade
		var rune_core := MeshInstance3D.new()
		var rc_mesh := BoxMesh.new()
		rc_mesh.size = Vector3(0.032, 1.15, 0.042)
		rune_core.mesh = rc_mesh
		rune_core.position = Vector3(0.0, 0.68, 0.0)
		rune_core.material_override = _rune_mat
		sword_root.add_child(rune_core)

		# Spiral iron crossguard
		var guard := MeshInstance3D.new()
		var gmesh := TorusMesh.new()
		gmesh.inner_radius = 0.11
		gmesh.outer_radius = 0.15
		guard.mesh = gmesh
		guard.position = Vector3(0, 1.38, 0)
		guard.rotation_degrees = Vector3(90, 0, 20)
		guard.scale = Vector3(1.8, 0.55, 0.7)
		guard.material_override = iron_mat
		sword_root.add_child(guard)

		# Grip
		var grip := MeshInstance3D.new()
		var gr_mesh := CylinderMesh.new()
		gr_mesh.top_radius = 0.032
		gr_mesh.bottom_radius = 0.038
		gr_mesh.height = 0.44
		grip.mesh = gr_mesh
		grip.position = Vector3(0, 1.62, 0)
		grip.material_override = char_wood_mat
		sword_root.add_child(grip)

		# Ring pommel
		var pommel := MeshInstance3D.new()
		var pm_mesh := TorusMesh.new()
		pm_mesh.inner_radius = 0.045
		pm_mesh.outer_radius = 0.072
		pommel.mesh = pm_mesh
		pommel.position = Vector3(0, 1.88, 0)
		pommel.rotation_degrees = Vector3(0, 0, 90)
		pommel.material_override = _rune_mat
		sword_root.add_child(pommel)

	# Volumetric shader flame anchored directly over the coals!
	var vf: Dictionary = WorldAssets.build_volumetric_flame(1.38, 0.56, Color(1.0, 0.46, 0.12), 2.15, 1.65)
	var vf_root: Node3D = vf["root"] as Node3D
	vf_root.position = Vector3(0, 0.24, 0)
	add_child(vf_root)


func _build_particles() -> void:
	var soft_tex := _make_radial_texture(Color(1.0, 0.95, 0.85, 1.0))

	# Flickering hearth flame tongues
	_flame_particles = GPUParticles3D.new()
	_flame_particles.position = Vector3(0, 0.34, 0)
	_flame_particles.amount = 34
	_flame_particles.lifetime = 0.85
	_flame_particles.preprocess = 0.6

	var f_proc := ParticleProcessMaterial.new()
	f_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	f_proc.emission_sphere_radius = 0.38
	f_proc.direction = Vector3.UP
	f_proc.spread = 18.0
	f_proc.initial_velocity_min = 1.0
	f_proc.initial_velocity_max = 2.0
	f_proc.gravity = Vector3(0, 1.4, 0)
	f_proc.scale_min = 0.55
	f_proc.scale_max = 1.25
	var f_grad := Gradient.new()
	f_grad.set_color(0, Color(1.0, 0.90, 0.42, 0.92))
	f_grad.set_color(1, Color(0.55, 0.10, 0.02, 0.0))
	f_grad.add_point(0.35, Color(1.0, 0.45, 0.10, 0.78))
	var f_ramp := GradientTexture1D.new()
	f_ramp.gradient = f_grad
	f_proc.color_ramp = f_ramp
	_flame_particles.process_material = f_proc

	var f_mesh := QuadMesh.new()
	f_mesh.size = Vector2(0.45, 0.62)
	var f_mat := StandardMaterial3D.new()
	f_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	f_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	f_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	f_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	f_mat.vertex_color_use_as_albedo = true
	f_mat.albedo_texture = soft_tex
	f_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	f_mesh.material = f_mat
	_flame_particles.draw_pass_1 = f_mesh
	add_child(_flame_particles)

	# Rising glowing embers
	_ember_particles = GPUParticles3D.new()
	_ember_particles.position = Vector3(0, 0.45, 0)
	_ember_particles.amount = 28
	_ember_particles.lifetime = 2.2
	_ember_particles.preprocess = 1.4

	var e_proc := ParticleProcessMaterial.new()
	e_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	e_proc.emission_sphere_radius = 0.55
	e_proc.direction = Vector3(0.08, 1.0, -0.05)
	e_proc.spread = 28.0
	e_proc.initial_velocity_min = 0.9
	e_proc.initial_velocity_max = 2.4
	e_proc.gravity = Vector3(0.18, 0.45, -0.1)
	e_proc.turbulence_enabled = true
	e_proc.turbulence_noise_strength = 1.2
	e_proc.turbulence_noise_scale = 2.5
	var e_grad := Gradient.new()
	e_grad.set_color(0, Color(1.0, 0.85, 0.42, 1.0))
	e_grad.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	e_grad.add_point(0.65, Color(1.0, 0.36, 0.08, 0.9))
	var e_ramp := GradientTexture1D.new()
	e_ramp.gradient = e_grad
	e_proc.color_ramp = e_ramp
	_ember_particles.process_material = e_proc

	var e_mesh := SphereMesh.new()
	e_mesh.radius = 0.018
	e_mesh.height = 0.036
	e_mesh.radial_segments = 8
	e_mesh.rings = 4
	var e_mat := StandardMaterial3D.new()
	e_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	e_mat.vertex_color_use_as_albedo = true
	e_mat.albedo_color = Color(1.0, 0.72, 0.25)
	e_mat.emission_enabled = true
	e_mat.emission = Color(1.0, 0.52, 0.14)
	e_mat.emission_energy_multiplier = 2.0
	e_mesh.material = e_mat
	_ember_particles.draw_pass_1 = e_mesh
	add_child(_ember_particles)


func _build_lights() -> void:
	_main_light = OmniLight3D.new()
	_main_light.position = Vector3(0, 1.35, 0)
	_main_light.light_color = Color(1.0, 0.54, 0.17)
	_main_light.light_energy = BASE_LIGHT_ENERGY
	_main_light.omni_range = 16.5
	_main_light.omni_attenuation = 1.25
	_main_light.shadow_enabled = true
	_main_light.shadow_bias = 0.05
	add_child(_main_light)

	_bounce_light = OmniLight3D.new()
	_bounce_light.position = Vector3(0, 2.8, 0.4)
	_bounce_light.light_color = Color(1.0, 0.62, 0.28)
	_bounce_light.light_energy = 1.35
	_bounce_light.omni_range = 20.0
	_bounce_light.omni_attenuation = 1.5
	_bounce_light.shadow_enabled = false
	add_child(_bounce_light)


func _build_interact_area() -> void:
	_interact_area = Area3D.new()
	_interact_area.name = "InteractArea"
	_interact_area.collision_layer = CombatTypes.LAYER_INTERACTABLE
	_interact_area.collision_mask = CombatTypes.LAYER_PLAYER
	_interact_area.monitoring = true
	_interact_area.monitorable = true

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = INTERACT_RADIUS
	col.shape = sphere
	col.position = Vector3(0, 1.0, 0)
	_interact_area.add_child(col)

	_interact_area.body_entered.connect(_on_body_entered)
	_interact_area.body_exited.connect(_on_body_exited)
	add_child(_interact_area)


func _make_radial_texture(tint: Color) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, tint)
	grad.set_color(1, Color(tint.r, tint.g, tint.b, 0.0))
	grad.add_point(0.45, Color(tint.r, tint.g, tint.b, 0.55))
	var tex := GradientTexture2D.new()
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = grad
	return tex
