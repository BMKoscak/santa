class_name SantaSculptor
extends RefCounted

## Red-robed Saint Nicholas: folded coat, strand-fur mantle and trim, a 420-lock
## severable beard, candle-lit antlers, coal sack and a candy-cane war crook.
## Pivot names and rest positions match what santa_boss.gd animates.

const BEARD_LOCKS := 420
const FLUTE_AMP := 0.05
const FLUTE_FREQ := 13


static func build(body: Node3D) -> void:
	var MF := ModelFactory
	var cloth := MF._make_pbr_mat(MF.TEX_VELVET_COAT, Color(0.96, 0.88, 0.88), Vector3(2.8, 1.4, 1.0), 0.95, 1.0, 1.0, 0.35, 0.0, true)
	cloth.roughness = 0.92
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lining := MF._make_mat(Color(0.05, 0.012, 0.015), 0.0, 0.95)
	var leather := MF._make_mat(Color(0.035, 0.028, 0.026), 0.0, 0.42, Color.BLACK, 0.0, false, false, 0.2)
	var gold := MF._make_mat(Color(0.72, 0.48, 0.16), 0.9, 0.34)
	var fur := HairBuilder.make_material(Color(0.40, 0.40, 0.44), Color(0.92, 0.92, 0.94), 0.02)
	var pelt := HairBuilder.make_material(Color(0.10, 0.095, 0.11), Color(0.60, 0.61, 0.66), 0.035)
	var frost_steel := MF._make_pbr_mat(MF.TEX_STEEL, Color(0.34, 0.41, 0.51), Vector3(1.5, 1.5, 1.0), 1.1, 0.96, 0.27, 0.50, 0.18)
	var dark_steel := MF._make_pbr_mat(MF.TEX_STEEL, Color(0.085, 0.11, 0.16), Vector3(1.5, 1.5, 1.0), 1.1, 0.90, 0.36, 0.34, 0.08)
	var cape_cloth := MF._make_pbr_mat(MF.TEX_CLOAK, Color(0.12, 0.15, 0.20), Vector3(2.0, 2.0, 1.0), 1.0, 0.12, 0.82, 0.22)
	cape_cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var under_fur := MF._make_mat(Color(0.36, 0.36, 0.39), 0.0, 1.0)
	var under_pelt := MF._make_mat(Color(0.12, 0.115, 0.13), 0.0, 1.0)
	var hair_mats: Array[ShaderMaterial] = [fur, pelt]

	# --- Boots -----------------------------------------------------------------
	var boot_prof: Array[Vector2] = [Vector2(0.24, 0.0), Vector2(0.25, 0.12), Vector2(0.21, 0.4), Vector2(0.24, 0.9)]
	var toe := SphereMesh.new()
	toe.radius = 0.2
	toe.height = 0.3
	for side: float in [-1.0, 1.0]:
		var sfx := "L" if side < 0.0 else "R"
		MF._add_mesh(body, "Boot_" + sfx, MF._build_lathe_mesh(boot_prof, 24), Vector3(side * 0.40, 0.0, -0.05), Vector3.ZERO, leather)
		MF._add_mesh(body, "BootToe_" + sfx, toe, Vector3(side * 0.40, 0.12, -0.28), Vector3.ZERO, leather, "", Vector3(1.0, 0.85, 1.5))

	# --- Long coat skirt (hides the static legs, so walking reads as a glide) ----
	var skirt: Array[Vector2] = [
		Vector2(1.16, 0.20), Vector2(1.08, 0.50), Vector2(0.97, 0.95), Vector2(0.86, 1.40), Vector2(0.80, 1.78), Vector2(0.80, 1.98),
	]
	var sq := Vector2(1.06, 0.86)
	MF._add_mesh(body, "CoatSkirt", MF._build_lathe_mesh(skirt, 104, false, false, 6.0, 4.0, sq, FLUTE_AMP, FLUTE_FREQ), Vector3.ZERO, Vector3.ZERO, cloth, "robe")
	var lin: Array[Vector2] = [Vector2(1.10, 0.24), Vector2(0.92, 0.95), Vector2(0.76, 1.78)]
	MF._add_mesh(body, "CoatLining", MF._build_lathe_mesh(lin, 52, true, false, 1.0, 1.0, sq, FLUTE_AMP, FLUTE_FREQ), Vector3.ZERO, Vector3.ZERO, lining)
	for band: Array in [[0.50, 0.035], [0.62, 0.018], [0.80, 0.018]]:
		var by: float = band[0]
		var bh: float = band[1]
		var br := _profile_radius(skirt, by) + 0.012
		var bp: Array[Vector2] = [Vector2(br + bh * 0.24, by - bh), Vector2(br + 0.01, by), Vector2(br - bh * 0.24, by + bh)]
		MF._add_mesh(body, "GoldBand_%d" % int(by * 100.0), MF._build_lathe_mesh(bp, 104, false, false, 1.0, 1.0, sq, FLUTE_AMP, FLUTE_FREQ), Vector3.ZERO, Vector3.ZERO, gold)
	# Embroidered diamonds between the bands
	var gem := MF._build_crystal_shard_mesh(0.10, 0.032, 4, 2)
	for i in range(FLUTE_FREQ * 2):
		var th := float(i) / float(FLUTE_FREQ * 2) * TAU
		var r := (_profile_radius(skirt, 0.70) + 0.012) * (1.0 + FLUTE_AMP * cos(th * FLUTE_FREQ))
		MF._add_mesh(body, "Embroidery_%d" % i, gem, Vector3(sin(th) * r * sq.x, 0.66, cos(th) * r * sq.y), Vector3(0.0, rad_to_deg(th), 0.0), gold)
	var hem: Array[Vector2] = [Vector2(1.10, 0.10), Vector2(1.22, 0.14), Vector2(1.24, 0.26), Vector2(1.14, 0.36)]
	MF._add_mesh(body, "HemBase", MF._build_lathe_mesh(hem, 72, false, false, 1.0, 1.0, sq, FLUTE_AMP, FLUTE_FREQ), Vector3.ZERO, Vector3.ZERO, under_fur)
	HairBuilder.fur_on_lathe(body, "HemFur", hem, sq, 7000, 0.12, 0.012, fur, 0.5, 0.9, FLUTE_AMP, FLUTE_FREQ, 11)

	# Twin fur strips framing the front opening, over a dark gap
	for side: float in [-1.0, 1.0]:
		var strip: Array[Vector3] = []
		for i in range(9):
			var y := lerpf(0.26, 1.92, float(i) / 8.0)
			var x := side * lerpf(0.24, 0.07, float(i) / 8.0)
			var rz := _profile_radius(skirt, y) * sq.y * (1.0 + FLUTE_AMP * 0.4)
			strip.append(Vector3(x, y, -rz - 0.01))
		MF._add_mesh(body, "FrontTrim_%d" % int(side), MF._build_tube_along_curve(strip, MF._linear_radii(0.075, 0.065, 8), 8), Vector3.ZERO, Vector3.ZERO, under_fur)
		HairBuilder.fur_on_path(body, "FrontTrimFur_%d" % int(side), strip, 0.055, 2000, 0.09, 0.011, fur, 0.6, 21 + int(side))

	# --- Torso -----------------------------------------------------------------
	var torso := Node3D.new()
	torso.name = "TorsoPivot"
	torso.position = Vector3(0.0, 1.72, 0.0)
	torso.rotation_degrees = Vector3(4.5, 0.0, 0.0)
	body.add_child(torso)
	var coat: Array[Vector2] = [
		Vector2(0.76, -0.16), Vector2(0.80, 0.04), Vector2(0.89, 0.30), Vector2(0.94, 0.62),
		Vector2(0.93, 0.95), Vector2(0.80, 1.28), Vector2(0.45, 1.50),
	]
	var tsq := Vector2(1.08, 0.86)
	MF._add_mesh(torso, "CoatTorso", MF._build_lathe_mesh(coat, 56, true, true, 5.0, 4.0, tsq, 0.012, 9), Vector3.ZERO, Vector3.ZERO, cloth, "robe")
	var belt: Array[Vector2] = [Vector2(0.83, 0.0), Vector2(0.89, 0.02), Vector2(0.92, 0.12), Vector2(0.93, 0.22), Vector2(0.88, 0.24)]
	MF._add_mesh(torso, "Belt", MF._build_lathe_mesh(belt, 56, false, false, 3.0, 1.0, tsq), Vector3.ZERO, Vector3.ZERO, leather)
	var bz := -0.93 * tsq.y - 0.01
	for bar: Array in [[Vector3(0, 0.25, bz), Vector3(0.40, 0.05, 0.05)], [Vector3(0, -0.01, bz + 0.03), Vector3(0.40, 0.05, 0.05)], [Vector3(-0.18, 0.12, bz), Vector3(0.05, 0.30, 0.05)], [Vector3(0.18, 0.12, bz), Vector3(0.05, 0.30, 0.05)], [Vector3(0.04, 0.12, bz - 0.01), Vector3(0.24, 0.035, 0.04)]]:
		var bm := BoxMesh.new()
		bm.size = bar[1]
		MF._add_mesh(torso, "Buckle", bm, bar[0], Vector3(6.0, 0.0, 0.0), gold)

	# Massive wolf-pelt mantle
	var mantle: Array[Vector2] = [
		Vector2(1.02, 0.84), Vector2(1.20, 0.96), Vector2(1.24, 1.12), Vector2(1.10, 1.32), Vector2(0.80, 1.46), Vector2(0.36, 1.52),
	]
	var msq := Vector2(1.27, 0.76)
	var pelt_root := Node3D.new()
	pelt_root.name = "MantleRoot"
	pelt_root.position = Vector3(0.0, 0.0, 0.10)
	torso.add_child(pelt_root)
	MF._add_mesh(pelt_root, "MantleBase", MF._build_lathe_mesh(mantle, 48, true, true, 1.0, 1.0, msq, 0.04, 11), Vector3.ZERO, Vector3.ZERO, under_pelt)
	HairBuilder.fur_on_lathe(pelt_root, "MantleFur", mantle, msq, 20000, 0.24, 0.015, pelt, 1.05, 0.60, 0.04, 11, 31)
	var cape_root := Node3D.new()
	cape_root.name = "WarlordCapeRoot"
	cape_root.position = Vector3(0.0, 0.82, 0.48)
	torso.add_child(cape_root)
	var cape_mesh := MF._build_draped_cloak_mesh(28, 20, 0.94, 1.34, 1.62, 0.20, 0.042, 5.2, 0.16, 17, 0.11)
	MF._add_mesh(cape_root, "WarlordCape", cape_mesh, Vector3.ZERO, Vector3.ZERO, cape_cloth)
	var cape_hem := [Vector3(-0.65, -1.48, 0.35), Vector3(-0.34, -1.56, 0.37), Vector3(0.0, -1.52, 0.39), Vector3(0.34, -1.56, 0.37), Vector3(0.65, -1.48, 0.35)] as Array[Vector3]
	HairBuilder.fur_on_path(cape_root, "WarlordCapeHemFur", cape_hem, 0.052, 1800, 0.095, 0.010, pelt, 0.75, 43)

	# --- Coal sack on the back ---------------------------------------------------
	var sock := Node3D.new()
	sock.name = "FurnaceMantleSocket"
	sock.position = Vector3(0.0, 0.96, 0.82)
	torso.add_child(sock)
	var burlap := MF._make_pbr_mat(MF.TEX_BURLAP, Color(0.92, 0.88, 0.84), Vector3(2.6, 2.2, 1.0), 1.35, 0.0, 1.0, 0.12)
	var sack: Array[Vector2] = [
		Vector2(0.10, -1.18), Vector2(0.50, -1.10), Vector2(0.74, -0.76), Vector2(0.76, -0.34), Vector2(0.56, 0.10),
		Vector2(0.27, 0.34), Vector2(0.22, 0.42), Vector2(0.36, 0.60),
	]
	MF._add_mesh(sock, "CoalSack", MF._build_lathe_mesh(_smooth(sack), 64, true, false, 3.0, 3.0, Vector2(1.05, 0.86), 0.035, 8), Vector3(0.12, 0.02, 0.22), Vector3(-10.0, 0.0, -9.0), burlap)
	var rope: Array[Vector2] = [Vector2(0.25, 0.32), Vector2(0.29, 0.37), Vector2(0.25, 0.42)]
	MF._add_mesh(sock, "SackRope", MF._build_lathe_mesh(rope, 24, false, false), Vector3(0.12, 0.02, 0.22), Vector3(-10.0, 0.0, -9.0), gold)
	var ember := MF._make_mat(Color(0.28, 0.70, 1.0), 0.0, 0.4, Color(0.28, 0.70, 1.0), 2.0)
	var char_mat := MF._make_mat(Color(0.03, 0.028, 0.03), 0.0, 0.85)
	for i in range(9): # lumps of coal, a few still lit from inside
		var a := float(i) * 2.4
		var r := 0.055 * sqrt(float(i)) * 1.15
		var lit := i % 4 == 1
		MF._add_mesh(sock, "SackCoals", WorldAssets.build_boulder_mesh(40 + i), Vector3(0.20 + cos(a) * r, 0.44 + 0.03 * float(i % 3), 0.12 + sin(a) * r),
			Vector3(i * 40.0, i * 70.0, 0.0), ember if lit else char_mat, "furnace" if lit else "", Vector3.ONE * (0.10 if lit else 0.17))

	_build_head(torso, cloth, leather, gold, fur, under_fur, hair_mats)

	# --- Arms --------------------------------------------------------------------
	for side: float in [1.0, -1.0]:
		var arm := Node3D.new()
		arm.name = "RightArmPivot" if side > 0.0 else "LeftArmPivot"
		arm.position = Vector3(side * 1.06, 1.22, 0.0)
		torso.add_child(arm)
		var pauldron_pos := Vector3(-side * 0.14, 0.06, 0.02)
		MF._add_mesh(arm, "FrostforgedPauldron", MF._build_cathedral_pauldron_mesh(0.57, 0.49, 0.40), pauldron_pos, Vector3(0.0, 0.0, side * 0.06), frost_steel)
		for lame in range(3):
			var inset := float(lame) * 0.055
			var lame_mesh := MF._build_fluted_pauldron_mesh(0.48 - inset, 0.41 - inset, 0.15, 7)
			MF._add_mesh(arm, "PauldronLame_%d" % lame, lame_mesh, pauldron_pos + Vector3(0.0, -0.15 - float(lame) * 0.11, 0.025), Vector3(0.0, 0.0, side * 0.10), dark_steel if lame == 2 else frost_steel)
		var sleeve: Array[Vector3] = [
			Vector3(-side * 0.10, 0.08, 0.0), Vector3(side * 0.12, -0.24, 0.02), Vector3(side * 0.20, -0.62, 0.02),
			Vector3(side * 0.20, -0.90, -0.13), Vector3(side * 0.19, -1.08, -0.28),
		]
		var radii: Array[float] = [0.36, 0.37, 0.33, 0.29, 0.25]
		MF._add_mesh(arm, "Sleeve", MF._build_tube_along_curve(sleeve, radii, 26, 0.045, 2.6, 3.0, 3.0), Vector3.ZERO, Vector3.ZERO, cloth, "robe")
		var cuff: Array[Vector3] = [Vector3(side * 0.195, -1.00, -0.215), Vector3(side * 0.19, -1.15, -0.34)]
		MF._add_mesh(arm, "CuffBase", MF._build_tube_along_curve(cuff, [0.27, 0.25] as Array[float], 20), Vector3.ZERO, Vector3.ZERO, under_fur)
		HairBuilder.fur_on_path(arm, "CuffFur", cuff, 0.25, 2400, 0.12, 0.012, fur, 0.35, 41 + int(side))
		var palm := SphereMesh.new()
		palm.radius = 0.20
		palm.height = 0.40
		MF._add_mesh(arm, "Glove", palm, Vector3(side * 0.20, -1.25, -0.42), Vector3(40.0, 0.0, 0.0), leather, "", Vector3(0.95, 1.1, 0.85))
		for f in range(4):
			var fz := -0.30 - float(f) * 0.085
			var fy := -1.16 - float(f) * 0.075
			var fp: Array[Vector3] = [
				Vector3(side * 0.34, fy, fz), Vector3(side * 0.36, fy - 0.08, fz - 0.12),
				Vector3(side * 0.20, fy - 0.12, fz - 0.19), Vector3(side * 0.08, fy - 0.06, fz - 0.14),
			]
			MF._add_mesh(arm, "Finger_%d" % f, MF._build_tube_along_curve(fp, MF._linear_radii(0.062, 0.050, 3), 10), Vector3.ZERO, Vector3.ZERO, leather)
		if side > 0.0:
			var ws := Node3D.new()
			ws.name = "WeaponSocket"
			ws.position = Vector3(0.20, -1.24, -0.44)
			ws.rotation_degrees = Vector3(-42.0, 0.0, 0.0)
			arm.add_child(ws)

	body.set_meta("hair_mats", hair_mats)
	body.set_meta("under_mats", [under_fur, under_pelt])


