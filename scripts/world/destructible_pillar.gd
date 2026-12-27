class_name DestructiblePillar
extends StaticBody3D

## Octagonal gothic pillar: snow on its capital, icicles on the rim, candles at its foot.
## Shatters dramatically from ~65 cumulative damage, heavy attacks, or boss charges.

@export var max_hp: float = 65.0

const PILLAR_HEIGHT: float = 6.5
const BASE_RADIUS: float = 1.25

var _hp: float = 65.0
var _destroyed: bool = false
var _body_shape: CollisionShape3D
var _hurtbox: Area3D
var _hurtbox_shape: CollisionShape3D
var _intact_root: Node3D
var _stump_root: Node3D
var _debris_root: Node3D
var _crystal_mat: StandardMaterial3D
var _stone_mat: Material
var _iron_mat: StandardMaterial3D
var _shake_timer: float = 0.0
var _snow_cap: MeshInstance3D
var _icicles: Node3D
var _candle_flames: Array[MeshInstance3D] = []
var _ice_fall := -1.0
var _flash_timer: float = 0.0
var _active_debris: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("destructible_pillar")
	collision_layer = CombatTypes.LAYER_DESTRUCTIBLE
	collision_mask = 0
	_hp = max_hp
	_build_materials()
	_build_collision()
	_build_intact_visual()
	_build_stump_visual()
	_debris_root = Node3D.new()
	_debris_root.name = "DebrisRoot"
	add_child(_debris_root)


func _process(delta: float) -> void:
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		if _intact_root:
			var mag: float = _shake_timer * 0.45
			_intact_root.position = Vector3(
				sin(_shake_timer * 65.0) * mag,
				0.0,
				cos(_shake_timer * 53.0) * mag
			)
	elif _intact_root and _intact_root.position != Vector3.ZERO:
		_intact_root.position = Vector3.ZERO

	_flash_timer = maxf(0.0, _flash_timer - delta)

	if _ice_fall >= 0.0:
		_ice_fall += delta
		_icicles.position.y = -9.0 * _ice_fall * _ice_fall
		if _icicles.position.y < -6.2:
			_ice_fall = -1.0
			_icicles.visible = false
			GameBus.sfx_requested.emit("ice_shatter", global_position, 1.15, -6.0)
			GameBus.vfx_requested.emit("spark_hit", global_position + Vector3(0, 0.3, 0), Vector3.UP, 0.6)

	if _active_debris.size() > 0:
		_update_debris(delta)


## A blow nearby: the pillar shudders, sheds its snow and drops its icicles.
func jolt(strength: float) -> void:
	if _destroyed or strength < 0.12:
		return
	_shake_timer = maxf(_shake_timer, strength * 0.30)
	_snow_cap.scale.y = maxf(0.06, _snow_cap.scale.y - strength * 0.12)
	for i in range(_candle_flames.size()):
		if randf() < strength * 0.6:
			_candle_flames[i].visible = false
	if strength > 0.55 and _icicles.visible and _ice_fall < 0.0:
		_ice_fall = 0.0


func take_hit(hit_data: Dictionary) -> Dictionary:
	if _destroyed:
		return CombatTypes.make_result("immune", 0.0)

	var dmg: float = float(hit_data.get("damage", 20.0))
	var is_heavy: bool = bool(hit_data.get("is_heavy", false))
	var hit_pos: Vector3 = hit_data.get("hit_pos", global_position + Vector3(0, 1.8, 0))
	var attacker: Node3D = hit_data.get("attacker", null) as Node3D

	var boss_hit: bool = attacker != null and is_instance_valid(attacker) and attacker.is_in_group("boss")
	_hp -= dmg

	if is_heavy or boss_hit or _hp <= 0.0:
		shatter(hit_pos)
	else:
		_shake_timer = 0.22
		_flash_timer = 0.16
		GameBus.vfx_requested.emit("spark_hit", hit_pos, Vector3.UP, 0.85)
		GameBus.sfx_requested.emit("ice_shatter", hit_pos, 1.35, -4.5)

	return CombatTypes.make_result("hit", dmg)


func shatter(impact_pos: Vector3 = Vector3.INF) -> void:
	if _destroyed:
		return
	_destroyed = true

	var origin: Vector3 = impact_pos if impact_pos != Vector3.INF else (global_position + Vector3(0, 2.0, 0))
	collision_layer = 0
	if _body_shape:
		_body_shape.set_deferred("disabled", true)
	if _hurtbox:
		_hurtbox.collision_layer = 0
		_hurtbox.set_deferred("monitorable", false)
	if _hurtbox_shape:
		_hurtbox_shape.set_deferred("disabled", true)

	if _intact_root:
		_intact_root.visible = false
	if _stump_root:
		_stump_root.visible = true

	_spawn_debris(origin)

	GameBus.vfx_requested.emit("pillar_shatter", global_position + Vector3(0, 2.2, 0), Vector3.UP, 1.25)
	GameBus.sfx_requested.emit("pillar_crumble", global_position + Vector3(0, 1.5, 0), 1.0, 2.0)
	GameBus.camera_juice_requested.emit(0.42, 0.04, 0.32, 0.14, global_position + Vector3(0, 1.5, 0))


