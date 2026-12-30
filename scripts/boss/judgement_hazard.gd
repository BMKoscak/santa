class_name JudgementHazard
extends Node3D

const GROUP_HAZARD := "boss_hazard"

var hazard_type: String = "coal_bomb"
var origin_pos: Vector3 = Vector3.ZERO
var target_pos: Vector3 = Vector3.ZERO
var direction: Vector3 = Vector3.FORWARD
var radius: float = 3.0
var length: float = 16.0
var delay: float = 1.0
var damage: float = 30.0
var posture_damage: float = 22.0
var phase: int = 1
var attacker: Node3D = null
var target_player: Node3D = null

var _age: float = 0.0
var _activated: bool = false
var _finished: bool = false
var _player_resolved: bool = false

# Hazard-specific runtime state
var _visual_group: Node3D = null
var _lob_orb: MeshInstance3D = null
var _ring_mesh: MeshInstance3D = null
var _ring_inner: MeshInstance3D = null
var _ring_current_radius: float = 1.4
var _ring_expand_speed: float = 14.5
var _ring_thickness: float = 1.35
var _spike_index: int = 0
var _spike_count: int = 8
var _spike_timer: float = 0.0
var _spike_interval: float = 0.065
var _spike_nodes: Array[Node3D] = []
var _pillar_core: MeshInstance3D = null
var _pillar_outer: MeshInstance3D = null
var _pillar_light: OmniLight3D = null
var _pillar_rune: MeshInstance3D = null
var _blast_sphere: MeshInstance3D = null
var _post_active_time: float = 0.0


func _ready() -> void:
	add_to_group(GROUP_HAZARD)


func setup(
	p_type: String,
	p_origin: Vector3,
	p_target: Vector3,
	p_direction: Vector3,
	p_radius: float,
	p_length: float,
	p_delay: float,
	p_damage: float,
	p_posture: float,
	p_phase: int,
	p_attacker: Node3D = null,
	p_player: Node3D = null
) -> void:
	hazard_type = p_type
	origin_pos = p_origin
	target_pos = Vector3(p_target.x, 0.0, p_target.z)
	direction = Vector3(p_direction.x, 0.0, p_direction.z)
	if direction.length_squared() < 0.001:
		direction = Vector3.BACK
	else:
		direction = direction.normalized()
	radius = maxf(p_radius, 0.8)
	length = maxf(p_length, 2.0)
	delay = maxf(p_delay, 0.15)
	damage = p_damage
	posture_damage = p_posture
	phase = p_phase
	attacker = p_attacker
	target_player = p_player
	global_position = target_pos

	_visual_group = Node3D.new()
	add_child(_visual_group)

	match hazard_type:
		"ice_spike_line":
			_setup_ice_spike_line()
		"coal_bomb":
			_setup_coal_bomb()
		"judgement_pillar":
			_setup_judgement_pillar()
		"shockwave_ring":
			_setup_shockwave_ring()
		_:
			_setup_coal_bomb()


func cancel_and_free() -> void:
	if is_instance_valid(self):
		queue_free()


func _make_mat(albedo: Color, emission: Color, energy: float, alpha: float = 1.0, unshaded: bool = false, additive: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(albedo.r, albedo.g, albedo.b, alpha)
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = energy
	if alpha < 0.99 or additive:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _find_player() -> Node3D:
	if is_instance_valid(target_player):
		return target_player
	var tree := get_tree()
	if tree != null:
		var p := tree.get_first_node_in_group("player") as Node3D
		if p != null:
			target_player = p
	return target_player


func _setup_ice_spike_line() -> void:
	global_position = Vector3(origin_pos.x, 0.0, origin_pos.z)
	GameBus.telegraph_requested.emit("line", global_position + Vector3(0, 0.05, 0), direction, radius, length, delay, phase)
	_spike_count = clampi(int(round(length / 2.1)), 5, 11)
	_spike_interval = 0.055


func _setup_coal_bomb() -> void:
	global_position = target_pos
	GameBus.telegraph_requested.emit("circle", target_pos + Vector3(0, 0.05, 0), Vector3.FORWARD, radius, 0.0, delay, 2)

	# Arcing jagged volcanic coal meteor flying from boss to target_pos
	var meteor := MeshInstance3D.new()
	meteor.mesh = WorldAssets.build_boulder_mesh(17)
	meteor.scale = Vector3.ONE * 0.56
	meteor.material_override = _make_mat(Color(0.09, 0.05, 0.04), Color(1.0, 0.30, 0.04), 3.6)
	meteor.top_level = true
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.42, 0.10)
	glow.light_energy = 3.2
	glow.omni_range = 7.5
	meteor.add_child(glow)
	var trail := GPUParticles3D.new()
	trail.amount = 24
	trail.lifetime = 0.36
	trail.local_coords = false
	var tpm := ParticleProcessMaterial.new()
	tpm.direction = Vector3(0.0, 1.0, 0.0)
	tpm.spread = 45.0
	tpm.initial_velocity_min = 0.4
	tpm.initial_velocity_max = 1.6
	tpm.gravity = Vector3(0.0, 1.2, 0.0)
	tpm.scale_min = 0.5
	tpm.scale_max = 1.3
	trail.process_material = tpm
	var puff := SphereMesh.new()
	puff.radius = 0.11
	puff.height = 0.22
	var puff_mat := _make_mat(Color(1.0, 0.46, 0.12), Color(1.0, 0.36, 0.06), 2.8, 0.72, true, true)
	puff.material = puff_mat
	trail.draw_pass_1 = puff
	meteor.add_child(trail)
	_lob_orb = meteor
	_visual_group.add_child(_lob_orb)
	_lob_orb.global_position = origin_pos


