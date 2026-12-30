class_name ModelFactory
extends RefCounted
## Builds high-detail sculpted hero visuals for the Pilgrim Knight and Saint Nicholas,
## Lord of Ash & Frost (Godot 4.8 Forward+).
## Uses smooth-shaded SurfaceTool lofted/lathed/subdivided ArrayMeshes with tangents
## and seamless 1024x1024 PBR texture sets in `res://assets/textures/characters/`.
## Automatically loads Tripo Studio `.glb` assets from `res://assets/models/` when present.

const PLAYER_MODEL_PATH := "res://assets/models/player_knight.glb"
const PLAYER_WEAPON_PATH := "res://assets/models/player_greatsword.glb"
const SANTA_MODEL_PATH := "res://assets/models/santa_boss.glb"
const SANTA_WEAPON_PATH := "res://assets/models/santa_halberd.glb"

const TEX_STEEL := "res://assets/textures/characters/gothic_steel"
const TEX_CRIMSON_IRON := "res://assets/textures/characters/crimson_frost_iron"
const TEX_CHAINMAIL := "res://assets/textures/characters/chainmail"
const TEX_CLOAK := "res://assets/textures/characters/woven_cloak"
const TEX_VELVET_COAT := "res://assets/textures/characters/crimson_velvet_coat"
const TEX_BURLAP := "res://assets/textures/characters/burlap_sack"
const TEX_FUR := "res://assets/textures/characters/wolf_fur"

const PLAYER_TARGET_HEIGHT := 1.85
const PLAYER_WEAPON_LENGTH := 1.58
const SANTA_TARGET_HEIGHT := 3.85
const SANTA_WEAPON_LENGTH := 4.40

const RIGHT_HAND_BONE_CANDIDATES: Array[String] = [
	"mixamorig:RightHand",
	"mixamorig_RightHand",
	"RightHand",
	"hand_r",
	"Hand_R",
	"hand.R",
	"R_Hand",
	"weapon_r",
	"right_hand",
]

const HEAD_BONE_CANDIDATES: Array[String] = [
	"mixamorig:Head",
	"mixamorig_Head",
	"Head",
	"head",
]

const SPINE_BONE_CANDIDATES: Array[String] = [
	"mixamorig:Spine2",
	"mixamorig:Spine1",
	"mixamorig:Spine",
	"Spine2",
	"Spine1",
	"Spine",
	"chest",
	"Chest",
	"spine_02",
	"spine_03",
]

static var _tex_cache: Dictionary = {}


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

static func build_player_visual() -> Node3D:
	var root := Node3D.new()
	root.name = "PlayerVisual"
	root.set_meta("entity_role", "player")

	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)

	# Always build articulated procedural rig so Hip/Knee pivots, WinterCloak,
	# ChainmailSkirt, FurCowl, and all limb sockets remain 100% animated.
	_build_procedural_player(body_pivot)

	var glb_loaded := false
	var knight_scene := _try_load_glb_scene(PLAYER_MODEL_PATH)
	if knight_scene != null:
		var inst := knight_scene.instantiate() as Node3D
		if inst != null:
			_graft_player_glb(body_pivot, inst)
			inst.free()
			glb_loaded = true

	var weapon_socket := body_pivot.find_child("WeaponSocket", true, false) as Node3D
	if weapon_socket == null:
		var arm_pivot := body_pivot.find_child("RightArmPivot", true, false) as Node3D
		if arm_pivot == null:
			arm_pivot = body_pivot
		weapon_socket = Node3D.new()
		weapon_socket.name = "WeaponSocket"
		arm_pivot.add_child(weapon_socket)

	var sword := _build_player_greatsword()
	weapon_socket.add_child(sword)
	_ensure_weapon_tip(weapon_socket, sword, PLAYER_WEAPON_LENGTH * 0.88)

	root.set_meta("using_glb_body", glb_loaded)
	return root


static func build_santa_visual() -> Node3D:
	var root := Node3D.new()
	root.name = "SantaVisual"
	root.set_meta("entity_role", "santa")

	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)

	# Always build SantaSculptor rig so the 420-lock severable BeardMultiMesh,
	# 35,000+ GPU fur strands, CoatSkirt, Boots, and candle-lit antlers stay live.
	SantaSculptor.build(body_pivot)

	var glb_loaded := false
	var santa_scene := _try_load_glb_scene(SANTA_MODEL_PATH)
	if santa_scene != null:
		var inst := santa_scene.instantiate() as Node3D
		if inst != null:
			_graft_santa_glb(body_pivot, inst)
			inst.free()
			glb_loaded = true

	var weapon_socket := body_pivot.find_child("WeaponSocket", true, false) as Node3D
	if weapon_socket == null:
		var arm_pivot := body_pivot.find_child("RightArmPivot", true, false) as Node3D
		if arm_pivot == null:
			arm_pivot = body_pivot
		weapon_socket = Node3D.new()
		weapon_socket.name = "WeaponSocket"
		arm_pivot.add_child(weapon_socket)

	var halberd := _build_santa_halberd()
	weapon_socket.add_child(halberd)
	_ensure_weapon_tip(weapon_socket, halberd, SANTA_WEAPON_LENGTH * 0.72)

	var furnace_socket := body_pivot.find_child("FurnaceMantleSocket", true, false) as Node3D
	if furnace_socket != null and furnace_socket.find_child("FurnaceLight", true, false) == null:
		var f_light := OmniLight3D.new()
		f_light.name = "FurnaceLight"
		f_light.position = Vector3(0.0, 0.25, 0.42)
		f_light.omni_range = 7.5
		f_light.omni_attenuation = 1.35
		f_light.light_energy = 2.0
		f_light.light_color = Color(0.45, 0.82, 1.0)
		furnace_socket.add_child(f_light)

	root.set_meta("using_glb_body", glb_loaded)
	apply_santa_phase_visuals(root, 1)
	return root


static func apply_santa_phase_visuals(visual_root: Node3D, phase: int) -> void:
	if visual_root == null:
		return

	var clamped_phase := clampi(phase, 1, 3)
	visual_root.set_meta("santa_phase", clamped_phase)

	var rune_color := Color(0.32, 0.84, 1.0)
	var rune_energy := 2.0
	var furnace_color := Color(0.28, 0.70, 1.0)
	var furnace_energy := 2.2
	var eye_color := Color(0.58, 0.94, 1.0)
	var eye_energy := 2.8
	var ice_color := Color(0.52, 0.86, 1.0, 0.80)
	var ice_emission := Color(0.22, 0.70, 0.98)
	var ice_energy := 1.15
	var maul_emission := Color(0.20, 0.56, 0.88)
	var maul_energy := 0.55
	var armor_albedo := Color(0.96, 0.90, 0.92)
	var armor_emission := Color(0.18, 0.44, 0.68)
	var armor_emission_energy := 0.12
	var mantle_albedo := Color(0.94, 0.96, 1.0)
	var crown_albedo := Color(0.20, 0.30, 0.42, 0.92)
	var crown_emission := Color(0.26, 0.74, 0.98)
	var crown_energy := 0.85
	var light_color := Color(0.42, 0.82, 1.0)
	var light_energy := 2.0
	var light_range := 7.0
	var overlay_tint := Color(0.22, 0.62, 1.0, 0.0)

	match clamped_phase:
		2:
			rune_color = Color(1.0, 0.46, 0.10)
			rune_energy = 2.6
			furnace_color = Color(1.0, 0.38, 0.05)
			furnace_energy = 3.2
			eye_color = Color(1.0, 0.72, 0.20)
			eye_energy = 3.2
			ice_color = Color(0.72, 0.78, 0.88, 0.78)
			ice_emission = Color(1.0, 0.36, 0.08)
			ice_energy = 0.75
			maul_emission = Color(1.0, 0.36, 0.05)
			maul_energy = 2.4
			armor_albedo = Color(1.0, 0.76, 0.66)
			armor_emission = Color(0.95, 0.28, 0.04)
			armor_emission_energy = 0.26
			mantle_albedo = Color(0.76, 0.66, 0.60)
			crown_albedo = Color(0.18, 0.16, 0.20, 0.94)
			crown_emission = Color(1.0, 0.34, 0.06)
			crown_energy = 0.95
			light_color = Color(1.0, 0.46, 0.12)
			light_energy = 3.8
			light_range = 9.0
			overlay_tint = Color(1.0, 0.38, 0.08, 0.12)
		3:
			rune_color = Color(0.98, 0.14, 0.30)
			rune_energy = 3.0
			furnace_color = Color(0.94, 0.10, 0.26)
			furnace_energy = 3.6
			eye_color = Color(1.0, 0.80, 0.86)
			eye_energy = 4.2
			ice_color = Color(0.28, 0.08, 0.24, 0.86)
			ice_emission = Color(0.88, 0.10, 0.36)
			ice_energy = 1.9
			maul_emission = Color(0.98, 0.12, 0.26)
			maul_energy = 2.8
			armor_albedo = Color(0.56, 0.38, 0.56)
			armor_emission = Color(0.78, 0.08, 0.28)
			armor_emission_energy = 0.36
			mantle_albedo = Color(0.36, 0.28, 0.36)
			crown_albedo = Color(0.12, 0.04, 0.14, 0.95)
			crown_emission = Color(0.86, 0.12, 0.42)
			crown_energy = 1.5
			light_color = Color(0.95, 0.16, 0.36)
			light_energy = 4.6
			light_range = 10.5
			overlay_tint = Color(0.75, 0.08, 0.34, 0.16)

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(visual_root, meshes)

	for mesh in meshes:
		var role := String(mesh.get_meta("phase_role", ""))
		if role.is_empty():
			continue

		if role == "ice_blade" and mesh.material_override is ShaderMaterial:
			var war_ice := mesh.material_override as ShaderMaterial
			war_ice.set_shader_parameter("body_color", [Color(0.10, 0.22, 0.32), Color(0.13, 0.055, 0.035), Color(0.10, 0.02, 0.05)][clamped_phase - 1])
			war_ice.set_shader_parameter("glow_color", [Color(0.30, 0.74, 1.0), Color(1.0, 0.36, 0.08), Color(1.0, 0.10, 0.20)][clamped_phase - 1])
			war_ice.set_shader_parameter("glow", [1.0, 1.7, 1.9][clamped_phase - 1])
			continue

		var mat := mesh.material_override as StandardMaterial3D
		if mat == null:
			continue

		match role:
			"rune":
				mat.albedo_color = rune_color
				mat.emission_enabled = true
				mat.emission = rune_color
				mat.emission_energy_multiplier = rune_energy
			"furnace":
				mat.albedo_color = furnace_color
				mat.emission_enabled = true
				mat.emission = furnace_color
				mat.emission_energy_multiplier = furnace_energy
			"eye":
				mat.albedo_color = eye_color
				mat.emission_enabled = true
				mat.emission = eye_color
				mat.emission_energy_multiplier = eye_energy
			"ice_blade":
				mat.albedo_color = ice_color
				mat.emission_enabled = true
				mat.emission = ice_emission
				mat.emission_energy_multiplier = ice_energy
			"maul":
				mat.emission_enabled = true
				mat.emission = maul_emission
				mat.emission_energy_multiplier = maul_energy
			"armor":
				mat.albedo_color = armor_albedo
				mat.emission_enabled = true
				mat.emission = armor_emission
				mat.emission_energy_multiplier = armor_emission_energy
			"mantle":
				mat.albedo_color = mantle_albedo
			"robe":
				# Rich textured crimson velvet scorches and smoulders across phases.
				if mat.albedo_texture != null:
					mat.albedo_color = [Color(0.96, 0.88, 0.88), Color(0.78, 0.56, 0.50), Color(0.32, 0.16, 0.16)][clamped_phase - 1]
				else:
					mat.albedo_color = [Color(0.40, 0.022, 0.025), Color(0.33, 0.020, 0.018), Color(0.085, 0.012, 0.012)][clamped_phase - 1]
				mat.emission_enabled = clamped_phase == 3
				mat.emission = Color(0.9, 0.10, 0.02)
				mat.emission_energy_multiplier = 0.08
			"crown":
				mat.albedo_color = crown_albedo
				mat.emission_enabled = true
				mat.emission = crown_emission
				mat.emission_energy_multiplier = crown_energy
			"imported_body":
				if overlay_tint.a > 0.01:
					var ov := StandardMaterial3D.new()
					ov.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					ov.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					ov.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
					ov.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
					ov.albedo_color = overlay_tint
					mesh.material_overlay = ov
					mesh.set_meta("_phase_overlay", ov)
				else:
					if mesh.has_meta("_phase_overlay") and mesh.material_overlay == mesh.get_meta("_phase_overlay"):
						mesh.material_overlay = null
					mesh.remove_meta("_phase_overlay")

	SantaSculptor.apply_phase(visual_root, clamped_phase)

	var f_light := visual_root.find_child("FurnaceLight", true, false) as OmniLight3D
	if f_light != null:
		f_light.light_color = light_color
		f_light.light_energy = light_energy
		f_light.omni_range = light_range

	var crown_socket := visual_root.find_child("CrownSocket", true, false) as Node3D
	if crown_socket != null:
		var crown_light := crown_socket.find_child("CrownAuraLight", true, false) as OmniLight3D
		if crown_light == null and clamped_phase >= 2:
			crown_light = OmniLight3D.new()
			crown_light.name = "CrownAuraLight"
			crown_light.position = Vector3(0.0, 0.25, -0.10)
			crown_light.omni_attenuation = 1.6
			crown_socket.add_child(crown_light)
		if crown_light != null:
			crown_light.visible = clamped_phase >= 2
			crown_light.light_color = eye_color if clamped_phase == 3 else rune_color
			crown_light.light_energy = 1.2 if clamped_phase == 2 else 2.6
			crown_light.omni_range = 3.8 if clamped_phase == 2 else 5.5

	if visual_root.is_inside_tree() and f_light != null:
		if visual_root.has_meta("_furnace_tween"):
			var old_tw: Variant = visual_root.get_meta("_furnace_tween")
			if old_tw is Tween and is_instance_valid(old_tw):
				(old_tw as Tween).kill()
		if clamped_phase >= 2:
			var tw := visual_root.create_tween().set_loops()
			var base_e := light_energy
			tw.tween_property(f_light, "light_energy", base_e * 1.24, 0.14).set_trans(Tween.TRANS_SINE)
			tw.tween_property(f_light, "light_energy", base_e * 0.84, 0.18).set_trans(Tween.TRANS_SINE)
			tw.tween_property(f_light, "light_energy", base_e * 1.14, 0.12).set_trans(Tween.TRANS_SINE)
			tw.tween_property(f_light, "light_energy", base_e * 0.92, 0.20).set_trans(Tween.TRANS_SINE)
			visual_root.set_meta("_furnace_tween", tw)


