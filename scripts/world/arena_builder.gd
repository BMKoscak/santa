class_name ArenaBuilder
extends Node3D

## Builds the AAA Saint Nicholas Gothic North Pole Cathedral world:
## Hearth Bonfire Courtyard -> Snow-Swept Gothic Bridge -> Cathedral Portal & Fog Gate
## -> 2-Tier Ruined Cathedral Boss Arena with PBR Floor/SSR, Stained-Glass Rose Window,
## Sleigh-Throne, Poly Haven Statues/Chandeliers/Rocks, 4 Destructible Pillars,
## 360° Frozen Mountain Horizon Ring, Chasm FogVolume, Volumetric Flames & Weather.

const ARENA_RADIUS: float = 24.5
const BRIDGE_HALF_WIDTH: float = 3.5
const BRIDGE_Z_START: float = 44.0
const BRIDGE_Z_END: float = 24.5
const PORTAL_Z: float = 25.0

const PILLAR_POSITIONS: Array[Vector3] = [
	Vector3(-10.0, 0.0, -9.0),
	Vector3(10.0, 0.0, -9.0),
	Vector3(-10.0, 0.0, 9.0),
	Vector3(10.0, 0.0, 9.0),
]

var _bonfire: BonfireStation
var _fog_gate: FogGate
var _pillars: Array[DestructiblePillar] = []

var _arena_floor_shader_mat: ShaderMaterial
var _shader_has_phase_mix: bool = false
var _brazier_lights: Array[OmniLight3D] = []
var _brazier_flame_shader_mats: Array[ShaderMaterial] = []
var _brazier_flame_fallback_mats: Array[StandardMaterial3D] = []
var _brazier_base_energies: Array[float] = []
var _brazier_zones: Array[String] = [] # "courtyard", "bridge", "arena"
var _banners: Array[Node3D] = []
var _portal_chandelier: Node3D
var _yard: YuletideWorld
var _snow_tracks: SnowTracks
var _reactions: ArenaReactions
var _brazier_states: Array[Dictionary] = []
var _chasm_fog_mat: FogMaterial
var _snow_particles: GPUParticles3D
var _ash_particles: GPUParticles3D
var _snow_proc: ParticleProcessMaterial

var _mat_stone_dark: Material
var _mat_stone_mid: Material
var _mat_stone_trimmed: Material
var _mat_floor: ShaderMaterial
var _mat_snow: Material
var _mat_iron: StandardMaterial3D
var _lump_mesh: ArrayMesh
var _mat_brass: StandardMaterial3D
var _mat_ice: StandardMaterial3D
var _mat_crimson_cloth: StandardMaterial3D
var _mat_gold_trim: StandardMaterial3D

var _current_phase: int = 1
var _phase_time: float = 0.0
var _phase_mix_current: float = 0.0
var _phase_mix_target: float = 0.0


func _ready() -> void:
	_init_materials()
	_build_chasm_fog_volume()
	_build_bonfire_courtyard()
	_build_gothic_bridge()
	_build_cathedral_portal()
	_build_boss_arena_floor()
	_build_cathedral_yard()
	_build_sleigh_throne_dais()
	_build_cliff_rock_clusters()
	_build_destructible_pillars()
	_build_weather_particles()
	_reactions = ArenaReactions.new()
	_reactions.yard = _yard
	_reactions.tracks = _snow_tracks
	_reactions.braziers = _brazier_states.filter(func(b: Dictionary) -> bool: return b["zone"] == "arena")
	add_child(_reactions)
	set_phase_visuals(1)

	if GameBus and not GameBus.boss_phase_changed.is_connected(set_phase_visuals):
		GameBus.boss_phase_changed.connect(set_phase_visuals)


func _process(delta: float) -> void:
	_phase_time += delta
	_phase_mix_current = lerpf(_phase_mix_current, _phase_mix_target, minf(1.0, delta * 2.2))

	if _arena_floor_shader_mat and _shader_has_phase_mix:
		_arena_floor_shader_mat.set_shader_parameter("phase_mix", _phase_mix_current)

	# Organic brazier firelight flicker
	for i in range(_brazier_lights.size()):
		var l: OmniLight3D = _brazier_lights[i]
		if l and is_instance_valid(l):
			var base_e: float = _brazier_base_energies[i]
			var flk: float = sin(_phase_time * 7.8 + float(i) * 1.9) * 0.14 + sin(_phase_time * 15.2 + float(i) * 0.7) * 0.07
			l.light_energy = maxf(0.05, base_e * (1.0 + flk) * float(_brazier_states[i]["level"]))

	# Gentle cathedral wind sway on banners
	for i in range(_banners.size()):
		var b: Node3D = _banners[i]
		if b and is_instance_valid(b):
			b.rotation.x = sin(_phase_time * 1.35 + float(i) * 0.9) * 0.08 + (0.11 if _current_phase == 3 else 0.03)
			b.rotation.z = cos(_phase_time * 0.95 + float(i) * 1.3) * 0.03


func reset_pillars() -> void:
	if _reactions:
		_reactions.reset()
	reset_snow()
	for p in _pillars:
		if p and is_instance_valid(p):
			p.reset_pillar()


func set_fog_gate_locked(locked: bool) -> void:
	if _fog_gate and is_instance_valid(_fog_gate):
		_fog_gate.set_locked(locked)


func get_fog_gate() -> Node3D:
	return _fog_gate


func get_bonfire() -> Node3D:
	return _bonfire


func set_phase_visuals(phase: int) -> void:
	_current_phase = clampi(phase, 1, 3)
	if _bonfire and is_instance_valid(_bonfire):
		_bonfire.set_phase_mood(_current_phase)

	if _yard:
		_yard.set_phase(_current_phase)

	match _current_phase:
		1:
			_phase_mix_target = 0.0
			_apply_brazier_palette(Color(1.0, 0.60, 0.26), Color(1.0, 0.44, 0.10), 2.6, false)
			if _chasm_fog_mat:
				_chasm_fog_mat.albedo = Color(0.36, 0.54, 0.68)
				_chasm_fog_mat.emission = Color(0.08, 0.16, 0.24)
			if _snow_particles:
				_snow_particles.emitting = true
			if _ash_particles:
				_ash_particles.emitting = false
			if _snow_proc:
				_snow_proc.gravity = Vector3(-0.35, -2.1, 0.18)
		2:
			_phase_mix_target = 1.0
			_apply_brazier_palette(Color(1.0, 0.38, 0.14), Color(1.0, 0.30, 0.06), 2.6, true)
			if _chasm_fog_mat:
				_chasm_fog_mat.albedo = Color(0.56, 0.28, 0.14)
				_chasm_fog_mat.emission = Color(0.24, 0.09, 0.03)
			if _snow_particles:
				_snow_particles.emitting = true
			if _ash_particles:
				_ash_particles.emitting = true
			if _snow_proc:
				_snow_proc.gravity = Vector3(-1.4, -3.2, 0.45)
		3:
			_phase_mix_target = 2.0
			_apply_brazier_palette(Color(1.0, 0.18, 0.08), Color(1.0, 0.16, 0.05), 2.4, true)
			if _chasm_fog_mat:
				_chasm_fog_mat.albedo = Color(0.46, 0.12, 0.16)
				_chasm_fog_mat.emission = Color(0.22, 0.04, 0.06)
			if _snow_particles:
				_snow_particles.emitting = false
			if _ash_particles:
				_ash_particles.emitting = true


