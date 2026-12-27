class_name BossProjectile
extends Area3D

const GROUP_HAZARD := "boss_hazard"

var kind: String = "frost_gift"
var element: String = "frost"
var velocity: Vector3 = Vector3.ZERO
var gravity_accel: float = 0.0
var homing_strength: float = 0.0
var damage: float = 22.0
var posture_damage: float = 16.0
var attacker: Node3D = null
var target: Node3D = null

var _age: float = 0.0
var _max_lifetime: float = 4.8
var _hit_radius: float = 0.72
var _resolved: bool = false
var _reflected: bool = false
var _player_dodged: bool = false
var _spin_node: Node3D = null
var _light: OmniLight3D = null
var _particles: GPUParticles3D = null
var _mesh_root: Node3D = null


func _ready() -> void:
	add_to_group(GROUP_HAZARD)
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = CombatTypes.LAYER_WORLD | CombatTypes.LAYER_PLAYER | CombatTypes.LAYER_DESTRUCTIBLE
	body_entered.connect(_on_body_entered)


func setup(
	p_kind: String,
	p_pos: Vector3,
	p_vel: Vector3,
	p_damage: float,
	p_posture: float,
	p_attacker: Node3D = null,
	p_element: String = "",
	p_gravity: float = 0.0,
	p_homing: float = 0.0
) -> void:
	kind = p_kind
	global_position = p_pos
	velocity = p_vel
	damage = p_damage
	posture_damage = p_posture
	attacker = p_attacker
	gravity_accel = p_gravity
	homing_strength = p_homing

	if p_element != "":
		element = p_element
	else:
		match kind:
			"coal_orb":
				element = "fire"
			"frostfire_wave":
				element = "fire"
			_:
				element = "frost"

	_build_collision_and_visuals()
	_face_velocity()


func set_target(p_target: Node3D) -> void:
	target = p_target


func cancel_and_free() -> void:
	if is_instance_valid(self):
		queue_free()


func _build_collision_and_visuals() -> void:
	if _mesh_root != null:
		return

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	match kind:
		"frostfire_wave":
			sphere.radius = 1.15
			_hit_radius = 1.45
			_max_lifetime = 3.2
		"coal_orb":
			sphere.radius = 0.62
			_hit_radius = 0.92
			_max_lifetime = 4.2
		_:
			sphere.radius = 0.56
			_hit_radius = 0.85
			_max_lifetime = 5.0
	col.shape = sphere
	add_child(col)

	_mesh_root = Node3D.new()
	add_child(_mesh_root)

	_spin_node = Node3D.new()
	_mesh_root.add_child(_spin_node)

	match kind:
		"frost_gift":
			_build_frost_gift_mesh()
		"coal_orb":
			_build_coal_orb_mesh()
		"frostfire_wave":
			_build_frostfire_wave_mesh()
		_:
			_build_frost_gift_mesh()


func _make_emissive_mat(albedo: Color, emission: Color, energy: float, metallic: float = 0.2, rough: float = 0.25, alpha: float = 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(albedo.r, albedo.g, albedo.b, alpha)
	mat.emission_enabled = true
	mat.emission = emission
	mat.emission_energy_multiplier = energy
	mat.metallic = metallic
	mat.roughness = rough
	if alpha < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


func _build_frost_gift_mesh() -> void:
	var core := MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.36
	core_mesh.height = 0.72
	core.mesh = core_mesh
	core.material_override = _make_emissive_mat(
		Color(0.55, 0.9, 1.0),
		Color(0.35, 0.82, 1.0),
		3.6,
		0.1,
		0.15,
		0.95
	)
	_spin_node.add_child(core)

	# Iron reliquary ribbon cage around the glowing frost core
	for i in range(3):
		var band := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.42
		torus.outer_radius = 0.50
		torus.rings = 16
		torus.ring_segments = 8
		band.mesh = torus
		band.material_override = _make_emissive_mat(
			Color(0.18, 0.22, 0.28),
			Color(0.2, 0.55, 0.9),
			0.9,
			0.9,
			0.25
		)
		if i == 0:
			band.rotation_degrees = Vector3(90, 0, 0)
		elif i == 1:
			band.rotation_degrees = Vector3(0, 90, 35)
		else:
			band.rotation_degrees = Vector3(45, 25, 0)
		_spin_node.add_child(band)

	# Four crystalline shards orbiting the reliquary
	var shard_mat := _make_emissive_mat(Color(0.75, 0.96, 1.0), Color(0.45, 0.9, 1.0), 2.8, 0.0, 0.1, 0.9)
	for i in range(4):
		var shard := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.18, 0.42, 0.18)
		shard.mesh = prism
		shard.material_override = shard_mat
		var angle := float(i) * PI * 0.5
		shard.position = Vector3(cos(angle) * 0.56, sin(angle) * 0.22, sin(angle) * 0.56)
		shard.rotation_degrees = Vector3(25.0 * i, rad_to_deg(angle), 90.0)
		_spin_node.add_child(shard)

	_add_light(Color(0.4, 0.88, 1.0), 2.6, 7.0)
	_add_trail_particles(Color(0.55, 0.92, 1.0), 0.12, 22, 0.35)


