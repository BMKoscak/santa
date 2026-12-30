class_name WorldAssets
extends RefCounted

## Shared resilient PBR texture loader, Poly Haven glTF prop loader,
## volumetric flame shader builder, and high-detail procedural gothic mesh builders.

const PBR_BASE: String = "res://assets/pbr/world/"
const PROPS_BASE: String = "res://assets/props/"

static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _uniform_cache: Dictionary = {}


static func load_tex(res_path: String, _srgb: bool = false) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D

	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		tex = ResourceLoader.load(res_path) as Texture2D

	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)

	_tex_cache[res_path] = tex
	return tex


static func make_pbr_material(
	asset_id: String,
	tint: Color = Color.WHITE,
	uv_scale: Vector3 = Vector3.ONE,
	triplanar: bool = true,
	normal_scale: float = 1.0,
	roughness_mult: float = 1.0,
	metallic: float = 0.0,
	ao_strength: float = 0.72
) -> StandardMaterial3D:
	var key: String = "%s|%s|%s|%s|%.2f|%.2f|%.2f|%.2f" % [
		asset_id, tint.to_html(), str(uv_scale), str(triplanar), normal_scale, roughness_mult, metallic, ao_strength
	]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = metallic
	mat.roughness = roughness_mult
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = triplanar
	mat.uv1_triplanar_sharpness = 4.0

	var dir: String = PBR_BASE + asset_id + "/"
	var alb := load_tex(dir + "albedo.png", true)
	var nor := load_tex(dir + "normal.png", false)
	var rgh := load_tex(dir + "rough.png", false)
	var ao := load_tex(dir + "ao.png", false)

	if alb:
		mat.albedo_texture = alb
	if nor:
		mat.normal_enabled = true
		mat.normal_texture = nor
		mat.normal_scale = normal_scale
	if rgh:
		mat.roughness_texture = rgh
	if ao:
		mat.ao_enabled = true
		mat.ao_texture = ao
		mat.ao_light_affect = ao_strength

	_mat_cache[key] = mat
	return mat


static func load_prop(asset_id: String) -> Node3D:
	var res_path: String = PROPS_BASE + asset_id + "/" + asset_id + ".gltf"
	if ResourceLoader.exists(res_path):
		var packed := ResourceLoader.load(res_path) as PackedScene
		if packed:
			return packed.instantiate() as Node3D

	# Direct GLTFDocument fallback if assets were just fetched before editor reimport
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err: Error = doc.append_from_file(abs_path, state)
		if err == OK:
			return doc.generate_scene(state) as Node3D
	return null


static func load_model_glb(model_name: String) -> Node3D:
	var res_path: String = "res://assets/models/" + model_name + ".glb"
	if ResourceLoader.exists(res_path):
		var packed := ResourceLoader.load(res_path) as PackedScene
		if packed:
			return packed.instantiate() as Node3D
	return null


static func normalize_prop_to_height(node: Node3D, target_height: float, align_bottom_zero: bool = true) -> void:
	if node == null:
		return
	var aabb: AABB = _compute_local_aabb(node)
	if aabb.size.y < 0.001:
		return
	var s: float = target_height / aabb.size.y
	node.scale = Vector3.ONE * s
	if align_bottom_zero:
		node.position.y -= aabb.position.y * s


static func _compute_local_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first: bool = true
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while stack.size() > 0:
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var xf: Transform3D = item[1]
		if n is Node3D and n != root:
			xf = xf * (n as Node3D).transform
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				var ma: AABB = xf * mi.mesh.get_aabb()
				if first:
					result = ma
					first = false
				else:
					result = result.merge(ma)
		for c in n.get_children():
			stack.append([c, xf])
	return result


static func has_uniform(sh: Shader, uniform_name: String) -> bool:
	if sh == null:
		return false
	var key: String = sh.resource_path
	if not _uniform_cache.has(key):
		var names: Dictionary = {}
		for u in sh.get_shader_uniform_list():
			if u is Dictionary:
				names[u.get("name", "")] = true
		_uniform_cache[key] = names
	var d: Dictionary = _uniform_cache[key]
	return d.has(uniform_name)


static func set_uniform_safe(mat: ShaderMaterial, uniform_name: String, value: Variant) -> void:
	if mat == null or mat.shader == null:
		return
	if has_uniform(mat.shader, uniform_name):
		mat.set_shader_parameter(uniform_name, value)