func _apply_brazier_palette(arena_light_col: Color, arena_flame_col: Color, arena_energy: float, include_bridge: bool) -> void:
	for i in range(_brazier_lights.size()):
		var zone: String = _brazier_zones[i]
		var l: OmniLight3D = _brazier_lights[i]
		var smat: ShaderMaterial = _brazier_flame_shader_mats[i]
		var fmat: StandardMaterial3D = _brazier_flame_fallback_mats[i]

		var light_c: Color
		var flame_c: Color
		var energy: float
		if zone == "courtyard":
			light_c = Color(1.0, 0.56, 0.20)
			flame_c = Color(1.0, 0.44, 0.08)
			energy = 2.65
		elif zone == "bridge" and not include_bridge:
			light_c = Color(1.0, 0.60, 0.24)
			flame_c = Color(1.0, 0.46, 0.10)
			energy = 2.45
		else:
			light_c = arena_light_col
			flame_c = arena_flame_col
			energy = arena_energy

		l.light_color = light_c
		_brazier_base_energies[i] = energy
		if smat:
			WorldAssets.set_uniform_safe(smat, "tint_color", flame_c)
			WorldAssets.set_uniform_safe(smat, "intensity", 2.05)
		if fmat:
			fmat.albedo_color = Color(flame_c.r, flame_c.g, flame_c.b, 0.72)


# ---------------------------------------------------------------------------
# POLY HAVEN PBR MATERIALS
# ---------------------------------------------------------------------------
func _init_materials() -> void:
	_lump_mesh = WorldAssets.build_boulder_mesh(3)
	_mat_stone_dark = WorldAssets.make_winter_stone(Color(0.36, 0.38, 0.46), 0.24)
	_mat_stone_mid = WorldAssets.make_winter_stone(Color(0.44, 0.46, 0.54), 0.28)
	_mat_stone_trimmed = WorldAssets.make_winter_stone(Color(0.56, 0.57, 0.64), 0.06)
	_mat_snow = WorldAssets.make_soft_snow()
	# Courtyard and bridge share the yard's snow-over-cobbles, melted round the fire
	_mat_floor = ShaderMaterial.new()
	_mat_floor.shader = preload("res://shaders/frost_ash_surface.gdshader")
	for tex: Array in [["stone_albedo_tex", "cobblestone_floor_05/albedo.png", true], ["stone_normal_tex", "cobblestone_floor_05/normal.png", false], ["stone_rough_tex", "cobblestone_floor_05/rough.png", false], ["snow_normal_tex", "snow_02/normal.png", false]]:
		_mat_floor.set_shader_parameter(tex[0], WorldAssets.load_tex("res://assets/pbr/world/" + tex[1], tex[2]))
	_mat_floor.set_shader_parameter("has_pbr_textures", 1.0)
	_mat_floor.set_shader_parameter("has_footprint_tex", 0.0)
	_mat_floor.set_shader_parameter("melt", Vector3(0.0, 50.0, 5.2))
	_mat_iron = WorldAssets.make_pbr_material(
		"rusty_metal_02", Color(0.46, 0.48, 0.54), Vector3(0.85, 0.85, 0.85), true, 1.0, 0.50, 0.90, 0.72
	)
	_mat_crimson_cloth = WorldAssets.make_pbr_material(
		"fabric_leather_02", Color(0.66, 0.14, 0.17), Vector3(0.80, 0.80, 0.80), true, 0.85, 0.90, 0.0, 0.72
	)
	_mat_crimson_cloth.cull_mode = BaseMaterial3D.CULL_DISABLED

	_mat_brass = StandardMaterial3D.new()
	_mat_brass.albedo_color = Color(0.70, 0.53, 0.24)
	_mat_brass.metallic = 0.88
	_mat_brass.roughness = 0.32

	_mat_gold_trim = StandardMaterial3D.new()
	_mat_gold_trim.albedo_color = Color(0.78, 0.60, 0.24)
	_mat_gold_trim.metallic = 0.80
	_mat_gold_trim.roughness = 0.38

	_mat_ice = WorldAssets.make_clear_ice()


func _build_chasm_fog_volume() -> void:
	var fv := FogVolume.new()
	fv.name = "ChasmFogVolume"
	fv.position = Vector3(0.0, -6.5, 22.0)
	fv.size = Vector3(165.0, 15.0, 165.0)
	_chasm_fog_mat = FogMaterial.new()
	_chasm_fog_mat.density = 0.085
	_chasm_fog_mat.albedo = Color(0.36, 0.54, 0.68)
	_chasm_fog_mat.emission = Color(0.08, 0.16, 0.24)
	_chasm_fog_mat.edge_fade = 0.35
	fv.material = _chasm_fog_mat
	add_child(fv)


# ---------------------------------------------------------------------------
# ZONE 1: HEARTH BONFIRE SANCTUARY (center Vector3(0, 0, 52), bonfire Z=50)
# ---------------------------------------------------------------------------
func _build_bonfire_courtyard() -> void:
	var root := Node3D.new()
	root.name = "BonfireCourtyard"
	add_child(root)

	# Octagonal courtyard slab (top strictly at Y = 0.0)
	var slab_body := _add_static_cylinder(root, Vector3(0, -0.75, 52.0), 10.6, 11.4, 1.5, 40, _mat_floor)
	slab_body.name = "CourtyardSlab"

	# Low ruined wall: ten straight runs meeting at piers, open to the bridge
	for i in range(10):
		var a: float = float(i) * (TAU / 10.0)
		var joint := a + TAU / 20.0
		if i != 7:
			_add_clustered_pier(root, Vector3(cos(joint) * 10.4, 0.0, 52.0 + sin(joint) * 10.4), 2.5, 0.85)
		if i == 7 or i == 8:
			continue
		_add_wall_run(root, Vector3(cos(a) * 9.9, 0.0, 52.0 + sin(a) * 9.9), 6.1, -a + PI * 0.5)
		if i % 2 == 0 or i == 3:
			_add_snowdrift(root, Vector3(cos(a) * 9.3, 0.0, 52.0 + sin(a) * 9.3), Vector3(2.6, 0.55, 1.1), float(i) * 1.7, -a + PI * 0.5)
	for side in [-1.0, 1.0]:
		_add_wall_run(root, Vector3(side * 5.1, 0.0, 43.75), 2.5, 0.0)

	# 4 warm flanking courtyard braziers
	for bp in [Vector3(-7.6, 0.0, 49.6), Vector3(7.6, 0.0, 49.6), Vector3(-6.2, 0.0, 57.4), Vector3(6.2, 0.0, 57.4)]:
		_add_brazier(root, bp, "courtyard", 1.15)

	# Poly Haven Gothic Statue Sentinels flanking bridge entry
	_place_statue(root, Vector3(-5.4, 0.0, 45.9), 3.2, PI * 0.12)
	_place_statue(root, Vector3(5.4, 0.0, 45.9), 3.2, -PI * 0.12)

	# Instantiate BonfireStation at exact Vector3(0, 0, 50)
	_bonfire = BonfireStation.new()
	_bonfire.name = "BonfireStation"
	_bonfire.position = Vector3(0.0, 0.0, 50.0)
	root.add_child(_bonfire)


