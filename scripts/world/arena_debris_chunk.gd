class_name ArenaDebrisChunk
extends RigidBody3D

const MAX_ACTIVE_CHUNKS := 56
const DISSOLVE_START := 6.8
const CHUNK_LIFETIME := 8.0

var _visual: MeshInstance3D
var _impact_world := Vector3.ZERO
var _fallback_direction := Vector3.RIGHT
var _radial_impulse := 0.0
var _upward_impulse := 0.0
var _torque_impulse := Vector3.ZERO
var _configured_mass := 1.0
var _age := 0.0
var _dissolving := false


func configure(
	visual: MeshInstance3D,
	impact_world: Vector3,
	radial_impulse: float,
	upward_impulse: float,
	torque_impulse: Vector3,
	chunk_mass: float,
	fallback_direction: Vector3 = Vector3.RIGHT
) -> void:
	_visual = visual
	_impact_world = impact_world
	_radial_impulse = radial_impulse
	_upward_impulse = upward_impulse
	_torque_impulse = torque_impulse
	_configured_mass = maxf(chunk_mass, 0.2)
	_fallback_direction = fallback_direction.normalized() if fallback_direction.length_squared() > 0.001 else Vector3.RIGHT
	mass = _configured_mass
	collision_layer = CombatTypes.LAYER_WORLD
	collision_mask = CombatTypes.LAYER_WORLD
	linear_damp = 0.24
	angular_damp = 0.68
	can_sleep = true
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.82
	physics_material_override.bounce = 0.16
	add_child(_visual)
	_visual.transform = Transform3D.IDENTITY
	_prepare_visuals(_visual)

	if _visual.mesh:
		var bounds := _visual.mesh.get_aabb()
		var box := BoxShape3D.new()
		box.size = (bounds.size * 0.84).max(Vector3(0.08, 0.08, 0.08))
		var collider := CollisionShape3D.new()
		collider.shape = box
		collider.position = bounds.get_center()
		add_child(collider)


func _ready() -> void:
	add_to_group("arena_debris")
	set_meta("debris_birth_usec", Time.get_ticks_usec())
	_enforce_active_cap()
	call_deferred("_launch")


func _process(delta: float) -> void:
	_age += delta
	if _age >= CHUNK_LIFETIME:
		queue_free()
		return
	if _age < DISSOLVE_START:
		return
	if not _dissolving:
		_dissolving = true
		collision_layer = 0
		collision_mask = 0
		freeze = true
	var fade := 1.0 - clampf((_age - DISSOLVE_START) / (CHUNK_LIFETIME - DISSOLVE_START), 0.0, 1.0)
	_visual.scale = Vector3.ONE * fade
	_set_visual_transparency(_visual, 1.0 - fade)


func _launch() -> void:
	if not is_inside_tree() or _visual == null:
		return
	var radial := global_position - _impact_world
	radial.y = 0.0
	if radial.length_squared() < 0.001:
		radial = _fallback_direction
	else:
		radial = radial.normalized()
	apply_central_impulse(radial * _radial_impulse + Vector3.UP * _upward_impulse)
	apply_torque_impulse(_torque_impulse)


func _enforce_active_cap() -> void:
	var active: Array[ArenaDebrisChunk] = []
	for node in get_tree().get_nodes_in_group("arena_debris"):
		var chunk := node as ArenaDebrisChunk
		if chunk != null and is_instance_valid(chunk) and not chunk.is_queued_for_deletion():
			active.append(chunk)
	if active.size() <= MAX_ACTIVE_CHUNKS:
		return
	var oldest := active[0]
	for chunk in active:
		if int(chunk.get_meta("debris_birth_usec", 0)) < int(oldest.get_meta("debris_birth_usec", 0)):
			oldest = chunk
	oldest.queue_free()


func _prepare_visuals(node: Node) -> void:
	if node is GeometryInstance3D:
		var geometry := node as GeometryInstance3D
		geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geometry.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.material_override:
			mesh_instance.material_override = mesh_instance.material_override.duplicate() as Material
		elif mesh_instance.mesh:
			for surface in range(mesh_instance.mesh.get_surface_count()):
				var source_mat := mesh_instance.get_surface_override_material(surface)
				if source_mat == null:
					source_mat = mesh_instance.mesh.surface_get_material(surface)
				if source_mat:
					mesh_instance.set_surface_override_material(surface, source_mat.duplicate() as Material)
	for child in node.get_children():
		_prepare_visuals(child)


func _set_visual_transparency(node: Node, amount: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).transparency = amount
	for child in node.get_children():
		_set_visual_transparency(child, amount)