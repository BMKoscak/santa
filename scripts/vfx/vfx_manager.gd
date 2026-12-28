class_name VfxManager
extends Node3D

const POST_FX_SHADER_PATH := "res://shaders/post_fx_impact.gdshader"
const TELEGRAPH_SHADER_PATH := "res://shaders/telegraph_decal.gdshader"
const VOL_FIRE_SHADER_PATH := "res://shaders/volumetric_fire.gdshader"
const LIGHTNING_SHADER_PATH := "res://shaders/judgement_lightning.gdshader"
const PLASMA_SHADER_PATH := "res://shaders/plasma_shockwave.gdshader"
const SPARK_STREAK_SHADER_PATH := "res://shaders/spark_streak.gdshader"
const MAX_HITSTOP_SEC := 0.18

var _post_fx_layer: CanvasLayer = null
var _post_fx_rect: ColorRect = null
var _post_fx_mat: ShaderMaterial = null

var _telegraph_shader: Shader = null
var _vol_fire_shader: Shader = null
var _lightning_shader: Shader = null
var _plasma_shader: Shader = null
var _spark_streak_shader: Shader = null

var _vfx_root: Node3D = null
var _telegraph_root: Node3D = null

# Hitstop & real wall-clock timing (never soft-locks even at low time_scale)
var _last_usec: int = 0
var _hitstop_end_usec: int = 0
var _hitstop_active: bool = false

# Post-FX state
var _shock_active: bool = false
var _shock_elapsed: float = 0.0
var _shock_duration: float = 0.42
var _shock_strength: float = 0.0
var _shock_world_pos: Vector3 = Vector3.ZERO
var _shock_center_uv: Vector2 = Vector2(0.5, 0.5)
var _shock_ring_color: Color = Color(0.92, 0.96, 1.0, 1.0)
var _ring_glow: float = 0.0

var _chroma_strength: float = 0.0
var _vig_intensity: float = 0.0
var _vig_color: Color = Color(0.6, 0.05, 0.08, 1.0)

# Reusable primitive meshes
var _sphere_mesh: SphereMesh = null
var _puff_mesh: QuadMesh = null
var _soft_dot: GradientTexture2D = null
var _box_mesh: BoxMesh = null
var _spark_quad_mesh: QuadMesh = null
var _flare_quad_mesh: QuadMesh = null
var _quad_mesh: QuadMesh = null
var _plane_disc_mesh: PlaneMesh = null
var _open_cyl_mesh: CylinderMesh = null
var _prism_mesh: PrismMesh = null
var _ice_shard_mesh: ArrayMesh = null

# Cached spark streak material
var _spark_mat: Material = null

# Active telegraph trackers
var _active_telegraphs: Array[Dictionary] = []


func _ready() -> void:
	# CRITICAL: Always process so hitstop timer restores Engine.time_scale reliably
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_usec = Time.get_ticks_usec()

	_vfx_root = Node3D.new()
	_vfx_root.name = "VfxContainer"
	add_child(_vfx_root)

	_telegraph_root = Node3D.new()
	_telegraph_root.name = "TelegraphContainer"
	add_child(_telegraph_root)

	_init_shaders()
	_init_meshes()
	_init_post_fx_overlay()
	_connect_signals()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	_hitstop_active = false
	_hitstop_end_usec = 0


func _init_shaders() -> void:
	if ResourceLoader.exists(TELEGRAPH_SHADER_PATH):
		_telegraph_shader = load(TELEGRAPH_SHADER_PATH)
	if ResourceLoader.exists(VOL_FIRE_SHADER_PATH):
		_vol_fire_shader = load(VOL_FIRE_SHADER_PATH)
	if ResourceLoader.exists(LIGHTNING_SHADER_PATH):
		_lightning_shader = load(LIGHTNING_SHADER_PATH)
	if ResourceLoader.exists(PLASMA_SHADER_PATH):
		_plasma_shader = load(PLASMA_SHADER_PATH)
	if ResourceLoader.exists(SPARK_STREAK_SHADER_PATH):
		_spark_streak_shader = load(SPARK_STREAK_SHADER_PATH)


func _init_meshes() -> void:
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 0.5
	_sphere_mesh.height = 1.0
	_sphere_mesh.radial_segments = 20
	_sphere_mesh.rings = 12

	_puff_mesh = QuadMesh.new()
	_puff_mesh.size = Vector2(1.5, 1.5)
	var dot := Gradient.new()
	dot.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	dot.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	_soft_dot = GradientTexture2D.new()
	_soft_dot.gradient = dot
	_soft_dot.fill = GradientTexture2D.FILL_RADIAL
	_soft_dot.fill_from = Vector2(0.5, 0.5)
	_soft_dot.fill_to = Vector2(1.0, 0.5)

	_box_mesh = BoxMesh.new()
	_box_mesh.size = Vector3(0.18, 0.18, 0.18)

	# Razor-slender hot-forged metal spark streak (0.014m x 0.32m), aligned along Y velocity
	_spark_quad_mesh = QuadMesh.new()
	_spark_quad_mesh.size = Vector2(0.014, 0.32)

	_flare_quad_mesh = QuadMesh.new()
	_flare_quad_mesh.size = Vector2(1.0, 1.0)

	_quad_mesh = QuadMesh.new()
	_quad_mesh.size = Vector2(0.28, 0.28)

	_plane_disc_mesh = PlaneMesh.new()
	_plane_disc_mesh.size = Vector2(2.0, 2.0)

	# Open-ended cylinder for seamless fresnel-feathered lightning & plasma beams
	_open_cyl_mesh = CylinderMesh.new()
	_open_cyl_mesh.top_radius = 0.5
	_open_cyl_mesh.bottom_radius = 0.5
	_open_cyl_mesh.height = 1.0
	_open_cyl_mesh.radial_segments = 24
	_open_cyl_mesh.cap_top = false
	_open_cyl_mesh.cap_bottom = false

	_prism_mesh = PrismMesh.new()
	_prism_mesh.size = Vector3(0.32, 1.4, 0.32)

	_ice_shard_mesh = _build_ice_shard_mesh()

	if _spark_streak_shader != null:
		var sm := ShaderMaterial.new()
		sm.shader = _spark_streak_shader
		sm.set_shader_parameter("intensity", 2.15)
		_spark_mat = sm
	else:
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		fm.vertex_color_use_as_albedo = true
		fm.albedo_color = Color(2.0, 1.65, 0.85, 0.92)
		_spark_mat = fm


func _build_ice_shard_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 5
	var top := Vector3(0.0, 0.85, 0.0)
	var bot := Vector3(0.0, -0.45, 0.0)
	var ring: Array[Vector3] = []
	for i in range(sides):
		var ang := TAU * float(i) / float(sides)
		var r := 0.16 + 0.04 * sin(float(i) * 2.3)
		ring.append(Vector3(cos(ang) * r, 0.0, sin(ang) * r))
	for i in range(sides):
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % sides]
		st.add_vertex(top)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(bot)
		st.add_vertex(b)
		st.add_vertex(a)
	st.generate_normals()
	return st.commit()