static func _build_head(torso: Node3D, cloth: StandardMaterial3D, _leather: StandardMaterial3D, gold: StandardMaterial3D, fur: ShaderMaterial, under_fur: StandardMaterial3D, hair_mats: Array[ShaderMaterial]) -> void:
	var MF := ModelFactory
	var head := Node3D.new()
	head.name = "HeadPivot"
	head.position = Vector3(0.0, 1.62, -0.50)
	head.rotation_degrees = Vector3(3.0, 0.0, 0.0)
	torso.add_child(head)

	var skin := MF._make_mat(Color(0.50, 0.255, 0.205), 0.0, 0.58, Color.BLACK, 0.0, false, false, 0.25)
	skin.subsurf_scatter_enabled = true
	skin.subsurf_scatter_strength = 0.25
	MF._add_mesh(head, "Face", _face_mesh(), Vector3(0.0, 0.18, 0.0), Vector3.ZERO, skin)

	var eye := MF._make_mat(Color(0.58, 0.94, 1.0), 0.1, 0.15, Color(0.58, 0.94, 1.0), 2.8)
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.036
	eye_mesh.height = 0.072
	for side: float in [-1.0, 1.0]:
		MF._add_mesh(head, "Eye_" + ("L" if side < 0.0 else "R"), eye_mesh, Vector3(side * 0.115, 0.225, -0.272), Vector3.ZERO, eye, "eye", Vector3(1.25, 0.72, 0.8))

	# --- Beard: solid under-form plus 420 individually severable locks -------------
	var beard_mat := ShaderMaterial.new()
	beard_mat.shader = preload("res://shaders/beard_strand.gdshader")
	beard_mat.set_shader_parameter("root_color", Color(0.42, 0.41, 0.42))
	beard_mat.set_shader_parameter("tip_color", Color(0.95, 0.94, 0.92))
	beard_mat.set_shader_parameter("sway_strength", 0.006)
	hair_mats.append(beard_mat)
	var ub: Array[Vector2] = [Vector2(0.03, -1.02), Vector2(0.15, -0.72), Vector2(0.27, -0.34), Vector2(0.32, 0.0), Vector2(0.22, 0.05)]
	MF._add_mesh(head, "BeardUnderform", MF._build_lathe_mesh(ub, 24, true, true, 1.0, 1.0, Vector2(1.05, 0.55)), Vector3(0.0, 0.0, -0.17), Vector3(10.0, 0.0, 0.0), under_fur)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2412
	var locks: Array[Transform3D] = []
	for i in range(BEARD_LOCKS):
		var u := rng.randf_range(-1.0, 1.0)
		var row := rng.randf()
		var ang := u * 1.45
		var pos := Vector3(sin(ang) * 0.30, lerpf(lerpf(0.02, 0.17, absf(u)), -0.62, row * row) - absf(u) * 0.05 * (1.0 - row), -cos(ang) * 0.24 - 0.10 - row * 0.09)
		pos.x *= 1.0 - row * 0.45
		var n := Vector3(sin(ang), 0.1, -cos(ang)).normalized()
		var flow := Vector3(sin(ang) * 0.22 * (1.0 - row) + rng.randf_range(-0.10, 0.10), -1.0, -0.12 - 0.12 * (1.0 - row) + rng.randf_range(-0.07, 0.07))
		var l := lerpf(1.02, 0.66, absf(u)) * rng.randf_range(0.72, 1.12) * lerpf(1.0, 0.75, row)
		locks.append(Transform3D(HairBuilder.strand_basis(flow, n, rng.randf_range(0.045, 0.085), l), pos))
	var beard := HairBuilder.commit(head, "BeardMultiMesh", locks, HairBuilder.strand_mesh(7, 0.10), beard_mat, true, rng)
	beard.set_meta("rest_xforms", locks)
	beard.set_meta("severed", {})

	# Moustache, brows and side whiskers
	var brush: Array[Transform3D] = []
	for i in range(260):
		var side := -1.0 if i % 2 == 0 else 1.0
		var t := rng.randf()
		var pos := Vector3(side * lerpf(-0.015, 0.16, t), 0.095 - t * 0.02 + rng.randf_range(-0.03, 0.02), -0.375 + t * 0.045)
		var flow := Vector3(side * 0.85, -0.55 - t * 0.4 + rng.randf_range(-0.15, 0.15), -0.22 + rng.randf_range(-0.15, 0.15))
		brush.append(Transform3D(HairBuilder.strand_basis(flow, Vector3(0, 0.2, -1), 0.030, rng.randf_range(0.20, 0.36)), pos))
	for i in range(170):
		var side := -1.0 if i % 2 == 0 else 1.0
		var t := rng.randf()
		var pos := Vector3(side * lerpf(0.045, 0.21, t), 0.292 + t * 0.035 + rng.randf_range(-0.014, 0.014), -0.315 + t * 0.085)
		var flow := Vector3(side * 0.9, 0.30 - t * 0.25 + rng.randf_range(-0.2, 0.2), -0.55)
		brush.append(Transform3D(HairBuilder.strand_basis(flow, Vector3(0, 0.6, -1), 0.018, rng.randf_range(0.09, 0.17)), pos))
	for i in range(320):
		var side := -1.0 if i % 2 == 0 else 1.0
		var pos := Vector3(side * rng.randf_range(0.24, 0.29), rng.randf_range(-0.05, 0.36), rng.randf_range(-0.14, 0.12))
		brush.append(Transform3D(HairBuilder.strand_basis(Vector3(side * 0.35, -1.0, rng.randf_range(-0.3, 0.2)), Vector3(side, 0.1, -0.2), 0.045, rng.randf_range(0.25, 0.5)), pos))
	# Long hair over the nape
	for i in range(520):
		var a := rng.randf_range(-1.5, 1.5)
		var pos := Vector3(sin(a) * 0.29, rng.randf_range(-0.08, 0.40), cos(a) * 0.29)
		brush.append(Transform3D(HairBuilder.strand_basis(Vector3(sin(a) * 0.3 + rng.randf_range(-0.1, 0.1), -1.0, cos(a) * 0.35), Vector3(sin(a), 0.1, cos(a)), 0.05, rng.randf_range(0.35, 0.6)), pos))
	HairBuilder.commit(head, "FacialHair", brush, HairBuilder.strand_mesh(4, 0.16), beard_mat, false, rng)

	# --- Hat ---------------------------------------------------------------------
	var hat_pts := MF._build_curve_pts(Vector3(0, 0.34, 0.02), Vector3(0.0, 0.78, 0.04), Vector3(0.16, 1.02, 0.18), Vector3(0.52, 0.62, 0.34), 16)
	var hat_r: Array[float] = []
	for i in range(hat_pts.size()):
		hat_r.append(lerpf(0.315, 0.05, pow(float(i) / float(hat_pts.size() - 1), 0.85)))
	MF._add_mesh(head, "Hat", MF._build_tube_along_curve(hat_pts, hat_r, 26, 0.05, 1.5, 3.0, 3.0), Vector3.ZERO, Vector3.ZERO, cloth, "robe")
	var brim: Array[Vector2] = [Vector2(0.30, 0.36), Vector2(0.36, 0.39), Vector2(0.37, 0.47), Vector2(0.31, 0.53)]
	MF._add_mesh(head, "BrimBase", MF._build_lathe_mesh(brim, 32, false, false), Vector3.ZERO, Vector3(-5.0, 0.0, 0.0), under_fur)
	HairBuilder.fur_on_lathe(head, "BrimFur", brim, Vector2.ONE, 3600, 0.10, 0.010, fur, 0.35, 0.9, 0.0, 0, 51)
	var pom: Array[Vector2] = [Vector2(0.01, -0.09), Vector2(0.08, -0.04), Vector2(0.09, 0.03), Vector2(0.01, 0.09)]
	var pom_root := Node3D.new()
	pom_root.position = hat_pts[hat_pts.size() - 1]
	head.add_child(pom_root)
	HairBuilder.fur_on_lathe(pom_root, "PomFur", pom, Vector2.ONE, 900, 0.09, 0.010, fur, 0.1, 1.0, 0.0, 0, 52)

	# --- Antlers with a candle on every tine ----------------------------------------
	var crown := Node3D.new()
	crown.name = "CrownSocket"
	crown.position = Vector3(0.0, 0.39, 0.0)
	head.add_child(crown)
	var bone := MF._make_mat(Color(0.30, 0.37, 0.47), 0.64, 0.34, Color(0.12, 0.22, 0.36), 0.10, false, false, 0.36)
	var wax := MF._make_mat(Color(0.86, 0.80, 0.66), 0.0, 0.5, Color(0.9, 0.45, 0.12), 0.35)
	var flame := MF._make_mat(Color(1.0, 0.72, 0.30), 0.0, 1.0, Color(1.0, 0.55, 0.16), 5.0)
	var wax_mesh := CylinderMesh.new()
	wax_mesh.top_radius = 0.022
	wax_mesh.bottom_radius = 0.028
	wax_mesh.height = 0.15
	wax_mesh.radial_segments = 8
	var flame_prof: Array[Vector2] = [Vector2(0.004, 0.0), Vector2(0.021, 0.030), Vector2(0.016, 0.065), Vector2(0.002, 0.13)]
	var flame_mesh := MF._build_lathe_mesh(flame_prof, 8, false, false)
	for side: float in [-1.0, 1.0]:
		var sfx := "L" if side < 0.0 else "R"
		var beam := MF._build_curve_pts(Vector3(side * 0.24, 0.02, 0.02), Vector3(side * 0.66, 0.10, 0.10), Vector3(side * 0.92, 0.50, 0.02), Vector3(side * 0.70, 0.98, -0.12), 18)
		MF._add_mesh(crown, "Antler_" + sfx, MF._build_tube_along_curve(beam, MF._linear_radii(0.058, 0.016, 18, 0.006), 10), Vector3.ZERO, Vector3.ZERO, bone)
		var tips: Array[Vector3] = [beam[beam.size() - 1]]
		for tine: Array in [[5, Vector3(0.04, 0.42, -0.22)], [9, Vector3(0.26, 0.40, 0.02)], [13, Vector3(-0.20, 0.36, -0.14)]]:
			var a: Vector3 = beam[int(tine[0])]
			var e: Vector3 = tine[1]
			e.x *= side
			var tp := MF._build_curve_pts(a, a + Vector3(e.x * 0.7, e.y * 0.2, e.z * 0.7), a + Vector3(e.x, e.y * 0.6, e.z), a + e, 9)
			MF._add_mesh(crown, "Tine_" + sfx, MF._build_tube_along_curve(tp, MF._linear_radii(0.034, 0.012, 9), 8), Vector3.ZERO, Vector3.ZERO, bone)
			tips.append(tp[tp.size() - 1])
		for p in tips:
			MF._add_mesh(crown, "Candle", wax_mesh, p + Vector3(0, 0.06, 0), Vector3.ZERO, wax)
			var fl := MF._add_mesh(crown, "CandleFlame", flame_mesh, p + Vector3(0, 0.135, 0), Vector3.ZERO, flame)
			fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bell := SphereMesh.new()
	bell.radius = 0.055
	bell.height = 0.11
	MF._add_mesh(crown, "HatBell", bell, Vector3(0.0, 0.0, -0.36), Vector3.ZERO, gold)
	var glow := OmniLight3D.new()
	glow.name = "CandleCrownLight"
	glow.position = Vector3(0.0, 0.75, -0.35)
	glow.light_color = Color(1.0, 0.62, 0.28)
	glow.light_energy = 1.5
	glow.omni_range = 4.5
	crown.add_child(glow)