func _setup_judgement_pillar() -> void:
	global_position = target_pos
	GameBus.telegraph_requested.emit("circle", target_pos + Vector3(0, 0.05, 0), Vector3.FORWARD, radius, 0.0, delay, 3)

	# Persistent glowing crimson floor rune ring for extra silhouette readability
	_pillar_rune = MeshInstance3D.new()
	var rune_torus := TorusMesh.new()
	rune_torus.inner_radius = radius * 0.86
	rune_torus.outer_radius = radius * 0.98
	rune_torus.rings = 28
	rune_torus.ring_segments = 8
	_pillar_rune.mesh = rune_torus
	_pillar_rune.position = Vector3(0, 0.09, 0)
	_pillar_rune.material_override = _make_mat(Color(1.0, 0.14, 0.25), Color(1.0, 0.12, 0.28), 3.2, 0.85, true, true)
	_visual_group.add_child(_pillar_rune)

	# Pre-strike vertical omen thread
	_pillar_core = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.12
	cyl.bottom_radius = 0.18
	cyl.height = 28.0
	cyl.radial_segments = 16
	_pillar_core.mesh = cyl
	_pillar_core.position = Vector3(0, 14.0, 0)
	_pillar_core.material_override = _make_mat(Color(1.0, 0.3, 0.42), Color(1.0, 0.12, 0.28), 2.5, 0.45, true, true)
	_visual_group.add_child(_pillar_core)


func _setup_shockwave_ring() -> void:
	global_position = Vector3(origin_pos.x, 0.0, origin_pos.z)
	_ring_current_radius = 1.4
	_ring_expand_speed = clampf(length / 0.85, 11.5, 19.5) if length > 2.5 else 14.5
	_ring_thickness = 1.5
	GameBus.telegraph_requested.emit("ring", global_position + Vector3(0, 0.05, 0), Vector3.FORWARD, radius, _ring_thickness, delay, phase)


func _physics_process(delta: float) -> void:
	_age += delta
	match hazard_type:
		"ice_spike_line":
			_tick_ice_spike_line(delta)
		"coal_bomb":
			_tick_coal_bomb(delta)
		"judgement_pillar":
			_tick_judgement_pillar(delta)
		"shockwave_ring":
			_tick_shockwave_ring(delta)


func _tick_ice_spike_line(delta: float) -> void:
	if not _activated:
		if _age >= delay * 0.72:
			_activated = true
			GameBus.sfx_requested.emit("ice_shatter", global_position + direction * 2.0, 0.9, -2.0)
			GameBus.vfx_requested.emit("ice_spikes", global_position + direction * 2.5, direction, 0.95)
		return

	_post_active_time += delta
	if _spike_index < _spike_count:
		_spike_timer += delta
		while _spike_timer >= _spike_interval and _spike_index < _spike_count:
			_spike_timer -= _spike_interval
			var dist := 1.6 + float(_spike_index) * (length / float(max(_spike_count, 1)))
			var spike_pos := global_position + direction * dist
			_spawn_ice_spike_cluster(spike_pos, _spike_index)
			_check_point_hit_player(spike_pos, radius * 0.78 + 0.55, 2.8, "frost")
			_spike_index += 1

	# Animate spikes popping up then receding
	for i in range(_spike_nodes.size()):
		var node := _spike_nodes[i]
		if not is_instance_valid(node):
			continue
		var s_age := float(node.get_meta("age", 0.0)) + delta
		node.set_meta("age", s_age)
		if s_age < 0.12:
			var t := s_age / 0.12
			node.scale = Vector3(1.0, maxf(t, 0.05), 1.0)
		elif s_age > 0.75:
			var fade := clampf(1.0 - (s_age - 0.75) / 0.45, 0.01, 1.0)
			node.scale = Vector3(fade, fade, fade)

	if _post_active_time > float(_spike_count) * _spike_interval + 1.25:
		queue_free()