func reset_pillar() -> void:
	_destroyed = false
	_hp = max_hp
	_shake_timer = 0.0
	_flash_timer = 0.0
	collision_layer = CombatTypes.LAYER_DESTRUCTIBLE
	if _body_shape:
		_body_shape.disabled = false
	if _hurtbox:
		_hurtbox.collision_layer = CombatTypes.LAYER_DESTRUCTIBLE
		_hurtbox.monitorable = true
	if _hurtbox_shape:
		_hurtbox_shape.disabled = false

	_snow_cap.scale.y = 0.30
	_icicles.visible = true
	_icicles.position = Vector3.ZERO
	_ice_fall = -1.0
	for f in _candle_flames:
		f.visible = true
	if _intact_root:
		_intact_root.visible = true
		_intact_root.position = Vector3.ZERO
	if _stump_root:
		_stump_root.visible = false

	_clear_debris()


func is_destroyed() -> bool:
	return _destroyed


func _build_materials() -> void:
	_stone_mat = WorldAssets.make_winter_stone(Color(0.46, 0.49, 0.58), 0.30)
	_iron_mat = WorldAssets.make_pbr_material(
		"rusty_metal_02", Color(0.50, 0.52, 0.56), Vector3(0.85, 0.85, 0.85), true, 1.0, 0.50, 0.88, 0.72
	)

	_crystal_mat = WorldAssets.make_clear_ice()


func _build_collision() -> void:
	_body_shape = CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = BASE_RADIUS
	cyl.height = PILLAR_HEIGHT
	_body_shape.shape = cyl
	_body_shape.position = Vector3(0, PILLAR_HEIGHT * 0.5, 0)
	add_child(_body_shape)

	_hurtbox = Area3D.new()
	_hurtbox.name = "PillarHurtbox"
	_hurtbox.collision_layer = CombatTypes.LAYER_DESTRUCTIBLE
	_hurtbox.collision_mask = 0
	_hurtbox.monitoring = false
	_hurtbox.monitorable = true
	_hurtbox.add_to_group("hitbox_debug")
	_hurtbox.set_meta("pillar_owner", self)
	var fwd := _PillarHurtboxProxy.new(self)
	fwd.name = "HurtboxForwarder"
	_hurtbox.add_child(fwd)

	_hurtbox_shape = CollisionShape3D.new()
	var hcyl := CylinderShape3D.new()
	hcyl.radius = BASE_RADIUS + 0.08
	hcyl.height = PILLAR_HEIGHT
	_hurtbox_shape.shape = hcyl
	_hurtbox_shape.position = Vector3(0, PILLAR_HEIGHT * 0.5, 0)
	_hurtbox.add_child(_hurtbox_shape)
	add_child(_hurtbox)