## Ellipsoid sculpted with gaussian bumps: brow, sockets, nose, cheeks. Faces -Z.
static func _face_mesh() -> ArrayMesh:
	var bumps: Array = [
		# centre direction, width, height
		[Vector3(0.0, 0.05, -1.0), 0.13, 0.055], [Vector3(0.0, -0.13, -1.0), 0.12, 0.105],
		[Vector3(0.13, -0.17, -1.0), 0.10, 0.045], [Vector3(-0.13, -0.17, -1.0), 0.10, 0.045],
		[Vector3(0.36, 0.40, -1.0), 0.20, 0.045], [Vector3(-0.36, 0.40, -1.0), 0.20, 0.045], [Vector3(0.0, 0.38, -1.0), 0.16, 0.035],
		[Vector3(0.42, 0.14, -1.0), 0.17, -0.050], [Vector3(-0.42, 0.14, -1.0), 0.17, -0.050],
		[Vector3(0.52, -0.20, -0.9), 0.22, 0.040], [Vector3(-0.52, -0.20, -0.9), 0.22, 0.040],
		[Vector3(0.30, -0.42, -1.0), 0.14, -0.022], [Vector3(-0.30, -0.42, -1.0), 0.14, -0.022],
	]
	var rings: Array = []
	var rows := 44
	var cols := 60
	for r in range(rows + 1):
		var phi := lerpf(-PI * 0.495, PI * 0.495, float(r) / float(rows))
		var ring: Array[Vector3] = []
		for c in range(cols):
			var th := float(c) / float(cols) * TAU
			var d := Vector3(sin(th) * cos(phi), sin(phi), cos(th) * cos(phi))
			var rad := 0.29
			for b: Array in bumps:
				var dist: float = d.distance_to((b[0] as Vector3).normalized())
				rad += float(b[2]) * exp(-pow(dist / float(b[1]), 2.0))
			# Weathered forehead creases
			if d.z < -0.4 and d.y > 0.42:
				rad += sin(d.y * 60.0 + d.x * d.x * 9.0) * 0.0035
			ring.append(Vector3(d.x * rad * 0.94, d.y * rad * 1.12, d.z * rad))
		rings.append(ring)
	return ModelFactory._build_loft_mesh(rings, true, true, true, 1.0, 1.0, true)


