class_name KrampusSculptor
extends RefCounted
## Builds articulated rigs for Krampus (Lord of Chains & Birch), his Perchten Helpers,
## and the runic Iron Shackle Chains that bind Saint Nicholas to the Sleigh-Throne.
## Mounts normalized Hyper3D PBR `.glb` meshes + Blender 5.3 weapons inside pivot bones
## so spring sway, swings, posture breaks, hit flashes, and enrage glow work seamlessly.

const KRAMPUS_MODEL_PATH := "res://assets/models/krampus_boss.glb"
const KRAMPUS_WEAPON_PATH := "res://assets/models/krampus_chain_hook.glb"
const HELPER_MODEL_PATH := "res://assets/models/krampus_helper.glb"
const HELPER_WEAPON_PATH := "res://assets/models/helper_birch_cleaver.glb"
const SHACKLE_PILLAR_PATH := "res://assets/models/binding_shackle_pillar.glb"


static func build_krampus(body_pivot: Node3D) -> void:
	var torso := Node3D.new()
	torso.name = "TorsoPivot"
	torso.position = Vector3(0.0, 1.85, 0.0)
	body_pivot.add_child(torso)

	var head := Node3D.new()
	head.name = "HeadPivot"
	head.position = Vector3(0.0, 1.50, -0.05)
	torso.add_child(head)

	var r_arm := Node3D.new()
	r_arm.name = "RightArmPivot"
	r_arm.position = Vector3(0.92, 1.02, -0.08)
	torso.add_child(r_arm)

	var l_arm := Node3D.new()
	l_arm.name = "LeftArmPivot"
	l_arm.position = Vector3(-0.92, 1.02, -0.08)
	torso.add_child(l_arm)

	var weapon_socket := Node3D.new()
	weapon_socket.name = "WeaponSocket"
	weapon_socket.position = Vector3(0.06, -0.78, -0.26)
	weapon_socket.rotation_degrees = Vector3(-14.0, 0.0, -5.0)
	r_arm.add_child(weapon_socket)

	var glb_ok := _mount_glb(KRAMPUS_MODEL_PATH, body_pivot, "KrampusHeroMesh", Vector3.ZERO, 180.0, 1.0)
	if not glb_ok:
		_build_krampus_fallback(torso, head, r_arm, l_arm)

	# Mount Krampus Punisher Scythe-Hook & Iron Birch Staff
	var hook_ok := _mount_glb(KRAMPUS_WEAPON_PATH, weapon_socket, "KrampusChainHook", Vector3.ZERO, 0.0, 1.0)
	if not hook_ok:
		_build_weapon_fallback(weapon_socket, 4.0, Color(0.24, 0.14, 0.12), Color(1.0, 0.30, 0.08))

	var tip := weapon_socket.find_child("WeaponTip", true, false) as Node3D
	if tip == null:
		tip = Node3D.new()
		tip.name = "WeaponTip"
		tip.position = Vector3(0.0, 3.35, -0.58)
		weapon_socket.add_child(tip)

	# Glowing beast eyes & chest hellbell ember light
	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(1.0, 0.34, 0.08)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.28, 0.06)
	eye_mat.emission_energy_multiplier = 4.5
	for side: float in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.name = "KrampusEye_%s" % ("L" if side < 0.0 else "R")
		var sm := SphereMesh.new()
		sm.radius = 0.042
		sm.height = 0.084
		eye.mesh = sm
		eye.material_override = eye_mat
		eye.position = Vector3(side * 0.11, 0.10, -0.34)
		eye.set_meta("krampus_role", "ember_glow")
		head.add_child(eye)

	var chest_light := OmniLight3D.new()
	chest_light.name = "KrampusAuraLight"
	chest_light.position = Vector3(0.0, 0.55, -0.55)
	chest_light.light_color = Color(1.0, 0.30, 0.10)
	chest_light.light_energy = 2.6
	chest_light.omni_range = 9.5
	chest_light.omni_attenuation = 1.2
	torso.add_child(chest_light)

	body_pivot.set_meta("using_glb_body", glb_ok)


