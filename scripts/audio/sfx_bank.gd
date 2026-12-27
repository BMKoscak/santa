class_name SfxBank
extends RefCounted

## Synthesizes and caches all 27 procedural combat, ambient, & boss SFX streams.

const MIX_RATE: int = 22050

const SFX_IDS: Array[String] = [
	"sword_swing",
	"sword_heavy",
	"sword_hit",
	"sword_hit_heavy",
	"parry_clang",
	"guard_block",
	"dodge_roll",
	"footstep_snow",
	"weapon_art",
	"flask_drink",
	"bonfire_kindle",
	"fog_traverse",
	"posture_break",
	"riposte_impact",
	"boss_footstep",
	"boss_swing",
	"boss_slam",
	"frost_cast",
	"ice_shatter",
	"coal_explode",
	"sleigh_bells",
	"santa_laugh",
	"phase_roar",
	"judgement_lightning",
	"pillar_crumble",
	"player_hurt",
	"boss_death",
]

var _bank: Dictionary = {}


func _init() -> void:
	build_all()


func build_all() -> void:
	_bank.clear()
	_put("sword_swing", _make_sword_swing)
	_put("sword_heavy", _make_sword_heavy)
	_put("sword_hit", _make_sword_hit)
	_put("sword_hit_heavy", _make_sword_hit_heavy)
	_put("parry_clang", _make_parry_clang)
	_put("guard_block", _make_guard_block)
	_put("dodge_roll", _make_dodge_roll)
	_put("footstep_snow", _make_footstep_snow)
	_put("weapon_art", _make_weapon_art)
	_put("flask_drink", _make_flask_drink)
	_put("bonfire_kindle", _make_bonfire_kindle)
	_put("fog_traverse", _make_fog_traverse)
	_put("posture_break", _make_posture_break)
	_put("riposte_impact", _make_riposte_impact)
	_put("boss_footstep", _make_boss_footstep)
	_put("boss_swing", _make_boss_swing)
	_put("boss_slam", _make_boss_slam)
	_put("frost_cast", _make_frost_cast)
	_put("ice_shatter", _make_ice_shatter)
	_put("coal_explode", _make_coal_explode)
	_put("sleigh_bells", _make_sleigh_bells)
	_put("santa_laugh", _make_santa_laugh)
	_put("phase_roar", _make_phase_roar)
	_put("judgement_lightning", _make_judgement_lightning)
	_put("pillar_crumble", _make_pillar_crumble)
	_put("player_hurt", _make_player_hurt)
	_put("boss_death", _make_boss_death)


## Recorded sound from assets/audio/sfx when present, otherwise the procedural one.
func _put(sfx_id: String, fallback: Callable) -> void:
	var path := "res://assets/audio/sfx/%s.ogg" % sfx_id
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path) as AudioStream
	_bank[sfx_id] = stream if stream != null else fallback.call()


func get_sfx(sfx_id: String) -> AudioStream:
	return _bank.get(sfx_id, null) as AudioStream


func has_sfx(sfx_id: String) -> bool:
	return _bank.has(sfx_id) and _bank[sfx_id] != null


func get_sfx_count() -> int:
	return _bank.size()


func get_sfx_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for s in SFX_IDS:
		out.append(s)
	return out


func _finalize(buf: PackedFloat32Array, peak: float = 0.88, drive: float = 1.25) -> AudioStreamWAV:
	ProceduralSynth.soft_clip(buf, drive)
	ProceduralSynth.normalize_buf(buf, peak)
	ProceduralSynth.fade_edges(buf, 0.002, 0.015, MIX_RATE)
	return ProceduralSynth.make_wav(buf, MIX_RATE, false)


func _make_sword_swing() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.28, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.0, 0.24, 2400.0, 520.0, 1.8, 0.95, 0.36, 101, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.03, 0.19, 4400.0, 1300.0, 3.2, 0.45, 0.30, 103, MIX_RATE)
	return _finalize(buf, 0.78, 1.2)


func _make_sword_heavy() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.46, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.0, 0.42, 1650.0, 220.0, 1.5, 1.0, 0.40, 202, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.04, 0.34, 3400.0, 720.0, 2.8, 0.46, 0.35, 205, MIX_RATE)
	ProceduralSynth.add_tone_sweep(buf, 0.02, 0.28, 150.0, 52.0, 0.34, 0.22, MIX_RATE)
	return _finalize(buf, 0.86, 1.35)