func _build_coal_orb_mesh() -> void:
	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.44
	sphere.height = 0.88
	core.mesh = sphere
	core.material_override = _make_emissive_mat(
		Color(1.0, 0.48, 0.1),
		Color(1.0, 0.38, 0.05),
		4.2,
		0.0,
		0.35
	)
	_spin_node.add_child(core)

	# Jagged charred crust plates
	var crust_mat := _make_emissive_mat(Color(0.12, 0.08, 0.06), Color(0.95, 0.22, 0.04), 0.8, 0.3, 0.88)
	for i in range(5):
		var chunk := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.28, 0.22, 0.28)
		chunk.mesh = box
		chunk.material_override = crust_mat
		var a := float(i) * TAU / 5.0
		chunk.position = Vector3(cos(a) * 0.38, sin(a * 2.0) * 0.22, sin(a) * 0.38)
		chunk.rotation_degrees = Vector3(i * 33.0, i * 67.0, i * 19.0)
		_spin_node.add_child(chunk)

	_add_light(Color(1.0, 0.45, 0.1), 3.4, 8.5)
	_add_trail_particles(Color(1.0, 0.52, 0.12), 0.14, 26, 0.42)


func _build_frostfire_wave_mesh() -> void:
	var is_frost := (element == "frost")
	var base_col := Color(0.45, 0.9, 1.0) if is_frost else Color(1.0, 0.42, 0.1)
	var emit_col := Color(0.28, 0.85, 1.0) if is_frost else Color(1.0, 0.32, 0.05)

	# Swept horizontal crescent blade
	var arc := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.05
	torus.outer_radius = 1.55
	torus.rings = 24
	torus.ring_segments = 10
	arc.mesh = torus
	arc.scale = Vector3(1.15, 0.22, 0.65)
	arc.position = Vector3(0, 0, 0.5)
	arc.material_override = _make_emissive_mat(base_col, emit_col, 4.4, 0.1, 0.2, 0.9)
	_mesh_root.add_child(arc)

	var core_bar := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.8, 0.16, 0.45)
	core_bar.mesh = box
	core_bar.material_override = _make_emissive_mat(Color(1.0, 1.0, 1.0), emit_col, 5.2, 0.0, 0.1, 0.85)
	_mesh_root.add_child(core_bar)

	# Vertical energy edge fins
	for s in [-1.0, 1.0]:
		var fin := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.45, 0.72, 0.95)
		fin.mesh = prism
		fin.position = Vector3(s * 1.25, 0.0, 0.28)
		fin.rotation_degrees = Vector3(90, s * 22.0, 0)
		fin.material_override = _make_emissive_mat(base_col, emit_col, 3.4, 0.0, 0.2, 0.8)
		_mesh_root.add_child(fin)

	_add_light(emit_col, 3.2, 9.0)
	_add_trail_particles(base_col, 0.15, 28, 0.35)


func _add_light(col: Color, energy: float, range_m: float) -> void:
	_light = OmniLight3D.new()
	_light.light_color = col
	_light.light_energy = energy
	_light.omni_range = range_m
	_light.shadow_enabled = false
	add_child(_light)