func _build_intact_visual() -> void:
	_intact_root = Node3D.new()
	_intact_root.name = "IntactRoot"
	add_child(_intact_root)

	# Stepped octagonal plinth base
	var base1 := MeshInstance3D.new()
	var b1_mesh := CylinderMesh.new()
	b1_mesh.top_radius = 1.32
	b1_mesh.bottom_radius = 1.48
	b1_mesh.height = 0.45
	b1_mesh.radial_segments = 8
	base1.mesh = b1_mesh
	base1.position = Vector3(0, 0.225, 0)
	base1.material_override = _stone_mat
	_intact_root.add_child(base1)

	var base2 := MeshInstance3D.new()
	var b2_mesh := CylinderMesh.new()
	b2_mesh.top_radius = 1.06
	b2_mesh.bottom_radius = 1.24
	b2_mesh.height = 0.36
	b2_mesh.radial_segments = 8
	base2.mesh = b2_mesh
	base2.position = Vector3(0, 0.62, 0)
	base2.material_override = _stone_mat
	_intact_root.add_child(base2)

	# Octagonal gothic main shaft
	var shaft := MeshInstance3D.new()
	var sh_mesh := CylinderMesh.new()
	sh_mesh.top_radius = 0.88
	sh_mesh.bottom_radius = 0.96
	sh_mesh.height = 5.0
	sh_mesh.radial_segments = 8
	shaft.mesh = sh_mesh
	shaft.position = Vector3(0, 3.25, 0)
	shaft.material_override = _stone_mat
	_intact_root.add_child(shaft)

	# 4 vertical buttress ribs along sides
	for i in range(4):
		var a: float = float(i) * (TAU / 4.0) + PI * 0.25
		var rib := MeshInstance3D.new()
		var r_mesh := BoxMesh.new()
		r_mesh.size = Vector3(0.24, 4.9, 0.26)
		rib.mesh = r_mesh
		rib.position = Vector3(cos(a) * 0.92, 3.25, sin(a) * 0.92)
		rib.rotation.y = -a
		rib.material_override = _stone_mat
		_intact_root.add_child(rib)

	# Moulded stone string courses round the shaft
	for band: Array in [[1.8, 0.99], [5.2, 0.95]]:
		var ring := CylinderMesh.new()
		ring.top_radius = float(band[1]) + 0.05
		ring.bottom_radius = float(band[1]) + 0.12
		ring.height = 0.18
		ring.radial_segments = 8
		_add_part(_intact_root, ring, Vector3(0, float(band[0]), 0), _stone_mat)

	# Upper gothic capital
	var cap := MeshInstance3D.new()
	var c_mesh := CylinderMesh.new()
	c_mesh.top_radius = 1.38
	c_mesh.bottom_radius = 0.92
	c_mesh.height = 0.68
	c_mesh.radial_segments = 8
	cap.mesh = c_mesh
	cap.position = Vector3(0, 6.08, 0)
	cap.material_override = _stone_mat
	_intact_root.add_child(cap)

	# Snow heaped on the capital and drifted round the foot
	var snow := WorldAssets.make_soft_snow()
	_snow_cap = _add_mound(_intact_root, Vector3(0, 6.40, 0), Vector3(1.24, 0.30, 1.24), snow)
	_add_mound(_intact_root, Vector3(0.35, 0.0, -0.25), Vector3(1.95, 0.30, 1.75), snow)

	# Icicles along each side of the capital rim
	_icicles = Node3D.new()
	_intact_root.add_child(_icicles)
	for i in range(8):
		var a0 := (float(i)) * TAU / 8.0
		var a1 := (float(i) + 1.0) * TAU / 8.0
		var rim := 1.35
		WorldAssets.hang_icicles(_icicles, Vector3(sin(a0) * rim, 6.40, cos(a0) * rim), Vector3(sin(a1) * rim, 6.40, cos(a1) * rim), 5, 0.75, _crystal_mat, i + int(position.x * 10.0))

	# Votive candles standing on the plinth step
	var wax := StandardMaterial3D.new()
	wax.albedo_color = Color(0.80, 0.74, 0.62)
	wax.emission_enabled = true
	wax.emission = Color(1.0, 0.45, 0.14)
	wax.emission_energy_multiplier = 0.25
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.albedo_color = Color(2.6, 1.35, 0.45)
	for i in range(9):
		var a := float(i) * 2.4 + position.x
		var h := 0.12 + 0.05 * float((i * 7) % 4)
		var at := Vector3(cos(a) * 1.27, 0.45, sin(a) * 1.27)
		var candle := CylinderMesh.new()
		candle.top_radius = 0.035
		candle.bottom_radius = 0.042
		candle.height = h
		candle.radial_segments = 7
		_add_part(_intact_root, candle, at + Vector3(0, h * 0.5, 0), wax)
		var tongue := SphereMesh.new()
		tongue.radius = 0.02
		tongue.height = 0.10
		tongue.radial_segments = 6
		tongue.rings = 4
		var lit := _add_part(_intact_root, tongue, at + Vector3(0, h + 0.05, 0), flame)
		lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_candle_flames.append(lit)


func _add_part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_mound(parent: Node3D, pos: Vector3, half: Vector3, mat: Material) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 24
	ball.rings = 10
	var mound := _add_part(parent, ball, pos, mat)
	mound.scale = half
	return mound


func _build_stump_visual() -> void:
	_stump_root = Node3D.new()
	_stump_root.name = "StumpRoot"
	_stump_root.visible = false
	add_child(_stump_root)

	# Plinth remains
	var base := MeshInstance3D.new()
	var b_mesh := CylinderMesh.new()
	b_mesh.top_radius = 1.32
	b_mesh.bottom_radius = 1.48
	b_mesh.height = 0.45
	b_mesh.radial_segments = 8
	base.mesh = b_mesh
	base.position = Vector3(0, 0.225, 0)
	base.material_override = _stone_mat
	_stump_root.add_child(base)

	# Jagged broken shaft tooth chunks
	for i in range(6):
		var a: float = float(i) * (TAU / 6.0)
		var tooth := MeshInstance3D.new()
		var t_mesh := BoxMesh.new()
		var h: float = 0.45 + fmod(float(i) * 0.37, 0.72)
		t_mesh.size = Vector3(0.62, h, 0.56)
		tooth.mesh = t_mesh
		tooth.position = Vector3(cos(a) * 0.48, 0.42 + h * 0.45, sin(a) * 0.48)
		tooth.rotation = Vector3(sin(a) * 0.14, -a, cos(a) * 0.18)
		tooth.material_override = _stone_mat
		_stump_root.add_child(tooth)

	_add_mound(_stump_root, Vector3(0.35, 0.0, -0.25), Vector3(1.95, 0.30, 1.75), WorldAssets.make_soft_snow())