func _make_sword_hit() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.26, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.0, 0.18, 240.0, 68.0, 0.78, 0.14, 0.65, MIX_RATE)
	ProceduralSynth.add_metallic_ring(buf, 0.0, 0.22, 620.0, 0.42, 0.14, 0.85, MIX_RATE)
	ProceduralSynth.add_white_noise(buf, 0.0, 0.06, 0.52, 0.001, 48.0, 303, MIX_RATE)
	return _finalize(buf, 0.88, 1.55)


func _make_sword_hit_heavy() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.44, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.0, 0.34, 195.0, 46.0, 0.96, 0.26, 0.82, MIX_RATE)
	ProceduralSynth.add_metallic_ring(buf, 0.0, 0.38, 490.0, 0.56, 0.26, 1.0, MIX_RATE)
	ProceduralSynth.add_fm_bell(buf, 0.0, 0.28, 980.0, 2.41, 2.2, 0.24, 0.22, 0.09, MIX_RATE)
	ProceduralSynth.add_white_noise(buf, 0.0, 0.10, 0.60, 0.001, 34.0, 404, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.16, 0.42, MIX_RATE)
	return _finalize(buf, 0.92, 1.7)


## Signature Sekiro-grade parry clash: crisp spark crack + high harmonic steel ping + cathedral ring + sub boom!
func _make_parry_clang() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(1.15, MIX_RATE)
	# Sub-bass punch so parry lands physically
	ProceduralSynth.add_timpani(buf, 0.0, 0.32, 185.0, 44.0, 0.88, 0.24, 0.45, MIX_RATE)
	# Sharp steel spark transient
	ProceduralSynth.add_white_noise(buf, 0.0, 0.022, 0.95, 0.0005, 110.0, 505, MIX_RATE)
	# High crystalline harmonic ping (distinct Sekiro gleam!)
	ProceduralSynth.add_fm_bell(buf, 0.0, 0.88, 2380.0, 1.56, 2.9, 0.68, 0.62, 0.22, MIX_RATE)
	ProceduralSynth.add_fm_bell(buf, 0.004, 0.72, 3560.0, 2.13, 1.8, 0.38, 0.48, 0.16, MIX_RATE)
	# Rich resonant sword-blade ring
	ProceduralSynth.add_metallic_ring(buf, 0.0, 1.05, 790.0, 0.92, 0.82, 1.25, MIX_RATE)
	ProceduralSynth.add_metallic_ring(buf, 0.003, 0.95, 1215.0, 0.64, 0.68, 1.10, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.22, 0.56, MIX_RATE)
	return _finalize(buf, 0.96, 1.45)


func _make_guard_block() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.32, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.0, 0.24, 155.0, 54.0, 0.92, 0.18, 0.55, MIX_RATE)
	ProceduralSynth.add_metallic_ring(buf, 0.0, 0.26, 360.0, 0.52, 0.16, 0.55, MIX_RATE)
	ProceduralSynth.add_white_noise(buf, 0.0, 0.045, 0.42, 0.001, 60.0, 606, MIX_RATE)
	ProceduralSynth.lowpass_1pole(buf, 2200.0, MIX_RATE)
	return _finalize(buf, 0.88, 1.55)


func _make_dodge_roll() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.38, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.0, 0.28, 920.0, 380.0, 1.4, 0.72, 0.34, 707, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.06, 0.26, 2600.0, 1100.0, 2.2, 0.38, 0.42, 709, MIX_RATE)
	ProceduralSynth.add_white_noise(buf, 0.14, 0.12, 0.32, 0.015, 22.0, 711, MIX_RATE)
	return _finalize(buf, 0.72, 1.2)


func _make_footstep_snow() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.18, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.0, 0.12, 3400.0, 1450.0, 1.8, 0.80, 0.28, 808, MIX_RATE)
	ProceduralSynth.add_white_noise(buf, 0.01, 0.11, 0.46, 0.006, 34.0, 811, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.0, 0.08, 120.0, 58.0, 0.28, 0.06, 0.15, MIX_RATE)
	return _finalize(buf, 0.68, 1.15)