func _init_post_fx_overlay() -> void:
	_post_fx_layer = CanvasLayer.new()
	_post_fx_layer.name = "PostFxLayer"
	_post_fx_layer.layer = 10
	_post_fx_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_post_fx_layer)

	_post_fx_rect = ColorRect.new()
	_post_fx_rect.name = "PostFxRect"
	_post_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_fx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post_fx_rect.color = Color(1.0, 1.0, 1.0, 0.0)

	if ResourceLoader.exists(POST_FX_SHADER_PATH):
		var sh: Shader = load(POST_FX_SHADER_PATH)
		if sh != null:
			_post_fx_mat = ShaderMaterial.new()
			_post_fx_mat.shader = sh
			_post_fx_mat.set_shader_parameter("shock_center", Vector2(0.5, 0.5))
			_post_fx_mat.set_shader_parameter("shock_progress", 0.0)
			_post_fx_mat.set_shader_parameter("shock_strength", 0.0)
			_post_fx_mat.set_shader_parameter("chromatic_strength", 0.0)
			_post_fx_mat.set_shader_parameter("vignette_intensity", 0.0)
			_post_fx_mat.set_shader_parameter("vignette_color", _vig_color)
			_post_fx_mat.set_shader_parameter("ring_color", _shock_ring_color)
			_post_fx_mat.set_shader_parameter("ring_glow", 0.0)
			_post_fx_rect.material = _post_fx_mat

	_post_fx_layer.add_child(_post_fx_rect)


func _connect_signals() -> void:
	var bus := get_node_or_null("/root/GameBus")
	if bus == null:
		return
	if bus.has_signal("camera_juice_requested"):
		bus.camera_juice_requested.connect(_on_camera_juice_requested)
	if bus.has_signal("player_damaged"):
		bus.player_damaged.connect(_on_player_damaged)
	if bus.has_signal("player_parried"):
		bus.player_parried.connect(_on_player_parried)
	if bus.has_signal("vfx_requested"):
		bus.vfx_requested.connect(_on_vfx_requested)
	if bus.has_signal("telegraph_requested"):
		bus.telegraph_requested.connect(_on_telegraph_requested)


const HITSTOP_SCALE := 0.04
var _set_speed := 1.0 # the player's chosen game speed, as last applied


func _process(delta: float) -> void:
	var now_usec := Time.get_ticks_usec()
	var real_dt := clampf(float(now_usec - _last_usec) / 1_000_000.0, 0.0, 0.1)
	_last_usec = now_usec

	if _hitstop_active and now_usec >= _hitstop_end_usec:
		_hitstop_active = false
	if not _hitstop_active:
		var speed := 1.0 if GameBus.cinematic_active else GameSettings.game_speed
		if speed != _set_speed or Engine.time_scale == HITSTOP_SCALE:
			Engine.time_scale = speed
			_set_speed = speed

	_update_post_fx(real_dt)
	if not get_tree().paused:
		_update_telegraphs(delta)


func _update_post_fx(real_dt: float) -> void:
	if _post_fx_mat == null:
		return

	if _shock_active:
		_shock_elapsed += real_dt
		var p := clampf(_shock_elapsed / maxf(_shock_duration, 0.05), 0.0, 1.0)
		_shock_center_uv = _project_world_to_uv(_shock_world_pos)
		_post_fx_mat.set_shader_parameter("shock_center", _shock_center_uv)
		_post_fx_mat.set_shader_parameter("shock_progress", p)
		_post_fx_mat.set_shader_parameter("shock_strength", _shock_strength)
		_post_fx_mat.set_shader_parameter("ring_glow", _ring_glow)
		_post_fx_mat.set_shader_parameter("ring_color", _shock_ring_color)
		if p >= 1.0:
			_shock_active = false
			_shock_strength = 0.0
			_ring_glow = 0.0
			_post_fx_mat.set_shader_parameter("shock_strength", 0.0)
			_post_fx_mat.set_shader_parameter("ring_glow", 0.0)
			_post_fx_mat.set_shader_parameter("shock_progress", 0.0)
	else:
		_ring_glow = maxf(0.0, _ring_glow - real_dt * 3.5)
		_post_fx_mat.set_shader_parameter("ring_glow", _ring_glow)

	if _chroma_strength > 0.0:
		_chroma_strength = maxf(0.0, _chroma_strength - real_dt * 3.6)
		_post_fx_mat.set_shader_parameter("chromatic_strength", _chroma_strength)

	if _vig_intensity > 0.0:
		_vig_intensity = maxf(0.0, _vig_intensity - real_dt * 2.8)
		_post_fx_mat.set_shader_parameter("vignette_intensity", _vig_intensity)
		_post_fx_mat.set_shader_parameter("vignette_color", _vig_color)


func _project_world_to_uv(world_pos: Vector3) -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2(0.5, 0.5)
	var cam := vp.get_camera_3d()
	if cam == null:
		return Vector2(0.5, 0.5)
	if cam.is_position_behind(world_pos):
		return Vector2(0.5, 0.5)
	var screen_pos := cam.unproject_position(world_pos)
	var size := vp.get_visible_rect().size
	if size.x <= 1.0 or size.y <= 1.0:
		return Vector2(0.5, 0.5)
	return Vector2(clampf(screen_pos.x / size.x, 0.0, 1.0), clampf(screen_pos.y / size.y, 0.0, 1.0))


func _trigger_hitstop(duration_sec: float) -> void:
	var clamped := clampf(duration_sec, 0.0, MAX_HITSTOP_SEC)
	if clamped <= 0.005:
		return
	var now_usec := Time.get_ticks_usec()
	var end_usec := now_usec + int(clamped * 1_000_000.0)
	if not _hitstop_active or end_usec > _hitstop_end_usec:
		_hitstop_end_usec = end_usec
	_hitstop_active = true
	Engine.time_scale = HITSTOP_SCALE


func trigger_test_shockwave(world_pos: Vector3, strength: float = 0.9) -> void:
	_start_shockwave(world_pos, strength, 0.45, maxf(strength * 0.7, 0.35), Color(0.95, 0.90, 0.65, 1.0), 0.90)


func clear_all_vfx() -> void:
	if _vfx_root != null:
		for child in _vfx_root.get_children():
			child.queue_free()
	if _telegraph_root != null:
		for child in _telegraph_root.get_children():
			child.queue_free()
	_active_telegraphs.clear()

	_shock_active = false
	_shock_elapsed = 0.0
	_shock_strength = 0.0
	_ring_glow = 0.0
	_chroma_strength = 0.0
	_vig_intensity = 0.0
	if _post_fx_mat != null:
		_post_fx_mat.set_shader_parameter("shock_progress", 0.0)
		_post_fx_mat.set_shader_parameter("shock_strength", 0.0)
		_post_fx_mat.set_shader_parameter("chromatic_strength", 0.0)
		_post_fx_mat.set_shader_parameter("vignette_intensity", 0.0)
		_post_fx_mat.set_shader_parameter("ring_glow", 0.0)

	if _hitstop_active:
		Engine.time_scale = _set_speed
		_hitstop_active = false
		_hitstop_end_usec = 0