static func build_volumetric_flame(
	height: float = 1.15,
	radius: float = 0.42,
	tint: Color = Color(1.0, 0.46, 0.12),
	intensity: float = 1.9,
	speed: float = 1.55
) -> Dictionary:
	## Returns {"root": Node3D, "shader_mat": ShaderMaterial, "fallback_mat": StandardMaterial3D}
	var root := Node3D.new()
	root.name = "VolumetricFlame"

	var sh_path: String = "res://shaders/volumetric_fire.gdshader"
	var sh_mat: ShaderMaterial = null
	var fb_mat: StandardMaterial3D = null

	if ResourceLoader.exists(sh_path):
		var sh := ResourceLoader.load(sh_path) as Shader
		if sh:
			sh_mat = ShaderMaterial.new()
			sh_mat.shader = sh
			set_uniform_safe(sh_mat, "tint_color", tint)
			set_uniform_safe(sh_mat, "intensity", intensity)
			set_uniform_safe(sh_mat, "speed", speed)
			set_uniform_safe(sh_mat, "flame_scale", 2.8)
			set_uniform_safe(sh_mat, "opacity", 0.90)

	if sh_mat == null:
		fb_mat = StandardMaterial3D.new()
		fb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fb_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fb_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		fb_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		fb_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.72)

	var mat_use: Material = sh_mat if sh_mat != null else fb_mat
	var flame_mesh := _build_teardrop_card_mesh(radius * 2.0, height)

	for i in range(3):
		var card := MeshInstance3D.new()
		card.mesh = flame_mesh
		card.position = Vector3(0, 0.0, 0)
		card.rotation.y = float(i) * (PI / 3.0)
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card.material_override = mat_use
		root.add_child(card)

	# Cross inner bright core card slightly smaller
	var inner := MeshInstance3D.new()
	inner.mesh = _build_teardrop_card_mesh(radius * 1.25, height * 0.74)
	inner.rotation.y = PI * 0.17
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inner.material_override = mat_use
	root.add_child(inner)

	return {"root": root, "shader_mat": sh_mat, "fallback_mat": fb_mat}


static func _build_teardrop_card_mesh(width: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rows: int = 8
	var cols: int = 6
	for r in range(rows):
		var v0: float = float(r) / float(rows)
		var v1: float = float(r + 1) / float(rows)
		for c in range(cols):
			var u0: float = float(c) / float(cols)
			var u1: float = float(c + 1) / float(cols)
			var p00 := _teardrop_pt(u0, v0, width, height)
			var p10 := _teardrop_pt(u1, v0, width, height)
			var p11 := _teardrop_pt(u1, v1, width, height)
			var p01 := _teardrop_pt(u0, v1, width, height)

			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)

	st.generate_normals()
	return st.commit()


static func _teardrop_pt(u: float, v: float, width: float, height: float) -> Vector3:
	var x_norm: float = (u - 0.5) * 2.0
	var bulge: float = sin(v * PI) * (1.0 - v * 0.42) + (1.0 - v) * 0.25
	var x: float = x_norm * (width * 0.5) * clampf(bulge, 0.08, 1.0)
	var z: float = (1.0 - x_norm * x_norm) * 0.08 * width * sin(v * PI)
	return Vector3(x, v * height, z)