func _make_weapon_art() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.92, MIX_RATE)
	# Golden hearthfire roar + rising power chord + crescent slash
	ProceduralSynth.add_whoosh(buf, 0.0, 0.78, 320.0, 2600.0, 1.3, 0.92, 0.32, 909, MIX_RATE)
	ProceduralSynth.add_brass_note(buf, 0.0, 0.65, ProceduralSynth.note_to_hz(50), 0.62, 0.03, 0.32, 0.75, MIX_RATE)
	ProceduralSynth.add_brass_note(buf, 0.0, 0.65, ProceduralSynth.note_to_hz(57), 0.48, 0.04, 0.32, 0.70, MIX_RATE)
	ProceduralSynth.add_fm_bell(buf, 0.04, 0.78, ProceduralSynth.note_to_hz(74), 2.0, 1.6, 0.36, 0.55, 0.25, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.02, 0.42, 160.0, 42.0, 0.78, 0.32, 0.65, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.28, 0.58, MIX_RATE)
	return _finalize(buf, 0.94, 1.5)


func _make_flask_drink() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.86, MIX_RATE)
	# Warm crystalline chime arpeggio (D5 -> F#5 -> A5) + soft hearth exhale
	ProceduralSynth.add_fm_bell(buf, 0.00, 0.62, ProceduralSynth.note_to_hz(74), 2.0, 1.1, 0.42, 0.48, 0.2, MIX_RATE)
	ProceduralSynth.add_fm_bell(buf, 0.09, 0.62, ProceduralSynth.note_to_hz(78), 2.0, 1.0, 0.40, 0.50, 0.2, MIX_RATE)
	ProceduralSynth.add_fm_bell(buf, 0.18, 0.66, ProceduralSynth.note_to_hz(81), 2.0, 0.9, 0.44, 0.56, 0.25, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.08, 0.52, 700.0, 1900.0, 2.2, 0.28, 0.45, 1010, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.30, 0.60, MIX_RATE)
	return _finalize(buf, 0.84, 1.15)


func _make_bonfire_kindle() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(1.45, MIX_RATE)
	# Igniting ember surge + warm golden choir chord + chime
	ProceduralSynth.add_whoosh(buf, 0.0, 0.95, 180.0, 1900.0, 1.0, 0.82, 0.25, 1111, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.0, 0.55, 120.0, 42.0, 0.66, 0.45, 0.35, MIX_RATE)
	ProceduralSynth.add_organ_note(buf, 0.06, 1.25, ProceduralSynth.note_to_hz(50), 0.42, 0.16, 0.65, MIX_RATE)
	ProceduralSynth.add_organ_note(buf, 0.08, 1.22, ProceduralSynth.note_to_hz(57), 0.34, 0.18, 0.65, MIX_RATE)
	ProceduralSynth.add_organ_note(buf, 0.12, 1.18, ProceduralSynth.note_to_hz(62), 0.30, 0.20, 0.65, MIX_RATE)
	ProceduralSynth.add_fm_bell(buf, 0.10, 1.15, ProceduralSynth.note_to_hz(74), 2.76, 1.3, 0.38, 0.95, 0.35, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.34, 0.66, MIX_RATE)
	return _finalize(buf, 0.90, 1.25)


func _make_fog_traverse() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(1.35, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.0, 1.25, 280.0, 1250.0, 1.4, 0.78, 0.38, 1212, MIX_RATE)
	ProceduralSynth.add_choir_note(buf, 0.05, 1.20, ProceduralSynth.note_to_hz(50), "OO", 0.56, 0.25, 0.55, MIX_RATE)
	ProceduralSynth.add_choir_note(buf, 0.08, 1.15, ProceduralSynth.note_to_hz(57), "OO", 0.40, 0.28, 0.55, MIX_RATE)
	ProceduralSynth.add_tone_sweep(buf, 0.0, 1.1, 95.0, 52.0, 0.36, 0.95, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.38, 0.68, MIX_RATE)
	return _finalize(buf, 0.88, 1.2)