# ---------------------------------------------------------------------------
# ZONE 2: SNOW-SWEPT GOTHIC BRIDGE (Z = +44 to Z = +24.5, width 7.0m)
# ---------------------------------------------------------------------------
func _build_gothic_bridge() -> void:
	var root := Node3D.new()
	root.name = "GothicBridge"
	add_child(root)

	var length: float = BRIDGE_Z_START - BRIDGE_Z_END
	var mid_z: float = (BRIDGE_Z_START + BRIDGE_Z_END) * 0.5

	# Main bridge deck slab (top surface strictly at Y = 0.0)
	_add_static_box(root, Vector3(0, -0.75, mid_z), Vector3(BRIDGE_HALF_WIDTH * 2.0 + 1.6, 1.5, length + 0.6), Vector3.ZERO, _mat_floor)

	# Underside stone viaduct arches dropping into the foggy chasm
	for z_off in [39.5, 34.0, 28.5]:
		_add_box_mesh(root, Vector3(0, -6.8, z_off), Vector3(6.2, 12.2, 2.3), Vector3.ZERO, _mat_stone_dark)
		_add_box_mesh(root, Vector3(-2.6, -2.0, z_off + 2.6), Vector3(1.4, 2.8, 3.4), Vector3(0.35, 0, 0), _mat_stone_dark)
		_add_box_mesh(root, Vector3(2.6, -2.0, z_off + 2.6), Vector3(1.4, 2.8, 3.4), Vector3(0.35, 0, 0), _mat_stone_dark)

	# Side stone parapets (solid collision keeping player on the bridge)
	for side in [-1.0, 1.0]:
		var px: float = side * (BRIDGE_HALF_WIDTH + 0.45)
		_add_static_box(root, Vector3(px, 0.72, mid_z), Vector3(0.9, 1.44, length + 0.4), Vector3.ZERO, _mat_stone_dark)
		for k in range(7):
			_add_snow_cap(root, Vector3(px, 1.45, BRIDGE_Z_END + (float(k) + 0.5) * length / 7.0), Vector3(length / 7.0 * 0.62, 0.17, 0.50), PI * 0.5)

		for z_post in [43.0, 36.5, 28.0]:
			_add_clustered_pier(root, Vector3(px, 0.0, z_post), 2.3, 0.85)

		# Snow blown against the foot of the parapet
		for z_d in [39.0, 32.0]:
			_add_snowdrift(root, Vector3(side * 3.45, 0.0, z_d), Vector3(2.8, 0.42, 0.75), z_d + side, PI * 0.5)

	# 3 pairs of flanking iron bridge braziers leading the eye straight to the Fog Gate
	for bz in [41.0, 34.5, 28.5]:
		_add_brazier(root, Vector3(-3.95, 1.55, bz), "bridge", 0.92)
		_add_brazier(root, Vector3(3.95, 1.55, bz), "bridge", 0.92)

	# 2 smooth curved pointed Gothic stone rib-vault arches framing the portal & rose window!
	for az in [40.0, 32.0]:
		_add_open_gothic_arch(root, Vector3(0, 0, az), 8.2, 10.6, 1.25)
		# The arch piers stand on their own footings outside the deck
		for side in [-1.0, 1.0]:
			_add_box_mesh(root, Vector3(side * 4.65, -5.5, az), Vector3(1.6, 11.0, 1.8), Vector3.ZERO, _mat_stone_dark)



# ---------------------------------------------------------------------------
# ZONE 3: CATHEDRAL ARCHWAY & FOG GATE (Vector3(0, 0, 25.0))
# ---------------------------------------------------------------------------
func _build_cathedral_portal() -> void:
	var root := Node3D.new()
	root.name = "CathedralPortal"
	add_child(root)

	for side in [-1.0, 1.0]:
		_add_static_box(root, Vector3(side * 7.85, 8.5, PORTAL_Z), Vector3(9.2, 17.0, 2.6), Vector3.ZERO, _mat_stone_dark)
		_add_clustered_pier(root, Vector3(side * 3.95, 0.0, PORTAL_Z + 0.8), 15.6, 1.55)

		# Spire turret crowning each portal buttress
		var spire := MeshInstance3D.new()
		var sp_mesh := CylinderMesh.new()
		sp_mesh.top_radius = 0.08
		sp_mesh.bottom_radius = 1.05
		sp_mesh.height = 7.4
		sp_mesh.radial_segments = 8
		spire.mesh = sp_mesh
		spire.position = Vector3(side * 3.95, 19.3, PORTAL_Z + 0.8)
		spire.material_override = _mat_stone_trimmed
		root.add_child(spire)

	# Upper lintel wall & pointed archivolt above doorway (Y >= 9.5m)
	_add_static_box(root, Vector3(0, 13.8, PORTAL_Z), Vector3(9.4, 8.4, 2.5), Vector3.ZERO, _mat_stone_dark)
	_add_open_gothic_arch(root, Vector3(0, 0, PORTAL_Z + 0.92), 6.5, 10.6, 1.25)
	WorldAssets.hang_icicles(root, Vector3(-3.1, 9.62, PORTAL_Z - 1.2), Vector3(3.1, 9.62, PORTAL_Z - 1.2), 26, 0.9, _mat_ice, 5)
	# Poly Haven Gothic Chandelier suspended beneath the portal vault
	_portal_chandelier = _place_chandelier(root, Vector3(0.0, 9.45, PORTAL_Z - 0.1), 2.15)
	# Blender horned gargoyle sentinels perched on the portal buttresses
	for side_g: float in [-1.0, 1.0]:
		_place_gargoyle(root, Vector3(side_g * 5.9, 13.6, PORTAL_Z - 1.75), 1.65, 0.0)
	_dress_gatehouse(root)

	_fog_gate = FogGate.new()
	_fog_gate.name = "FogGate"
	_fog_gate.position = Vector3(0.0, 0.0, PORTAL_Z)
	root.add_child(_fog_gate)