func _start_shockwave(
	world_pos: Vector3,
	strength: float,
	duration: float,
	chroma: float,
	ring_col: Color,
	ring_glow_amt: float
) -> void:
	if strength > 0.01 or ring_glow_amt > 0.01:
		_shock_active = true
		_shock_elapsed = 0.0
		_shock_duration = maxf(duration, 0.16)
		_shock_strength = maxf(_shock_strength * 0.35, clampf(strength, 0.0, 1.8))
		_shock_world_pos = world_pos
		_shock_center_uv = _project_world_to_uv(world_pos)
		_shock_ring_color = ring_col
		_ring_glow = maxf(_ring_glow, clampf(ring_glow_amt, 0.0, 1.6))
	if chroma > 0.01:
		_chroma_strength = maxf(_chroma_strength, clampf(chroma, 0.0, 1.8))


func _flash_vignette(color: Color, intensity: float) -> void:
	_vig_color = color
	_vig_intensity = maxf(_vig_intensity * 0.4, clampf(intensity, 0.0, 1.6))
	if _post_fx_mat != null:
		_post_fx_mat.set_shader_parameter("vignette_color", _vig_color)
		_post_fx_mat.set_shader_parameter("vignette_intensity", _vig_intensity)


func _on_camera_juice_requested(
	_trauma: float,
	hitstop_sec: float,
	shockwave_strength: float,
	chromatic_strength: float,
	world_origin: Vector3
) -> void:
	if hitstop_sec > 0.0:
		_trigger_hitstop(hitstop_sec)
	if shockwave_strength > 0.01 or chromatic_strength > 0.01:
		_start_shockwave(
			world_origin,
			shockwave_strength,
			0.38 + clampf(shockwave_strength, 0.0, 1.0) * 0.16,
			chromatic_strength,
			Color(0.95, 0.92, 0.80, 1.0),
			clampf(shockwave_strength * 0.55, 0.0, 1.1)
		)


func _on_player_damaged(amount: float, _hit_pos: Vector3, _hit_dir: Vector3, was_blocked: bool) -> void:
	var mag := clampf(amount / 40.0, 0.3, 1.15)
	if was_blocked:
		_flash_vignette(Color(0.85, 0.72, 0.45, 0.45), 0.48 * mag)
	else:
		_flash_vignette(Color(0.72, 0.05, 0.07, 0.85), 0.85 * mag)


func _on_player_parried(clash_pos: Vector3, perfect: bool) -> void:
	var strength := 0.95 if perfect else 0.55
	_flash_vignette(Color(1.0, 0.86, 0.48, 0.55), 0.65 if perfect else 0.40)
	_start_shockwave(
		clash_pos,
		strength,
		0.34,
		0.65 if perfect else 0.25,
		Color(1.0, 0.90, 0.56, 1.0),
		1.25 if perfect else 0.60
	)


# ==============================================================================
# 3D GROUND TELEGRAPH SPAWNER
# ==============================================================================
func _on_telegraph_requested(
	shape: String,
	world_pos: Vector3,
	direction: Vector3,
	radius_or_width: float,
	length_or_angle: float,
	duration: float,
	phase: int
) -> void:
	var dur := maxf(duration, 0.12)
	var flat_dir := Vector3(direction.x, 0.0, direction.z)
	if flat_dir.length_squared() < 0.0001:
		flat_dir = Vector3(0.0, 0.0, 1.0)
	else:
		flat_dir = flat_dir.normalized()

	var base_color := Color(0.30, 0.88, 1.0, 1.0)
	if phase == 2:
		base_color = Color(1.0, 0.44, 0.08, 1.0)
	elif phase >= 3:
		base_color = Color(1.0, 0.14, 0.20, 1.0)

	var shape_id := 0
	var mesh_w := maxf(radius_or_width * 2.0, 0.6)
	var mesh_l := mesh_w
	var spawn_pos := Vector3(world_pos.x, 0.06, world_pos.z)
	var yaw := atan2(-flat_dir.x, -flat_dir.z)
	var cone_rad := 1.15
	var ring_thick := 0.20

	match shape.to_lower():
		"line":
			shape_id = 1
			mesh_w = maxf(radius_or_width, 0.6)
			mesh_l = maxf(length_or_angle, 1.0)
			spawn_pos += flat_dir * (mesh_l * 0.5)
		"cone":
			shape_id = 2
			var reach := maxf(radius_or_width, 1.5)
			cone_rad = length_or_angle if length_or_angle <= TAU * 1.05 else deg_to_rad(length_or_angle)
			cone_rad = clampf(cone_rad, 0.2, TAU)
			var sq := reach / 0.91
			mesh_w = sq
			mesh_l = sq
			spawn_pos += flat_dir * (sq * 0.45)
		"ring":
			shape_id = 3
			var outer_r := maxf(radius_or_width, 1.2)
			mesh_w = outer_r * 2.0
			mesh_l = outer_r * 2.0
			if length_or_angle > 0.03 and length_or_angle < 0.8:
				ring_thick = length_or_angle
			elif length_or_angle >= 0.8:
				ring_thick = clampf(length_or_angle / outer_r, 0.08, 0.45)
		_:
			shape_id = 0
			var r := maxf(radius_or_width, 0.5)
			mesh_w = r * 2.0
			mesh_l = r * 2.0
			yaw = 0.0

	var plane := PlaneMesh.new()
	plane.size = Vector2(mesh_w, mesh_l)

	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.position = spawn_pos
	mi.rotation = Vector3(0.0, yaw, 0.0)

	var mat: Material = null
	var is_shader := false
	if _telegraph_shader != null:
		var sm := ShaderMaterial.new()
		sm.shader = _telegraph_shader
		sm.set_shader_parameter("shape_mode", shape_id)
		sm.set_shader_parameter("fill_progress", 0.0)
		sm.set_shader_parameter("base_color", base_color)
		sm.set_shader_parameter("cone_angle_rad", cone_rad)
		sm.set_shader_parameter("ring_thickness", ring_thick)
		sm.set_shader_parameter("emission_strength", 2.1 if phase < 3 else 2.5)
		mat = sm
		is_shader = true
	else:
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.albedo_color = Color(base_color.r, base_color.g, base_color.b, 0.45)
		mat = fm

	mi.material_override = mat
	_telegraph_root.add_child(mi)

	_active_telegraphs.append({
		"node": mi,
		"mat": mat,
		"is_shader": is_shader,
		"elapsed": 0.0,
		"duration": dur,
	})


func _update_telegraphs(delta: float) -> void:
	for i in range(_active_telegraphs.size() - 1, -1, -1):
		var entry: Dictionary = _active_telegraphs[i]
		var node: MeshInstance3D = entry["node"]
		if not is_instance_valid(node):
			_active_telegraphs.remove_at(i)
			continue
		var elapsed := float(entry["elapsed"]) + delta
		var dur := float(entry["duration"])
		entry["elapsed"] = elapsed
		var p := clampf(elapsed / dur, 0.0, 1.0)
		if bool(entry["is_shader"]):
			(entry["mat"] as ShaderMaterial).set_shader_parameter("fill_progress", p)
		if elapsed >= dur:
			node.queue_free()
			_active_telegraphs.remove_at(i)