func _add_trail_particles(col: Color, size: float, amount: int, lifetime: float) -> void:
	_particles = GPUParticles3D.new()
	_particles.amount = amount
	_particles.lifetime = lifetime
	_particles.local_coords = false
	_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 2.0
	pm.gravity = Vector3(0, 0.5, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	pm.color = col
	_particles.process_material = pm

	var draw_mesh := SphereMesh.new()
	draw_mesh.radius = size
	draw_mesh.height = size * 2.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw_mesh.material = mat
	_particles.draw_pass_1 = draw_mesh
	add_child(_particles)


func _face_velocity() -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length_squared() > 0.01:
		rotation.y = atan2(-flat.x, -flat.z)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= _max_lifetime:
		_detonate(global_position, false)
		return

	if _spin_node != null:
		_spin_node.rotate_y(delta * (8.0 if _reflected else 4.2))
		_spin_node.rotate_x(delta * 2.6)

	if not _reflected and homing_strength > 0.0 and is_instance_valid(target):
		var speed := velocity.length()
		if speed > 0.1:
			var aim_pos := target.global_position + Vector3(0, 1.15, 0)
			var desired_dir := (aim_pos - global_position).normalized()
			var cur_dir := velocity / speed
			var blended := cur_dir.lerp(desired_dir, clampf(homing_strength * delta, 0.0, 1.0)).normalized()
			velocity = blended * speed

	if gravity_accel != 0.0:
		velocity.y -= gravity_accel * delta

	global_position += velocity * delta
	if kind == "frostfire_wave":
		_face_velocity()

	if _resolved:
		return

	# Check ground impact (below chest height / hits floor)
	if global_position.y <= 0.25 and velocity.y < 0.0:
		_detonate(Vector3(global_position.x, 0.15, global_position.z), true)
		return

	# Distance fallback check against player so fast projectiles always register crisply
	if not _reflected and not _player_dodged and is_instance_valid(target):
		var p_center := target.global_position + Vector3(0, 1.1, 0)
		if global_position.distance_to(p_center) <= _hit_radius + 0.55:
			_try_hit_player(target)


func _on_body_entered(body: Node3D) -> void:
	if _resolved or _reflected:
		return
	if body == attacker:
		return
	if body.is_in_group("player"):
		if not _player_dodged:
			_try_hit_player(body)
		return
	if body.is_in_group("destructible_pillar"):
		if body.has_method("take_hit"):
			var hit := CombatTypes.make_hit(
				damage * 1.4,
				0.0,
				global_position,
				velocity.normalized(),
				attacker,
				false,
				kind == "coal_orb",
				false,
				element
			)
			body.take_hit(hit)
		_detonate(global_position, true)
		return
	if (body is StaticBody3D) and not body.is_in_group("boss"):
		_detonate(global_position, true)


func _try_hit_player(player_node: Node3D) -> void:
	if _resolved or _reflected or _player_dodged:
		return
	if not player_node.has_method("take_hit"):
		return
	var hit_dir := velocity.normalized() if velocity.length_squared() > 0.01 else Vector3.BACK
	var hit_data := CombatTypes.make_hit(
		damage,
		posture_damage,
		global_position,
		hit_dir,
		attacker,
		true, # parryable to deflect/destroy!
		kind == "frostfire_wave",
		false,
		element
	)
	var res: Dictionary = player_node.take_hit(hit_data)
	var result_str := str(res.get("result", "hit"))
	if result_str == "parried":
		_on_parried()
	elif result_str == "dodged":
		# Never double-hit or detonate on a clean dodge roll!
		_player_dodged = true
	else:
		_detonate(global_position, true)


func _on_parried() -> void:
	_reflected = true
	_resolved = true
	_age = 0.0
	_max_lifetime = 0.34
	# Reflect harmlessly skyward/back toward boss
	var away := -velocity.normalized()
	if is_instance_valid(attacker):
		away = ((attacker.global_position + Vector3(0, 2.2, 0)) - global_position).normalized()
	velocity = (away + Vector3(0, 0.55, 0)).normalized() * 19.0
	GameBus.vfx_requested.emit("parry_flash", global_position, away, 0.9)
	GameBus.vfx_requested.emit("ice_spikes" if element == "frost" else "heavy_spark", global_position, away, 0.65)
	if is_instance_valid(attacker) and attacker.has_method("apply_projectile_parry_posture"):
		attacker.apply_projectile_parry_posture(18.0)


func _detonate(pos: Vector3, emit_fx: bool) -> void:
	if _resolved and not _reflected:
		return
	_resolved = true
	if emit_fx:
		if element == "frost":
			GameBus.vfx_requested.emit("frost_nova", pos, Vector3.UP, 0.45)
			GameBus.sfx_requested.emit("ice_shatter", pos, 1.05, -4.0)
		else:
			GameBus.vfx_requested.emit("coal_explosion", pos, Vector3.UP, 0.62)
			GameBus.sfx_requested.emit("coal_explode", pos, 1.05, -4.0)
	queue_free()