## Catmull-Rom resample so hand-written profiles do not show facets.
static func _smooth(p: Array[Vector2]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in range(p.size() - 1):
		for k in range(4):
			out.append(p[i].cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, p.size() - 1)], float(k) / 4.0))
	out.append(p[p.size() - 1])
	return out


static func _profile_radius(profile: Array[Vector2], y: float) -> float:
	for i in range(profile.size() - 1):
		if y >= profile[i].y and y <= profile[i + 1].y:
			return lerpf(profile[i].x, profile[i + 1].x, inverse_lerp(profile[i].y, profile[i + 1].y, y))
	return profile[profile.size() - 1].x


# ---------------------------------------------------------------------------
# Candy-cane war crook (same reach and WeaponTip as the old halberd)
# ---------------------------------------------------------------------------
static func build_crook() -> Node3D:
	var MF := ModelFactory
	var root := Node3D.new()
	root.name = "CinderfrostHalberd"
	var stripe := ShaderMaterial.new()
	stripe.shader = preload("res://shaders/candy_stripe.gdshader")
	stripe.set_shader_parameter("turns", 1.0)
	stripe.set_shader_parameter("pitch", 15.0)
	stripe.set_shader_parameter("snow_amount", 0.12)
	var iron := MF._make_pbr_mat(MF.TEX_STEEL, Color(0.30, 0.31, 0.35), Vector3(1.5, 6.0, 1.0), 1.2, 0.96, 0.8, 0.25)
	var gold := MF._make_mat(Color(0.72, 0.48, 0.16), 0.9, 0.34)
	var ice := ShaderMaterial.new()
	ice.shader = preload("res://shaders/war_ice.gdshader")
	var tip_ice := ice.duplicate() as ShaderMaterial
	tip_ice.set_shader_parameter("edge_on_u", 0.0)
	var core := MF._make_mat(Color(1.0, 0.6, 0.2), 0.1, 0.24, Color(1.0, 0.55, 0.2), 2.2)

	var path: Array[Vector3] = [Vector3(0, -0.88, 0), Vector3(0, 0.0, 0), Vector3(0, 0.9, 0), Vector3(0, 1.8, 0), Vector3(0, 2.55, 0)]
	for i in range(1, 15):
		var a := float(i) / 14.0 * PI * 1.18
		path.append(Vector3(0.0, 2.75 + sin(a) * 0.62, 0.50 - cos(a) * 0.50))
	var radii: Array[float] = []
	for i in range(path.size()):
		radii.append(0.078 if i < 5 else lerpf(0.082, 0.052, float(i - 5) / float(path.size() - 6)))
	var shaft := MeshInstance3D.new()
	shaft.name = "CandyShaft"
	shaft.mesh = MF._build_tube_along_curve(path, radii, 18)
	shaft.material_override = stripe
	root.add_child(shaft)

	MF._add_mesh(root, "PommelSpike", MF._build_crystal_shard_mesh(0.52, 0.10, 6, 4), Vector3(0.0, -0.82, 0.0), Vector3(180.0, 0.0, 0.0), iron)
	for y: float in [-0.5, 0.45, 1.9, 2.5]:
		var bp: Array[Vector2] = [Vector2(0.082, y - 0.06), Vector2(0.108, y), Vector2(0.082, y + 0.06)]
		MF._add_mesh(root, "Collar", MF._build_lathe_mesh(bp, 18, false, false), Vector3.ZERO, Vector3.ZERO, gold)
	MF._add_mesh(root, "FrostBlade", MF._build_crescent_axe_mesh(), Vector3(0.0, 2.30, 0.10), Vector3.ZERO, null, "ice_blade").material_override = ice
	MF._add_mesh(root, "SpearTip", MF._build_crystal_shard_mesh(0.62, 0.08, 6, 9), Vector3(0.0, 3.28, 0.42), Vector3(-14.0, 0.0, 0.0), null, "ice_blade").material_override = tip_ice

	# Lantern swinging from the hook
	var hook := path[path.size() - 1]
	var lantern := Node3D.new()
	lantern.name = "LanternPivot"
	lantern.position = hook + Vector3(0, -0.10, 0)
	root.add_child(lantern)
	var cap: Array[Vector2] = [Vector2(0.17, -0.04), Vector2(0.10, 0.04), Vector2(0.02, 0.10)]
	MF._add_mesh(lantern, "LanternCap", MF._build_lathe_mesh(cap, 6), Vector3.ZERO, Vector3.ZERO, iron)
	var foot: Array[Vector2] = [Vector2(0.13, -0.40), Vector2(0.16, -0.36)]
	MF._add_mesh(lantern, "LanternFoot", MF._build_lathe_mesh(foot, 6), Vector3.ZERO, Vector3.ZERO, iron)
	for i in range(6):
		var a := float(i) / 6.0 * TAU
		var bar := CylinderMesh.new()
		bar.top_radius = 0.011
		bar.bottom_radius = 0.011
		bar.height = 0.33
		bar.radial_segments = 5
		MF._add_mesh(lantern, "LanternBar", bar, Vector3(sin(a) * 0.14, -0.20, cos(a) * 0.14), Vector3.ZERO, iron)
	var coal: Array[Vector2] = [Vector2(0.03, -0.32), Vector2(0.09, -0.26), Vector2(0.07, -0.16), Vector2(0.01, -0.06)]
	MF._add_mesh(lantern, "LanternCore", MF._build_lathe_mesh(coal, 10), Vector3.ZERO, Vector3.ZERO, core, "maul")

	var tip := Marker3D.new()
	tip.name = "WeaponTip"
	tip.position = Vector3(0.0, 3.60, -0.22)
	root.add_child(tip)
	return root