static func build_helper(body_pivot: Node3D, variant_idx: int = 0) -> void:
	var torso := Node3D.new()
	torso.name = "TorsoPivot"
	torso.position = Vector3(0.0, 0.72, 0.0)
	body_pivot.add_child(torso)

	var head := Node3D.new()
	head.name = "HeadPivot"
	head.position = Vector3(0.0, 0.56, -0.04)
	torso.add_child(head)

	var r_arm := Node3D.new()
	r_arm.name = "RightArmPivot"
	r_arm.position = Vector3(0.38, 0.38, -0.04)
	torso.add_child(r_arm)

	var l_arm := Node3D.new()
	l_arm.name = "LeftArmPivot"
	l_arm.position = Vector3(-0.38, 0.38, -0.04)
	torso.add_child(l_arm)

	var weapon_socket := Node3D.new()
	weapon_socket.name = "WeaponSocket"
	weapon_socket.position = Vector3(0.08, -0.24, -0.20)
	weapon_socket.rotation_degrees = Vector3(-22.0, 0.0, 0.0)
	r_arm.add_child(weapon_socket)

	var scale_var := 0.94 + float(variant_idx % 3) * 0.07
	var glb_ok := _mount_glb(HELPER_MODEL_PATH, body_pivot, "PerchtenMesh", Vector3.ZERO, 180.0, scale_var)
	if not glb_ok:
		_build_helper_fallback(torso, head, r_arm, l_arm)

	var weap_ok := _mount_glb(HELPER_WEAPON_PATH, weapon_socket, "BirchCleaver", Vector3.ZERO, 0.0, 1.0)
	if not weap_ok:
		_build_weapon_fallback(weapon_socket, 1.35, Color(0.26, 0.18, 0.13), Color(1.0, 0.42, 0.10))

	var tip := Node3D.new()
	tip.name = "WeaponTip"
	tip.position = Vector3(0.0, 1.05, -0.20)
	weapon_socket.add_child(tip)

	var bell_light := OmniLight3D.new()
	bell_light.name = "HelperEmberLight"
	bell_light.position = Vector3(0.0, 0.25, -0.25)
	bell_light.light_color = Color(1.0, 0.44, 0.12)
	bell_light.light_energy = 1.15
	bell_light.omni_range = 4.2
	bell_light.omni_attenuation = 1.4
	torso.add_child(bell_light)

	body_pivot.set_meta("using_glb_body", glb_ok)


static func build_shackle_chains_rig() -> Node3D:
	var rig := Node3D.new()
	rig.name = "ShackleChainsRig"

	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.16, 0.15, 0.18)
	iron_mat.metallic = 0.90
	iron_mat.roughness = 0.42

	var rune_mat := StandardMaterial3D.new()
	rune_mat.albedo_color = Color(1.0, 0.30, 0.12)
	rune_mat.emission_enabled = true
	rune_mat.emission = Color(1.0, 0.24, 0.08)
	rune_mat.emission_energy_multiplier = 3.6
	rune_mat.roughness = 0.22

	# Flanking gothic iron shackle pillars around Saint Nicholas at (0, 0, -16.2)
	var anchors: Array[Vector3] = [
		Vector3(-2.85, 0.0, -0.75),
		Vector3(2.85, 0.0, -0.75),
		Vector3(-1.45, 0.0, -2.05),
		Vector3(1.45, 0.0, -2.05),
	]
	for i in range(2):
		var stake_wrap := Node3D.new()
		stake_wrap.name = "ShacklePillar_%d" % i
		stake_wrap.position = anchors[i]
		rig.add_child(stake_wrap)
		if not _mount_glb(SHACKLE_PILLAR_PATH, stake_wrap, "StakeMesh", Vector3.ZERO, 0.0, 1.0):
			var post := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.16
			cyl.bottom_radius = 0.26
			cyl.height = 2.8
			post.mesh = cyl
			post.position = Vector3(0.0, 1.4, 0.0)
			post.material_override = iron_mat
			stake_wrap.add_child(post)

	# 4 heavy taut runic iron chain spans stretching cleanly to Nicholas's wrists & shoulders
	var targets: Array[Vector3] = [
		Vector3(-1.12, 1.38, 0.34),
		Vector3(1.12, 1.38, 0.34),
		Vector3(-0.72, 2.08, 0.08),
		Vector3(0.72, 2.08, 0.08),
	]
	for i in range(4):
		var from_pt := anchors[i] + Vector3(0.0, 1.92 if i < 2 else 1.55, 0.0)
		var to_pt := targets[i]
		var span := to_pt - from_pt
		var span_len := maxf(0.2, span.length())
		var mid := (from_pt + to_pt) * 0.5

		var chain_holder := Node3D.new()
		chain_holder.name = "ChainSpan_%d" % i
		chain_holder.position = mid
		chain_holder.look_at_from_position(mid, to_pt, Vector3.UP)
		chain_holder.set_meta("chain_span", true)
		rig.add_child(chain_holder)

		var links := maxi(6, int(round(span_len / 0.24)))
		for k in range(links):
			var t := (float(k) + 0.5) / float(links) - 0.5
			var link := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.072
			tm.outer_radius = 0.135
			tm.rings = 10
			tm.ring_segments = 6
			link.mesh = tm
			link.position = Vector3(0.0, 0.0, t * span_len)
			link.rotation_degrees = Vector3(0.0, 90.0 if (k % 2 == 0) else 0.0, 90.0 if (k % 2 == 1) else 0.0)
			link.material_override = rune_mat if (k % 3 == 1) else iron_mat
			link.set_meta("chain_link", true)
			chain_holder.add_child(link)

	# Glowing wrist/collar rune rings
	var glow_ring := MeshInstance3D.new()
	glow_ring.name = "BindingLightAnchor"
	var l := OmniLight3D.new()
	l.name = "ShackleGlow"
	l.position = Vector3(0.0, 1.85, 0.35)
	l.light_color = Color(1.0, 0.28, 0.12)
	l.light_energy = 2.6
	l.omni_range = 7.0
	glow_ring.add_child(l)
	glow_ring.set_meta("chain_span", true)
	rig.add_child(glow_ring)

	return rig