func _make_posture_break() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(1.05, MIX_RATE)
	# Dramatic iron shatter + dissonant brass stab + heavy sub drop
	ProceduralSynth.add_timpani(buf, 0.0, 0.65, 160.0, 32.0, 1.0, 0.52, 0.85, MIX_RATE)
	ProceduralSynth.add_brass_note(buf, 0.0, 0.85, ProceduralSynth.note_to_hz(38), 0.72, 0.015, 0.42, 0.95, MIX_RATE)
	ProceduralSynth.add_brass_note(buf, 0.0, 0.85, ProceduralSynth.note_to_hz(44), 0.52, 0.015, 0.42, 0.95, MIX_RATE)
	ProceduralSynth.add_metallic_ring(buf, 0.0, 0.82, 540.0, 0.74, 0.58, 1.2, MIX_RATE)
	ProceduralSynth.add_white_noise(buf, 0.0, 0.16, 0.72, 0.001, 24.0, 1313, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.28, 0.60, MIX_RATE)
	return _finalize(buf, 0.96, 1.7)


func _make_riposte_impact() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(1.30, MIX_RATE)
	# Massive cinematic critical boom + rising metallic shriek + booming cathedral bell
	ProceduralSynth.add_timpani(buf, 0.0, 0.85, 175.0, 28.0, 1.0, 0.68, 0.95, MIX_RATE)
	ProceduralSynth.add_tone_sweep(buf, 0.02, 0.48, 340.0, 1480.0, 0.36, 0.42, MIX_RATE)
	ProceduralSynth.add_fm_bell(buf, 0.0, 1.15, ProceduralSynth.note_to_hz(50), 2.76, 3.2, 0.68, 0.98, 0.34, MIX_RATE)
	ProceduralSynth.add_metallic_ring(buf, 0.0, 0.98, 690.0, 0.72, 0.68, 1.3, MIX_RATE)
	ProceduralSynth.add_white_noise(buf, 0.0, 0.18, 0.78, 0.001, 22.0, 1414, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.30, 0.64, MIX_RATE)
	return _finalize(buf, 0.98, 1.8)


func _make_boss_footstep() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.45, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.0, 0.38, 92.0, 31.0, 1.0, 0.30, 0.55, MIX_RATE)
	ProceduralSynth.add_metallic_ring(buf, 0.0, 0.24, 185.0, 0.28, 0.16, 0.45, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.0, 0.22, 650.0, 190.0, 1.2, 0.45, 0.18, 1515, MIX_RATE)
	ProceduralSynth.lowpass_1pole(buf, 1100.0, MIX_RATE)
	return _finalize(buf, 0.90, 1.55)


func _make_boss_swing() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.62, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.0, 0.56, 980.0, 145.0, 1.5, 1.0, 0.44, 1616, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.06, 0.46, 2200.0, 420.0, 2.6, 0.44, 0.40, 1619, MIX_RATE)
	ProceduralSynth.add_tone_sweep(buf, 0.05, 0.42, 118.0, 42.0, 0.42, 0.36, MIX_RATE)
	return _finalize(buf, 0.88, 1.35)


func _make_boss_slam() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.95, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.0, 0.72, 130.0, 26.0, 1.0, 0.58, 0.95, MIX_RATE)
	ProceduralSynth.add_white_noise(buf, 0.0, 0.34, 0.78, 0.002, 12.0, 1717, MIX_RATE)
	ProceduralSynth.add_metallic_ring(buf, 0.0, 0.55, 240.0, 0.54, 0.38, 0.75, MIX_RATE)
	ProceduralSynth.lowpass_1pole(buf, 2800.0, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.28, 0.62, MIX_RATE)
	return _finalize(buf, 0.96, 1.8)


func _make_frost_cast() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.88, MIX_RATE)
	# Shimmering icy minor-9th crystal chord + arctic breeze
	var freqs: Array[float] = [
		ProceduralSynth.note_to_hz(69),
		ProceduralSynth.note_to_hz(74),
		ProceduralSynth.note_to_hz(77),
		ProceduralSynth.note_to_hz(84),
	]
	for k in range(freqs.size()):
		ProceduralSynth.add_fm_bell(buf, float(k) * 0.035, 0.75, freqs[k], 3.17, 1.4, 0.34, 0.58, 0.24, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.0, 0.72, 4800.0, 1600.0, 2.8, 0.42, 0.30, 1818, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.32, 0.64, MIX_RATE)
	return _finalize(buf, 0.86, 1.15)