# ==============================================================================
# STANDARDIZED AAA VFX LIBRARY
# ==============================================================================
func _on_vfx_requested(effect_id: String, world_pos: Vector3, direction: Vector3, scale_mult: float) -> void:
	var s := maxf(scale_mult, 0.15)
	var dir := direction.normalized() if direction.length_squared() > 0.0001 else Vector3.UP

	match effect_id:
		"parry_star_glint":
			_spawn_glint(world_pos, 1.5 * s, 0.34, Color(1.0, 0.82, 0.36), [0.0, 45.0, 90.0, 135.0])

		"perilous_cross_glint":
			_spawn_glint(world_pos, 2.6 * s, 0.70, Color(1.0, 0.06, 0.04), [45.0, 135.0])
			_spawn_flash_light(world_pos, Color(1.0, 0.10, 0.06), 3.0 * s, 7.0 * s, 0.45)

		"beard_sever":
			_spawn_particles(world_pos, dir + Vector3.UP * 0.5, 16, 1.3, 1.2 * s, 3.4 * s, 0.95, 60.0, _quad_mesh, 0.05 * s, Color(0.86, 0.88, 0.92), 0.25, -4.0, true)

		"ice_geyser":
			_spawn_particles(world_pos, Vector3.UP, 14, 0.8, 5.0 * s, 9.5 * s, 0.96, 14.0, _ice_shard_mesh, 0.30 * s, Color(0.62, 0.86, 1.0), 0.6, -16.0, false)
			_spawn_particles(world_pos, Vector3.UP, 20, 0.9, 2.0 * s, 5.5 * s, 0.92, 35.0, _quad_mesh, 0.16 * s, Color(0.80, 0.88, 1.0), 0.35, -5.0, true)

		"spark_hit":
			_spawn_sekiro_sparks(world_pos, dir, 48, 0.34, 7.5 * s, 14.0 * s, 1.0 * s, 150.0)
			_spawn_star_flare(world_pos, 1.15 * s, 0.14, Color(1.0, 0.86, 0.48))

		"heavy_spark":
			_spawn_sekiro_sparks(world_pos, dir, 86, 0.46, 9.5 * s, 18.0 * s, 1.25 * s, 130.0)
			_spawn_plasma_ring(world_pos, 0.30 * s, 3.0 * s, 0.26, Color(1.0, 0.62, 0.18), Color(1.0, 0.90, 0.56), Vector3.UP, 0.62)
			_spawn_star_flare(world_pos, 1.85 * s, 0.18, Color(1.0, 0.78, 0.34))
			_spawn_flash_light(world_pos, Color(1.0, 0.66, 0.22), 5.0 * s, 8.5 * s, 0.22)

		"parry_flash":
			# 128 razor-slender hot-forged metal sparks radiating with gravity, drag & blackbody cooling
			_spawn_sekiro_sparks(world_pos, dir, 128, 0.56, 11.5 * s, 23.0 * s, 1.35 * s, 180.0)
			_spawn_plasma_ring(world_pos, 0.25 * s, 3.8 * s, 0.28, Color(1.0, 0.78, 0.26), Color(1.0, 0.96, 0.78), dir, 0.72)
			_spawn_plasma_ring(world_pos, 0.22 * s, 2.9 * s, 0.24, Color(1.0, 0.88, 0.48), Color(1.0, 0.98, 0.90), Vector3.UP, 0.55)
			_spawn_star_flare(world_pos, 2.65 * s, 0.22, Color(1.0, 0.90, 0.52))
			_spawn_flash_light(world_pos, Color(1.0, 0.84, 0.40), 7.5 * s, 11.5 * s, 0.26)

		"posture_break":
			_spawn_sekiro_sparks(world_pos + Vector3(0, 0.8, 0), Vector3.UP, 110, 0.72, 8.5 * s, 18.0 * s, 1.4 * s, 180.0)
			_spawn_plasma_ring(world_pos + Vector3(0, 0.14, 0), 0.5 * s, 7.2 * s, 0.48, Color(1.0, 0.54, 0.12), Color(1.0, 0.90, 0.52), Vector3.UP, 0.72)
			_spawn_plasma_dome(world_pos + Vector3(0, 1.2, 0), 0.4 * s, 3.1 * s, 0.36, Color(1.0, 0.62, 0.18), Color(1.0, 0.92, 0.60), 0.42)
			_spawn_star_flare(world_pos + Vector3(0, 1.2, 0), 3.1 * s, 0.30, Color(1.0, 0.76, 0.30))
			_spawn_flash_light(world_pos + Vector3(0, 1.2, 0), Color(1.0, 0.55, 0.15), 7.5 * s, 14.0 * s, 0.38)
			_start_shockwave(world_pos + Vector3(0, 1.0, 0), 0.95, 0.44, 0.75, Color(1.0, 0.78, 0.30), 1.0)

		"riposte_explosion":
			_spawn_sekiro_sparks(world_pos, dir, 130, 0.84, 10.0 * s, 22.0 * s, 1.5 * s, 180.0)
			_spawn_volumetric_fire_burst(world_pos - Vector3(0, 0.6, 0), 2.4 * s, 3.6 * s, 0.62, Color(1.0, 0.42, 0.08), 1.85)
			_spawn_particles(world_pos, Vector3.UP, 42, 0.85, 4.5 * s, 11.0 * s, 0.92, 180.0, _sphere_mesh, 0.13 * s, Color(0.95, 0.12, 0.14), 1.65, -4.0, true)
			_spawn_plasma_ring(world_pos, 0.4 * s, 8.2 * s, 0.48, Color(1.0, 0.62, 0.16), Color(1.0, 0.92, 0.58), Vector3.UP, 0.72)
			_spawn_plasma_dome(world_pos, 0.45 * s, 3.6 * s, 0.38, Color(1.0, 0.40, 0.10), Color(1.0, 0.86, 0.48), 0.46)
			_spawn_star_flare(world_pos, 3.6 * s, 0.30, Color(1.0, 0.80, 0.36))
			_spawn_flash_light(world_pos, Color(1.0, 0.56, 0.18), 8.5 * s, 16.0 * s, 0.46)
			_start_shockwave(world_pos, 1.15, 0.50, 0.95, Color(1.0, 0.82, 0.38), 1.2)

		"dodge_snow":
			_spawn_particles(world_pos + Vector3(0, 0.14, 0), -dir + Vector3(0, 0.45, 0), 26, 0.55, 2.2 * s, 5.4 * s, 0.86, 75.0, _sphere_mesh, 0.14 * s, Color(0.76, 0.88, 0.98), 1.05, -2.5, true)

		"heal_aura":
			_spawn_particles(world_pos + Vector3(0, 0.2, 0), Vector3.UP, 38, 1.05, 2.0 * s, 5.0 * s, 0.68, 50.0, _sphere_mesh, 0.09 * s, Color(1.0, 0.76, 0.28), 1.75, 2.6, true)
			_spawn_plasma_ring(world_pos + Vector3(0, 0.12, 0), 0.35 * s, 2.6 * s, 0.62, Color(1.0, 0.72, 0.22), Color(1.0, 0.94, 0.68), Vector3.UP, 0.62)
			_spawn_flash_light(world_pos + Vector3(0, 1.0, 0), Color(1.0, 0.72, 0.24), 4.0 * s, 7.5 * s, 0.50)

		"bonfire_kindle":
			_spawn_volumetric_fire_burst(world_pos, 1.8 * s, 3.0 * s, 0.85, Color(1.0, 0.48, 0.10), 1.75)
			_spawn_particles(world_pos + Vector3(0, 0.25, 0), Vector3.UP, 48, 1.15, 2.6 * s, 6.8 * s, 0.78, 55.0, _sphere_mesh, 0.09 * s, Color(1.0, 0.48, 0.10), 1.85, 3.2, true)
			_spawn_plasma_ring(world_pos + Vector3(0, 0.14, 0), 0.40 * s, 4.6 * s, 0.65, Color(1.0, 0.50, 0.12), Color(1.0, 0.86, 0.44), Vector3.UP, 0.58)
			_spawn_flash_light(world_pos + Vector3(0, 1.2, 0), Color(1.0, 0.50, 0.14), 5.0 * s, 11.0 * s, 0.62)

		"flame_wave":
			_spawn_volumetric_fire_burst(world_pos, 1.7 * s, 2.6 * s, 0.52, Color(1.0, 0.36, 0.06), 1.85)
			_spawn_particles(world_pos, dir, 40, 0.68, 5.0 * s, 11.5 * s, 0.86, 65.0, _sphere_mesh, 0.12 * s, Color(1.0, 0.40, 0.08), 1.85, 2.2, true)
			_spawn_plasma_ring(world_pos + Vector3(0, 0.75, 0), 0.35 * s, 2.9 * s, 0.34, Color(1.0, 0.44, 0.08), Color(1.0, 0.86, 0.42), dir, 0.62)
			_spawn_flash_light(world_pos + Vector3(0, 0.8, 0), Color(1.0, 0.42, 0.08), 5.0 * s, 9.0 * s, 0.30)

		"frost_nova":
			_spawn_particles(world_pos + Vector3(0, 0.25, 0), Vector3.UP, 58, 0.78, 6.2 * s, 13.5 * s, 0.94, 115.0, _ice_shard_mesh, 0.42 * s, Color(0.32, 0.82, 1.0), 1.55, -8.5, true)
			_spawn_particles(world_pos + Vector3(0, 0.35, 0), Vector3.UP, 34, 0.92, 2.5 * s, 6.8 * s, 0.82, 120.0, _sphere_mesh, 0.24 * s, Color(0.68, 0.90, 1.0), 1.05, 0.8, true)
			_spawn_plasma_ring(world_pos + Vector3(0, 0.16, 0), 0.6 * s, 8.2 * s, 0.50, Color(0.28, 0.82, 1.0), Color(0.84, 0.96, 1.0), Vector3.UP, 0.70)
			_spawn_plasma_dome(world_pos + Vector3(0, 0.3, 0), 0.4 * s, minf(3.4, 3.4 * s), 0.36, Color(0.24, 0.74, 1.0), Color(0.78, 0.96, 1.0), 0.42)
			_spawn_flash_light(world_pos + Vector3(0, 1.0, 0), Color(0.32, 0.78, 1.0), 5.5 * s, 12.0 * s, 0.36)

		"ice_spikes":
			_spawn_particles(world_pos + Vector3(0, 0.2, 0), Vector3.UP, 32, 0.68, 4.5 * s, 10.5 * s, 0.92, 35.0, _ice_shard_mesh, 0.55 * s, Color(0.38, 0.86, 1.0), 1.60, -14.0, true)
			_spawn_lightning_column(world_pos, 0.55 * s, 4.2 * s, 0.38, Color(0.28, 0.80, 1.0), Color(0.82, 0.96, 1.0), 1.55)
			_spawn_plasma_ring(world_pos + Vector3(0, 0.12, 0), 0.25 * s, 2.8 * s, 0.32, Color(0.42, 0.88, 1.0), Color(0.88, 0.98, 1.0), Vector3.UP, 0.58)

		"coal_explosion":
			_spawn_volumetric_fire_burst(world_pos, 2.5 * s, 4.2 * s, 0.68, Color(1.0, 0.34, 0.05), 1.95)
			_spawn_sekiro_sparks(world_pos + Vector3(0, 0.3, 0), Vector3.UP, 74, 0.78, 7.5 * s, 16.5 * s, 1.2 * s, 130.0)
			_spawn_particles(world_pos + Vector3(0, 0.3, 0), Vector3.UP, 34, 0.95, 3.0 * s, 7.5 * s, 0.88, 90.0, _sphere_mesh, 0.18 * s, Color(1.0, 0.44, 0.08), 1.65, 2.2, true)
			_spawn_plasma_ring(world_pos + Vector3(0, 0.14, 0), 0.4 * s, 6.0 * s, 0.42, Color(1.0, 0.38, 0.06), Color(1.0, 0.84, 0.38), Vector3.UP, 0.68)
			_spawn_plasma_dome(world_pos + Vector3(0, 0.5, 0), 0.3 * s, minf(3.0, 3.0 * s), 0.32, Color(1.0, 0.42, 0.08), Color(1.0, 0.86, 0.42), 0.44)
			_spawn_flash_light(world_pos + Vector3(0, 1.0, 0), Color(1.0, 0.38, 0.06), 6.5 * s, 13.0 * s, 0.34)

		"phase2_burst":
			_spawn_volumetric_fire_burst(world_pos, 3.8 * s, 6.5 * s, 0.95, Color(1.0, 0.36, 0.05), 2.0)
			_spawn_sekiro_sparks(world_pos + Vector3(0, 1.4, 0), Vector3.UP, 110, 1.05, 8.5 * s, 20.0 * s, 1.4 * s, 180.0)
			_spawn_particles(world_pos + Vector3(0, 0.5, 0), Vector3.UP, 56, 1.45, 3.5 * s, 10.5 * s, 0.80, 75.0, _sphere_mesh, 0.14 * s, Color(1.0, 0.52, 0.10), 1.85, 3.8, true)
			_spawn_plasma_ring(world_pos + Vector3(0, 0.22, 0), 0.8 * s, 14.5 * s, 0.72, Color(1.0, 0.38, 0.06), Color(1.0, 0.86, 0.42), Vector3.UP, 0.74)
			_spawn_plasma_dome(world_pos + Vector3(0, 1.4, 0), 0.7 * s, minf(4.5, 4.5 * s), 0.50, Color(1.0, 0.42, 0.08), Color(1.0, 0.84, 0.40), 0.46)
			_spawn_lightning_column(world_pos, 1.35 * s, 16.0 * s, 0.58, Color(1.0, 0.34, 0.06), Color(1.0, 0.86, 0.42), 1.75)
			_spawn_star_flare(world_pos + Vector3(0, 1.6, 0), 3.4 * s, 0.34, Color(1.0, 0.56, 0.16))
			_spawn_flash_light(world_pos + Vector3(0, 2.2, 0), Color(1.0, 0.40, 0.06), 8.5 * s, 20.0 * s, 0.68)
			_start_shockwave(world_pos + Vector3(0, 1.4, 0), 1.10, 0.52, 0.85, Color(1.0, 0.52, 0.14), 1.05)

		"phase3_eclipse":
			_spawn_lightning_column(world_pos, 1.75 * s, 24.0 * s, 0.80, Color(1.0, 0.08, 0.14), Color(1.0, 0.76, 0.46), 2.15)
			_spawn_volumetric_fire_burst(world_pos, 3.6 * s, 6.2 * s, 1.0, Color(0.95, 0.08, 0.16), 1.85)
			_spawn_sekiro_sparks(world_pos + Vector3(0, 1.8, 0), Vector3.UP, 120, 1.15, 9.0 * s, 22.0 * s, 1.45 * s, 180.0)
			_spawn_particles(world_pos + Vector3(0, 1.8, 0), Vector3.UP, 58, 1.40, 3.5 * s, 12.0 * s, 0.82, 180.0, _sphere_mesh, 0.14 * s, Color(0.62, 0.06, 0.48), 1.65, 2.6, true)
			_spawn_plasma_ring(world_pos + Vector3(0, 0.22, 0), 0.9 * s, 16.5 * s, 0.78, Color(1.0, 0.08, 0.16), Color(1.0, 0.74, 0.44), Vector3.UP, 0.76)
			_spawn_plasma_dome(world_pos + Vector3(0, 2.0, 0), 0.8 * s, minf(5.2, 5.2 * s), 0.58, Color(0.92, 0.06, 0.16), Color(1.0, 0.62, 0.36), 0.48)
			_spawn_star_flare(world_pos + Vector3(0, 1.8, 0), 3.8 * s, 0.38, Color(1.0, 0.18, 0.22))
			_spawn_flash_light(world_pos + Vector3(0, 2.8, 0), Color(1.0, 0.10, 0.18), 9.0 * s, 22.0 * s, 0.80)
			_start_shockwave(world_pos + Vector3(0, 1.8, 0), 1.20, 0.58, 0.95, Color(1.0, 0.16, 0.22), 1.15)

		"sky_dive_impact":
			_spawn_lightning_column(world_pos, 1.55 * s, 20.0 * s, 0.58, Color(1.0, 0.12, 0.14), Color(1.0, 0.78, 0.44), 2.05)
			_spawn_volumetric_fire_burst(world_pos, 3.2 * s, 4.8 * s, 0.72, Color(1.0, 0.18, 0.10), 1.85)
			_spawn_sekiro_sparks(world_pos + Vector3(0, 0.4, 0), Vector3.UP, 96, 0.85, 9.5 * s, 21.0 * s, 1.35 * s, 120.0)
			_spawn_plasma_ring(world_pos + Vector3(0, 0.18, 0), 0.8 * s, 13.5 * s, 0.58, Color(1.0, 0.16, 0.14), Color(1.0, 0.80, 0.42), Vector3.UP, 0.74)
			_spawn_plasma_dome(world_pos + Vector3(0, 0.4, 0), 0.5 * s, minf(3.8, 3.8 * s), 0.40, Color(1.0, 0.18, 0.12), Color(1.0, 0.76, 0.36), 0.44)
			_spawn_flash_light(world_pos + Vector3(0, 1.8, 0), Color(1.0, 0.18, 0.12), 8.5 * s, 18.0 * s, 0.52)
			_start_shockwave(world_pos + Vector3(0, 0.8, 0), 1.15, 0.48, 0.90, Color(1.0, 0.24, 0.18), 1.05)

		"judgement_pillar":
			# Jagged high-voltage branching lightning + helical plasma filaments (no plain cylinder!)
			_spawn_lightning_column(world_pos, clampf(1.25 * s, 1.05, 1.55), 24.0 * s, 0.70, Color(1.0, 0.08, 0.14), Color(1.0, 0.84, 0.56), 2.15)
			_spawn_lightning_column(world_pos, clampf(0.62 * s, 0.50, 0.78), 24.0 * s, 0.52, Color(1.0, 0.28, 0.22), Color(1.0, 0.96, 0.80), 2.25)
			_spawn_volumetric_fire_burst(world_pos, 1.8 * s, 3.2 * s, 0.55, Color(1.0, 0.12, 0.14), 1.75)
			_spawn_particles(world_pos + Vector3(0, 0.4, 0), Vector3.UP, 48, 0.90, 5.0 * s, 14.0 * s, 0.90, 52.0, _sphere_mesh, 0.09 * s, Color(1.0, 0.16, 0.18), 1.95, 5.5, true)
			_spawn_plasma_ring(world_pos + Vector3(0, 0.14, 0), 0.5 * s, 5.2 * s, 0.44, Color(1.0, 0.12, 0.16), Color(1.0, 0.76, 0.44), Vector3.UP, 0.68)
			_spawn_flash_light(world_pos + Vector3(0, 2.0, 0), Color(1.0, 0.12, 0.16), 6.5 * s, 12.0 * s, 0.42)

		"pillar_shatter":
			_spawn_particles(world_pos + Vector3(0, 1.8, 0), dir, 48, 0.98, 4.5 * s, 11.5 * s, 0.94, 140.0, _ice_shard_mesh, 0.52 * s, Color(0.46, 0.82, 1.0), 1.5, -17.0, true)
			_spawn_particles(world_pos + Vector3(0, 1.4, 0), Vector3.UP, 28, 0.92, 2.8 * s, 6.8 * s, 0.86, 120.0, _sphere_mesh, 0.28 * s, Color(0.72, 0.82, 0.92), 1.0, -3.5, true)
			_spawn_plasma_ring(world_pos + Vector3(0, 0.16, 0), 0.5 * s, 4.6 * s, 0.36, Color(0.42, 0.82, 1.0), Color(0.86, 0.96, 1.0), Vector3.UP, 0.55)

		"blood_hit":
			_spawn_particles(world_pos, dir, 28, 0.45, 4.2 * s, 9.8 * s, 0.94, 65.0, _sphere_mesh, 0.09 * s, Color(0.76, 0.04, 0.06), 1.2, -16.0, false)
			_spawn_sekiro_sparks(world_pos, dir, 18, 0.28, 4.0 * s, 8.5 * s, 0.65 * s, 90.0)

		"death_ash":
			_spawn_particles(world_pos + Vector3(0, 0.8, 0), Vector3.UP, 64, 1.85, 1.6 * s, 4.5 * s, 0.68, 180.0, _quad_mesh, 0.16 * s, Color(0.42, 0.38, 0.40), 0.95, 1.8, true)
			_spawn_particles(world_pos + Vector3(0, 0.6, 0), Vector3.UP, 28, 1.50, 2.0 * s, 5.2 * s, 0.72, 95.0, _sphere_mesh, 0.08 * s, Color(1.0, 0.36, 0.08), 1.9, 2.4, true)

		"boss_dissolve":
			_spawn_particles(world_pos + Vector3(0, 1.6, 0), Vector3.UP, 108, 2.3, 2.2 * s, 7.2 * s, 0.68, 180.0, _quad_mesh, 0.15 * s, Color(0.95, 0.78, 0.42), 1.9, 3.0, true)
			_spawn_particles(world_pos + Vector3(0, 1.4, 0), Vector3.UP, 64, 2.0, 1.8 * s, 5.2 * s, 0.62, 180.0, _sphere_mesh, 0.16 * s, Color(0.48, 0.80, 1.0), 1.65, 2.4, true)
			_spawn_plasma_ring(world_pos + Vector3(0, 0.28, 0), 1.0 * s, 16.5 * s, 1.1, Color(1.0, 0.80, 0.40), Color(1.0, 0.96, 0.78), Vector3.UP, 0.68)
			_spawn_flash_light(world_pos + Vector3(0, 2.0, 0), Color(1.0, 0.80, 0.44), 8.0 * s, 20.0 * s, 1.15)
			_start_shockwave(world_pos + Vector3(0, 1.6, 0), 1.10, 0.72, 0.75, Color(1.0, 0.84, 0.48), 1.1)

		_:
			_spawn_particles(world_pos, dir, 22, 0.45, 4.5 * s, 9.5 * s, 0.9, 120.0, _sphere_mesh, 0.12 * s, Color(0.76, 0.86, 1.0), 1.55)
			_spawn_plasma_ring(world_pos, 0.2 * s, 2.4 * s, 0.28, Color(0.76, 0.86, 1.0), Color(1.0, 1.0, 1.0), Vector3.UP, 0.50)