static func set_enrage_visuals(visual_root: Node3D, enraged: bool) -> void:
	if visual_root == null:
		return
	var aura := visual_root.find_child("KrampusAuraLight", true, false) as OmniLight3D
	if aura != null:
		aura.light_color = Color(1.0, 0.14, 0.04) if enraged else Color(1.0, 0.30, 0.10)
		aura.light_energy = 5.4 if enraged else 2.6
		aura.omni_range = 12.5 if enraged else 9.5
	for mi in visual_root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.get_meta("krampus_role", "") == "ember_glow" and m.material_override is StandardMaterial3D:
			var sm := m.material_override as StandardMaterial3D
			sm.emission_energy_multiplier = 9.0 if enraged else 4.5


static func set_helper_vanguard(visual_root: Node3D, active: bool) -> void:
	if visual_root == null:
		return
	var light := visual_root.find_child("HelperEmberLight", true, false) as OmniLight3D
	if light != null:
		light.light_color = Color(1.0, 0.24, 0.06) if active else Color(1.0, 0.44, 0.12)
		light.light_energy = 2.5 if active else 1.15


static func _mount_glb(path: String, parent: Node3D, node_name: String, offset: Vector3, yaw_deg: float, uniform_scale: float) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return false
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return false
	_clear_owner_recursive(inst)
	inst.name = node_name
	inst.position = offset
	inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	inst.scale = Vector3.ONE * uniform_scale
	parent.add_child(inst)
	return true


static func _clear_owner_recursive(node: Node) -> void:
	node.owner = null
	for child in node.get_children():
		_clear_owner_recursive(child)


static func _build_krampus_fallback(torso: Node3D, head: Node3D, r_arm: Node3D, l_arm: Node3D) -> void:
	var fur_mat := StandardMaterial3D.new()
	fur_mat.albedo_color = Color(0.11, 0.09, 0.10)
	fur_mat.roughness = 0.88
	var horn_mat := StandardMaterial3D.new()
	horn_mat.albedo_color = Color(0.24, 0.18, 0.14)
	horn_mat.roughness = 0.56

	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.72
	cap.height = 2.2
	body.mesh = cap
	body.material_override = fur_mat
	torso.add_child(body)

	var skull := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.36
	sm.height = 0.72
	skull.mesh = sm
	skull.material_override = fur_mat
	head.add_child(skull)

	for side: float in [-1.0, 1.0]:
		var horn := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.02
		cone.bottom_radius = 0.11
		cone.height = 1.05
		horn.mesh = cone
		horn.position = Vector3(side * 0.32, 0.45, 0.12)
		horn.rotation_degrees = Vector3(-34.0, 0.0, side * -28.0)
		horn.material_override = horn_mat
		head.add_child(horn)

		var arm := MeshInstance3D.new()
		var ac := CapsuleMesh.new()
		ac.radius = 0.19
		ac.height = 1.35
		arm.mesh = ac
		arm.position = Vector3(0.0, -0.45, 0.0)
		arm.material_override = fur_mat
		(r_arm if side > 0.0 else l_arm).add_child(arm)


static func _build_helper_fallback(torso: Node3D, head: Node3D, r_arm: Node3D, l_arm: Node3D) -> void:
	var pelt := StandardMaterial3D.new()
	pelt.albedo_color = Color(0.18, 0.13, 0.11)
	pelt.roughness = 0.9
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 0.9
	body.mesh = cap
	body.material_override = pelt
	torso.add_child(body)

	var mask := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.30, 0.36, 0.24)
	mask.mesh = bm
	mask.material_override = pelt
	head.add_child(mask)

	for arm_node: Node3D in [r_arm, l_arm]:
		var a := MeshInstance3D.new()
		var ac := CapsuleMesh.new()
		ac.radius = 0.09
		ac.height = 0.56
		a.mesh = ac
		a.position = Vector3(0.0, -0.22, 0.0)
		a.material_override = pelt
		arm_node.add_child(a)


static func _build_weapon_fallback(socket: Node3D, length: float, col: Color, glow: Color) -> void:
	var shaft := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.04
	cyl.bottom_radius = 0.032
	cyl.height = length
	shaft.mesh = cyl
	shaft.position = Vector3(0.0, length * 0.35, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = glow
	mat.emission_energy_multiplier = 0.6
	shaft.material_override = mat
	socket.add_child(shaft)