## Yard side of the gatehouse: arch surround, buttresses, lit windows and battlements.
func _dress_gatehouse(root: Node3D) -> void:
	var face := PORTAL_Z - 1.3
	for i in range(3):
		var arch := WorldAssets.build_pointed_gothic_arch_mesh(7.2 + float(i) * 1.1, 6.6, 10.9 + float(i) * 0.75, 0.62, 0.7, 16)
		_add_mesh(root, arch, Vector3(0, 0, face - 0.05 + float(i) * 0.16), _mat_stone_trimmed)
		for side in [-1.0, 1.0]:
			var shaft := CylinderMesh.new()
			shaft.top_radius = 0.24
			shaft.bottom_radius = 0.26
			shaft.height = 6.7
			_add_mesh(root, shaft, Vector3(side * (3.6 + float(i) * 0.55), 3.35, face - 0.05 + float(i) * 0.16), _mat_stone_trimmed)
	for y in [0.5, 12.6, 16.8]:
		for side in [-1.0, 1.0]:
			_add_box_mesh(root, Vector3(side * 8.8, y, face - 0.12), Vector3(7.4, 0.5 if y > 1.0 else 1.0, 0.5), Vector3.ZERO, _mat_stone_trimmed)
	_add_box_mesh(root, Vector3(0, 17.9, PORTAL_Z), Vector3(10.2, 0.5, 3.1), Vector3.ZERO, _mat_stone_trimmed)
	for side in [-1.0, 1.0]:
		for bx in [5.9, 11.9]:
			_add_box_mesh(root, Vector3(side * bx, 6.2, face - 0.45), Vector3(1.0, 12.4, 1.1), Vector3.ZERO, _mat_stone_mid)
			var slope := PrismMesh.new()
			slope.size = Vector3(1.0, 1.5, 1.1)
			_add_mesh(root, slope, Vector3(side * bx, 13.15, face - 0.45), _mat_stone_mid)
		for wy in [[3.9, 4.4], [9.4, 4.0]]:
			var pane := QuadMesh.new()
			pane.size = Vector2(1.5, wy[1])
			var glass := StandardMaterial3D.new()
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			glass.albedo_texture = WorldAssets.make_elf_lancet_window_texture()
			glass.albedo_color = Color(0.25, 0.22, 0.2)
			glass.emission_enabled = true
			glass.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			glass.emission_texture = glass.albedo_texture
			glass.emission = Color(1.0, 0.62, 0.28)
			glass.emission_energy_multiplier = 1.5
			_add_mesh(root, pane, Vector3(side * 8.9, wy[0], face - 0.03), glass).rotation.y = PI
	# Battlements
	for i in range(13):
		var x := -12.0 + float(i) * 2.0
		var top := 18.6 if absf(x) < 5.0 else 17.5
		_add_box_mesh(root, Vector3(x, top, PORTAL_Z), Vector3(1.05, 1.1, 2.7), Vector3.ZERO, _mat_stone_dark)


func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_wall_run(parent: Node3D, base: Vector3, length: float, yaw: float) -> void:
	_add_static_box(parent, base + Vector3(0, 0.6, 0), Vector3(length, 1.2, 0.8), Vector3(0, yaw, 0), _mat_stone_dark)
	_add_box_mesh(parent, base + Vector3(0, 1.27, 0), Vector3(length, 0.16, 1.0), Vector3(0, yaw, 0), _mat_stone_trimmed)
	var along := Vector3(cos(yaw), 0.0, -sin(yaw))
	var n := maxi(1, roundi(length / 2.0))
	for k in range(n):
		_add_snow_cap(parent, base + Vector3(0, 1.33, 0) + along * ((float(k) + 0.5) / n - 0.5) * length, Vector3(length / n * 0.62, 0.15, 0.44), yaw)


func _add_snow_cap(parent: Node3D, pos: Vector3, half: Vector3, yaw: float) -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 16
	ball.rings = 8
	var mi := _add_mesh(parent, ball, pos, _mat_snow)
	mi.rotation.y = yaw
	mi.scale = half



# ---------------------------------------------------------------------------
# ZONE 4A: BOSS ARENA FLOOR (PBR + SSR) & INLAID COMPASS MEDALLION
# ---------------------------------------------------------------------------
func _build_boss_arena_floor() -> void:
	var root := Node3D.new()
	root.name = "ArenaFloor"
	add_child(root)

	var floor_body := StaticBody3D.new()
	floor_body.name = "ArenaFloorBody"
	floor_body.collision_layer = CombatTypes.LAYER_WORLD
	floor_body.collision_mask = CombatTypes.LAYER_WORLD
	var col := CollisionShape3D.new()
	var cshape := CylinderShape3D.new()
	cshape.radius = ARENA_RADIUS + 1.2
	cshape.height = 1.6
	col.shape = cshape
	col.position = Vector3(0, -0.8, 0)
	floor_body.add_child(col)

	var floor_mesh_inst := MeshInstance3D.new()
	floor_mesh_inst.name = "SnowFloor"
	floor_mesh_inst.mesh = WorldAssets.build_subdivided_arena_grid(ARENA_RADIUS + 1.2, 150)

	var sh_path: String = "res://shaders/frost_ash_surface.gdshader"
	if ResourceLoader.exists(sh_path):
		var sh: Shader = load(sh_path) as Shader
		if sh:
			_arena_floor_shader_mat = ShaderMaterial.new()
			_arena_floor_shader_mat.shader = sh
			_shader_has_phase_mix = WorldAssets.has_uniform(sh, "phase_mix")
			if _shader_has_phase_mix:
				_arena_floor_shader_mat.set_shader_parameter("phase_mix", 0.0)
			# Wire scanned Poly Haven cobblestone & snow PBR maps if supported by shader!
			var stone_alb := WorldAssets.load_tex("res://assets/pbr/world/cobblestone_floor_05/albedo.png", true)
			var stone_nor := WorldAssets.load_tex("res://assets/pbr/world/cobblestone_floor_05/normal.png", false)
			var stone_rgh := WorldAssets.load_tex("res://assets/pbr/world/cobblestone_floor_05/rough.png", false)
			var snow_nor := WorldAssets.load_tex("res://assets/pbr/world/snow_02/normal.png", false)
			if stone_alb and stone_nor and stone_rgh:
				WorldAssets.set_uniform_safe(_arena_floor_shader_mat, "stone_albedo_tex", stone_alb)
				WorldAssets.set_uniform_safe(_arena_floor_shader_mat, "stone_normal_tex", stone_nor)
				WorldAssets.set_uniform_safe(_arena_floor_shader_mat, "stone_rough_tex", stone_rgh)
				if snow_nor:
					WorldAssets.set_uniform_safe(_arena_floor_shader_mat, "snow_normal_tex", snow_nor)
				WorldAssets.set_uniform_safe(_arena_floor_shader_mat, "has_pbr_textures", 1.0)
			_snow_tracks = SnowTracks.new()
			_snow_tracks.name = "SnowTracks"
			add_child(_snow_tracks)
			_arena_floor_shader_mat.set_shader_parameter("snow_footprint_tex", _snow_tracks.texture)
			_arena_floor_shader_mat.set_shader_parameter("has_footprint_tex", 1.0)
			_arena_floor_shader_mat.set_shader_parameter("footprint_extent", SnowTracks.EXTENT)
			_arena_floor_shader_mat.set_shader_parameter("writing_tex", _build_writing_texture())
			floor_mesh_inst.material_override = _arena_floor_shader_mat

	if _arena_floor_shader_mat == null:
		floor_mesh_inst.material_override = _mat_stone_trimmed

	floor_body.add_child(floor_mesh_inst)
	root.add_child(floor_body)