static func flash_damage(
	visual_root: Node3D,
	color: Color = Color(1.0, 0.85, 0.7),
	duration: float = 0.1
) -> void:
	if visual_root == null or not visual_root.is_inside_tree():
		return

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(visual_root, meshes)
	if meshes.is_empty():
		return

	var is_flashing := bool(visual_root.get_meta("_hit_flash_active", false))
	if not is_flashing:
		for mesh in meshes:
			mesh.set_meta("_orig_overlay", mesh.material_overlay)

	if visual_root.has_meta("_hit_flash_tween"):
		var old_tw: Variant = visual_root.get_meta("_hit_flash_tween")
		if old_tw is Tween and is_instance_valid(old_tw):
			(old_tw as Tween).kill()

	var flash_mat := StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	flash_mat.albedo_color = Color(color.r, color.g, color.b, 0.56)

	for mesh in meshes:
		mesh.material_overlay = flash_mat

	visual_root.set_meta("_hit_flash_active", true)

	var tw := visual_root.create_tween()
	tw.tween_property(
		flash_mat,
		"albedo_color",
		Color(color.r, color.g, color.b, 0.0),
		maxf(duration, 0.03)
	).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		if not is_instance_valid(visual_root):
			return
		for mesh in meshes:
			if is_instance_valid(mesh):
				var orig: Variant = mesh.get_meta("_orig_overlay", null)
				mesh.material_overlay = orig as Material if orig is Material else null
				mesh.remove_meta("_orig_overlay")
		visual_root.set_meta("_hit_flash_active", false)
	)
	visual_root.set_meta("_hit_flash_tween", tw)


# ---------------------------------------------------------------------------
# PBR texture loading & materials
# ---------------------------------------------------------------------------

static func _load_pbr_tex(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D

	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path)
		if loaded is Texture2D:
			tex = loaded as Texture2D

	if tex == null:
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)

	_tex_cache[res_path] = tex
	return tex