func _spawn_ice_spike_cluster(world_pos: Vector3, idx: int) -> void:
	var cluster := Node3D.new()
	cluster.top_level = true
	_visual_group.add_child(cluster)
	cluster.global_position = Vector3(world_pos.x, 0.0, world_pos.z)
	cluster.scale = Vector3(1.0, 0.05, 1.0)
	cluster.set_meta("age", 0.0)
	_spike_nodes.append(cluster)

	var spike_mat := _make_mat(Color(0.42, 0.62, 0.74), Color(0.12, 0.42, 0.62), 0.55, 0.86)
	spike_mat.roughness = 0.08
	spike_mat.rim_enabled = true
	spike_mat.rim = 0.8
	var main_h := 2.4 + float(idx % 3) * 0.55
	for k in range(7):
		var m := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.30 if k == 3 else randf_range(0.13, 0.22)
		cone.height = main_h if k == 3 else main_h * randf_range(0.35, 0.75)
		cone.radial_segments = 6
		m.mesh = cone
		m.material_override = spike_mat
		var side := (float(k) - 3.0) * 0.27
		var perp := Vector3(-direction.z, 0.0, direction.x)
		m.position = perp * side + direction * randf_range(-0.35, 0.35) + Vector3(0, cone.height * 0.42, 0)
		m.rotation_degrees = Vector3(randf_range(-20.0, 20.0), randf_range(0.0, 180.0), randf_range(-22.0, 22.0))
		cluster.add_child(m)

	if idx % 2 == 0:
		GameBus.vfx_requested.emit("ice_spikes", world_pos + Vector3(0, 0.4, 0), Vector3.UP, 0.65)


func _tick_coal_bomb(delta: float) -> void:
	if not _activated:
		var t := clampf(_age / delay, 0.0, 1.0)
		if is_instance_valid(_lob_orb):
			var p := origin_pos.lerp(target_pos + Vector3(0, 0.35, 0), t)
			p.y += sin(t * PI) * 8.5
			_lob_orb.global_position = p
			_lob_orb.rotate_x(delta * 6.5)
			_lob_orb.rotate_y(delta * 4.2)
			var s := 0.50 + t * 0.22
			_lob_orb.scale = Vector3(s, s, s)
		if _age >= delay:
			_detonate_coal_bomb()
		return

	_post_active_time += delta
	if is_instance_valid(_blast_sphere):
		var bt := clampf(_post_active_time / 0.26, 0.0, 1.0)
		var sc := lerpf(0.4, radius * 1.18, ease(bt, 0.30))
		_blast_sphere.scale = Vector3(sc, lerpf(0.45, 0.12, bt), sc)
		var mat := _blast_sphere.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = clampf((1.0 - bt) * 0.72, 0.0, 0.72)
	if _post_active_time >= 0.30:
		queue_free()


func _detonate_coal_bomb() -> void:
	_activated = true
	_post_active_time = 0.0
	if is_instance_valid(_lob_orb):
		_lob_orb.queue_free()

	# Crisp low ground shockwave torus flash instead of an opaque ball
	_blast_sphere = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.72
	tor.outer_radius = 1.0
	tor.rings = 32
	tor.ring_segments = 8
	_blast_sphere.mesh = tor
	_blast_sphere.position = Vector3(0, 0.12, 0)
	_blast_sphere.material_override = _make_mat(Color(1.0, 0.52, 0.14), Color(1.0, 0.38, 0.05), 3.6, 0.72, true, true)
	_visual_group.add_child(_blast_sphere)

	GameBus.vfx_requested.emit("coal_explosion", target_pos + Vector3(0, 0.2, 0), Vector3.UP, radius / 3.0)
	GameBus.sfx_requested.emit("coal_explode", target_pos, randf_range(0.92, 1.08), -1.0)
	GameBus.camera_juice_requested.emit(0.28, 0.0, 0.22, 0.15, target_pos)
	_check_point_hit_player(target_pos, radius, 3.2, "fire")
	_check_pillars_in_radius(target_pos, radius * 0.9, true)