## The List itself, scrawled in the snow; the floor shader lights it in phase 3.
func _build_writing_texture() -> Texture2D:
	var vp := SubViewport.new()
	vp.name = "ListWriting"
	vp.size = Vector2i(1024, 1024)
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.size = Vector2(1024, 1024)
	vp.add_child(bg)
	var script_font := SystemFont.new()
	script_font.font_names = PackedStringArray(["Segoe Script", "Gabriola", "Lucida Handwriting", "cursive"])
	var names: Array[String] = [
		"Agnes  -  naughty", "Tobias, who lied", "Wilhelmina  -  nice", "Emil  -  naughty, twice",
		"Ottilie, Henrik, Maud", "the baker's boy", "Casimir  -  forgiven", "Ingrid  -  naughty",
		"and you", "Lucia  -  nice", "Matthias, who ran",
	]
	for i in range(names.size()):
		var l := Label.new()
		l.text = names[i]
		l.add_theme_font_override("font", script_font)
		l.add_theme_font_size_override("font_size", 62)
		l.add_theme_color_override("font_color", Color.WHITE)
		l.position = Vector2(30.0 + fmod(float(i) * 137.0, 260.0), float(i) * 92.0 - 4.0)
		vp.add_child(l)
	return vp.get_texture()


func reset_snow() -> void:
	if _snow_tracks:
		_snow_tracks.clear()


# ---------------------------------------------------------------------------
# ZONE 4B: OPEN CATHEDRAL YARD (fence, candle tree, facade, forest, mountains)
# ---------------------------------------------------------------------------
func _build_cathedral_yard() -> void:
	_yard = YuletideWorld.new()
	_yard.name = "YuletideWorld"
	add_child(_yard)
	if _portal_chandelier != null:
		_yard._add_swing(_portal_chandelier, _portal_chandelier.global_position, 2.2, null)
	for deg: float in [25.7, 77.0, 103.0, 154.3, 205.7, 334.3]:
		var a := deg_to_rad(deg)
		_add_brazier(_yard, Vector3(cos(a), 0.0, sin(a)) * (ARENA_RADIUS - 1.6), "arena", 1.1)


# ---------------------------------------------------------------------------
# ELEVATED FROZEN IRON SLEIGH-THRONE DAIS (Vector3(0, 0, -20.5))
# ---------------------------------------------------------------------------
func _build_sleigh_throne_dais() -> void:
	var root := Node3D.new()
	root.name = "SleighThroneDais"
	root.position = Vector3(0, 0, -20.5)
	add_child(root)

	for step in [
		[0.20, 6.2, 4.0],
		[0.60, 4.8, 3.2],
		[1.00, 3.5, 2.5],
	]:
		var y_mid: float = float(step[0])
		var rad_x: float = float(step[1])
		var rad_z: float = float(step[2])
		_add_static_box(root, Vector3(0, y_mid, 0), Vector3(rad_x * 2.0, 0.4, rad_z * 2.0), Vector3.ZERO, _mat_stone_dark)

	# Flanking Gothic Statue sentinels on the throne approach
	_place_statue(root, Vector3(-7.9, 0.0, 2.0), 4.0, PI * 0.2)
	_place_statue(root, Vector3(7.9, 0.0, 2.0), 4.0, -PI * 0.2)

	var throne := Node3D.new()
	throne.name = "SleighThrone"
	throne.position = Vector3(0, 1.2, -0.45)
	root.add_child(throne)

	var glb_throne := WorldAssets.load_model_glb("sleigh_throne")
	if glb_throne != null:
		WorldAssets.normalize_prop_to_height(glb_throne, 6.2, true)
		throne.add_child(glb_throne)
		# Soft warm rim light highlighting the cursed iron runners & velvet seat
		var t_light := OmniLight3D.new()
		t_light.position = Vector3(0.0, 2.8, 1.8)
		t_light.light_color = Color(1.0, 0.64, 0.30)
		t_light.light_energy = 1.35
		t_light.omni_range = 9.0
		t_light.shadow_enabled = false
		throne.add_child(t_light)
	else:
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color(0.055, 0.032, 0.022)
		wood.roughness = 0.55
		# Seat on a moulded base
		_add_box_mesh(throne, Vector3(0, 0.12, 0.1), Vector3(3.1, 0.24, 2.3), Vector3.ZERO, wood)
		_add_box_mesh(throne, Vector3(0, 0.72, 0.1), Vector3(2.7, 1.0, 1.9), Vector3.ZERO, wood)
		_add_box_mesh(throne, Vector3(0, 1.28, 0.1), Vector3(2.9, 0.14, 2.1), Vector3.ZERO, _mat_gold_trim)
		var cushion := SphereMesh.new()
		cushion.radius = 1.0
		cushion.height = 2.0
		_add_mesh(throne, cushion, Vector3(0, 1.38, 0.15), _mat_crimson_cloth).scale = Vector3(1.22, 0.24, 0.92)
		# High back under a pointed arch
		_add_box_mesh(throne, Vector3(0, 2.75, -0.82), Vector3(2.5, 2.9, 0.22), Vector3.ZERO, wood)
		_add_box_mesh(throne, Vector3(0, 2.85, -0.68), Vector3(1.75, 2.5, 0.10), Vector3.ZERO, _mat_crimson_cloth)
		var gable := PrismMesh.new()
		gable.size = Vector3(2.5, 1.7, 0.22)
		_add_mesh(throne, gable, Vector3(0, 5.05, -0.82), wood)
		_add_mesh(throne, WorldAssets.build_pointed_gothic_arch_mesh(2.55, 4.0, 6.0, 0.20, 0.34, 14), Vector3(0, 0, -0.80), _mat_gold_trim)
		var knob := SphereMesh.new()
		knob.radius = 0.17
		knob.height = 0.34
		for side in [-1.0, 1.0]:
			for post: Array in [[1.35, -0.82, 4.35, 0.14], [1.32, 0.95, 2.05, 0.13]]:
				var leg := CylinderMesh.new()
				leg.top_radius = post[3] * 0.85
				leg.bottom_radius = post[3]
				leg.height = post[2]
				leg.radial_segments = 12
				_add_mesh(throne, leg, Vector3(side * post[0], post[2] * 0.5, post[1]), wood)
				_add_mesh(throne, knob, Vector3(side * post[0], post[2] + 0.12, post[1]), _mat_gold_trim)
			_add_box_mesh(throne, Vector3(side * 1.32, 1.98, 0.06), Vector3(0.34, 0.15, 1.85), Vector3.ZERO, wood)
		_add_mesh(throne, knob, Vector3(0, 6.15, -0.80), _mat_gold_trim).scale = Vector3.ONE * 1.3
	_add_snow_cap(throne, Vector3(0, 0.02, 1.35), Vector3(1.7, 0.16, 0.45), 0.0)
	# Presents he never handed out, stacked beside the seat
	var gifts := [[Vector3(-2.35, 0.32, 0.2), 0.64, 0.3, Color(0.34, 0.02, 0.03)], [Vector3(-2.25, 0.84, 0.15), 0.42, 1.0, Color(0.03, 0.14, 0.09)], [Vector3(2.4, 0.28, 0.45), 0.56, -0.4, Color(0.03, 0.14, 0.09)], [Vector3(2.5, 0.22, -0.4), 0.44, 0.7, Color(0.45, 0.42, 0.36)]]
	for g: Array in gifts:
		var paper := StandardMaterial3D.new()
		paper.albedo_color = g[3]
		paper.roughness = 0.45
		var sz: float = g[1]
		_add_box_mesh(throne, g[0], Vector3.ONE * sz, Vector3(0, g[2], 0), paper)
		_add_box_mesh(throne, g[0], Vector3(sz * 0.16, sz * 1.02, sz * 1.02), Vector3(0, g[2], 0), _mat_gold_trim)
		_add_box_mesh(throne, g[0], Vector3(sz * 1.02, sz * 1.02, sz * 0.16), Vector3(0, g[2], 0), _mat_gold_trim)