# ==============================================================================
# SPECIALIZED AAA EFFECT BUILDERS
# ==============================================================================
func _spawn_sekiro_sparks(
	pos: Vector3,
	dir: Vector3,
	amount: int,
	lifetime: float,
	min_speed: float,
	max_speed: float,
	scale_mult: float,
	spread_deg: float
) -> void:
	var p := GPUParticles3D.new()
	p.position = pos
	p.amount = maxi(8, amount)
	p.lifetime = maxf(0.16, lifetime)
	p.one_shot = true
	p.explosiveness = 0.97
	p.emitting = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

	var pm := ParticleProcessMaterial.new()
	pm.direction = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP
	pm.spread = spread_deg
	pm.initial_velocity_min = min_speed
	pm.initial_velocity_max = max_speed
	pm.gravity = Vector3(0.0, -18.0, 0.0)
	pm.damping_min = 3.5
	pm.damping_max = 8.5
	pm.scale_min = 0.65 * scale_mult
	pm.scale_max = 1.65 * scale_mult
	pm.particle_flag_align_y = true

	# Blackbody cooling ramp: white-yellow -> gold -> molten orange -> ember fade
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.98, 0.82, 1.0))
	grad.set_color(1, Color(0.78, 0.14, 0.02, 0.0))
	grad.add_point(0.28, Color(1.0, 0.80, 0.28, 0.98))
	grad.add_point(0.65, Color(1.0, 0.42, 0.06, 0.72))
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	pm.color_ramp = grad_tex
	p.process_material = pm

	p.material_override = _spark_mat
	p.draw_pass_1 = _spark_quad_mesh

	_vfx_root.add_child(p)
	_schedule_free(p, lifetime + 0.6)