func _tick_judgement_pillar(delta: float) -> void:
	if not _activated:
		var t := clampf(_age / delay, 0.0, 1.0)
		if is_instance_valid(_pillar_core):
			var w := lerpf(0.08, 0.45, t * t)
			_pillar_core.scale = Vector3(w, 1.0, w)
		if is_instance_valid(_pillar_rune):
			_pillar_rune.rotate_y(delta * (2.2 + t * 5.0))
			var rs := lerpf(0.95, 1.06, sin(t * PI))
			_pillar_rune.scale = Vector3(rs, 1.0, rs)
		if _age >= delay:
			_ignite_judgement_pillar()
		return

	_post_active_time += delta
	var dur := 0.95
	var ft := clampf(_post_active_time / dur, 0.0, 1.0)
	if is_instance_valid(_pillar_core):
		var core_w := radius * 0.72 * (1.0 - smoothstep(0.35, 1.0, ft))
		_pillar_core.scale = Vector3(maxf(core_w, 0.02), 1.0, maxf(core_w, 0.02))
	if is_instance_valid(_pillar_outer):
		var out_w := radius * 1.15 * (1.0 - smoothstep(0.25, 1.0, ft))
		_pillar_outer.scale = Vector3(maxf(out_w, 0.02), 1.0, maxf(out_w, 0.02))
		_pillar_outer.rotate_y(delta * 9.0)
	if is_instance_valid(_pillar_light):
		_pillar_light.light_energy = 7.5 * (1.0 - ft)
	if is_instance_valid(_pillar_rune):
		_pillar_rune.rotate_y(delta * 8.0)
		var mat := _pillar_rune.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = clampf(1.0 - ft, 0.0, 0.9)

	if _post_active_time >= dur:
		queue_free()


func _ignite_judgement_pillar() -> void:
	_activated = true
	_post_active_time = 0.0

	if is_instance_valid(_pillar_core):
		_pillar_core.material_override = _make_mat(Color(1.0, 0.78, 0.78), Color(1.0, 0.14, 0.28), 6.2, 0.95, true, true)
		var core_cyl := CylinderMesh.new()
		core_cyl.top_radius = 1.0
		core_cyl.bottom_radius = 1.15
		core_cyl.height = 30.0
		core_cyl.radial_segments = 18
		_pillar_core.mesh = core_cyl
		_pillar_core.position = Vector3(0, 15.0, 0)
		_pillar_core.scale = Vector3(radius * 0.65, 1.0, radius * 0.65)

	_pillar_outer = MeshInstance3D.new()
	var outer_cyl := CylinderMesh.new()
	outer_cyl.top_radius = 1.05
	outer_cyl.bottom_radius = 1.35
	outer_cyl.height = 28.0
	outer_cyl.radial_segments = 10
	_pillar_outer.mesh = outer_cyl
	_pillar_outer.position = Vector3(0, 14.0, 0)
	_pillar_outer.material_override = _make_mat(Color(0.95, 0.08, 0.25), Color(0.9, 0.05, 0.35), 4.2, 0.62, true, true)
	_pillar_outer.scale = Vector3(radius * 1.1, 1.0, radius * 1.1)
	_visual_group.add_child(_pillar_outer)

	_pillar_light = OmniLight3D.new()
	_pillar_light.light_color = Color(1.0, 0.2, 0.32)
	_pillar_light.light_energy = 7.5
	_pillar_light.omni_range = 16.0
	_pillar_light.position = Vector3(0, 2.5, 0)
	_visual_group.add_child(_pillar_light)

	GameBus.vfx_requested.emit("judgement_pillar", target_pos, Vector3.UP, radius / 2.4)
	GameBus.sfx_requested.emit("judgement_lightning", target_pos, randf_range(0.94, 1.06), 0.5)
	GameBus.camera_juice_requested.emit(0.45, 0.03, 0.45, 0.35, target_pos)
	_check_point_hit_player(target_pos, radius, 8.0, "eclipse")
	_check_pillars_in_radius(target_pos, radius * 1.15, true)