# ---------------------------------------------------------------------------
# POLY HAVEN CLIFF ROCK CRAGS
# ---------------------------------------------------------------------------
func _build_cliff_rock_clusters() -> void:
	var root := Node3D.new()
	root.name = "CliffRocks"
	add_child(root)

	var spots: Array = [
		[Vector3(-12.2, -1.8, 52.0), 4.8, 0.4],
		[Vector3(12.6, -2.0, 51.0), 5.2, 1.9],
		[Vector3(-11.0, -5.5, 34.0), 7.5, 2.7],
		[Vector3(11.4, -5.2, 36.0), 7.2, 4.1],
		[Vector3(-27.0, -1.5, 4.0), 6.2, 0.8],
		[Vector3(27.5, -1.5, -4.0), 6.5, 3.2],
	]
	var rock := ShaderMaterial.new()
	rock.shader = preload("res://shaders/snow_rock.gdshader")
	for sp in spots:
		var rprop := WorldAssets.load_prop("coast_rocks_01")
		if rprop:
			WorldAssets.normalize_prop_to_height(rprop, float(sp[1]), true)
			rprop.position = sp[0]
			rprop.rotation.y = float(sp[2])
			for mi in rprop.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = rock
				# 680k triangles each at full detail, for scenery beyond the walls
				(mi as MeshInstance3D).lod_bias = 0.03
				(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(rprop)


# ---------------------------------------------------------------------------
# 4 DESTRUCTIBLE FROST-RELIQUARY PILLARS
# ---------------------------------------------------------------------------
func _build_destructible_pillars() -> void:
	var root := Node3D.new()
	root.name = "DestructiblePillars"
	add_child(root)

	for i in range(PILLAR_POSITIONS.size()):
		var pillar := DestructiblePillar.new()
		pillar.name = "FrostPillar_%d" % i
		pillar.position = PILLAR_POSITIONS[i]
		root.add_child(pillar)
		_pillars.append(pillar)


# ---------------------------------------------------------------------------
# ATMOSPHERIC SNOWFALL & ASH STORM
# ---------------------------------------------------------------------------
func _build_weather_particles() -> void:
	var soft_tex := _make_soft_circle_texture()

	_snow_particles = GPUParticles3D.new()
	_snow_particles.name = "Snowfall"
	_snow_particles.position = Vector3(0, 19.0, 16.0)
	_snow_particles.amount = 760
	_snow_particles.lifetime = 8.2
	_snow_particles.preprocess = 5.0
	_snow_particles.visibility_aabb = AABB(Vector3(-42, -24, -52), Vector3(84, 30, 104))

	_snow_proc = ParticleProcessMaterial.new()
	_snow_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_snow_proc.emission_box_extents = Vector3(32.0, 2.0, 48.0)
	_snow_proc.direction = Vector3(-0.15, -1.0, 0.08)
	_snow_proc.spread = 22.0
	_snow_proc.initial_velocity_min = 1.2
	_snow_proc.initial_velocity_max = 2.6
	_snow_proc.gravity = Vector3(-0.35, -2.1, 0.18)
	_snow_proc.turbulence_enabled = true
	_snow_proc.turbulence_noise_strength = 0.90
	_snow_proc.turbulence_noise_scale = 3.8
	_snow_proc.scale_min = 0.40
	_snow_proc.scale_max = 1.10
	_snow_particles.process_material = _snow_proc

	var sm := QuadMesh.new()
	sm.size = Vector2(0.16, 0.16)
	var s_mat := StandardMaterial3D.new()
	s_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	s_mat.albedo_color = Color(0.88, 0.94, 1.0, 0.72)
	s_mat.albedo_texture = soft_tex
	s_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sm.material = s_mat
	_snow_particles.draw_pass_1 = sm
	add_child(_snow_particles)

	_ash_particles = GPUParticles3D.new()
	_ash_particles.name = "AshStorm"
	_ash_particles.position = Vector3(0, 6.5, 0.0)
	_ash_particles.amount = 460
	_ash_particles.lifetime = 4.6
	_ash_particles.emitting = false
	_ash_particles.visibility_aabb = AABB(Vector3(-34, -10, -34), Vector3(68, 22, 68))

	var a_proc := ParticleProcessMaterial.new()
	a_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	a_proc.emission_box_extents = Vector3(26.0, 7.5, 26.0)
	a_proc.direction = Vector3(1.0, 0.45, 0.35)
	a_proc.spread = 38.0
	a_proc.initial_velocity_min = 2.6
	a_proc.initial_velocity_max = 5.4
	a_proc.gravity = Vector3(0.8, 0.55, 0.25)
	a_proc.turbulence_enabled = true
	a_proc.turbulence_noise_strength = 2.6
	a_proc.turbulence_noise_scale = 2.8
	var a_grad := Gradient.new()
	a_grad.set_color(0, Color(1.0, 0.42, 0.14, 0.0))
	a_grad.set_color(1, Color(0.45, 0.06, 0.08, 0.0))
	a_grad.add_point(0.25, Color(1.0, 0.36, 0.12, 0.95))
	a_grad.add_point(0.7, Color(0.92, 0.14, 0.16, 0.85))
	var a_ramp := GradientTexture1D.new()
	a_ramp.gradient = a_grad
	a_proc.color_ramp = a_ramp
	_ash_particles.process_material = a_proc

	var am := SphereMesh.new()
	am.radius = 0.022
	am.height = 0.044
	am.radial_segments = 8
	am.rings = 4
	var a_mat := StandardMaterial3D.new()
	a_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	a_mat.vertex_color_use_as_albedo = true
	a_mat.albedo_color = Color(1.0, 0.38, 0.14)
	a_mat.emission_enabled = true
	a_mat.emission = Color(1.0, 0.32, 0.10)
	a_mat.emission_energy_multiplier = 2.2
	a_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	a_mat.distance_fade_min_distance = 1.5
	a_mat.distance_fade_max_distance = 3.0
	am.material = a_mat
	_ash_particles.draw_pass_1 = am
	add_child(_ash_particles)


# ---------------------------------------------------------------------------
# ARCHITECTURAL HELPERS
# ---------------------------------------------------------------------------
func _place_statue(parent: Node3D, pos: Vector3, height: float, rot_y: float) -> void:
	# Stone plinth base
	_add_static_box(parent, pos + Vector3(0, 0.35, 0), Vector3(1.5, 0.7, 1.5), Vector3(0, rot_y, 0), _mat_stone_dark)
	_add_box_mesh(parent, pos + Vector3(0, 0.74, 0), Vector3(1.7, 0.12, 1.7), Vector3(0, rot_y, 0), _mat_stone_trimmed)
	var st := WorldAssets.load_prop("gothic_statue")
	if st:
		WorldAssets.normalize_prop_to_height(st, height, true)
		st.position = pos + Vector3(0, 0.80, 0)
		st.rotation.y = rot_y
		parent.add_child(st)
	else:
		# Sculpted gothic obelisk sentinel fallback
		var ob := MeshInstance3D.new()
		var om := CylinderMesh.new()
		om.top_radius = 0.15
		om.bottom_radius = 0.45
		om.height = height
		om.radial_segments = 8
		ob.mesh = om
		ob.position = pos + Vector3(0, 0.80 + height * 0.5, 0)
		ob.material_override = _mat_stone_trimmed
		parent.add_child(ob)


func _add_clustered_pier(parent: Node3D, base_pos: Vector3, height: float, width: float) -> void:
	# Core pier with solid collision
	_add_static_box(parent, base_pos + Vector3(0, height * 0.5, 0), Vector3(width, height, width), Vector3.ZERO, _mat_stone_mid)
	# Molded plinth base
	_add_box_mesh(parent, base_pos + Vector3(0, 0.35, 0), Vector3(width * 1.28, 0.7, width * 1.28), Vector3.ZERO, _mat_stone_dark)
	# 4 engaged slender gothic colonnette shafts at corners
	var off: float = width * 0.48
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var col := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = width * 0.14
			cm.bottom_radius = width * 0.15
			cm.height = height
			cm.radial_segments = 12
			col.mesh = cm
			col.position = base_pos + Vector3(sx * off, height * 0.5, sz * off)
			col.material_override = _mat_stone_trimmed
			parent.add_child(col)
	# Carved capital ring
	_add_box_mesh(parent, base_pos + Vector3(0, height + 0.25, 0), Vector3(width * 1.32, 0.5, width * 1.32), Vector3.ZERO, _mat_stone_trimmed)


func _place_chandelier(parent: Node3D, hang_pos: Vector3, height: float) -> Node3D:
	var ch := WorldAssets.load_prop("Chandelier_03")
	if ch == null:
		return null
	var pivot := Node3D.new()
	pivot.position = hang_pos
	parent.add_child(pivot)
	WorldAssets.normalize_prop_to_height(ch, height, false)
	ch.position.y -= height * 0.5
	pivot.add_child(ch)
	var l := OmniLight3D.new()
	l.position = Vector3(0.0, -height * 0.65, 0.0)
	l.light_color = Color(1.0, 0.64, 0.28)
	l.light_energy = 3.2
	l.omni_range = 14.0
	l.shadow_enabled = false
	pivot.add_child(l)
	if _yard != null:
		_yard._add_swing(pivot, hang_pos, 2.2, null)
	return pivot


func _place_gargoyle(parent: Node3D, pos: Vector3, height: float, rot_y: float) -> void:
	var g := WorldAssets.load_model_glb("cathedral_gargoyle")
	if g == null:
		return
	WorldAssets.normalize_prop_to_height(g, height, true)
	g.position = pos
	g.rotation.y = rot_y
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _mat_stone_mid
	parent.add_child(g)


func _add_brazier(parent: Node3D, pos: Vector3, zone: String, scale_f: float) -> void:
	var b := Node3D.new()
	b.position = pos
	b.scale = Vector3.ONE * scale_f
	parent.add_child(b)

	var glb_brazier := WorldAssets.load_model_glb("gothic_brazier")
	if glb_brazier != null:
		WorldAssets.normalize_prop_to_height(glb_brazier, 1.34, true)
		b.add_child(glb_brazier)
	else:
		var ped := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.34
		pm.bottom_radius = 0.48
		pm.height = 0.92
		pm.radial_segments = 12
		ped.mesh = pm
		ped.position = Vector3(0, 0.46, 0)
		ped.material_override = _mat_stone_dark
		b.add_child(ped)

		var bowl := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.64
		bm.bottom_radius = 0.28
		bm.height = 0.44
		bm.radial_segments = 16
		bowl.mesh = bm
		bowl.position = Vector3(0, 1.08, 0)
		bowl.material_override = _mat_iron
		b.add_child(bowl)

	# Glowing ember bed inside iron bowl
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color(0.08, 0.03, 0.02)
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.26, 0.04)
	ember.emission_energy_multiplier = 1.6
	var char_mat := StandardMaterial3D.new()
	char_mat.albedo_color = Color(0.03, 0.026, 0.026)
	for i in range(15):
		var lump_a := float(i) * 2.4
		var lump := _add_mesh(b, _lump_mesh, Vector3(cos(lump_a), 0.0, sin(lump_a)) * 0.125 * sqrt(float(i)) + Vector3(0, 1.32, 0), ember if i % 3 == 0 else char_mat)
		lump.scale = Vector3(0.24, 0.18, 0.22)
		lump.rotation.y = lump_a
		lump.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Volumetric shader flame!
	var vf: Dictionary = WorldAssets.build_volumetric_flame(0.85, 0.34, Color(1.0, 0.46, 0.12), 2.05, 1.55)
	var vf_root: Node3D = vf["root"] as Node3D
	vf_root.position = Vector3(0, 1.30, 0)
	b.add_child(vf_root)

	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.95, 0)
	light.light_color = Color(1.0, 0.56, 0.20)
	light.light_energy = 2.6
	light.omni_range = 14.5 if zone == "arena" else 11.5
	light.omni_attenuation = 1.35
	light.shadow_enabled = false
	b.add_child(light)

	_brazier_lights.append(light)
	_brazier_flame_shader_mats.append(vf["shader_mat"] as ShaderMaterial)
	_brazier_flame_fallback_mats.append(vf["fallback_mat"] as StandardMaterial3D)
	_brazier_base_energies.append(2.6)
	_brazier_zones.append(zone)
	_brazier_states.append({"node": b, "flame": vf_root, "level": 1.0, "out_until": 0.0, "zone": zone})