func _make_ice_shatter() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.68, MIX_RATE)
	ProceduralSynth.add_white_noise(buf, 0.0, 0.14, 0.72, 0.001, 28.0, 1919, MIX_RATE)
	# Sparkling crystalline shard cluster
	var shards: Array[float] = [2150.0, 2840.0, 3420.0, 4190.0, 2610.0, 3860.0, 4680.0]
	for k in range(shards.size()):
		var t: float = float(k) * 0.022
		ProceduralSynth.add_fm_bell(buf, t, 0.42 - float(k) * 0.02, shards[k], 2.71, 2.0, 0.32, 0.26, 0.11, MIX_RATE)
	ProceduralSynth.highpass_1pole(buf, 650.0, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.26, 0.56, MIX_RATE)
	return _finalize(buf, 0.88, 1.3)


func _make_coal_explode() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(1.10, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.0, 0.78, 145.0, 25.0, 1.0, 0.62, 0.90, MIX_RATE)
	ProceduralSynth.add_white_noise(buf, 0.0, 0.68, 0.85, 0.004, 7.5, 2020, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.02, 0.85, 260.0, 1400.0, 1.1, 0.62, 0.20, 2023, MIX_RATE)
	# Crackling embers
	for k in range(6):
		ProceduralSynth.add_white_noise(buf, 0.12 + float(k) * 0.11, 0.03, 0.38, 0.001, 95.0, 2030 + k * 7, MIX_RATE)
	ProceduralSynth.lowpass_1pole(buf, 3200.0, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.26, 0.58, MIX_RATE)
	return _finalize(buf, 0.95, 1.85)


## Ominous jangling metallic sleigh-bell surge heralding Saint Nicholas' attacks!
func _make_sleigh_bells() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.72, MIX_RATE)
	var hits: Array[float] = [0.0, 0.075, 0.15, 0.225, 0.30, 0.375, 0.46]
	for k in range(hits.size()):
		var gain: float = 0.78 - float(k) * 0.06
		var pitch: float = 3600.0 + float(k % 3) * 580.0
		ProceduralSynth.add_sleigh_bell_hit(buf, hits[k], gain, pitch, 2100 + k * 13, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.26, 0.55, MIX_RATE)
	return _finalize(buf, 0.88, 1.2)


## Deep booming demonic "HO... HO... HO..." formant war-laugh!
func _make_santa_laugh() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(1.75, MIX_RATE)
	ProceduralSynth.add_formant_ho(buf, 0.02, 0.46, 114.0, 86.0, 0.96, 0.22, 6661, MIX_RATE)
	ProceduralSynth.add_formant_ho(buf, 0.52, 0.48, 102.0, 74.0, 1.00, 0.24, 6662, MIX_RATE)
	ProceduralSynth.add_formant_ho(buf, 1.04, 0.58, 92.0, 58.0, 1.02, 0.26, 6663, MIX_RATE)
	# Subtle deep chest sub-growl
	ProceduralSynth.add_timpani(buf, 0.02, 0.35, 86.0, 44.0, 0.26, 0.25, 0.1, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.52, 0.35, 78.0, 40.0, 0.28, 0.26, 0.1, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 1.04, 0.42, 70.0, 34.0, 0.32, 0.32, 0.1, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.36, 0.68, MIX_RATE)
	return _finalize(buf, 0.96, 1.6)


func _make_phase_roar() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(1.85, MIX_RATE)
	# Colossal brass war-horn + demonic guttural roar + sleigh-bell omen
	ProceduralSynth.add_brass_note(buf, 0.0, 1.65, ProceduralSynth.note_to_hz(38), 0.78, 0.08, 0.65, 1.0, MIX_RATE)
	ProceduralSynth.add_brass_note(buf, 0.02, 1.60, ProceduralSynth.note_to_hz(45), 0.56, 0.10, 0.65, 0.95, MIX_RATE)
	ProceduralSynth.add_brass_note(buf, 0.04, 1.55, ProceduralSynth.note_to_hz(44), 0.34, 0.12, 0.60, 0.95, MIX_RATE)
	ProceduralSynth.add_formant_ho(buf, 0.06, 1.25, 118.0, 52.0, 0.85, 0.34, 2323, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.0, 0.95, 130.0, 26.0, 0.82, 0.72, 0.7, MIX_RATE)
	ProceduralSynth.add_sleigh_bell_hit(buf, 0.04, 0.34, 4100.0, 2329, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.36, 0.70, MIX_RATE)
	return _finalize(buf, 0.98, 1.75)