func _tick_shockwave_ring(delta: float) -> void:
	if not _activated:
		if _age >= delay:
			_spawn_ring_meshes()
			_activated = true
		return

	_ring_current_radius += _ring_expand_speed * delta
	var progress := clampf(_ring_current_radius / radius, 0.0, 1.0)
	if is_instance_valid(_ring_mesh):
		_ring_mesh.scale = Vector3(_ring_current_radius, 0.55 + (1.0 - progress) * 0.45, _ring_current_radius)
		var mat := _ring_mesh.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = clampf((1.0 - progress * 0.85) * 0.92, 0.0, 0.95)
	if is_instance_valid(_ring_inner):
		var ir := maxf(_ring_current_radius * 0.88, 0.4)
		_ring_inner.scale = Vector3(ir, 0.35, ir)
		var imat := _ring_inner.material_override as StandardMaterial3D
		if imat != null:
			imat.albedo_color.a = clampf((1.0 - progress) * 0.65, 0.0, 0.7)

	# Expanding dodgeable ring damage check
	if not _player_resolved:
		var p := _find_player()
		if is_instance_valid(p):
			var flat_dist := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
			if absf(flat_dist - _ring_current_radius) <= _ring_thickness * 0.65 and p.global_position.y < 1.65:
				var out_dir := Vector3(p.global_position.x - global_position.x, 0.0, p.global_position.z - global_position.z).normalized()
				if out_dir.length_squared() < 0.01:
					out_dir = Vector3.BACK
				_apply_hit_to_player(p, out_dir, _phase_element())

	if _ring_current_radius >= radius:
		queue_free()


func _spawn_ring_meshes() -> void:
	var col := _phase_color()
	_ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.08
	torus.rings = 48
	torus.ring_segments = 12
	_ring_mesh.mesh = torus
	_ring_mesh.position = Vector3(0, 0.42, 0)
	_ring_mesh.scale = Vector3(_ring_current_radius, 0.9, _ring_current_radius)
	_ring_mesh.material_override = _make_mat(col, col, 4.4, 0.92, true, true)
	_visual_group.add_child(_ring_mesh)

	_ring_inner = MeshInstance3D.new()
	var torus2 := TorusMesh.new()
	torus2.inner_radius = 0.72
	torus2.outer_radius = 0.92
	torus2.rings = 40
	torus2.ring_segments = 8
	_ring_inner.mesh = torus2
	_ring_inner.position = Vector3(0, 0.2, 0)
	_ring_inner.scale = Vector3(_ring_current_radius * 0.88, 0.35, _ring_current_radius * 0.88)
	_ring_inner.material_override = _make_mat(Color(1.0, 1.0, 1.0), col, 3.6, 0.65, true, true)
	_visual_group.add_child(_ring_inner)


func _check_point_hit_player(center: Vector3, hit_r: float, max_h: float, elem: String) -> void:
	if _player_resolved:
		return
	var p := _find_player()
	if not is_instance_valid(p):
		return
	var flat_dist := Vector2(p.global_position.x - center.x, p.global_position.z - center.z).length()
	if flat_dist <= hit_r and p.global_position.y <= max_h:
		var out_dir := Vector3(p.global_position.x - center.x, 0.0, p.global_position.z - center.z).normalized()
		if out_dir.length_squared() < 0.01:
			out_dir = direction
		_apply_hit_to_player(p, out_dir, elem)


func _apply_hit_to_player(p: Node3D, out_dir: Vector3, elem: String) -> void:
	if _player_resolved or not p.has_method("take_hit"):
		return
	_player_resolved = true
	var hit_data := CombatTypes.make_hit(
		damage,
		posture_damage,
		p.global_position + Vector3(0, 1.0, 0),
		out_dir,
		attacker,
		false, # ground hazards are dodge/position checks
		true,
		false,
		elem
	)
	var res: Dictionary = p.take_hit(hit_data)
	var result_str := str(res.get("result", "hit"))
	if result_str == "parried" and is_instance_valid(attacker) and attacker.has_method("apply_projectile_parry_posture"):
		attacker.apply_projectile_parry_posture(20.0)


func _check_pillars_in_radius(center: Vector3, hit_r: float, shatter: bool) -> void:
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group("destructible_pillar"):
		var pillar := node as Node3D
		if not is_instance_valid(pillar):
			continue
		var flat_dist := Vector2(pillar.global_position.x - center.x, pillar.global_position.z - center.z).length()
		if flat_dist <= hit_r:
			if shatter and pillar.has_method("shatter"):
				pillar.shatter(center)


func _phase_color() -> Color:
	match phase:
		2:
			return Color(1.0, 0.45, 0.1)
		3:
			return Color(1.0, 0.14, 0.32)
		_:
			return Color(0.45, 0.9, 1.0)


func _phase_element() -> String:
	match phase:
		2:
			return "fire"
		3:
			return "eclipse"
		_:
			return "frost"
