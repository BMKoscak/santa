class_name ProceduralCape
extends Node3D

const SEGMENT_COUNT := 5
const SEGMENT_HEIGHT := 0.245
const STIFFNESS := 9.0
const DAMPING := 0.86

var _links: Array[Node3D] = []
var _angles: Array[Vector3] = []
var _velocities: Array[Vector3] = []
var _cloth: StandardMaterial3D


func _ready() -> void:
	_build_cloth()


func _build_cloth() -> void:
	_cloth = StandardMaterial3D.new()
	_cloth.albedo_color = Color(0.028, 0.042, 0.064)
	_cloth.metallic = 0.18
	_cloth.roughness = 0.82
	_cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cloth.roughness = 0.78

	var parent_link: Node3D = self
	for row in range(SEGMENT_COUNT):
		var link := Node3D.new()
		link.name = "CapeLink_%d" % row
		if row > 0:
			link.position = Vector3(0.0, -SEGMENT_HEIGHT, 0.015)
		parent_link.add_child(link)

		var panel := MeshInstance3D.new()
		panel.name = "CapeCloth_%d" % row
		panel.mesh = _build_panel_mesh(row)
		panel.material_override = _cloth
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		link.add_child(panel)

		_links.append(link)
		_angles.append(Vector3.ZERO)
		_velocities.append(Vector3.ZERO)
		parent_link = link


func _build_panel_mesh(row: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := 18
	var rows := 3
	var width_top := lerpf(0.40, 0.62, float(row) / float(SEGMENT_COUNT - 1))
	var width_bottom := lerpf(0.46, 0.72, float(row + 1) / float(SEGMENT_COUNT))
	for y in range(rows):
		var v0 := float(y) / float(rows)
		var v1 := float(y + 1) / float(rows)
		for x in range(columns):
			var u0 := float(x) / float(columns)
			var u1 := float(x + 1) / float(columns)
			var a := _panel_point(u0, v0, width_top, width_bottom, row)
			var b := _panel_point(u1, v0, width_top, width_bottom, row)
			var c := _panel_point(u0, v1, width_top, width_bottom, row)
			var d := _panel_point(u1, v1, width_top, width_bottom, row)
			_add_cloth_triangle(surface, a, c, b, Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v0))
			_add_cloth_triangle(surface, b, c, d, Vector2(u1, v0), Vector2(u0, v1), Vector2(u1, v1))
	surface.generate_normals()
	return surface.commit()


func _panel_point(u: float, v: float, width_top: float, width_bottom: float, row: int) -> Vector3:
	var width := lerpf(width_top, width_bottom, v)
	var side := (u - 0.5) * 2.0
	var x := side * width * 0.5
	var hem := 0.0
	if row == SEGMENT_COUNT - 1 and v > 0.82:
		var jag := sin(u * 35.0) * 0.52 + cos(u * 57.0 + 1.4) * 0.34 + sin(u * 17.0 + 2.0) * 0.24
		hem = maxf(jag, 0.0) * 0.065 * smoothstep(0.82, 1.0, v)
	var y := -v * SEGMENT_HEIGHT - hem
	var pleat := sin(side * 7.0 * PI + float(row) * 0.5) * 0.022 * v
	var curve := 0.035 * (1.0 - side * side) + pleat + 0.035 * v
	return Vector3(x, y, curve)


func _add_cloth_triangle(
	surface: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	uv_a: Vector2,
	uv_b: Vector2,
	uv_c: Vector2
	) -> void:
	surface.set_uv(uv_a)
	surface.add_vertex(a)
	surface.set_uv(uv_b)
	surface.add_vertex(b)
	surface.set_uv(uv_c)
	surface.add_vertex(c)


func simulate(
	delta: float,
	local_velocity: Vector3,
	yaw_rate: float,
	torso_yaw: float,
	rolling: bool
	) -> void:
	if _links.is_empty():
		return
	var dt := clampf(delta, 0.0, 1.0 / 30.0)
	if dt <= 0.0:
		return
	var response := 1.0 - exp(-STIFFNESS * dt)
	var speed := Vector2(local_velocity.x, local_velocity.z).length()
	var roll_boost := 0.24 if rolling else 0.0
	var drive := clampf(speed * 0.10, 0.0, 0.58)
	var turn := clampf(yaw_rate * 0.020, -0.34, 0.34)
	for i in range(_links.size()):
		var depth := float(i + 1) / float(_links.size())
		var target := Vector3(
			clampf(local_velocity.z * 0.085 - roll_boost, -0.68, 0.48) * depth + torso_yaw * 0.08,
			-clampf(turn, -0.34, 0.34) * depth,
			clampf(-local_velocity.x * 0.045 - yaw_rate * 0.012, -0.32, 0.32) * depth
		)
		var desired_velocity := (target - _angles[i]) * STIFFNESS
		_velocities[i] = _velocities[i].lerp(desired_velocity, response)
		_velocities[i] *= exp(-DAMPING * STIFFNESS * dt)
		_angles[i] += _velocities[i] * dt
		_angles[i] = _angles[i].lerp(target, response * 0.12)
		_links[i].rotation = Vector3(
			clampf(_angles[i].x, -0.78, 0.52),
			clampf(_angles[i].y, -0.38, 0.38),
			clampf(_angles[i].z, -0.42, 0.42)
		)


func reset_pose() -> void:
	for i in range(_links.size()):
		_angles[i] = Vector3.ZERO
		_velocities[i] = Vector3.ZERO
		_links[i].rotation = Vector3.ZERO