func _add_open_gothic_arch(parent: Node3D, base_pos: Vector3, span_w: float, apex_y: float, thickness: float) -> void:
	var arch := Node3D.new()
	arch.position = base_pos
	parent.add_child(arch)

	var half_w: float = span_w * 0.5
	var spring_y: float = apex_y * 0.58

	for side in [-1.0, 1.0]:
		_add_clustered_pier(arch, Vector3(side * (half_w + 0.55), 0.0, 0), spring_y + 0.4, 1.15)

	# Smooth pointed gothic rib arch `ArrayMesh` with tangents!
	var rib_mesh: ArrayMesh = WorldAssets.build_pointed_gothic_arch_mesh(span_w + 1.1, spring_y, apex_y, thickness * 0.85, thickness, 16)
	var rib_inst := MeshInstance3D.new()
	rib_inst.mesh = rib_mesh
	rib_inst.material_override = _mat_stone_trimmed
	arch.add_child(rib_inst)

	# Keystone finial crowning the pointed apex
	var fin := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 0.05
	fm.bottom_radius = 0.34
	fm.height = 1.35
	fm.radial_segments = 8
	fin.mesh = fm
	fin.position = Vector3(0, apex_y + 0.85, 0)
	fin.material_override = _mat_stone_trimmed
	arch.add_child(fin)