static func build_pointed_gothic_arch_mesh(
	span_w: float,
	spring_y: float,
	apex_y: float,
	thickness: float,
	depth: float,
	segs_per_side: int = 16,
	half_only: bool = false
) -> ArrayMesh:
	## Sweeps a chamfered gothic stone rib along a smooth pointed arch curve with tangents.
	## When half_only=true, only the left rib springs from (-span_w/2, spring_y) up to (0, apex_y).
	var half_w: float = span_w * 0.5
	var arch_h: float = apex_y - spring_y
	var pts: Array[Vector3] = []
	var tangents: Array[Vector3] = []

	# Left springing curve up to pointed keystone apex
	for i in range(segs_per_side + 1):
		var t: float = float(i) / float(segs_per_side)
		var x: float = -half_w + pow(t, 1.45) * half_w
		var y: float = spring_y + sin(t * PI * 0.5) * arch_h
		pts.append(Vector3(x, y, 0.0))

	# Right side descending from apex to right springing
	if not half_only:
		for i in range(1, segs_per_side + 1):
			var t: float = float(i) / float(segs_per_side)
			var rt: float = 1.0 - t
			var x: float = half_w - pow(rt, 1.45) * half_w
			var y: float = spring_y + sin(rt * PI * 0.5) * arch_h
			pts.append(Vector3(x, y, 0.0))

	for i in range(pts.size()):
		var prev_p: Vector3 = pts[maxi(0, i - 1)]
		var next_p: Vector3 = pts[mini(pts.size() - 1, i + 1)]
		tangents.append((next_p - prev_p).normalized())

	# 8-point chamfered octagonal gothic rib cross-section (in local normal, Z plane)
	var hw: float = thickness * 0.5
	var hd: float = depth * 0.5
	var ch: float = minf(hw, hd) * 0.34
	var profile: Array[Vector2] = [
		Vector2(-hw + ch, -hd),
		Vector2(hw - ch, -hd),
		Vector2(hw, -hd + ch),
		Vector2(hw, hd - ch),
		Vector2(hw - ch, hd),
		Vector2(-hw + ch, hd),
		Vector2(-hw, hd - ch),
		Vector2(-hw, -hd + ch),
	]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arc_len: float = 0.0
	var pcount: int = profile.size()

	for i in range(pts.size() - 1):
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var step_len: float = p0.distance_to(p1)
		var n0 := Vector3(-tangents[i].y, tangents[i].x, 0.0).normalized()
		var n1 := Vector3(-tangents[i + 1].y, tangents[i + 1].x, 0.0).normalized()
		var v0: float = arc_len * 0.35
		var v1: float = (arc_len + step_len) * 0.35

		for k in range(pcount):
			var kn: int = (k + 1) % pcount
			var u0: float = float(k) / float(pcount)
			var u1: float = float(k + 1) / float(pcount)

			var a0 := p0 + n0 * profile[k].x + Vector3(0, 0, profile[k].y)
			var b0 := p0 + n0 * profile[kn].x + Vector3(0, 0, profile[kn].y)
			var a1 := p1 + n1 * profile[k].x + Vector3(0, 0, profile[k].y)
			var b1 := p1 + n1 * profile[kn].x + Vector3(0, 0, profile[kn].y)

			st.set_uv(Vector2(u0, v0)); st.add_vertex(a0)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(b0)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(b1)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(a0)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(b1)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(a1)
		arc_len += step_len

	st.generate_normals()
	st.generate_tangents()
	return st.commit()


static func build_subdivided_arena_grid(radius: float, segs: int = 96) -> ArrayMesh:
	## High-density flat grid covering [-radius..+radius] at Y=0.0 so vertex() snow footprint
	## displacement renders smooth 3D boot prints and roll furrows across the arena floor.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step: float = (radius * 2.0) / float(segs)
	for iz in range(segs):
		var z0: float = -radius + float(iz) * step
		var z1: float = z0 + step
		var v0: float = float(iz) / float(segs)
		var v1: float = float(iz + 1) / float(segs)
		for ix in range(segs):
			var x0: float = -radius + float(ix) * step
			var x1: float = x0 + step
			var cx: float = (x0 + x1) * 0.5
			var cz: float = (z0 + z1) * 0.5
			if (cx * cx + cz * cz) > (radius + step) * (radius + step):
				continue
			var u0: float = float(ix) / float(segs)
			var u1: float = float(ix + 1) / float(segs)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(Vector3(x0, 0.0, z0))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(Vector3(x1, 0.0, z0))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(Vector3(x1, 0.0, z1))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(Vector3(x0, 0.0, z0))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(Vector3(x1, 0.0, z1))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(Vector3(x0, 0.0, z1))
	st.generate_tangents()
	return st.commit()