## Crossed light streaks that always face the camera, drawn over geometry as a warning.
func _spawn_glint(pos: Vector3, size: float, duration: float, color: Color, angles: Array) -> void:
	var root := Node3D.new()
	root.position = pos
	_vfx_root.add_child(root)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		root.basis = cam.global_basis
	var grad := Gradient.new()
	grad.set_color(0, Color.WHITE)
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	mat.albedo_texture = tex
	mat.albedo_color = Color(color.r * 3.0, color.g * 3.0, color.b * 3.0, 1.0)
	for i in range(angles.size()):
		var streak := MeshInstance3D.new()
		streak.mesh = _flare_quad_mesh
		streak.material_override = mat
		streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var reach := size * (1.0 if angles.size() == 2 or i % 2 == 0 else 0.45)
		streak.rotation.z = deg_to_rad(angles[i])
		streak.scale = Vector3(reach, size * 0.075, 1.0)
		root.add_child(streak)
	root.scale = Vector3.ONE * 0.2
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector3.ONE, duration * 0.25).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration * 0.75).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)


func _spawn_star_flare(pos: Vector3, size: float, duration: float, color: Color) -> void:
	var root := Node3D.new()
	root.position = pos
	_vfx_root.add_child(root)

	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 0.95))
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	grad.add_point(0.35, Color(1.0, 1.0, 1.0, 0.45))
	var flare_tex := GradientTexture2D.new()
	flare_tex.gradient = grad
	flare_tex.fill = GradientTexture2D.FILL_RADIAL
	flare_tex.fill_from = Vector2(0.5, 0.5)
	flare_tex.fill_to = Vector2(1.0, 0.5)
	flare_tex.width = 64
	flare_tex.height = 64

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = flare_tex
	mat.albedo_color = Color(color.r * 1.9, color.g * 1.9, color.b * 1.9, 0.85)

	# Anamorphic horizontal streak
	var h := MeshInstance3D.new()
	h.mesh = _flare_quad_mesh
	h.material_override = mat
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.scale = Vector3(size * 2.2, maxf(0.05, size * 0.09), 1.0)
	root.add_child(h)

	# Tight vertical glint
	var v := MeshInstance3D.new()
	v.mesh = _flare_quad_mesh
	v.material_override = mat
	v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.scale = Vector3(maxf(0.04, size * 0.07), size * 0.9, 1.0)
	root.add_child(v)

	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(h, "scale:x", size * 3.1, duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(root.queue_free)


func _spawn_volumetric_fire_burst(
	pos: Vector3,
	width: float,
	height: float,
	duration: float,
	tint: Color,
	intensity: float
) -> void:
	if _vol_fire_shader == null:
		return
	var root := Node3D.new()
	root.position = pos
	_vfx_root.add_child(root)

	var q := QuadMesh.new()
	q.size = Vector2(width, height)

	var sm := ShaderMaterial.new()
	sm.shader = _vol_fire_shader
	sm.set_shader_parameter("tint_color", tint)
	sm.set_shader_parameter("intensity", clampf(intensity, 0.8, 2.2))
	sm.set_shader_parameter("speed", 1.75)
	sm.set_shader_parameter("flame_scale", 2.8)
	sm.set_shader_parameter("opacity", 0.90)

	for i in range(3):
		var card := MeshInstance3D.new()
		card.mesh = q
		card.material_override = sm
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		card.position = Vector3(0.0, height * 0.48, 0.0)
		card.rotation = Vector3(0.0, float(i) * (PI / 3.0), 0.0)
		root.add_child(card)

	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(root, "scale", Vector3(1.18, 1.32, 1.18), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(val: float) -> void:
		sm.set_shader_parameter("opacity", val)
	, 0.92, 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(root.queue_free)


func _spawn_lightning_column(
	pos: Vector3,
	radius: float,
	height: float,
	duration: float,
	bolt_col: Color,
	core_col: Color,
	intensity: float
) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _open_cyl_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.position = pos + Vector3(0.0, height * 0.5, 0.0)

	if _lightning_shader != null:
		var sm := ShaderMaterial.new()
		sm.shader = _lightning_shader
		sm.set_shader_parameter("bolt_color", bolt_col)
		sm.set_shader_parameter("core_color", core_col)
		sm.set_shader_parameter("intensity", clampf(intensity, 1.0, 2.5))
		sm.set_shader_parameter("opacity", 0.96)
		mi.material_override = sm
		mi.scale = Vector3(radius * 0.65, height, radius * 0.65)
		_vfx_root.add_child(mi)

		var tw := mi.create_tween()
		tw.tween_property(mi, "scale", Vector3(radius * 2.1, height, radius * 2.1), duration * 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(val: float) -> void:
			sm.set_shader_parameter("opacity", val)
		, 0.96, 0.0, duration * 0.78).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(mi, "scale", Vector3(radius * 0.45, height, radius * 0.45), duration * 0.78).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(mi.queue_free)
	else:
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.albedo_color = Color(bolt_col.r * 1.6, bolt_col.g * 1.6, bolt_col.b * 1.6, 0.5)
		mi.material_override = fm
		mi.scale = Vector3(radius * 1.4, height, radius * 1.4)
		_vfx_root.add_child(mi)
		var tw2 := mi.create_tween()
		tw2.tween_property(fm, "albedo_color:a", 0.0, duration)
		tw2.tween_callback(mi.queue_free)


func _spawn_plasma_ring(
	pos: Vector3,
	start_radius: float,
	end_radius: float,
	duration: float,
	plasma_col: Color,
	core_col: Color,
	normal: Vector3,
	opacity: float = 0.68
) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _plane_disc_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.position = pos

	var n := normal.normalized() if normal.length_squared() > 0.0001 else Vector3.UP
	if absf(n.dot(Vector3.UP)) < 0.99:
		mi.look_at_from_position(pos, pos + n, Vector3.UP)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	if _plasma_shader != null:
		var sm := ShaderMaterial.new()
		sm.shader = _plasma_shader
		sm.set_shader_parameter("mode", 0)
		sm.set_shader_parameter("plasma_color", plasma_col)
		sm.set_shader_parameter("core_color", core_col)
		sm.set_shader_parameter("intensity", 1.75)
		sm.set_shader_parameter("opacity", clampf(opacity, 0.35, 0.85))
		sm.set_shader_parameter("progress", 0.0)
		mi.material_override = sm
		mi.scale = Vector3(start_radius, 1.0, start_radius)
		_vfx_root.add_child(mi)

		var tw := mi.create_tween()
		tw.set_parallel(true)
		tw.tween_property(mi, "scale", Vector3(end_radius, 1.0, end_radius), duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(val: float) -> void:
			sm.set_shader_parameter("progress", val)
		, 0.0, 1.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(mi.queue_free)
	else:
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.albedo_color = Color(plasma_col.r * 1.4, plasma_col.g * 1.4, plasma_col.b * 1.4, 0.45)
		mi.material_override = fm
		mi.scale = Vector3(start_radius, 1.0, start_radius)
		_vfx_root.add_child(mi)
		var tw2 := mi.create_tween()
		tw2.set_parallel(true)
		tw2.tween_property(mi, "scale", Vector3(end_radius, 1.0, end_radius), duration)
		tw2.tween_property(fm, "albedo_color:a", 0.0, duration)
		tw2.chain().tween_callback(mi.queue_free)


func _spawn_plasma_dome(
	pos: Vector3,
	start_radius: float,
	end_radius: float,
	duration: float,
	plasma_col: Color,
	core_col: Color,
	opacity: float = 0.45
) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _sphere_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.position = pos

	if _plasma_shader != null:
		var sm := ShaderMaterial.new()
		sm.shader = _plasma_shader
		sm.set_shader_parameter("mode", 1)
		sm.set_shader_parameter("plasma_color", plasma_col)
		sm.set_shader_parameter("core_color", core_col)
		sm.set_shader_parameter("intensity", 1.65)
		sm.set_shader_parameter("opacity", clampf(opacity, 0.25, 0.65))
		sm.set_shader_parameter("progress", 0.0)
		mi.material_override = sm
		mi.scale = Vector3.ONE * (start_radius * 2.0)
		_vfx_root.add_child(mi)

		var tw := mi.create_tween()
		tw.set_parallel(true)
		tw.tween_property(mi, "scale", Vector3.ONE * (end_radius * 2.0), duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(val: float) -> void:
			sm.set_shader_parameter("progress", val)
		, 0.0, 1.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(mi.queue_free)
	else:
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.albedo_color = Color(plasma_col.r * 1.3, plasma_col.g * 1.3, plasma_col.b * 1.3, 0.16)
		mi.material_override = fm
		mi.scale = Vector3.ONE * (start_radius * 2.0)
		_vfx_root.add_child(mi)
		var tw2 := mi.create_tween()
		tw2.set_parallel(true)
		tw2.tween_property(mi, "scale", Vector3.ONE * (end_radius * 2.0), duration)
		tw2.tween_property(fm, "albedo_color:a", 0.0, duration)
		tw2.chain().tween_callback(mi.queue_free)


func _spawn_particles(
	pos: Vector3,
	dir: Vector3,
	amount: int,
	lifetime: float,
	min_speed: float,
	max_speed: float,
	explosiveness: float,
	spread_deg: float,
	particle_mesh: Mesh,
	particle_scale: float,
	color: Color,
	emission_mult: float,
	gravity_y: float = -12.0,
	use_turbulence: bool = false
) -> void:
	var p := GPUParticles3D.new()
	p.position = pos
	p.amount = maxi(4, amount)
	p.lifetime = maxf(0.1, lifetime)
	p.one_shot = true
	p.explosiveness = clampf(explosiveness, 0.0, 1.0)
	p.emitting = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

	var pm := ParticleProcessMaterial.new()
	pm.direction = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP
	pm.spread = spread_deg
	pm.initial_velocity_min = min_speed
	pm.initial_velocity_max = max_speed
	pm.gravity = Vector3(0.0, gravity_y, 0.0)
	pm.scale_min = particle_scale * 0.55
	pm.scale_max = particle_scale * 1.35
	pm.damping_min = 0.8
	pm.damping_max = 2.8
	pm.angular_velocity_min = -200.0
	pm.angular_velocity_max = 200.0

	if use_turbulence:
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 2.6
		pm.turbulence_noise_scale = 2.8
		pm.turbulence_influence_min = 0.10
		pm.turbulence_influence_max = 0.30
		pm.turbulence_noise_speed_random = 0.6

	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 0.88))
	grad.set_color(1, Color(0.85, 0.78, 0.78, 0.0))
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	pm.color_ramp = grad_tex
	p.process_material = pm

	var hdr := clampf(emission_mult, 0.5, 2.2)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if hdr >= 1.35 else BaseMaterial3D.BLEND_MODE_MIX
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(color.r * hdr, color.g * hdr, color.b * hdr, 0.88)
	var draw := particle_mesh
	if draw == _sphere_mesh:
		draw = _puff_mesh # soft round sprites; solid balls read as confetti
	if draw is QuadMesh:
		mat.albedo_texture = _soft_dot
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		if hdr < 1.35:
			mat.albedo_color = Color(color.r * 0.55, color.g * 0.55, color.b * 0.55, 0.55)
	p.material_override = mat
	p.draw_pass_1 = draw

	_vfx_root.add_child(p)
	_schedule_free(p, lifetime + 0.6)


func _spawn_flash_light(pos: Vector3, color: Color, energy: float, light_range: float, duration: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = clampf(energy, 0.0, 9.0)
	light.omni_range = light_range
	light.shadow_enabled = false
	_vfx_root.add_child(light)

	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(light.queue_free)


func _schedule_free(node: Node, delay: float) -> void:
	var ref: WeakRef = weakref(node)
	var timer := get_tree().create_timer(delay, true, false, true)
	timer.timeout.connect(func() -> void:
		var obj: Object = ref.get_ref()
		if obj != null and is_instance_valid(obj):
			(obj as Node).queue_free()
	)