func _add_banner(parent: Node3D, anchor_pos: Vector3, rot_y: float) -> void:
	var pivot := Node3D.new()
	pivot.position = anchor_pos
	pivot.rotation.y = rot_y
	parent.add_child(pivot)

	_add_box_mesh(pivot, Vector3(0, 0, 0), Vector3(2.2, 0.14, 0.14), Vector3.ZERO, _mat_iron)
	# Subdivided cloth banner with subtle sinusoidal ripple
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w: float = 1.85
	var h: float = 6.2
	var cols: int = 8
	var rows: int = 12
	for r in range(rows):
		var v0: float = float(r) / rows
		var v1: float = float(r + 1) / rows
		for c in range(cols):
			var u0: float = float(c) / cols
			var u1: float = float(c + 1) / cols
			var p00 := Vector3((u0 - 0.5) * w, -v0 * h, sin(v0 * PI * 2.5 + u0 * 2.0) * 0.11 * v0)
			var p10 := Vector3((u1 - 0.5) * w, -v0 * h, sin(v0 * PI * 2.5 + u1 * 2.0) * 0.11 * v0)
			var p11 := Vector3((u1 - 0.5) * w, -v1 * h, sin(v1 * PI * 2.5 + u1 * 2.0) * 0.11 * v1)
			var p01 := Vector3((u0 - 0.5) * w, -v1 * h, sin(v1 * PI * 2.5 + u0 * 2.0) * 0.11 * v1)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	st.generate_normals()
	st.generate_tangents()
	var cloth := MeshInstance3D.new()
	cloth.mesh = st.commit()
	cloth.material_override = _mat_crimson_cloth
	pivot.add_child(cloth)

	_add_box_mesh(pivot, Vector3(-0.68, -2.9, 0.08), Vector3(0.12, 5.5, 0.03), Vector3.ZERO, _mat_gold_trim)
	_add_box_mesh(pivot, Vector3(0.68, -2.9, 0.08), Vector3(0.12, 5.5, 0.03), Vector3.ZERO, _mat_gold_trim)
	_add_box_mesh(pivot, Vector3(0, -2.5, 0.08), Vector3(0.70, 0.70, 0.03), Vector3(0, 0, PI * 0.25), _mat_gold_trim)
	_banners.append(pivot)


func _add_snowdrift(parent: Node3D, pos: Vector3, scl: Vector3, seed_val: float = 0.0, yaw: float = 0.0) -> void:
	var m := MeshInstance3D.new()
	m.rotation.y = yaw
	m.mesh = WorldAssets.build_curved_snowdrift_mesh(scl.x, scl.y, scl.z, seed_val)
	m.position = pos
	m.material_override = _mat_snow
	parent.add_child(m)


func _add_static_box(parent: Node3D, pos: Vector3, size: Vector3, rot: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = CombatTypes.LAYER_WORLD
	body.collision_mask = 0
	body.position = pos
	body.rotation = rot

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)

	parent.add_child(body)
	return body


func _add_static_cylinder(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, height: float, segs: int, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = CombatTypes.LAYER_WORLD
	body.collision_mask = 0
	body.position = pos

	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = top_r
	shape.height = height
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	body.add_child(mi)

	parent.add_child(body)
	return body


func _add_box_mesh(parent: Node3D, pos: Vector3, size: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _make_soft_circle_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1.0))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	grad.add_point(0.45, Color(1, 1, 1, 0.55))
	var tex := GradientTexture2D.new()
	tex.width = 32
	tex.height = 32
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = grad
	return tex