static func _make_pbr_mat(
	prefix: String,
	tint: Color = Color.WHITE,
	uv_scale: Vector3 = Vector3.ONE,
	normal_scale: float = 1.1,
	metallic_val: float = 1.0,
	rough_val: float = 1.0,
	rim_amt: float = 0.28,
	aniso_amt: float = 0.0,
	double_sided: bool = false,
	emission: Color = Color.BLACK,
	emission_energy: float = 0.0
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.uv1_scale = uv_scale
	m.metallic = metallic_val
	m.roughness = rough_val

	var alb := _load_pbr_tex(prefix + "_albedo.png")
	if alb != null:
		m.albedo_texture = alb

	var nrm := _load_pbr_tex(prefix + "_normal.png")
	if nrm != null:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = normal_scale

	var rgh := _load_pbr_tex(prefix + "_roughness.png")
	if rgh != null:
		m.roughness_texture = rgh
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	var met := _load_pbr_tex(prefix + "_metallic.png")
	if met != null:
		m.metallic_texture = met
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	if rim_amt > 0.0:
		m.rim_enabled = true
		m.rim = rim_amt
		m.rim_tint = 0.45

	if aniso_amt > 0.0:
		m.anisotropy_enabled = true
		m.anisotropy = aniso_amt

	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED

	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy

	return m


static func _make_mat(
	albedo: Color,
	metallic: float = 0.2,
	roughness: float = 0.55,
	emission: Color = Color.BLACK,
	emission_energy: float = 0.0,
	transparent: bool = false,
	double_sided: bool = false,
	rim_amt: float = 0.0
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.metallic = metallic
	m.roughness = roughness
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if rim_amt > 0.0:
		m.rim_enabled = true
		m.rim = rim_amt
		m.rim_tint = 0.4
	return m


static func _add_mesh(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	pos: Vector3,
	rot_deg: Vector3,
	mat: StandardMaterial3D,
	phase_role: String = "",
	scale_vec: Vector3 = Vector3.ONE
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scale_vec
	if not phase_role.is_empty():
		mi.set_meta("phase_role", phase_role)
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------------------
# High-resolution SurfaceTool Sculpting Primitives
# ---------------------------------------------------------------------------

static func _finalize_st(st: SurfaceTool, smooth: bool, has_uv: bool = true) -> ArrayMesh:
	st.generate_normals(false)
	if has_uv:
		st.generate_tangents()
	return st.commit()


static func _add_quad(
	st: SurfaceTool,
	p00: Vector3,
	p10: Vector3,
	p01: Vector3,
	p11: Vector3,
	uv00: Vector2,
	uv10: Vector2,
	uv01: Vector2,
	uv11: Vector2,
	smooth: bool
) -> void:
	var sg := 0 if smooth else -1
	st.set_smooth_group(sg)
	st.set_uv(uv00)
	st.add_vertex(p00)
	st.set_uv(uv01)
	st.add_vertex(p01)
	st.set_uv(uv11)
	st.add_vertex(p11)

	st.set_smooth_group(sg)
	st.set_uv(uv00)
	st.add_vertex(p00)
	st.set_uv(uv11)
	st.add_vertex(p11)
	st.set_uv(uv10)
	st.add_vertex(p10)


static func _add_tri(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	uva: Vector2,
	uvb: Vector2,
	uvc: Vector2,
	smooth: bool
) -> void:
	st.set_smooth_group(0 if smooth else -1)
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_uv(uvc)
	st.add_vertex(c)


static func _build_lathe_mesh(
	profile: Array[Vector2],
	radial_segs: int = 36,
	cap_bottom: bool = true,
	cap_top: bool = true,
	u_scale: float = 1.0,
	v_scale: float = 1.0,
	squash_xz: Vector2 = Vector2.ONE,
	flute_amp: float = 0.0,
	flute_freq: int = 0
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var p_count := profile.size()
	var rings: Array[Array] = []
	var v_coords: Array[float] = [0.0]
	var total_arc := 0.0

	for i: int in range(p_count):
		var pt: Vector2 = profile[i]
		if i > 0:
			total_arc += pt.distance_to(profile[i - 1])
			v_coords.append(total_arc)
		var ring: Array[Vector3] = []
		for j: int in range(radial_segs + 1):
			var frac := float(j) / float(radial_segs)
			var theta := frac * TAU
			var mod := 1.0
			if flute_amp != 0.0 and flute_freq > 0:
				mod += flute_amp * cos(theta * float(flute_freq))
			var rx := pt.x * squash_xz.x * mod
			var rz := pt.x * squash_xz.y * mod
			ring.append(Vector3(sin(theta) * rx, pt.y, cos(theta) * rz))
		rings.append(ring)

	var v_norm := maxf(total_arc, 0.001)
	for i: int in range(p_count - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var v0: float = (v_coords[i] / v_norm) * v_scale
		var v1: float = (v_coords[i + 1] / v_norm) * v_scale
		for j: int in range(radial_segs):
			var u0 := (float(j) / float(radial_segs)) * u_scale
			var u1 := (float(j + 1) / float(radial_segs)) * u_scale
			_add_quad(
				st,
				r0[j] as Vector3,
				r0[j + 1] as Vector3,
				r1[j] as Vector3,
				r1[j + 1] as Vector3,
				Vector2(u0, v0),
				Vector2(u1, v0),
				Vector2(u0, v1),
				Vector2(u1, v1),
				true
			)

	if cap_bottom and profile[0].x > 0.001:
		var cb := Vector3(0.0, profile[0].y, 0.0)
		var rb: Array = rings[0]
		for j: int in range(radial_segs):
			_add_tri(st, cb, rb[j] as Vector3, rb[j + 1] as Vector3, Vector2(0.5, 0.5), Vector2(0.0, 0.0), Vector2(1.0, 0.0), false)

	if cap_top and profile[p_count - 1].x > 0.001:
		var ct := Vector3(0.0, profile[p_count - 1].y, 0.0)
		var rt: Array = rings[p_count - 1]
		for j: int in range(radial_segs):
			_add_tri(st, ct, rt[j + 1] as Vector3, rt[j] as Vector3, Vector2(0.5, 0.5), Vector2(1.0, 1.0), Vector2(0.0, 1.0), false)

	return _finalize_st(st, true, true)


static func _build_loft_mesh(
	rings: Array,
	closed_ring: bool = true,
	cap_bottom: bool = true,
	cap_top: bool = true,
	u_scale: float = 1.0,
	v_scale: float = 1.0,
	smooth: bool = true
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var num_rings := rings.size()
	if num_rings < 2:
		return ArrayMesh.new()
	var segs: int = (rings[0] as Array).size()
	var step_count := segs if closed_ring else segs - 1

	for i: int in range(num_rings - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var v0 := (float(i) / float(num_rings - 1)) * v_scale
		var v1 := (float(i + 1) / float(num_rings - 1)) * v_scale
		for j: int in range(step_count):
			var jn := (j + 1) % segs if closed_ring else j + 1
			var u0 := (float(j) / float(step_count)) * u_scale
			var u1 := (float(j + 1) / float(step_count)) * u_scale
			_add_quad(
				st,
				r0[j] as Vector3,
				r0[jn] as Vector3,
				r1[j] as Vector3,
				r1[jn] as Vector3,
				Vector2(u0, v0),
				Vector2(u1, v0),
				Vector2(u0, v1),
				Vector2(u1, v1),
				smooth
			)

	if cap_bottom and closed_ring:
		var r0: Array = rings[0]
		var c0 := Vector3.ZERO
		for p: Variant in r0:
			c0 += p as Vector3
		c0 /= float(segs)
		for j: int in range(segs):
			var jn := (j + 1) % segs
			_add_tri(st, c0, r0[j] as Vector3, r0[jn] as Vector3, Vector2(0.5, 0.5), Vector2(0.0, 0.0), Vector2(1.0, 0.0), false)

	if cap_top and closed_ring:
		var rt: Array = rings[num_rings - 1]
		var ct := Vector3.ZERO
		for p: Variant in rt:
			ct += p as Vector3
		ct /= float(segs)
		for j: int in range(segs):
			var jn := (j + 1) % segs
			_add_tri(st, ct, rt[jn] as Vector3, rt[j] as Vector3, Vector2(0.5, 0.5), Vector2(1.0, 1.0), Vector2(0.0, 1.0), false)

	return _finalize_st(st, smooth, true)


static func _build_tube_along_curve(
	points: Array[Vector3],
	radii: Array[float],
	radial_segs: int = 16,
	braid_amp: float = 0.0,
	braid_freq: float = 0.0,
	u_scale: float = 1.0,
	v_scale: float = 1.0,
	smooth: bool = true
) -> ArrayMesh:
	var n := points.size()
	if n < 2:
		return ArrayMesh.new()

	var rings: Array = []
	var prev_r := Vector3.ZERO

	for i: int in range(n):
		var t_vec: Vector3
		if i == 0:
			t_vec = (points[1] - points[0]).normalized()
		elif i == n - 1:
			t_vec = (points[n - 1] - points[n - 2]).normalized()
		else:
			t_vec = (points[i + 1] - points[i - 1]).normalized()
		if t_vec.length_squared() < 0.0001:
			t_vec = Vector3.UP

		var r_vec: Vector3
		var u_vec: Vector3
		if i == 0:
			var ref := Vector3.FORWARD if absf(t_vec.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
			u_vec = t_vec.cross(ref).normalized()
			r_vec = u_vec.cross(t_vec).normalized()
		else:
			# Parallel transport frame prevents twisting
			r_vec = prev_r - t_vec * prev_r.dot(t_vec)
			if r_vec.length_squared() < 0.0001:
				var ref2 := Vector3.RIGHT if absf(t_vec.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
				r_vec = ref2.cross(t_vec).normalized()
			else:
				r_vec = r_vec.normalized()
			u_vec = t_vec.cross(r_vec).normalized()
		prev_r = r_vec

		var rad := radii[i]
		var frac_v := float(i) / float(n - 1)
		var ring: Array[Vector3] = []
		for j: int in range(radial_segs):
			var theta := (float(j) / float(radial_segs)) * TAU
			var mod := 1.0
			if braid_amp > 0.0 and braid_freq > 0.0:
				mod += braid_amp * sin(theta * 3.0 + frac_v * braid_freq * TAU)
			var offset := (r_vec * cos(theta) + u_vec * sin(theta)) * (rad * mod)
			ring.append(points[i] + offset)
		rings.append(ring)

	return _build_loft_mesh(rings, true, true, true, u_scale, v_scale, smooth)


static func _build_draped_cloak_mesh(
	cols: int,
	rows: int,
	top_width: float,
	bottom_width: float,
	length: float,
	curve_back: float,
	pleat_amp: float,
	pleat_freq: float,
	tatter_depth: float,
	tatter_seed: int,
	shoulder_arch: float
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var grid: Array = []
	for r: int in range(rows + 1):
		var v := float(r) / float(rows)
		var row_pts: Array[Vector3] = []
		var w := lerpf(top_width, bottom_width, pow(v, 0.85))
		for c: int in range(cols + 1):
			var u := float(c) / float(cols)
			var sn := (u - 0.5) * 2.0 # -1..1
			var x := sn * w * 0.5

			# Irregular tattered gothic bottom hem
			var jag := sin(u * 29.0 + float(tatter_seed) * 1.7) * 0.45
			jag += sin(u * 53.0 - float(tatter_seed) * 3.1) * 0.35
			jag += cos(u * 13.0 + float(tatter_seed) * 0.9) * 0.30
			var hem_ext := maxf(0.0, jag) * tatter_depth * pow(v, 3.2)
			var arch_drop := (sn * sn) * shoulder_arch * (1.0 - v * 0.65)
			var y := -(v * length + hem_ext + arch_drop)

			# Wrap gently around shoulders at top, flare backward with wind billow & deep pleats
			var wrap_z := -(1.0 - sn * sn) * lerpf(0.08, 0.02, v)
			var billow := pow(v, 1.35) * curve_back
			var pleat := sin(sn * pleat_freq * PI) * pleat_amp * (0.28 + 0.92 * v)
			var flutter := sin(v * 9.0 + sn * 5.0 + float(tatter_seed)) * 0.025 * pow(v, 1.8)
			var z := wrap_z + billow + pleat + flutter
			row_pts.append(Vector3(x, y, z))
		grid.append(row_pts)

	for r: int in range(rows):
		var r0: Array = grid[r]
		var r1: Array = grid[r + 1]
		var v0 := float(r) / float(rows) * 1.8
		var v1 := float(r + 1) / float(rows) * 1.8
		for c: int in range(cols):
			var u0 := float(c) / float(cols) * 1.4
			var u1 := float(c + 1) / float(cols) * 1.4
			_add_quad(
				st,
				r0[c] as Vector3,
				r0[c + 1] as Vector3,
				r1[c] as Vector3,
				r1[c + 1] as Vector3,
				Vector2(u0, v0),
				Vector2(u1, v0),
				Vector2(u0, v1),
				Vector2(u1, v1),
				true
			)

	return _finalize_st(st, true, true)


static func _build_beveled_blade_mesh(
	length: float,
	base_width: float,
	tip_width: float,
	base_thick: float,
	tip_thick: float,
	sections: int = 16
) -> ArrayMesh:
	## Hollow-ground hexagonal/diamond blade with razor-sharp specular edge planes.
	var rings: Array = []
	for i: int in range(sections + 1):
		var v := float(i) / float(sections)
		var y := v * length
		var w: float
		var th: float
		if v < 0.80:
			var t := v / 0.80
			w = lerpf(base_width, tip_width, t)
			th = lerpf(base_thick, tip_thick, t)
		else:
			var t := (v - 0.80) / 0.20
			w = lerpf(tip_width, 0.002, pow(t, 1.15))
			th = lerpf(tip_thick, 0.002, pow(t, 1.15))
		var hw := w * 0.5
		var ht := th * 0.5
		var ring: Array[Vector3] = [
			Vector3(-hw, y, 0.0),
			Vector3(0.0, y, ht),
			Vector3(hw, y, 0.0),
			Vector3(0.0, y, -ht),
		]
		rings.append(ring)

	return _build_loft_mesh(rings, true, true, true, 1.0, 2.2, false)


static func _build_crystal_shard_mesh(
	length: float,
	radius: float,
	sides: int = 6,
	seed_val: int = 1
) -> ArrayMesh:
	var rings: Array = []
	var steps := 4
	for i: int in range(steps + 1):
		var v := float(i) / float(steps)
		var y := v * length
		var taper := 1.0
		if v < 0.15:
			taper = lerpf(0.65, 1.0, v / 0.15)
		elif v > 0.62:
			taper = lerpf(1.0, 0.02, pow((v - 0.62) / 0.38, 1.05))
		var ring: Array[Vector3] = []
		for j: int in range(sides):
			var theta := (float(j) / float(sides)) * TAU
			var asym := 0.82 + 0.34 * sin(theta * 2.0 + float(seed_val) * 1.9 + v * 2.4)
			var rx := radius * taper * asym
			var rz := radius * taper * (0.72 + 0.22 * cos(theta * 3.0 - float(seed_val)))
			ring.append(Vector3(sin(theta) * rx, y, cos(theta) * rz))
		rings.append(ring)
	return _build_loft_mesh(rings, true, true, true, 1.0, 1.0, false)


static func _build_crescent_axe_mesh() -> ArrayMesh:
	## Sweeping faceted gothic crescent halberd axe-blade extending toward -Z.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var steps := 18
	var spine_pts: Array[Vector3] = []
	var edge_pts: Array[Vector3] = []
	var mid_pts_l: Array[Vector3] = []
	var mid_pts_r: Array[Vector3] = []

	for i: int in range(steps + 1):
		var t := float(i) / float(steps) # 0=bottom horn, 1=top horn
		var sn := (t - 0.5) * 2.0 # -1..1
		var arc := 1.0 - sn * sn # 0 at horns, 1 at center
		var y := sn * 0.72 + 0.08 * arc
		var z_spine := -0.14 - 0.14 * (1.0 - arc)
		var z_edge := -0.26 - 0.58 * pow(arc, 0.72)
		var z_mid := lerpf(z_spine, z_edge, 0.62)
		var thick := 0.036 * (0.35 + 0.65 * arc)

		spine_pts.append(Vector3(0.0, y, z_spine))
		edge_pts.append(Vector3(0.0, y, z_edge))
		mid_pts_l.append(Vector3(-thick, y, z_mid))
		mid_pts_r.append(Vector3(thick, y, z_mid))

	for i: int in range(steps):
		var v0 := float(i) / float(steps)
		var v1 := float(i + 1) / float(steps)
		# Left cheek (outer bevel -> razor edge)
		_add_quad(st, spine_pts[i], mid_pts_l[i], spine_pts[i + 1], mid_pts_l[i + 1], Vector2(0.0, v0), Vector2(0.5, v0), Vector2(0.0, v1), Vector2(0.5, v1), false)
		_add_quad(st, mid_pts_l[i], edge_pts[i], mid_pts_l[i + 1], edge_pts[i + 1], Vector2(0.5, v0), Vector2(1.0, v0), Vector2(0.5, v1), Vector2(1.0, v1), false)
		# Right cheek (razor edge -> outer bevel)
		_add_quad(st, mid_pts_r[i], spine_pts[i], mid_pts_r[i + 1], spine_pts[i + 1], Vector2(0.5, v0), Vector2(0.0, v0), Vector2(0.5, v1), Vector2(0.0, v1), false)
		_add_quad(st, edge_pts[i], mid_pts_r[i], edge_pts[i + 1], mid_pts_r[i + 1], Vector2(1.0, v0), Vector2(0.5, v0), Vector2(1.0, v1), Vector2(0.5, v1), false)

	return _finalize_st(st, false, true)


static func _build_sallet_helm_mesh() -> ArrayMesh:
	## Sculpted 36-segment gothic sallet helmet with sweeping lobster-tail rear guard.
	var rings: Array = []
	var segs := 36
	var prof_y: Array[float] = [0.00, 0.04, 0.09, 0.14, 0.19, 0.23, 0.26, 0.278]
	var prof_r: Array[float] = [0.130, 0.128, 0.132, 0.130, 0.118, 0.092, 0.048, 0.004]
	var prof_tail: Array[float] = [0.115, 0.088, 0.052, 0.022, 0.006, 0.0, 0.0, 0.0]
	var prof_beak: Array[float] = [0.015, 0.036, 0.052, 0.028, 0.008, 0.0, 0.0, 0.0]

	for i: int in range(prof_y.size()):
		var y: float = prof_y[i]
		var r: float = prof_r[i]
		var tail: float = prof_tail[i]
		var beak: float = prof_beak[i]
		var ring: Array[Vector3] = []
		for j: int in range(segs):
			var theta := (float(j) / float(segs)) * TAU
			var sx := sin(theta)
			var cz := cos(theta)
			var back_fac := pow(maxf(0.0, cz), 2.2)
			var front_fac := pow(maxf(0.0, -cz), 3.0)
			var x := sx * r * 0.94
			var z := cz * r * 1.06 + back_fac * tail - front_fac * beak
			var ry := y - back_fac * (1.0 - float(i) / 7.0) * 0.035
			ring.append(Vector3(x, ry, z))
		rings.append(ring)

	return _build_loft_mesh(rings, true, false, true, 1.8, 1.4, true)


static func _build_fluted_pauldron_mesh(width: float, depth: float, height: float, ridge_count: int = 5) -> ArrayMesh:
	var rings: Array = []
	var segs := 32
	var layers := 9
	for i: int in range(layers):
		var v := float(i) / float(layers - 1)
		var ang := lerpf(-0.18, PI * 0.49, v)
		var rr := cos(ang)
		var yy := sin(ang) * height
		var ring: Array[Vector3] = []
		for j: int in range(segs):
			var theta := (float(j) / float(segs)) * TAU
			var flute := 1.0 + 0.048 * cos(theta * float(ridge_count)) * (1.0 - v * 0.5)
			var rx := sin(theta) * width * rr * flute
			var rz := cos(theta) * depth * rr * flute
			ring.append(Vector3(rx, yy, rz))
		rings.append(ring)
	return _build_loft_mesh(rings, true, false, true, 1.6, 1.2, true)


static func _build_cathedral_pauldron_mesh(width: float, depth: float, height: float) -> ArrayMesh:
	## Arched multi-tiered gothic cathedral pauldron shell with soaring buttress lip.
	var rings: Array = []
	var segs := 36
	var layers := 11
	for i: int in range(layers):
		var v := float(i) / float(layers - 1)
		var ang := lerpf(-0.26, PI * 0.48, v)
		var rr := cos(ang)
		var yy := sin(ang) * height
		var ring: Array[Vector3] = []
		for j: int in range(segs):
			var theta := (float(j) / float(segs)) * TAU
			var sx := sin(theta)
			var cz := cos(theta)
			# Pointed gothic arch peak toward outer shoulder (+X) and crisp vertical ribs
			var rib := 1.0 + 0.065 * absf(cos(theta * 3.0))
			var flare := 1.0 + 0.14 * pow(1.0 - v, 2.0) * maxf(0.0, sx)
			var peak_y := pow(maxf(0.0, 1.0 - absf(cz)), 2.5) * 0.16 * v
			var rx := sx * width * rr * rib * flare
			var rz := cz * depth * rr * rib
			ring.append(Vector3(rx, yy + peak_y, rz))
		rings.append(ring)
	return _build_loft_mesh(rings, true, false, true, 2.0, 1.5, true)


static func _build_curve_pts(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, steps: int = 12) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for i: int in range(steps + 1):
		var t := float(i) / float(steps)
		var u := 1.0 - t
		pts.append(
			u * u * u * p0
			+ 3.0 * u * u * t * p1
			+ 3.0 * u * t * t * p2
			+ t * t * t * p3
		)
	return pts


static func _linear_radii(r0: float, r1: float, steps: int, bulge: float = 0.0) -> Array[float]:
	var out: Array[float] = []
	for i: int in range(steps + 1):
		var t := float(i) / float(steps)
		out.append(maxf(0.002, lerpf(r0, r1, t) + sin(t * PI) * bulge))
	return out


# ---------------------------------------------------------------------------
# Weapons (GLB + High-Detail Sculpted Procedural)
# ---------------------------------------------------------------------------

static func _build_player_greatsword() -> Node3D:
	var glb_scene := _try_load_glb_scene(PLAYER_WEAPON_PATH)
	if glb_scene != null:
		var inst := glb_scene.instantiate() as Node3D
		if inst != null:
			inst.name = "HearthfireGreatswordGLB"
			var steel_pbr := _make_pbr_mat(TEX_STEEL, Color(1.06, 1.08, 1.12), Vector3(1.2, 3.4, 1.0), 0.72, 1.0, 0.58, 0.34, 0.48)
			var dark_pbr := _make_pbr_mat(TEX_STEEL, Color(0.38, 0.40, 0.46), Vector3(1.5, 1.5, 1.0), 1.25, 0.96, 0.84, 0.25, 0.30)
			var ember_mat := _make_mat(Color(1.0, 0.56, 0.16), 0.2, 0.22, Color(1.0, 0.44, 0.08), 3.4)
			var meshes: Array[MeshInstance3D] = []
			_collect_meshes(inst, meshes)
			for mi in meshes:
				var n := String(mi.name)
				if n == "Blade":
					mi.material_override = steel_pbr
				elif n in ["Pommel", "CrossguardCore", "Quillon_L", "Quillon_R", "ParryLug_L", "ParryLug_R"]:
					mi.material_override = dark_pbr
				elif n.begins_with("Ember") or n.begins_with("BladeRune") or n.begins_with("PommelGem"):
					mi.material_override = ember_mat
			var wrap := Node3D.new()
			wrap.name = "HearthfireGreatsword"
			wrap.add_child(inst)
			var tip := Marker3D.new()
			tip.name = "WeaponTip"
			tip.position = Vector3(0.0, 1.38, 0.0)
			wrap.add_child(tip)
			return wrap

	var sword := Node3D.new()
	sword.name = "HearthfireGreatsword"

	var dark_iron := _make_pbr_mat(TEX_STEEL, Color(0.42, 0.44, 0.48), Vector3(1.5, 1.5, 1.0), 1.25, 0.96, 0.88, 0.25, 0.30)
	var blade_steel := _make_pbr_mat(TEX_STEEL, Color(1.06, 1.08, 1.12), Vector3(1.2, 3.4, 1.0), 0.72, 1.0, 0.62, 0.32, 0.48)
	var brass := _make_mat(Color(0.56, 0.44, 0.26), 0.88, 0.28, Color.BLACK, 0.0, false, false, 0.25)
	var leather := _make_mat(Color(0.16, 0.09, 0.06), 0.08, 0.76)
	var ember := _make_mat(Color(1.0, 0.56, 0.16), 0.2, 0.22, Color(1.0, 0.44, 0.08), 3.0)

	# Faceted pear-shaped plummet pommel
	var pommel_prof: Array[Vector2] = [
		Vector2(0.004, -0.30), Vector2(0.022, -0.28), Vector2(0.044, -0.25),
		Vector2(0.046, -0.22), Vector2(0.032, -0.19), Vector2(0.020, -0.18),
	]
	_add_mesh(sword, "Pommel", _build_lathe_mesh(pommel_prof, 16, true, true, 1.0, 1.0), Vector3.ZERO, Vector3.ZERO, dark_iron)

	# Spiral-grooved grip with brass wire collars
	var grip_prof: Array[Vector2] = [
		Vector2(0.020, -0.18), Vector2(0.024, -0.14), Vector2(0.022, -0.10),
		Vector2(0.025, -0.06), Vector2(0.022, -0.02), Vector2(0.027, 0.02), Vector2(0.029, 0.05),
	]
	_add_mesh(sword, "Grip", _build_lathe_mesh(grip_prof, 24, true, true, 2.0, 2.0), Vector3.ZERO, Vector3.ZERO, leather)
	for ci: int in range(3):
		var cy := -0.15 + float(ci) * 0.09
		var collar_prof: Array[Vector2] = [Vector2(0.024, cy - 0.009), Vector2(0.031, cy), Vector2(0.024, cy + 0.009)]
		_add_mesh(sword, "GripCollar_%d" % ci, _build_lathe_mesh(collar_prof, 20, false, false), Vector3.ZERO, Vector3.ZERO, brass)

	# Curved Gothic S-quillons + protective side-ring guard
	var guard_prof: Array[Vector2] = [Vector2(0.032, 0.045), Vector2(0.048, 0.068), Vector2(0.042, 0.092), Vector2(0.024, 0.115)]
	_add_mesh(sword, "GuardBlock", _build_lathe_mesh(guard_prof, 16, true, true, 1.0, 1.0, Vector2(1.45, 0.90)), Vector3.ZERO, Vector3.ZERO, dark_iron)

	for side: float in [-1.0, 1.0]:
		var suffix := "L" if side < 0.0 else "R"
		var q_pts := _build_curve_pts(
			Vector3(side * 0.03, 0.072, 0.0),
			Vector3(side * 0.14, 0.068, side * 0.025),
			Vector3(side * 0.21, 0.105, side * 0.015),
			Vector3(side * 0.25, 0.165, -side * 0.01),
			14
		)
		_add_mesh(sword, "Quillon_%s" % suffix, _build_tube_along_curve(q_pts, _linear_radii(0.022, 0.007, 14, 0.004), 12), Vector3.ZERO, Vector3.ZERO, dark_iron)
		var ring_pts := _build_curve_pts(
			Vector3(side * 0.06, 0.074, 0.0),
			Vector3(side * 0.09, 0.074, side * 0.068),
			Vector3(-side * 0.05, 0.074, side * 0.068),
			Vector3(-side * 0.06, 0.074, 0.0),
			14
		)
		_add_mesh(sword, "SideRing_%s" % suffix, _build_tube_along_curve(ring_pts, _linear_radii(0.008, 0.008, 14, 0.003), 10), Vector3.ZERO, Vector3.ZERO, brass)

	# Beveled hollow-ground steel blade (1.28m blade length from Y=0.09 to Y=1.37)
	var blade_mesh := _build_beveled_blade_mesh(1.28, 0.104, 0.068, 0.026, 0.016, 18)
	_add_mesh(sword, "Blade", blade_mesh, Vector3(0.0, 0.09, 0.0), Vector3.ZERO, blade_steel)

	# Glowing ember fuller channel & etched hearthfire rune bars
	var fuller_mesh := _build_beveled_blade_mesh(0.76, 0.020, 0.010, 0.029, 0.020, 10)
	_add_mesh(sword, "EmberFuller", fuller_mesh, Vector3(0.0, 0.13, 0.0), Vector3.ZERO, ember)
	var rune_rad: Array[float] = [0.005, 0.006, 0.005]
	for ri: int in range(4):
		var ry := 0.24 + float(ri) * 0.165
		var rw := 0.026 - float(ri) * 0.003
		var rune_pts: Array[Vector3] = [Vector3(-rw, ry, 0.0), Vector3(0.0, ry + 0.018, 0.0), Vector3(rw, ry, 0.0)]
		_add_mesh(sword, "BladeRune_%d" % ri, _build_tube_along_curve(rune_pts, rune_rad, 8), Vector3(0.0, 0.0, 0.012), Vector3.ZERO, ember)
		_add_mesh(sword, "BladeRuneB_%d" % ri, _build_tube_along_curve(rune_pts, rune_rad, 8), Vector3(0.0, 0.0, -0.012), Vector3.ZERO, ember)

	var tip := Marker3D.new()
	tip.name = "WeaponTip"
	tip.position = Vector3(0.0, 1.37, 0.0)
	sword.add_child(tip)
	return sword


static func _build_santa_halberd() -> Node3D:
	var glb_scene := _try_load_glb_scene(SANTA_WEAPON_PATH)
	if glb_scene != null:
		var inst := glb_scene.instantiate() as Node3D
		if inst != null:
			inst.name = "CinderfrostHalberdGLB"
			var stripe := ShaderMaterial.new()
			stripe.shader = preload("res://shaders/candy_stripe.gdshader")
			stripe.set_shader_parameter("turns", 1.0)
			stripe.set_shader_parameter("pitch", 15.0)
			stripe.set_shader_parameter("snow_amount", 0.12)
			var ice := ShaderMaterial.new()
			ice.shader = preload("res://shaders/war_ice.gdshader")
			var tip_ice := ice.duplicate() as ShaderMaterial
			tip_ice.set_shader_parameter("edge_on_u", 0.0)
			var iron := _make_pbr_mat(TEX_STEEL, Color(0.28, 0.30, 0.34), Vector3(1.5, 4.0, 1.0), 1.2, 0.96, 0.72, 0.25)
			var core := _make_mat(Color(1.0, 0.6, 0.2), 0.1, 0.24, Color(1.0, 0.55, 0.2), 2.4)
			var meshes: Array[MeshInstance3D] = []
			_collect_meshes(inst, meshes)
			for mi in meshes:
				var n := String(mi.name)
				if n == "CandyShaft":
					mi.material_override = stripe
				elif n == "FrostBlade":
					mi.material_override = ice
					mi.set_meta("phase_role", "ice_blade")
				elif n == "SpearTip":
					mi.material_override = tip_ice
					mi.set_meta("phase_role", "ice_blade")
				elif n == "LanternCore":
					mi.material_override = core
					mi.set_meta("phase_role", "maul")
				elif n in ["PommelSpike", "RearFluke"] or n.begins_with("LanternCap") or n.begins_with("LanternFoot") or n.begins_with("LanternBar"):
					mi.material_override = iron
			var wrap := Node3D.new()
			wrap.name = "CinderfrostHalberd"
			wrap.add_child(inst)
			var tip := Marker3D.new()
			tip.name = "WeaponTip"
			tip.position = Vector3(0.0, 3.60, -0.22)
			wrap.add_child(tip)
			return wrap

	return SantaSculptor.build_crook()


# ---------------------------------------------------------------------------
# Sculpted Pilgrim Knight (Player, ~1.85m tall, facing -Z)
# ---------------------------------------------------------------------------

static func _build_procedural_player(body_pivot: Node3D) -> void:
	var steel := _make_pbr_mat(TEX_STEEL, Color(0.34, 0.40, 0.48), Vector3(1.6, 1.6, 1.0), 1.10, 0.96, 0.28, 0.46, 0.16)
	var dark_steel := _make_pbr_mat(TEX_STEEL, Color(0.075, 0.092, 0.125), Vector3(1.6, 1.6, 1.0), 1.25, 0.90, 0.36, 0.34, 0.10)
	var chainmail := _make_pbr_mat(TEX_CHAINMAIL, Color(0.24, 0.28, 0.34), Vector3(2.8, 2.2, 1.0), 1.30, 0.74, 0.54, 0.20, 0.0, true)
	var cloak_mat := _make_pbr_mat(TEX_CLOAK, Color(0.055, 0.072, 0.10), Vector3(1.2, 1.2, 1.0), 1.15, 0.08, 0.88, 0.20, 0.0, true)
	var fur_mat := _make_pbr_mat(TEX_FUR, Color(0.38, 0.41, 0.46), Vector3(2.2, 1.2, 1.0), 1.20, 0.0, 0.92, 0.28, 0.0, true)
	var leather := _make_mat(Color(0.095, 0.061, 0.043), 0.06, 0.82)
	var brass := _make_mat(Color(0.54, 0.42, 0.24), 0.86, 0.30)
	var visor_glow := _make_mat(Color(1.0, 0.70, 0.32), 0.1, 0.2, Color(1.0, 0.54, 0.16), 2.4)
	var plume_mat := _make_pbr_mat(TEX_CLOAK, Color(0.42, 0.105, 0.12), Vector3(1.0, 2.0, 1.0), 0.9, 0.2, 0.72, 0.32, 0.0, true)

	# Sculpted articulated legs & sabatons planted cleanly at Y = 0
	var greave_prof: Array[Vector2] = [
		Vector2(0.052, 0.07), Vector2(0.058, 0.16), Vector2(0.072, 0.32),
		Vector2(0.075, 0.42), Vector2(0.068, 0.49),
	]
	var thigh_prof: Array[Vector2] = [
		Vector2(0.072, 0.52), Vector2(0.084, 0.66), Vector2(0.094, 0.80), Vector2(0.088, 0.90),
	]
	var sabaton_prof: Array[Vector2] = [
		Vector2(0.060, 0.00), Vector2(0.056, 0.08), Vector2(0.048, 0.16), Vector2(0.022, 0.23), Vector2(0.004, 0.26),
	]
	var greave_mesh := _build_lathe_mesh(greave_prof, 32, true, true, 1.6, 1.8, Vector2(0.92, 1.08), 0.03, 6)
	var thigh_mesh := _build_lathe_mesh(thigh_prof, 32, true, true, 1.6, 1.4, Vector2(0.95, 1.08))
	var sabaton_mesh := _build_lathe_mesh(sabaton_prof, 24, true, true, 1.2, 1.2, Vector2(0.96, 0.62))

	for side: float in [-1.0, 1.0]:
		var suffix := "L" if side < 0.0 else "R"
		var x: float = side * 0.128
		# Hip and knee pivots; the meshes are modelled from the ground up
		var hip := Node3D.new()
		hip.name = "Hip" + suffix
		hip.position = Vector3(x, 0.90, 0.0)
		body_pivot.add_child(hip)
		var knee := Node3D.new()
		knee.name = "Knee" + suffix
		knee.position = Vector3(0.0, -0.40, 0.0)
		hip.add_child(knee)
		_add_mesh(knee, "Sabaton_%s" % suffix, sabaton_mesh, Vector3(0.0, -0.458, 0.06), Vector3(-90.0, 0.0, 0.0), dark_steel)
		_add_mesh(knee, "Greave_%s" % suffix, greave_mesh, Vector3(0.0, -0.50, 0.0), Vector3.ZERO, steel)
		# Sculpted winged knee poleyn
		_add_mesh(knee, "KneePoleyn_%s" % suffix, _build_fluted_pauldron_mesh(0.078, 0.088, 0.075, 4), Vector3(0.0, 0.0, -0.02), Vector3(-90.0, 0.0, 0.0), steel)
		_add_mesh(hip, "Thigh_%s" % suffix, thigh_mesh, Vector3(0.0, -0.90, 0.0), Vector3.ZERO, dark_steel)

	# Torso Pivot
	var torso := Node3D.new()
	torso.name = "TorsoPivot"
	torso.position = Vector3(0.0, 0.90, 0.0)
	body_pivot.add_child(torso)

	# Chainmail hauberk skirt hanging below waist
	var skirt_prof: Array[Vector2] = [
		Vector2(0.245, -0.26), Vector2(0.222, -0.14), Vector2(0.195, -0.02), Vector2(0.175, 0.12),
	]
	_add_mesh(torso, "ChainmailSkirt", _build_lathe_mesh(skirt_prof, 36, false, false, 3.0, 1.6, Vector2(1.06, 0.78), 0.04, 12), Vector3.ZERO, Vector3.ZERO, chainmail)

	# Segmented waist faulds & curved side tassets
	var fauld_prof: Array[Vector2] = [
		Vector2(0.198, -0.02), Vector2(0.188, 0.05), Vector2(0.178, 0.12), Vector2(0.170, 0.18),
	]
	_add_mesh(torso, "Faulds", _build_lathe_mesh(fauld_prof, 36, false, false, 2.0, 1.0, Vector2(1.06, 0.78)), Vector3.ZERO, Vector3.ZERO, dark_steel)
	var sword_belt_prof: Array[Vector2] = [Vector2(0.192, 0.08), Vector2(0.196, 0.14), Vector2(0.190, 0.15)]
	_add_mesh(torso, "SwordBelt", _build_lathe_mesh(sword_belt_prof, 36, false, false, 2.0, 1.0, Vector2(1.06, 0.79)), Vector3.ZERO, Vector3.ZERO, leather)
	var buckle_prof: Array[Vector2] = [Vector2(0.018, -0.02), Vector2(0.036, 0.0), Vector2(0.018, 0.02)]
	_add_mesh(torso, "BeltBuckle", _build_lathe_mesh(buckle_prof, 12, true, true, 1.0, 1.0, Vector2(1.2, 0.45)), Vector3(0.0, 0.11, -0.158), Vector3.ZERO, brass)

	var tasset_mesh := _build_draped_cloak_mesh(12, 8, 0.16, 0.19, 0.24, 0.035, 0.012, 3.0, 0.0, 1, 0.0)
	_add_mesh(torso, "TassetL", tasset_mesh, Vector3(-0.20, 0.06, 0.0), Vector3(-6.0, 90.0, 0.0), steel)
	_add_mesh(torso, "TassetR", tasset_mesh, Vector3(0.20, 0.06, 0.0), Vector3(-6.0, -90.0, 0.0), steel)
	_add_mesh(torso, "TabardFront", _build_draped_cloak_mesh(14, 12, 0.19, 0.23, 0.42, -0.025, 0.016, 3.0, 0.06, 3, 0.0), Vector3(0.0, 0.09, -0.155), Vector3(0.0, 180.0, 0.0), cloak_mat)

	# Fluted anatomical gothic breastplate
	var cuirass_prof: Array[Vector2] = [
		Vector2(0.164, 0.14), Vector2(0.172, 0.24), Vector2(0.208, 0.36),
		Vector2(0.236, 0.47), Vector2(0.222, 0.56), Vector2(0.162, 0.62),
	]
	_add_mesh(torso, "Cuirass", _build_lathe_mesh(cuirass_prof, 40, true, true, 2.2, 1.8, Vector2(1.04, 0.72), 0.038, 12), Vector3.ZERO, Vector3.ZERO, steel)
	# Raised central breastplate keel ridge
	var keel_pts := _build_curve_pts(Vector3(0.0, 0.18, -0.125), Vector3(0.0, 0.34, -0.165), Vector3(0.0, 0.48, -0.172), Vector3(0.0, 0.59, -0.118), 12)
	_add_mesh(torso, "CuirassKeel", _build_tube_along_curve(keel_pts, _linear_radii(0.012, 0.016, 12, 0.008), 8), Vector3.ZERO, Vector3.ZERO, dark_steel)

	# Fluted gorget & wolf-fur shoulder cowl
	var gorget_prof: Array[Vector2] = [Vector2(0.152, 0.57), Vector2(0.132, 0.62), Vector2(0.116, 0.68), Vector2(0.112, 0.71)]
	_add_mesh(torso, "Gorget", _build_lathe_mesh(gorget_prof, 32, false, false, 2.0, 1.0, Vector2(1.04, 0.94), 0.025, 10), Vector3.ZERO, Vector3.ZERO, dark_steel)
	var cowl_prof: Array[Vector2] = [Vector2(0.285, 0.53), Vector2(0.268, 0.59), Vector2(0.224, 0.64), Vector2(0.168, 0.65)]
	_add_mesh(torso, "FurCowl", _build_lathe_mesh(cowl_prof, 36, true, true, 2.4, 1.0, Vector2(1.12, 0.88), 0.065, 14), Vector3(0.0, 0.0, 0.02), Vector3.ZERO, fur_mat)

	# Flowing WinterCloak on TorsoPivot displaying the antique-gold sun-clock sigil & frosted hem
	var hero_cloak_mat := _make_pbr_mat(TEX_CLOAK, Color(0.92, 0.94, 0.98), Vector3(1.0, 1.0, 1.0), 1.25, 0.15, 0.92, 0.28, 0.0, true)
	hero_cloak_mat.uv1_scale = Vector3(1.0 / 1.4, 1.0 / 1.8, 1.0)
	_add_mesh(torso, "WinterCloak", _build_draped_cloak_mesh(30, 22, 0.44, 0.88, 1.24, 0.16, 0.032, 5.0, 0.11, 13, 0.07), Vector3(0.0, 0.56, 0.14), Vector3.ZERO, hero_cloak_mat)
	for side_c: float in [-1.0, 1.0]:
		var clasp := SphereMesh.new()
		clasp.radius = 0.026
		clasp.height = 0.04
		_add_mesh(torso, "CloakClasp_%s" % ("L" if side_c < 0.0 else "R"), clasp, Vector3(side_c * 0.20, 0.56, 0.08), Vector3.ZERO, brass)

	# Head Pivot — Sculpted Gothic Sallet Helm + glowing slit + multi-ribbon plume
	var head := Node3D.new()
	head.name = "HeadPivot"
	head.position = Vector3(0.0, 0.68, 0.0)
	torso.add_child(head)

	_add_mesh(head, "SalletHelm", _build_sallet_helm_mesh(), Vector3(0.0, 0.0, 0.0), Vector3.ZERO, steel)
	var bevor_prof: Array[Vector2] = [Vector2(0.118, 0.01), Vector2(0.124, 0.06), Vector2(0.116, 0.10)]
	_add_mesh(head, "VisorBevor", _build_lathe_mesh(bevor_prof, 28, false, false, 1.6, 1.0, Vector2(0.95, 1.06)), Vector3(0.0, 0.0, -0.015), Vector3.ZERO, dark_steel)
	# Subtle recessed glowing visor slit
	var slit_pts := _build_curve_pts(Vector3(-0.072, 0.102, -0.142), Vector3(-0.025, 0.106, -0.168), Vector3(0.025, 0.106, -0.168), Vector3(0.072, 0.102, -0.142), 12)
	_add_mesh(head, "VisorSlit", _build_tube_along_curve(slit_pts, _linear_radii(0.005, 0.005, 12, 0.004), 8), Vector3.ZERO, Vector3.ZERO, visor_glow)
	# Crest comb
	var comb_pts := _build_curve_pts(Vector3(0.0, 0.17, -0.13), Vector3(0.0, 0.29, -0.04), Vector3(0.0, 0.295, 0.06), Vector3(0.0, 0.20, 0.14), 14)
	_add_mesh(head, "HelmCrest", _build_tube_along_curve(comb_pts, _linear_radii(0.010, 0.010, 14, 0.010), 10), Vector3.ZERO, Vector3.ZERO, dark_steel)
	# Multi-ribbon swept crimson plume (3 layered curved ribbons)
	for pi: int in range(3):
		var spread := (float(pi) - 1.0) * 0.024
		var plen := 0.28 + float(1 - abs(pi - 1)) * 0.07
		var pl_pts := _build_curve_pts(
			Vector3(spread * 0.3, 0.26, 0.06),
			Vector3(spread, 0.31 - float(pi) * 0.012, 0.16),
			Vector3(spread * 1.4, 0.24 - float(pi) * 0.02, 0.26),
			Vector3(spread * 1.7, 0.12 - float(pi) * 0.02, 0.18 + plen * 0.45),
			14
		)
		_add_mesh(head, "PlumeRibbon_%d" % pi, _build_tube_along_curve(pl_pts, _linear_radii(0.020, 0.005, 14, 0.012), 10), Vector3.ZERO, Vector3.ZERO, plume_mat)

	# Asymmetrical fluted pauldrons & articulated arms
	var right_arm := _build_player_arm(torso, "RightArmPivot", 1.0, steel, dark_steel, chainmail, false)
	_build_player_arm(torso, "LeftArmPivot", -1.0, steel, dark_steel, chainmail, true)

	var weapon_socket := Node3D.new()
	weapon_socket.name = "WeaponSocket"
	weapon_socket.position = Vector3(0.05, -0.50, -0.18)
	weapon_socket.rotation_degrees = Vector3(-52.0, 0.0, 0.0)
	right_arm.add_child(weapon_socket)


static func _build_player_arm(
	torso: Node3D,
	pivot_name: String,
	side: float,
	steel: StandardMaterial3D,
	dark_steel: StandardMaterial3D,
	chainmail: StandardMaterial3D,
	has_haute_piece: bool
) -> Node3D:
	var arm := Node3D.new()
	arm.name = pivot_name
	arm.position = Vector3(side * 0.255, 0.50, 0.0)
	torso.add_child(arm)

	var p_scale := 1.12 if has_haute_piece else 1.0
	_add_mesh(arm, "PauldronShell", _build_fluted_pauldron_mesh(0.125 * p_scale, 0.122 * p_scale, 0.112 * p_scale, 6), Vector3(side * 0.04, 0.02, 0.0), Vector3(0.0, 0.0, -side * 22.0), steel)
	# Secondary lame plate below pauldron
	_add_mesh(arm, "PauldronLame", _build_fluted_pauldron_mesh(0.106 * p_scale, 0.104 * p_scale, 0.068, 5), Vector3(side * 0.06, -0.06, 0.0), Vector3(0.0, 0.0, -side * 28.0), dark_steel)
	if has_haute_piece:
		# Raised neck-guard fin on off-hand knight shoulder
		var fin_pts := _build_curve_pts(Vector3(side * -0.02, 0.08, -0.05), Vector3(side * -0.04, 0.18, -0.02), Vector3(side * -0.04, 0.19, 0.04), Vector3(side * -0.02, 0.09, 0.07), 10)
		_add_mesh(arm, "HautePiece", _build_tube_along_curve(fin_pts, _linear_radii(0.016, 0.012, 10, 0.012), 10), Vector3.ZERO, Vector3.ZERO, dark_steel)

	var upper_prof: Array[Vector2] = [Vector2(0.056, -0.26), Vector2(0.064, -0.14), Vector2(0.068, -0.04)]
	_add_mesh(arm, "UpperArm", _build_lathe_mesh(upper_prof, 24, true, true, 2.0, 1.5), Vector3(side * 0.05, 0.0, 0.0), Vector3(0.0, 0.0, side * 6.0), chainmail)
	_add_mesh(arm, "ElbowCouter", _build_fluted_pauldron_mesh(0.068, 0.072, 0.065, 4), Vector3(side * 0.06, -0.28, -0.01), Vector3(90.0, 0.0, -side * 12.0), steel)
	var vam_prof: Array[Vector2] = [Vector2(0.048, -0.22), Vector2(0.058, -0.10), Vector2(0.062, 0.0)]
	_add_mesh(arm, "Vambrace", _build_lathe_mesh(vam_prof, 24, true, true, 1.6, 1.4, Vector2(0.95, 1.05)), Vector3(side * 0.06, -0.28, -0.01), Vector3(32.0, 0.0, 0.0), steel)
	# Articulated flared gauntlet cuff + knuckles
	var g_prof: Array[Vector2] = [Vector2(0.054, -0.08), Vector2(0.052, -0.02), Vector2(0.064, 0.05)]
	_add_mesh(arm, "Gauntlet", _build_lathe_mesh(g_prof, 18, true, true, 1.2, 1.0, Vector2(1.05, 0.78)), Vector3(side * 0.05, -0.49, -0.14), Vector3(24.0, 0.0, 0.0), dark_steel)
	return arm


# ---------------------------------------------------------------------------
# Sculpted Saint Nicholas, Lord of Ash & Frost (~3.85m colossal, facing -Z)
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# Hybrid Blender GLB grafting helpers (preserve articulated pivots & shaders)
# ---------------------------------------------------------------------------

static func _clear_owner_recursive(node: Node) -> void:
	node.owner = null
	for child in node.get_children():
		_clear_owner_recursive(child)


static func _graft_node(source_root: Node3D, node_name: String, target_parent: Node3D, mat_override: Material = null, phase_role: String = "", local_pos: Variant = null, local_rot_deg: Variant = null) -> Node3D:
	if target_parent == null:
		return null
	var src := source_root.find_child(node_name, true, false) as Node3D
	if src == null:
		return null
	if src.get_parent() != null:
		src.get_parent().remove_child(src)
	_clear_owner_recursive(src)
	var existing := target_parent.get_node_or_null(NodePath(String(src.name))) as Node3D
	if existing != null:
		existing.visible = false
		existing.name = String(src.name) + "_ProcBase"
	if local_pos != null:
		src.position = local_pos as Vector3
	if local_rot_deg != null:
		src.rotation_degrees = local_rot_deg as Vector3
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(src, meshes)
	for mi in meshes:
		if mat_override != null:
			mi.material_override = mat_override
		if not phase_role.is_empty():
			mi.set_meta("phase_role", phase_role)
	target_parent.add_child(src)
	return src


static func _hide_node(parent: Node3D, node_name: String) -> void:
	if parent == null:
		return
	var n := parent.find_child(node_name, true, false) as Node3D
	if n != null:
		n.visible = false
		n.name = node_name + "_ProcBase"


static func _graft_player_glb(body_pivot: Node3D, glb_inst: Node3D) -> void:
	var steel := _make_pbr_mat(TEX_STEEL, Color(0.36, 0.42, 0.50), Vector3(1.6, 1.6, 1.0), 1.15, 0.96, 0.27, 0.48, 0.16)
	var dark_steel := _make_pbr_mat(TEX_STEEL, Color(0.085, 0.10, 0.135), Vector3(1.6, 1.6, 1.0), 1.25, 0.92, 0.35, 0.36, 0.10)
	var brass := _make_mat(Color(0.68, 0.52, 0.24), 0.88, 0.28)

	var head := body_pivot.find_child("HeadPivot", true, false) as Node3D
	var torso := body_pivot.find_child("TorsoPivot", true, false) as Node3D
	var l_arm := body_pivot.find_child("LeftArmPivot", true, false) as Node3D
	var r_arm := body_pivot.find_child("RightArmPivot", true, false) as Node3D
	var knee_l := body_pivot.find_child("KneeL", true, false) as Node3D
	var knee_r := body_pivot.find_child("KneeR", true, false) as Node3D

	if _graft_node(glb_inst, "SalletHelm", head, steel) != null:
		_hide_node(head, "SalletHelm")
	_graft_node(glb_inst, "SalletBrowTrim", head, brass)

	if _graft_node(glb_inst, "MaximilianCuirass", torso, steel) != null:
		_hide_node(torso, "Cuirass")
	if _graft_node(glb_inst, "CuirassKeel", torso, dark_steel) != null:
		_hide_node(torso, "CuirassKeel")

	if _graft_node(glb_inst, "WingedPauldron_L", l_arm, steel) != null:
		_hide_node(l_arm, "PauldronShell")
	if _graft_node(glb_inst, "WingedPauldron_R", r_arm, steel) != null:
		_hide_node(r_arm, "PauldronShell")
	if _graft_node(glb_inst, "ArticulatedGauntlet_L", l_arm, dark_steel) != null:
		_hide_node(l_arm, "Gauntlet")
	if _graft_node(glb_inst, "ArticulatedGauntlet_R", r_arm, dark_steel) != null:
		_hide_node(r_arm, "Gauntlet")

	if _graft_node(glb_inst, "FlutedGreave_L", knee_l, steel) != null:
		_hide_node(knee_l, "Greave_L")
	if _graft_node(glb_inst, "FlutedGreave_R", knee_r, steel) != null:
		_hide_node(knee_r, "Greave_R")


static func _graft_santa_glb(body_pivot: Node3D, glb_inst: Node3D) -> void:
	var frost_steel := _make_pbr_mat(TEX_STEEL, Color(0.36, 0.44, 0.56), Vector3(1.5, 1.5, 1.0), 1.15, 0.96, 0.26, 0.52, 0.18)
	var dark_iron := _make_pbr_mat(TEX_STEEL, Color(0.10, 0.12, 0.16), Vector3(1.5, 1.5, 1.0), 1.25, 0.92, 0.36, 0.36, 0.08)
	var gold := _make_mat(Color(0.76, 0.52, 0.18), 0.90, 0.28)

	var torso := body_pivot.find_child("TorsoPivot", true, false) as Node3D
	var l_arm := body_pivot.find_child("LeftArmPivot", true, false) as Node3D
	var r_arm := body_pivot.find_child("RightArmPivot", true, false) as Node3D
	var crown_sock := body_pivot.find_child("CrownSocket", true, false) as Node3D
	var furnace_sock := body_pivot.find_child("FurnaceMantleSocket", true, false) as Node3D

	if _graft_node(glb_inst, "CathedralPauldron_L", l_arm, frost_steel, "armor") != null:
		_hide_node(l_arm, "FrostforgedPauldron")
	if _graft_node(glb_inst, "CathedralPauldron_R", r_arm, frost_steel, "armor") != null:
		_hide_node(r_arm, "FrostforgedPauldron")
	_graft_node(glb_inst, "PauldronTrim_L", l_arm, gold)
	_graft_node(glb_inst, "PauldronTrim_R", r_arm, gold)

	# Frost-iron spiked crown circlet crowning Santa's hat & antlers
	_graft_node(glb_inst, "FrostCrownCirclet", crown_sock, dark_iron, "crown", Vector3(0.0, 0.06, 0.0))
	for k in range(8):
		_graft_node(glb_inst, "CrownSpire_%d" % k, crown_sock, frost_steel, "crown")

	# Chained Naughty List Ledger Tome hanging from Santa's left belt hip
	_graft_node(glb_inst, "NaughtyLedgerTome", torso, null, "", Vector3(-0.88, -0.02, -0.26), Vector3(10.0, 22.0, -8.0))

	# Wrought-iron dorsal furnace cage hugging the burlap coal sack
	_graft_node(glb_inst, "FurnaceIronFrame", furnace_sock, dark_iron, "armor", Vector3(0.0, 0.0, 0.0), Vector3(-10.0, 0.0, -9.0))


# ---------------------------------------------------------------------------
# GLB loading & rig normalization helpers
# ---------------------------------------------------------------------------

static func _try_load_glb_scene(path: String) -> PackedScene:
	if not ResourceLoader.exists(path):
		return null
	var res := ResourceLoader.load(path)
	if res is PackedScene:
		return res as PackedScene
	return null


static func _expose_animation_player(root: Node3D, inst: Node3D) -> void:
	var existing_anim := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if existing_anim == null:
		existing_anim = _find_first_animation_player(inst)
	if existing_anim != null:
		existing_anim.name = "ModelAnimationPlayer"
		root.set_meta("model_animation_player_path", root.get_path_to(existing_anim))


static func _find_first_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_first_animation_player(child)
		if found != null:
			return found
	return null


static func _find_first_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_first_skeleton(child)
		if found != null:
			return found
	return null


static func _find_bone_name(skel: Skeleton3D, candidates: Array[String]) -> String:
	for c in candidates:
		if skel.find_bone(c) != -1:
			return c
	var count := skel.get_bone_count()
	for i: int in range(count):
		var bname := skel.get_bone_name(i)
		var lower := bname.to_lower()
		for c in candidates:
			if lower.contains(c.to_lower().replace("mixamorig:", "")):
				return bname
	return ""


static func _ensure_player_rig_pivots(body_pivot: Node3D, inst: Node3D) -> void:
	var torso := Node3D.new()
	torso.name = "TorsoPivot"
	torso.position = Vector3(0.0, 1.0, 0.0)
	body_pivot.add_child(torso)

	var head := Node3D.new()
	head.name = "HeadPivot"
	head.position = Vector3(0.0, 0.56, 0.0)
	torso.add_child(head)

	var right_arm := Node3D.new()
	right_arm.name = "RightArmPivot"
	right_arm.position = Vector3(0.32, 0.34, 0.0)
	torso.add_child(right_arm)

	var left_arm := Node3D.new()
	left_arm.name = "LeftArmPivot"
	left_arm.position = Vector3(-0.32, 0.34, 0.0)
	torso.add_child(left_arm)

	var weapon_socket := Node3D.new()
	weapon_socket.name = "WeaponSocket"

	var skel := _find_first_skeleton(inst)
	if skel != null:
		var hand_bone := _find_bone_name(skel, RIGHT_HAND_BONE_CANDIDATES)
		if not hand_bone.is_empty():
			var attach := BoneAttachment3D.new()
			attach.name = "RightHandAttachment"
			attach.bone_name = hand_bone
			skel.add_child(attach)
			weapon_socket.rotation_degrees = Vector3(-15.0, 0.0, 0.0)
			attach.add_child(weapon_socket)
			return

	weapon_socket.position = Vector3(0.06, -0.44, -0.22)
	weapon_socket.rotation_degrees = Vector3(-28.0, 0.0, 0.0)
	right_arm.add_child(weapon_socket)


static func _ensure_santa_rig_pivots(body_pivot: Node3D, inst: Node3D) -> void:
	var torso := Node3D.new()
	torso.name = "TorsoPivot"
	torso.position = Vector3(0.0, 1.95, 0.0)
	body_pivot.add_child(torso)

	var head := Node3D.new()
	head.name = "HeadPivot"
	head.position = Vector3(0.0, 1.25, -0.05)
	torso.add_child(head)

	var crown_socket := Node3D.new()
	crown_socket.name = "CrownSocket"
	crown_socket.position = Vector3(0.0, 0.38, 0.0)
	head.add_child(crown_socket)

	var furnace_socket := Node3D.new()
	furnace_socket.name = "FurnaceMantleSocket"
	furnace_socket.position = Vector3(0.0, 0.45, 0.68)
	torso.add_child(furnace_socket)

	var right_arm := Node3D.new()
	right_arm.name = "RightArmPivot"
	right_arm.position = Vector3(0.95, 0.72, 0.0)
	torso.add_child(right_arm)

	var left_arm := Node3D.new()
	left_arm.name = "LeftArmPivot"
	left_arm.position = Vector3(-0.95, 0.72, 0.0)
	torso.add_child(left_arm)

	var weapon_socket := Node3D.new()
	weapon_socket.name = "WeaponSocket"

	var skel := _find_first_skeleton(inst)
	if skel != null:
		var hand_bone := _find_bone_name(skel, RIGHT_HAND_BONE_CANDIDATES)
		if not hand_bone.is_empty():
			var attach := BoneAttachment3D.new()
			attach.name = "RightHandAttachment"
			attach.bone_name = hand_bone
			skel.add_child(attach)
			weapon_socket.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
			attach.add_child(weapon_socket)

		var head_bone := _find_bone_name(skel, HEAD_BONE_CANDIDATES)
		if not head_bone.is_empty():
			var head_attach := BoneAttachment3D.new()
			head_attach.name = "HeadAttachment"
			head_attach.bone_name = head_bone
			skel.add_child(head_attach)
			crown_socket.get_parent().remove_child(crown_socket)
			crown_socket.position = Vector3(0.0, 0.25, 0.0)
			head_attach.add_child(crown_socket)

		var spine_bone := _find_bone_name(skel, SPINE_BONE_CANDIDATES)
		if not spine_bone.is_empty():
			var spine_attach := BoneAttachment3D.new()
			spine_attach.name = "SpineAttachment"
			spine_attach.bone_name = spine_bone
			skel.add_child(spine_attach)
			furnace_socket.get_parent().remove_child(furnace_socket)
			furnace_socket.position = Vector3(0.0, 0.1, 0.52)
			spine_attach.add_child(furnace_socket)
		return

	weapon_socket.position = Vector3(0.18, -0.95, -0.35)
	weapon_socket.rotation_degrees = Vector3(-22.0, 0.0, 0.0)
	right_arm.add_child(weapon_socket)


static func _tag_imported_santa_meshes(inst: Node3D) -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(inst, meshes)
	for mesh in meshes:
		if not mesh.has_meta("phase_role"):
			mesh.set_meta("phase_role", "imported_body")


static func _collect_meshes(node: Node, out_meshes: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_meshes.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out_meshes)


static func _get_relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xform = (cur as Node3D).transform * xform
		cur = cur.get_parent()
	return xform


static func _compute_local_aabb(root: Node3D) -> AABB:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	var has_bounds := false
	var combined := AABB()

	for mi in meshes:
		if mi.mesh == null:
			continue
		var aabb := mi.mesh.get_aabb()
		if aabb.size == Vector3.ZERO:
			continue
		var rel := _get_relative_transform(mi, root)
		for ix: int in range(2):
			for iy: int in range(2):
				for iz: int in range(2):
					var corner := Vector3(
						aabb.position.x + aabb.size.x * float(ix),
						aabb.position.y + aabb.size.y * float(iy),
						aabb.position.z + aabb.size.z * float(iz)
					)
					var p := rel * corner
					if not has_bounds:
						combined = AABB(p, Vector3.ZERO)
						has_bounds = true
					else:
						combined = combined.expand(p)
	if not has_bounds:
		return AABB(Vector3(-0.5, 0.0, -0.5), Vector3(1.0, 1.0, 1.0))
	return combined


static func _normalize_node_height(node: Node3D, target_height: float, align_bottom_zero: bool) -> void:
	var aabb := _compute_local_aabb(node)
	var h := aabb.size.y
	if h < 0.0001:
		return
	var s := target_height / h
	node.scale = Vector3.ONE * s
	var center_x := aabb.position.x + aabb.size.x * 0.5
	var center_z := aabb.position.z + aabb.size.z * 0.5
	var min_y := aabb.position.y
	if align_bottom_zero:
		node.position = Vector3(-center_x * s, -min_y * s, -center_z * s)
	else:
		var center_y := aabb.position.y + aabb.size.y * 0.5
		node.position = Vector3(-center_x * s, -center_y * s, -center_z * s)


static func _normalize_weapon_length(node: Node3D, target_length: float) -> void:
	var aabb := _compute_local_aabb(node)
	var max_dim := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	if max_dim < 0.0001:
		return
	var s := target_length / max_dim
	var basis := Basis.IDENTITY
	var grip_local := Vector3(
		aabb.position.x + aabb.size.x * 0.5,
		aabb.position.y + aabb.size.y * 0.18,
		aabb.position.z + aabb.size.z * 0.5
	)
	if aabb.size.z > aabb.size.y and aabb.size.z > aabb.size.x:
		basis = Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0))
		grip_local = Vector3(
			aabb.position.x + aabb.size.x * 0.5,
			aabb.position.y + aabb.size.y * 0.5,
			aabb.position.z + aabb.size.z * 0.18
		)
	elif aabb.size.x > aabb.size.y and aabb.size.x > aabb.size.z:
		basis = Basis.from_euler(Vector3(0.0, 0.0, PI * 0.5))
		grip_local = Vector3(
			aabb.position.x + aabb.size.x * 0.18,
			aabb.position.y + aabb.size.y * 0.5,
			aabb.position.z + aabb.size.z * 0.5
		)
	node.basis = basis.scaled(Vector3.ONE * s)
	node.position = -(node.basis * grip_local)


static func _ensure_weapon_tip(weapon_socket: Node3D, weapon_node: Node3D, fallback_tip_y: float) -> void:
	var existing := weapon_socket.find_child("WeaponTip", true, false) as Marker3D
	if existing != null:
		return
	var tip := Marker3D.new()
	tip.name = "WeaponTip"
	var aabb := _compute_local_aabb(weapon_node)
	var local_tip_y := fallback_tip_y
	if aabb.size.y > 0.1:
		local_tip_y = (weapon_node.transform * Vector3(0.0, aabb.end.y, 0.0)).y
	tip.position = Vector3(0.0, maxf(local_tip_y, 0.8), 0.0)
	weapon_socket.add_child(tip)


# ---------------------------------------------------------------------------
# Severable beard
# ---------------------------------------------------------------------------
static func sever_santa_beard_locks(visual_root: Node3D, world_pos: Vector3, count: int = 8) -> int:
	return SantaSculptor.sever(visual_root, world_pos, count)


static func get_severed_beard_count(visual_root: Node3D) -> int:
	return SantaSculptor.severed_count(visual_root)


static func reset_santa_beard(visual_root: Node3D) -> void:
	SantaSculptor.reset(visual_root)


# ---------------------------------------------------------------------------
# Act II: Krampus, Perchten Helpers & Shackle Chains
# ---------------------------------------------------------------------------
static func build_krampus_visual() -> Node3D:
	var root := Node3D.new()
	root.name = "KrampusVisual"
	root.set_meta("entity_role", "krampus")
	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)
	KrampusSculptor.build_krampus(body_pivot)
	root.set_meta("using_glb_body", bool(body_pivot.get_meta("using_glb_body", false)))
	return root


static func build_krampus_helper_visual(variant_idx: int = 0) -> Node3D:
	var root := Node3D.new()
	root.name = "KrampusHelperVisual_%d" % variant_idx
	root.set_meta("entity_role", "krampus_helper")
	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)
	KrampusSculptor.build_helper(body_pivot, variant_idx)
	root.set_meta("using_glb_body", bool(body_pivot.get_meta("using_glb_body", false)))
	return root


static func apply_krampus_enrage_visuals(visual_root: Node3D, enraged: bool) -> void:
	KrampusSculptor.set_enrage_visuals(visual_root, enraged)


static func set_helper_vanguard_visuals(visual_root: Node3D, active: bool) -> void:
	KrampusSculptor.set_helper_vanguard(visual_root, active)


static func build_shackle_chains_rig() -> Node3D:
	return KrampusSculptor.build_shackle_chains_rig()