func _spawn_debris(impact_world: Vector3) -> void:
	_clear_debris()
	var local_impact: Vector3 = to_local(impact_world)
	var chunk_count: int = 11

	for i in range(chunk_count):
		var is_ice: bool = (i % 3 == 0)
		var inst := MeshInstance3D.new()
		if is_ice:
			var im := CylinderMesh.new()
			im.top_radius = 0.03
			im.bottom_radius = 0.06 + fmod(float(i) * 0.03, 0.05)
			im.height = 0.58 + fmod(float(i) * 0.19, 0.45)
			im.radial_segments = 5
			inst.mesh = im
			inst.material_override = _crystal_mat
		else:
			inst.mesh = WorldAssets.build_boulder_mesh(i)
			inst.scale = Vector3.ONE * (0.5 + fmod(float(i) * 0.17, 0.5))
			inst.material_override = _stone_mat

		var angle: float = float(i) * (TAU / float(chunk_count)) + fmod(float(i) * 0.41, 0.4)
		var start_y: float = 1.4 + float(i % 5) * 0.92
		inst.position = Vector3(cos(angle) * 0.65, start_y, sin(angle) * 0.65)
		_debris_root.add_child(inst)

		var out_dir: Vector3 = (inst.position - Vector3(local_impact.x * 0.4, 1.0, local_impact.z * 0.4)).normalized()
		if out_dir.length_squared() < 0.01:
			out_dir = Vector3(cos(angle), 0.3, sin(angle)).normalized()
		var speed: float = 4.2 + fmod(float(i) * 1.37, 4.8)
		var vel: Vector3 = Vector3(out_dir.x * speed, 3.4 + fmod(float(i) * 0.85, 3.8), out_dir.z * speed)
		var rot_vel := Vector3(
			(fmod(float(i) * 2.1, 7.0) - 3.5),
			(fmod(float(i) * 1.7, 6.0) - 3.0),
			(fmod(float(i) * 2.9, 7.0) - 3.5)
		)
		_active_debris.append({
			"node": inst,
			"vel": vel,
			"rot_vel": rot_vel,
			"age": 0.0,
			"max_age": 5.8 + fmod(float(i) * 0.25, 0.8),
			"settled": false,
		})


func _update_debris(delta: float) -> void:
	var keep: Array[Dictionary] = []
	for d in _active_debris:
		var node: MeshInstance3D = d["node"] as MeshInstance3D
		if node == null or not is_instance_valid(node):
			continue
		var age: float = float(d["age"]) + delta
		d["age"] = age
		var max_age: float = float(d["max_age"])

		if age >= max_age:
			node.queue_free()
			continue

		if not bool(d["settled"]):
			var vel: Vector3 = d["vel"]
			vel.y -= 18.5 * delta
			node.position += vel * delta
			var rvel: Vector3 = d["rot_vel"]
			node.rotation += rvel * delta

			if node.position.y <= 0.16:
				node.position.y = 0.16
				if absf(vel.y) > 1.8:
					vel.y = -vel.y * 0.34
					vel.x *= 0.62
					vel.z *= 0.62
					d["rot_vel"] = rvel * 0.55
				else:
					vel = Vector3.ZERO
					d["settled"] = true
			d["vel"] = vel

		# Fade/shrink smoothly near end of lifetime
		if age > max_age - 1.4:
			var t: float = clampf((max_age - age) / 1.4, 0.0, 1.0)
			node.scale = Vector3.ONE * t

		keep.append(d)
	_active_debris = keep


func _clear_debris() -> void:
	for d in _active_debris:
		var node: MeshInstance3D = d["node"] as MeshInstance3D
		if node and is_instance_valid(node):
			node.queue_free()
	_active_debris.clear()


class _PillarHurtboxProxy extends Node:
	var owner_pillar: DestructiblePillar
	func _init(p: DestructiblePillar) -> void:
		owner_pillar = p
	func take_hit(hit_data: Dictionary) -> Dictionary:
		if owner_pillar and is_instance_valid(owner_pillar):
			return owner_pillar.take_hit(hit_data)
		return CombatTypes.make_result("immune", 0.0)