# ---------------------------------------------------------------------------
# Beard severing
# ---------------------------------------------------------------------------
static func _beard_of(visual_root: Node) -> MultiMeshInstance3D:
	if visual_root == null:
		return null
	return visual_root.find_child("BeardMultiMesh", true, false) as MultiMeshInstance3D


## Cuts the `count` intact locks nearest to `world_pos`; returns how many were cut.
static func sever(visual_root: Node, world_pos: Vector3, count: int) -> int:
	var beard := _beard_of(visual_root)
	if beard == null:
		return 0
	var rest: Array[Transform3D] = beard.get_meta("rest_xforms")
	var severed: Dictionary = beard.get_meta("severed")
	var local := beard.global_transform.affine_inverse() * world_pos
	var order: Array = []
	for i in range(rest.size()):
		if not severed.has(i):
			order.append([rest[i].origin.distance_squared_to(local), i])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var n := mini(count, order.size())
	for k in range(n):
		var i: int = order[k][1]
		severed[i] = true
		var xf := rest[i]
		# Shorten along the lock (basis Y) and leave a blunt stub.
		xf.basis = Basis(xf.basis.x, xf.basis.y * (0.22 + 0.14 * float((i * 7) % 5) / 4.0), xf.basis.z * 0.3)
		beard.multimesh.set_instance_transform(i, xf)
	return n