func _make_judgement_lightning() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(1.35, MIX_RATE)
	# Sharp sky-crack bolt + rolling thunder + crimson choir stab
	ProceduralSynth.add_white_noise(buf, 0.0, 0.12, 0.95, 0.0005, 34.0, 2424, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.02, 1.15, 2200.0, 140.0, 1.2, 0.85, 0.08, 2427, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.0, 0.92, 165.0, 24.0, 0.96, 0.74, 0.9, MIX_RATE)
	ProceduralSynth.add_choir_note(buf, 0.0, 0.95, ProceduralSynth.note_to_hz(50), "AH", 0.52, 0.02, 0.55, MIX_RATE)
	ProceduralSynth.add_choir_note(buf, 0.0, 0.95, ProceduralSynth.note_to_hz(56), "AH", 0.42, 0.02, 0.55, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.34, 0.68, MIX_RATE)
	return _finalize(buf, 0.96, 1.8)


func _make_pillar_crumble() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(1.15, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.0, 0.55, 115.0, 28.0, 0.92, 0.42, 0.85, MIX_RATE)
	ProceduralSynth.add_white_noise(buf, 0.0, 0.85, 0.70, 0.004, 6.2, 2525, MIX_RATE)
	# Tumbling stone knocks
	var knocks: Array[float] = [0.14, 0.27, 0.39, 0.52, 0.68, 0.81]
	for k in range(knocks.size()):
		ProceduralSynth.add_timpani(buf, knocks[k], 0.16, 160.0 - float(k) * 14.0, 48.0, 0.44 - float(k) * 0.05, 0.11, 0.55, MIX_RATE)
	ProceduralSynth.lowpass_1pole(buf, 2400.0, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.22, 0.50, MIX_RATE)
	return _finalize(buf, 0.90, 1.6)


func _make_player_hurt() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(0.32, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.0, 0.22, 180.0, 56.0, 0.90, 0.16, 0.75, MIX_RATE)
	ProceduralSynth.add_metallic_ring(buf, 0.0, 0.20, 410.0, 0.34, 0.12, 0.75, MIX_RATE)
	ProceduralSynth.add_formant_ho(buf, 0.0, 0.22, 210.0, 118.0, 0.55, 0.18, 2626, MIX_RATE)
	return _finalize(buf, 0.88, 1.5)


func _make_boss_death() -> AudioStreamWAV:
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(2.40, MIX_RATE)
	# Deep tolling cathedral iron bell + collapsing frost-ash exhale + final bleak chord
	ProceduralSynth.add_fm_bell(buf, 0.0, 2.25, ProceduralSynth.note_to_hz(38), 2.756, 2.8, 0.84, 1.95, 0.75, MIX_RATE)
	ProceduralSynth.add_fm_bell(buf, 0.0, 2.10, ProceduralSynth.note_to_hz(50), 1.498, 1.9, 0.44, 1.70, 0.60, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.0, 1.15, 110.0, 24.0, 0.88, 0.92, 0.65, MIX_RATE)
	ProceduralSynth.add_whoosh(buf, 0.12, 2.05, 1800.0, 260.0, 1.2, 0.56, 0.22, 2727, MIX_RATE)
	ProceduralSynth.add_choir_note(buf, 0.08, 2.10, ProceduralSynth.note_to_hz(50), "OO", 0.46, 0.24, 1.15, MIX_RATE)
	ProceduralSynth.add_choir_note(buf, 0.10, 2.05, ProceduralSynth.note_to_hz(53), "OO", 0.36, 0.28, 1.15, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.40, 0.72, MIX_RATE)
	return _finalize(buf, 0.95, 1.35)
