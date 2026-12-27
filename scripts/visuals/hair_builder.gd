class_name HairBuilder
extends RefCounted

## Scatters opaque ribbon strands over surfaces as one MultiMesh per patch.
## Cheap (no alpha sorting, one draw call) and gives a real broken fur silhouette.

const STRAND_SHADER := preload("res://shaders/hair_strand.gdshader")

static var _mesh_cache: Dictionary = {}


static func make_material(root: Color, tip: Color, sway: float = 0.03) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = STRAND_SHADER
	m.set_shader_parameter("root_color", root)
	m.set_shader_parameter("tip_color", tip)
	m.set_shader_parameter("sway", sway)
	return m


## Unit ribbon along +Y, surface normal +Z, tapering to a point and curling by `curl` in Z.
static func strand_mesh(segments: int, curl: float) -> ArrayMesh:
	var key := "%d|%.2f" % [segments, curl]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in range(segments + 1):
		var t := float(i) / float(segments)
		var half := 0.5 * (1.0 - pow(t, 2.2)) * (0.75 + 0.5 * sin(minf(t * 2.2, 1.0) * PI * 0.5)) + 0.01
		var z := curl * t * t
		for s: float in [-1.0, 1.0]:
			verts.append(Vector3(s * half, t, z))
			# Fan the normals outward so a flat ribbon shades like a rounded lock.
			norms.append(Vector3(s * 0.55, 0.12, 1.0).normalized())
			uvs.append(Vector2(s * 0.5 + 0.5, t))
		if i < segments:
			var b := i * 2
			idx.append_array(PackedInt32Array([b, b + 1, b + 2, b + 1, b + 3, b + 2]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_mesh_cache[key] = mesh
	return mesh


## Basis with Y along the strand and Z as close to `normal` as possible.
static func strand_basis(flow: Vector3, normal: Vector3, width: float, length: float) -> Basis:
	var y := flow.normalized()
	var x := y.cross(normal)
	if x.length_squared() < 0.0001:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	return Basis(x * width, y * length, z * length)


static func commit(parent: Node3D, node_name: String, xforms: Array[Transform3D], mesh: Mesh, mat: Material, shadows: bool, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0.0, 0.0))
	var inst := MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.material_override = mat
	inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst


## Fur over a surface of revolution. `profile` is (radius, y) from bottom to top.
static func fur_on_lathe(
	parent: Node3D, node_name: String, profile: Array[Vector2], squash: Vector2, count: int,
	length: float, width: float, mat: Material, droop: float = 0.9, fluff: float = 0.5,
	flute_amp: float = 0.0, flute_freq: int = 0, seed_val: int = 1
) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	# Area-weighted segment picking keeps density even from rim to crown.
	var cumulative: Array[float] = []
	var total := 0.0
	for i in range(profile.size() - 1):
		total += profile[i].distance_to(profile[i + 1]) * maxf(0.02, (profile[i].x + profile[i + 1].x) * 0.5)
		cumulative.append(total)
	var xforms: Array[Transform3D] = []
	for n in range(count):
		var pick := rng.randf() * total
		var seg := 0
		while seg < cumulative.size() - 1 and cumulative[seg] < pick:
			seg += 1
		var p := profile[seg].lerp(profile[seg + 1], rng.randf())
		var d := (profile[seg + 1] - profile[seg]).normalized()
		var th := rng.randf() * TAU
		var r := p.x * (1.0 + (flute_amp * cos(th * float(flute_freq)) if flute_freq > 0 else 0.0))
		var pos := Vector3(sin(th) * r * squash.x, p.y, cos(th) * r * squash.y)
		var out2 := Vector2(d.y, -d.x)
		var normal := Vector3(sin(th) * out2.x / squash.x, out2.y, cos(th) * out2.x / squash.y).normalized()
		if normal.dot(Vector3(sin(th), 0.4, cos(th))) < 0.0:
			normal = -normal
		var jitter := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.38
		# Comb along the surface (down the profile) so near-flat tops stay covered too.
		var comb := Vector3(-sin(th) * d.x, -d.y, -cos(th) * d.x).normalized()
		var flow := normal * fluff + comb * droop + jitter
		var l := length * rng.randf_range(0.6, 1.25)
		xforms.append(Transform3D(strand_basis(flow, normal, width * rng.randf_range(0.7, 1.4), l), pos - normal * 0.01))
	return commit(parent, node_name, xforms, strand_mesh(3, 0.22), mat, false, rng)


## Fluffy trim following a polyline (coat opening, cuffs, garlands).
static func fur_on_path(
	parent: Node3D, node_name: String, points: Array[Vector3], radius: float, count: int,
	length: float, width: float, mat: Material, droop: float = 0.5, seed_val: int = 1
) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var xforms: Array[Transform3D] = []
	for n in range(count):
		var f := rng.randf() * float(points.size() - 1)
		var i := mini(int(f), points.size() - 2)
		var a := points[i]
		var b := points[i + 1]
		var tangent := (b - a).normalized()
		var side := tangent.cross(Vector3.FORWARD if absf(tangent.z) < 0.9 else Vector3.RIGHT).normalized()
		var normal := side.rotated(tangent, rng.randf() * TAU)
		var pos := a.lerp(b, f - float(i)) + normal * radius
		var jitter := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.35
		var flow := normal + Vector3.DOWN * droop + jitter
		xforms.append(Transform3D(strand_basis(flow, normal, width * rng.randf_range(0.7, 1.4), length * rng.randf_range(0.6, 1.25)), pos))
	return commit(parent, node_name, xforms, strand_mesh(3, 0.2), mat, false, rng)