static func make_clock_face_texture(midnight_crimson: bool = false) -> ImageTexture:
	## Procedural illuminated Roman-numeral clock face with Gothic border & crisp hour ticks.
	var sz: int = 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var bg := Color(0.95, 0.72, 0.34, 1.0) if not midnight_crimson else Color(0.92, 0.16, 0.16, 1.0)
	var edge := Color(0.45, 0.24, 0.08, 1.0) if not midnight_crimson else Color(0.32, 0.03, 0.04, 1.0)
	var ink := Color(0.05, 0.04, 0.04, 1.0)
	var half: float = float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			if r > 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			if r > 0.89 or (r > 0.64 and r < 0.67):
				img.set_pixel(x, y, ink)
				continue
			var c: Color = bg.lerp(edge, pow(clampf(r, 0.0, 1.0), 2.2))
			# 12 bold Roman-tick hour markers around the dial
			if r > 0.70 and r < 0.86:
				var a: float = atan2(dy, dx) + PI * 0.5
				var sector: float = absf(fposmod(a / (TAU / 12.0) + 0.5, 1.0) - 0.5)
				if sector < 0.085:
					c = ink
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func make_elf_lancet_window_texture() -> ImageTexture:
	## Warm candlelit golden stained-glass lancet window with dark gothic mullions
	## and eerie pointed-hat watching elf silhouettes peering out toward the arena!
	var w: int = 128
	var h: int = 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var vy: float = float(y) / float(h)
		for x in range(w):
			var vx: float = float(x) / float(w)
			var dx: float = absf(vx - 0.5) * 2.0
			# Pointed gothic lancet arch cutout at top
			var arch_y: float = 0.0
			if vy < 0.32:
				var t: float = 1.0 - vy / 0.32
				if dx > maxf(0.0, 1.0 - pow(t, 1.55)):
					img.set_pixel(x, y, Color(0.02, 0.02, 0.03, 0.0))
					continue
			# Warm golden lantern gradient brighter toward bottom-center
			var glow: float = (1.0 - dx * 0.38) * (0.65 + vy * 0.45)
			var lead_v: float = absf(sin(vx * PI * 4.0))
			var lead_h: float = absf(sin(vy * PI * 9.0))
			var mullion: bool = (dx > 0.88) or (absf(vx - 0.5) < 0.032) or (absf(vy - 0.38) < 0.018) or (absf(vy - 0.68) < 0.018)
			var c := Color(1.0 * glow, 0.66 * glow, 0.20 * glow, 1.0)
			if lead_v < 0.07 or lead_h < 0.06:
				c = c * 0.35
			if mullion:
				c = Color(0.04, 0.04, 0.05, 1.0)
			# Dark watching elf silhouette peeking from lower right/left pane
			var ex: float = (vx - 0.32) / 0.14
			var ey_head: float = (vy - 0.72) / 0.075
			var is_head: bool = (ex * ex + ey_head * ey_head) < 1.0
			var is_body: bool = (vy >= 0.77 and vy <= 1.0 and absf(vx - 0.32) < (0.14 + (vy - 0.77) * 0.22))
			var is_hat: bool = (vy >= 0.53 and vy <= 0.70 and absf(vx - (0.32 + (0.70 - vy) * 0.14)) < ((vy - 0.53) * 0.55))
			# Pointed elf ears peeking out!
			var is_ear_l: bool = (vy > 0.69 and vy < 0.74 and vx > 0.13 and vx < 0.22)
			var is_ear_r: bool = (vy > 0.69 and vy < 0.74 and vx > 0.42 and vx < 0.51)
			if is_head or is_body or is_hat or is_ear_l or is_ear_r:
				c = Color(0.03, 0.025, 0.035, 1.0)
				# Faint eerie pinpoint eye glints!
				if (absf(vx - 0.28) < 0.018 or absf(vx - 0.36) < 0.018) and absf(vy - 0.715) < 0.010:
					c = Color(1.0, 0.88, 0.48, 1.0)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func make_candy_cane_stripe_texture() -> ImageTexture:
	## Weathered dark-crimson & frost-ivory spiral stripe texture for festive-gothic pillars.
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var vy: float = float(y) / float(sz)
		for x in range(sz):
			var vx: float = float(x) / float(sz)
			var stripe: float = sin((vx * 2.0 + vy * 3.0) * TAU)
			var col := Color(0.36, 0.05, 0.07) if stripe > 0.0 else Color(0.68, 0.72, 0.78)
			# Subtle aged soot speckles
			var grit: float = 0.86 + 0.14 * sin(float(x * 13 + y * 29) * 0.17)
			img.set_pixel(x, y, Color(col.r * grit, col.g * grit, col.b * grit, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func build_curved_snowdrift_mesh(size_x: float, size_y: float, size_z: float, seed_val: float = 0.0) -> ArrayMesh:
	## Smooth organic FBM-displaced snowdrift mound tucked slightly under Y=0.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx: int = 16
	var nz: int = 14
	var grid: Array = []

	for iz in range(nz + 1):
		var row: Array[Vector3] = []
		var vz: float = float(iz) / float(nz) * 2.0 - 1.0
		for ix in range(nx + 1):
			var vx: float = float(ix) / float(nx) * 2.0 - 1.0
			var r2: float = vx * vx + vz * vz
			var dome: float = maxf(0.0, 1.0 - r2)
			dome = pow(dome, 1.15)
			var ridge: float = (
				sin(vx * 3.1 + seed_val) * 0.16
				+ cos(vz * 3.8 - seed_val * 0.7) * 0.14
				+ sin((vx + vz) * 5.2 + seed_val * 1.4) * 0.08
			)
			var y: float = maxf(-0.08, dome * size_y * (0.95 + ridge)) - 0.05
			if r2 >= 0.98:
				y = -0.09
			row.append(Vector3(vx * size_x, y, vz * size_z))
		grid.append(row)

	for iz in range(nz):
		for ix in range(nx):
			var p00: Vector3 = grid[iz][ix]
			var p10: Vector3 = grid[iz][ix + 1]
			var p11: Vector3 = grid[iz + 1][ix + 1]
			var p01: Vector3 = grid[iz + 1][ix]

			var uv00 := Vector2(float(ix) / nx, float(iz) / nz)
			var uv10 := Vector2(float(ix + 1) / nx, float(iz) / nz)
			var uv11 := Vector2(float(ix + 1) / nx, float(iz + 1) / nz)
			var uv01 := Vector2(float(ix) / nx, float(iz + 1) / nz)

			st.set_uv(uv00); st.add_vertex(p00)
			st.set_uv(uv10); st.add_vertex(p10)
			st.set_uv(uv11); st.add_vertex(p11)
			st.set_uv(uv00); st.add_vertex(p00)
			st.set_uv(uv11); st.add_vertex(p11)
			st.set_uv(uv01); st.add_vertex(p01)

	st.generate_normals()
	st.generate_tangents()
	return st.commit()


# ------------------------------------------------------------------------------
# Shared winter materials and props
# ------------------------------------------------------------------------------
## Weathered grey masonry with snow settled on every ledge.
static func make_winter_stone(tint := Color(0.34, 0.37, 0.46), scale := 0.22, snow := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/stone_snow.gdshader")
	m.set_shader_parameter("albedo_tex", load_tex("res://assets/pbr/world/castle_brick_broken_06/albedo.png", true))
	m.set_shader_parameter("normal_tex", load_tex("res://assets/pbr/world/castle_brick_broken_06/normal.png", false))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("scale", scale)
	m.set_shader_parameter("snow_amount", snow)
	return m


## Snow on every side, for caps, drifts and mounds.
static func make_soft_snow() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/snow_rock.gdshader")
	m.set_shader_parameter("slope_start", -0.9)
	m.set_shader_parameter("slope_end", -0.3)
	return m


## Clear ice: dim, glossy and see-through, never self-lit.
static func make_clear_ice() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.76, 0.86, 0.38)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06
	m.metallic_specular = 0.8
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.2
	return m


## Thin icicles hanging from an edge between two points; each one starts on the edge.
static func hang_icicles(parent: Node3D, from: Vector3, to: Vector3, count: int, max_len: float, mat: Material, seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for i in range(count):
		var h := max_len * (0.22 + 0.78 * pow(rng.randf(), 2.2))
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.018 + h * 0.045
		mesh.bottom_radius = 0.002
		mesh.height = h
		mesh.radial_segments = 7
		mesh.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = from.lerp(to, (float(i) + rng.randf()) / float(count)) - Vector3(0, h * 0.5 - 0.02, 0)
		parent.add_child(mi)


## A rough boulder, about one metre across.
static func build_boulder_mesh(seed_val: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = 0.9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 9
	var cols := 14
	for r in range(rows + 1):
		for c in range(cols + 1):
			var th := PI * float(r) / rows
			var ph := TAU * float(c % cols) / cols
			var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			st.set_uv(Vector2(float(c) / cols, float(r) / rows))
			st.add_vertex(d * (0.5 + noise.get_noise_3dv(d) * 0.26))
	for r in range(rows):
		for c in range(cols):
			var a := r * (cols + 1) + c
			var b := a + cols + 1
			for k: int in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()

