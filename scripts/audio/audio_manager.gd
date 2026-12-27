class_name AudioManager
extends Node

## Central audio router: 3D & global SFX pools, voice lines, wind bed and MusicConductor.
## Buses (Music, SFX, Voice, Ambience) are created at startup; music ducks under voices.

const POOL_3D_SIZE: int = 12
const POOL_2D_SIZE: int = 6
const VOICE_DIR := "res://assets/audio/voice/"
const WIND_PATH := "res://assets/audio/ambience/wind.ogg"

const GLOBAL_SFX_IDS: Array[String] = [
	"parry_clang",
	"posture_break",
	"riposte_impact",
	"flask_drink",
	"bonfire_kindle",
	"fog_traverse",
	"player_hurt",
	"boss_death",
	"phase_roar",
	"santa_laugh",
	"judgement_lightning",
]

var _sfx_bank: SfxBank = null
var _music_conductor: MusicConductor = null
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _voice: AudioStreamPlayer = null
var _wind: AudioStreamPlayer = null
var _idx_3d: int = 0
var _idx_2d: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_ensure_buses()
	_sfx_bank = SfxBank.new()

	_music_conductor = MusicConductor.new()
	_music_conductor.name = "MusicConductor"
	add_child(_music_conductor)

	_init_pools()
	_init_voice_and_wind()
	_connect_bus()


func _ensure_buses() -> void:
	for bus_name: StringName in [&"Music", &"SFX", &"Voice", &"Ambience"]:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, &"Master")
		match bus_name:
			&"Music":
				var duck := AudioEffectCompressor.new()
				duck.sidechain = &"Voice"
				duck.threshold = -30.0
				duck.ratio = 4.0
				duck.attack_us = 20000.0
				duck.release_ms = 600.0
				AudioServer.add_bus_effect(idx, duck)
			&"SFX":
				AudioServer.add_bus_effect(idx, _make_reverb(0.55, 0.10))
			&"Voice":
				AudioServer.add_bus_effect(idx, _make_reverb(0.80, 0.20))
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, limiter)


func _make_reverb(room: float, wet: float) -> AudioEffectReverb:
	var reverb := AudioEffectReverb.new()
	reverb.room_size = room
	reverb.damping = 0.55
	reverb.hipass = 0.25
	reverb.wet = wet
	reverb.dry = 1.0
	return reverb


func _init_voice_and_wind() -> void:
	_voice = AudioStreamPlayer.new()
	_voice.name = "VoicePlayer"
	_voice.bus = &"Voice"
	add_child(_voice)
	if ResourceLoader.exists(WIND_PATH):
		_wind = AudioStreamPlayer.new()
		_wind.name = "WindBed"
		_wind.bus = &"Ambience"
		var loop := load(WIND_PATH) as AudioStreamOggVorbis
		if loop != null:
			loop.loop = true
		_wind.stream = loop
		_wind.volume_db = -9.0
		add_child(_wind)
		_wind.play()


## Plays assets/audio/voice/<id>.ogg; an empty id stops the current line.
func play_voice(voice_id: String) -> void:
	if voice_id.is_empty():
		_voice.stop()
		return
	var path := VOICE_DIR + voice_id + ".ogg"
	if not ResourceLoader.exists(path):
		return
	_voice.stream = load(path) as AudioStream
	_voice.play()


func _init_pools() -> void:
	var pool_root: Node = Node.new()
	pool_root.name = "SfxPools"
	add_child(pool_root)

	_pool_3d.clear()
	for i in range(POOL_3D_SIZE):
		var p3: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p3.name = "Sfx3D_%02d" % i
		p3.bus = &"SFX"
		p3.unit_size = 9.0
		p3.max_distance = 72.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		pool_root.add_child(p3)
		_pool_3d.append(p3)

	_pool_2d.clear()
	for i in range(POOL_2D_SIZE):
		var p2: AudioStreamPlayer = AudioStreamPlayer.new()
		p2.name = "Sfx2D_%02d" % i
		p2.bus = &"SFX"
		pool_root.add_child(p2)
		_pool_2d.append(p2)


func _connect_bus() -> void:
	var bus: Node = get_node_or_null("/root/GameBus")
	if bus == null:
		push_warning("AudioManager: /root/GameBus not found; running without global signal routing.")
		return
	if bus.has_signal("sfx_requested"):
		var cb_sfx: Callable = Callable(self, "_on_sfx_requested")
		if not bus.is_connected("sfx_requested", cb_sfx):
			bus.connect("sfx_requested", cb_sfx)
	if bus.has_signal("voice_requested"):
		var cb_voice: Callable = Callable(self, "play_voice")
		if not bus.is_connected("voice_requested", cb_voice):
			bus.connect("voice_requested", cb_voice)
	if bus.has_signal("music_state_requested"):
		var cb_music: Callable = Callable(self, "_on_music_state_requested")
		if not bus.is_connected("music_state_requested", cb_music):
			bus.connect("music_state_requested", cb_music)


func _on_sfx_requested(sfx_id: String, world_pos: Vector3, pitch_scale: float, volume_db: float) -> void:
	play_sfx(sfx_id, world_pos, pitch_scale, volume_db)


func _on_music_state_requested(state: String) -> void:
	set_music_state(state)


func play_sfx(sfx_id: String, world_pos: Vector3 = Vector3.ZERO, pitch_scale: float = 1.0, volume_db: float = 0.0) -> void:
	if _sfx_bank == null:
		return
	var stream: AudioStream = _sfx_bank.get_sfx(sfx_id)
	if stream == null:
		push_warning("AudioManager: unknown sfx_id '%s'" % sfx_id)
		return

	var base_pitch: float = clampf(pitch_scale if pitch_scale > 0.01 else 1.0, 0.25, 3.0)
	var use_global: bool = (world_pos == Vector3.ZERO) or (sfx_id in GLOBAL_SFX_IDS)
	var jitter: float = _rng.randf_range(0.975, 1.025) if sfx_id in GLOBAL_SFX_IDS else _rng.randf_range(0.94, 1.06)
	var final_pitch: float = clampf(base_pitch * jitter, 0.25, 3.5)

	if use_global:
		if _pool_2d.is_empty():
			return
		var p2: AudioStreamPlayer = _pool_2d[_idx_2d]
		_idx_2d = (_idx_2d + 1) % _pool_2d.size()
		p2.stop()
		p2.stream = stream
		p2.pitch_scale = final_pitch
		p2.volume_db = volume_db
		p2.play()
	else:
		if _pool_3d.is_empty():
			return
		var p3: AudioStreamPlayer3D = _pool_3d[_idx_3d]
		_idx_3d = (_idx_3d + 1) % _pool_3d.size()
		p3.stop()
		p3.global_position = world_pos
		p3.stream = stream
		p3.pitch_scale = final_pitch
		p3.volume_db = volume_db
		p3.play()


func set_music_state(state: String) -> void:
	if _music_conductor != null:
		_music_conductor.set_music_state(state)


func get_music_conductor() -> MusicConductor:
	return _music_conductor


func get_sfx_count() -> int:
	if _sfx_bank == null:
		return 0
	return _sfx_bank.get_sfx_count()


func has_valid_audio() -> bool:
	if _sfx_bank == null or _sfx_bank.get_sfx_count() < 27:
		return false
	if _music_conductor == null or not _music_conductor.has_valid_streams():
		return false
	return _pool_3d.size() == POOL_3D_SIZE and _pool_2d.size() == POOL_2D_SIZE