static func severed_count(visual_root: Node) -> int:
	var beard := _beard_of(visual_root)
	return (beard.get_meta("severed") as Dictionary).size() if beard != null else 0


static func reset(visual_root: Node) -> void:
	var beard := _beard_of(visual_root)
	if beard == null:
		return
	var rest: Array[Transform3D] = beard.get_meta("rest_xforms")
	var severed: Dictionary = beard.get_meta("severed")
	for i in range(rest.size()):
		if severed.has(i):
			beard.multimesh.set_instance_transform(i, rest[i])
		var custom := beard.multimesh.get_instance_custom_data(i)
		beard.multimesh.set_instance_custom_data(i, Color(custom.r, 0.5, 0.5, 0.5))
	severed.clear()


## Phase look for strand materials and cloth. 1 = frost, 2 = coal, 3 = burning.
static func apply_phase(visual_root: Node, phase: int) -> void:
	var body := visual_root.find_child("BodyPivot", true, false)
	if body == null or not body.has_meta("hair_mats"):
		return
	var tip: float = [0.0, 0.45, 1.3][phase - 1]
	var charred: float = [0.0, 0.22, 0.80][phase - 1]
	for m: ShaderMaterial in body.get_meta("hair_mats"):
		m.set_shader_parameter("ember_tip", tip)
		m.set_shader_parameter("char_amount", charred)
	for m: StandardMaterial3D in body.get_meta("under_mats"):
		if not m.has_meta("base"):
			m.set_meta("base", m.albedo_color)
		m.albedo_color = (m.get_meta("base") as Color).lerp(Color(0.025, 0.018, 0.017), charred)
	var cane := visual_root.find_child("CandyShaft", true, false) as MeshInstance3D
	if cane != null:
		(cane.material_override as ShaderMaterial).set_shader_parameter("ember", [0.0, 0.25, 1.0][phase - 1])
