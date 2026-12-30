class_name MusicConductor
extends Node

## Crossfades the orchestral score in assets/audio/music between encounter states.
## A state whose file is missing falls back to a short procedural loop.

const MIX_RATE: int = 22050
const CROSSFADE_SEC: float = 1.6
const MUSIC_DIR := "res://assets/audio/music/"
const STINGERS: Array[String] = ["VICTORY", "DEATH", "INTRO"]

const ALL_STATES: Array[String] = [
	"AMBIENT",
	"PHASE_1",
	"PHASE_2",
	"PHASE_3",
	"KRAMPUS_PACK",
	"KRAMPUS_DUEL",
	"VICTORY",
	"DEATH",
	"INTRO",
]

var _streams: Dictionary = {}
var _current_state: String = ""
var _player_a: AudioStreamPlayer
var _player_b: AudioStreamPlayer
var _active_is_a: bool = true
var _fade_tween: Tween = null
var _built: bool = false


func _ready() -> void:
	_ensure_players()
	_ensure_streams()


func _ensure_players() -> void:
	if _player_a == null:
		_player_a = AudioStreamPlayer.new()
		_player_a.name = "MusicPlayerA"
		_player_a.bus = &"Music"
		_player_a.volume_db = -80.0
		add_child(_player_a)
	if _player_b == null:
		_player_b = AudioStreamPlayer.new()
		_player_b.name = "MusicPlayerB"
		_player_b.bus = &"Music"
		_player_b.volume_db = -80.0
		add_child(_player_b)


func _ensure_streams() -> void:
	if _built:
		return
	_built = true
	_streams["AMBIENT"] = _load_track("AMBIENT", _build_ambient_loop)
	_streams["PHASE_1"] = _load_track("PHASE_1", _build_phase_1_loop)
	_streams["PHASE_2"] = _load_track("PHASE_2", _build_phase_2_loop)
	_streams["PHASE_3"] = _load_track("PHASE_3", _build_phase_3_loop)
	_streams["KRAMPUS_PACK"] = _load_track("KRAMPUS_PACK", _build_krampus_pack_loop)
	_streams["KRAMPUS_DUEL"] = _load_track("KRAMPUS_DUEL", _build_krampus_duel_loop)
	_streams["VICTORY"] = _load_track("VICTORY", _build_victory_stinger)
	_streams["DEATH"] = _load_track("DEATH", _build_death_stinger)
	_streams["INTRO"] = _load_track("INTRO", func() -> AudioStream: return _streams["AMBIENT"])


func _load_track(state: String, fallback: Callable) -> AudioStream:
	var path := MUSIC_DIR + state.to_lower() + ".ogg"
	if ResourceLoader.exists(path):
		var ogg := load(path) as AudioStreamOggVorbis
		if ogg != null:
			ogg.loop = not (state in STINGERS)
			return ogg
	return fallback.call()


func get_current_state() -> String:
	return _current_state


func get_stream(state: String) -> AudioStream:
	_ensure_streams()
	return _streams.get(state.to_upper(), null) as AudioStream


func get_track_names() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for s in ALL_STATES:
		out.append(s)
	return out


func has_valid_streams() -> bool:
	_ensure_streams()
	for s in ALL_STATES:
		var track: AudioStream = _streams.get(s, null) as AudioStream
		if track == null or track.get_length() <= 0.0:
			return false
	return true


func set_music_state(state: String) -> void:
	_ensure_players()
	_ensure_streams()
	var key: String = state.to_upper()
	if not _streams.has(key):
		push_warning("MusicConductor: unknown music state '%s'" % state)
		return
	var target_stream: AudioStream = _streams[key] as AudioStream
	if target_stream == null:
		return

	var is_stinger: bool = key in STINGERS
	var current_player: AudioStreamPlayer = _player_a if _active_is_a else _player_b
	if _current_state == key and not is_stinger and current_player.playing:
		return

	var incoming: AudioStreamPlayer = _player_b if _active_is_a else _player_a
	var outgoing: AudioStreamPlayer = current_player
	_active_is_a = not _active_is_a
	_current_state = key

	var target_db: float = -2.0 if is_stinger else (-6.0 if key == "AMBIENT" else -3.5)
	var fade_dur: float = 0.55 if is_stinger else CROSSFADE_SEC

	incoming.stream = target_stream
	incoming.volume_db = -60.0
	incoming.play()

	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if not is_inside_tree():
		incoming.volume_db = target_db
		if outgoing.playing:
			outgoing.stop()
		return
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	_fade_tween.tween_property(incoming, "volume_db", target_db, fade_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if outgoing.playing:
		_fade_tween.tween_property(outgoing, "volume_db", -60.0, fade_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_fade_tween.chain().tween_callback(outgoing.stop)


func _finalize_track(buf: PackedFloat32Array, loop: bool, peak: float = 0.86, drive: float = 1.2) -> AudioStreamWAV:
	ProceduralSynth.soft_clip(buf, drive)
	ProceduralSynth.normalize_buf(buf, peak)
	if not loop:
		ProceduralSynth.fade_edges(buf, 0.008, 0.14, MIX_RATE)
	return ProceduralSynth.make_wav(buf, MIX_RATE, loop)


## AMBIENT (~8.0s seamless loop): howling arctic wind + distant hearth crackle + haunting celesta Carol of the Bells arpeggio.
func _build_ambient_loop() -> AudioStreamWAV:
	var dur: float = 8.0
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(dur, MIX_RATE)

	# Howling arctic wind bed
	var wind: PackedFloat32Array = ProceduralSynth.make_pink_noise(dur, 3101, MIX_RATE)
	ProceduralSynth.bandpass_biquad(wind, 420.0, 2.1, MIX_RATE)
	var wind2: PackedFloat32Array = ProceduralSynth.make_pink_noise(dur, 3109, MIX_RATE)
	ProceduralSynth.bandpass_biquad(wind2, 960.0, 3.4, MIX_RATE)
	var n: int = buf.size()
	var lut: PackedFloat32Array = ProceduralSynth.get_sin_lut()
	for i in range(n):
		var ph: float = float(i) / float(n)
		var gust: float = 0.55 + 0.45 * lut[int(ph * 2.0 * float(ProceduralSynth.LUT_SIZE)) & ProceduralSynth.LUT_MASK]
		var gust2: float = 0.40 + 0.60 * lut[int((ph + 0.35) * float(ProceduralSynth.LUT_SIZE)) & ProceduralSynth.LUT_MASK]
		buf[i] += wind[i] * gust * 0.24 + wind2[i] * gust2 * 0.09

	# Distant warm hearth crackle pops
	var crackles: Array[float] = [0.65, 1.42, 2.18, 3.05, 4.12, 4.88, 5.75, 6.62, 7.38]
	for k in range(crackles.size()):
		ProceduralSynth.add_white_noise(buf, crackles[k], 0.018, 0.08 + float(k % 3) * 0.03, 0.001, 140.0, 3200 + k * 19, MIX_RATE, true)

	# Low frosty drone (D2 + A2)
	ProceduralSynth.add_choir_note(buf, 0.0, dur, ProceduralSynth.note_to_hz(38), "OO", 0.26, 0.25, 0.25, MIX_RATE, true)
	ProceduralSynth.add_choir_note(buf, 0.0, dur, ProceduralSynth.note_to_hz(45), "OO", 0.16, 0.25, 0.25, MIX_RATE, true)

	# Haunting music-box / celesta Carol of the Bells 4-bar ostinato (D -> C -> Bb -> A)
	var bar_dur: float = 2.0
	var bass_notes: Array[int] = [50, 48, 46, 45]
	for bar in range(4):
		var t0: float = float(bar) * bar_dur
		ProceduralSynth.add_fm_bell(buf, t0, 1.45, ProceduralSynth.note_to_hz(bass_notes[bar]), 2.0, 0.9, 0.18, 1.35, 0.55, MIX_RATE, true)
		# Sinister bell motif: F5 - E5 - F5 - D5 (repeated gently)
		var motif: Array[int] = [77, 76, 77, 74]
		if bar == 3:
			motif = [77, 76, 74, 73] # leading C# tension back into D minor!
		var offsets: Array[float] = [0.0, 0.44, 0.70, 1.15]
		for m in range(4):
			var hz: float = ProceduralSynth.note_to_hz(motif[m])
			ProceduralSynth.add_fm_bell(buf, t0 + offsets[m], 0.95, hz, 3.0, 0.75, 0.22, 0.92, 0.28, MIX_RATE, true)

	ProceduralSynth.apply_comb_reverb(buf, 0.38, 0.70, MIX_RATE, true)
	return _finalize_track(buf, true, 0.80, 1.1)


## PHASE 1 (~6.4s seamless loop): Ominous 6/8 dark cello ostinato, tubular cathedral bells, icy choir pad, slow dread percussion.
func _build_phase_1_loop() -> AudioStreamWAV:
	var dur: float = 6.4
	var bar_dur: float = 1.6
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(dur, MIX_RATE)
	var bass_prog: Array[int] = [38, 36, 34, 33] # D2, C2, Bb1, A1
	var chord_mid: Array[int] = [53, 52, 50, 49] # F3, E3, D3, C#3

	for bar in range(4):
		var t0: float = float(bar) * bar_dur
		var bass_hz: float = ProceduralSynth.note_to_hz(bass_prog[bar])
		var mid_hz: float = ProceduralSynth.note_to_hz(chord_mid[bar])

		# 6/8 cello/bass ostinato pulses (heavy 1, lighter 4)
		for beat in range(6):
			var bt: float = t0 + float(beat) * (bar_dur / 6.0)
			var gain: float = 0.48 if beat == 0 else (0.34 if beat == 3 else 0.22)
			var note_len: float = 0.40 if (beat == 0 or beat == 3) else 0.22
			ProceduralSynth.add_string_note(buf, bt, note_len, bass_hz, gain, 0.015, 0.08, 0.005, 0.38, MIX_RATE, true)

		# Icy choir pad
		var vowel: String = "OO" if bar < 2 else "OH"
		ProceduralSynth.add_choir_note(buf, t0, bar_dur + 0.15, mid_hz, vowel, 0.34, 0.18, 0.24, MIX_RATE, true)
		ProceduralSynth.add_choir_note(buf, t0, bar_dur + 0.15, ProceduralSynth.note_to_hz(bass_prog[bar] + 12), "OO", 0.24, 0.20, 0.24, MIX_RATE, true)

		# Slow dread timpani heartbeat
		ProceduralSynth.add_timpani(buf, t0, 0.65, 92.0, 38.0, 0.54, 0.48, 0.35, MIX_RATE, true)
		if bar % 2 == 1:
			ProceduralSynth.add_timpani(buf, t0 + bar_dur * 0.5, 0.48, 108.0, 44.0, 0.36, 0.36, 0.25, MIX_RATE, true)

		# Tubular cathedral bells playing Carol of the Bells / Dies Irae motif
		var motif: Array[int] = [65, 64, 65, 62]
		if bar == 2:
			motif = [65, 64, 62, 60]
		elif bar == 3:
			motif = [64, 61, 62, 61] # ominous C# turn
		var m_off: Array[float] = [0.0, 0.32, 0.53, 0.80]
		for m in range(4):
			var hz: float = ProceduralSynth.note_to_hz(motif[m])
			ProceduralSynth.add_fm_bell(buf, t0 + m_off[m], 0.95, hz, 2.756, 1.7, 0.26, 0.88, 0.28, MIX_RATE, true)

	ProceduralSynth.apply_comb_reverb(buf, 0.32, 0.64, MIX_RATE, true)
	return _finalize_track(buf, true, 0.86, 1.25)


## PHASE 2 (~4.8s seamless loop): Driving tempo, pounding taiko war drums, staccato strings, blazing brass power fifths, dark choir.
func _build_phase_2_loop() -> AudioStreamWAV:
	var dur: float = 4.8
	var bar_dur: float = 1.2
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(dur, MIX_RATE)
	var bass_prog: Array[int] = [38, 34, 36, 33] # D2, Bb1, C2, A1

	for bar in range(4):
		var t0: float = float(bar) * bar_dur
		var root_midi: int = bass_prog[bar]
		var root_hz: float = ProceduralSynth.note_to_hz(root_midi)
		var fifth_hz: float = ProceduralSynth.note_to_hz(root_midi + 7)

		# Blazing low brass power fifths
		ProceduralSynth.add_brass_note(buf, t0, bar_dur * 0.92, root_hz, 0.44, 0.04, 0.14, 0.72, MIX_RATE, true)
		ProceduralSynth.add_brass_note(buf, t0, bar_dur * 0.92, fifth_hz, 0.34, 0.05, 0.14, 0.65, MIX_RATE, true)

		# Aggressive staccato 6/8 string chugs
		var step: float = bar_dur / 6.0
		var ostinato: Array[int] = [53, 52, 53, 50, 53, 52]
		if bar == 3:
			ostinato = [52, 49, 50, 52, 53, 56] # rising dim tension
		for beat in range(6):
			var bt: float = t0 + float(beat) * step
			var accent: float = 0.46 if (beat == 0 or beat == 3) else 0.30
			ProceduralSynth.add_string_note(buf, bt, step * 0.85, ProceduralSynth.note_to_hz(ostinato[beat]), accent, 0.008, 0.045, 0.006, 0.75, MIX_RATE, true)

		# Pounding taiko / timpani war drums
		ProceduralSynth.add_timpani(buf, t0, 0.38, 128.0, 38.0, 0.68, 0.28, 0.65, MIX_RATE, true)
		ProceduralSynth.add_timpani(buf, t0 + step * 2.0, 0.26, 150.0, 52.0, 0.42, 0.18, 0.50, MIX_RATE, true)
		ProceduralSynth.add_timpani(buf, t0 + step * 3.0, 0.34, 132.0, 42.0, 0.56, 0.24, 0.60, MIX_RATE, true)
		ProceduralSynth.add_timpani(buf, t0 + step * 5.0, 0.22, 165.0, 58.0, 0.46, 0.16, 0.55, MIX_RATE, true)

		# Subtle omen sleigh-bell accent on off-beats
		ProceduralSynth.add_sleigh_bell_hit(buf, t0 + step * 1.5, 0.16, 3900.0, 4000 + bar * 17, MIX_RATE, true)
		ProceduralSynth.add_sleigh_bell_hit(buf, t0 + step * 4.5, 0.18, 4300.0, 4050 + bar * 19, MIX_RATE, true)

		# Swelling dark choir
		ProceduralSynth.add_choir_note(buf, t0, bar_dur + 0.10, ProceduralSynth.note_to_hz(root_midi + 24), "AH", 0.34, 0.14, 0.18, MIX_RATE, true)
		ProceduralSynth.add_choir_note(buf, t0, bar_dur + 0.10, ProceduralSynth.note_to_hz(root_midi + 31), "OH", 0.24, 0.16, 0.18, MIX_RATE, true)

	ProceduralSynth.apply_comb_reverb(buf, 0.26, 0.58, MIX_RATE, true)
	return _finalize_track(buf, true, 0.90, 1.4)


## PHASE 3 (~4.0s seamless loop): Climactic desperate finale — frantic war drums, soaring tragic choir lead, cathedral organ chords, metallic sleigh-bell tremolo!
func _build_phase_3_loop() -> AudioStreamWAV:
	var dur: float = 4.0
	var bar_dur: float = 1.0
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(dur, MIX_RATE)
	var bass_prog: Array[int] = [38, 37, 34, 33] # D2, C#2, Bb1, A1 (extreme Phrygian/harmonic dread!)
	var choir_lead: Array[int] = [74, 77, 76, 73] # D5, F5, E5, C#5 tragic cry

	for bar in range(4):
		var t0: float = float(bar) * bar_dur
		var r: int = bass_prog[bar]

		# Thunderous cathedral organ power chords
		ProceduralSynth.add_organ_note(buf, t0, bar_dur * 0.98, ProceduralSynth.note_to_hz(r + 12), 0.34, 0.02, 0.08, MIX_RATE, true)
		ProceduralSynth.add_organ_note(buf, t0, bar_dur * 0.98, ProceduralSynth.note_to_hz(r + 19), 0.26, 0.02, 0.08, MIX_RATE, true)
		ProceduralSynth.add_organ_note(buf, t0, bar_dur * 0.98, ProceduralSynth.note_to_hz(r + 24), 0.22, 0.02, 0.08, MIX_RATE, true)

		# Blazing low brass foundation
		ProceduralSynth.add_brass_note(buf, t0, bar_dur * 0.94, ProceduralSynth.note_to_hz(r), 0.44, 0.02, 0.08, 0.90, MIX_RATE, true)

		# Soaring tragic choir soprano lead
		ProceduralSynth.add_choir_note(buf, t0, bar_dur * 0.96, ProceduralSynth.note_to_hz(choir_lead[bar]), "AH", 0.44, 0.06, 0.14, MIX_RATE, true)
		ProceduralSynth.add_choir_note(buf, t0, bar_dur * 0.96, ProceduralSynth.note_to_hz(choir_lead[bar] - 12), "AH", 0.30, 0.08, 0.14, MIX_RATE, true)

		# Frantic 6/8 war drums
		var step: float = bar_dur / 6.0
		for beat in range(6):
			var bt: float = t0 + float(beat) * step
			var heavy: bool = (beat == 0 or beat == 3)
			ProceduralSynth.add_timpani(buf, bt, 0.26 if heavy else 0.18, 138.0 if heavy else 168.0, 34.0 if heavy else 58.0, 0.72 if heavy else 0.42, 0.20 if heavy else 0.12, 0.78, MIX_RATE, true)
			# Metallic sleigh-bell tremolo every eighth!
			ProceduralSynth.add_sleigh_bell_hit(buf, bt, 0.22 if heavy else 0.15, 4200.0 + float(beat % 2) * 600.0, 5000 + bar * 23 + beat * 7, MIX_RATE, true)

		# Tolling cathedral bell accent on bar downbeat
		ProceduralSynth.add_fm_bell(buf, t0, 1.35, ProceduralSynth.note_to_hz(r + 24), 2.756, 2.3, 0.28, 1.05, 0.35, MIX_RATE, true)

	ProceduralSynth.apply_comb_reverb(buf, 0.26, 0.58, MIX_RATE, true)
	return _finalize_track(buf, true, 0.92, 1.5)


## VICTORY (non-looping ~3.8s): solemn triumphant golden brass & cathedral bell resolution stinger (D major).
func _build_victory_stinger() -> AudioStreamWAV:
	var dur: float = 3.8
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(dur, MIX_RATE)
	# Cadence Bb -> C -> D major golden triumph
	ProceduralSynth.add_brass_note(buf, 0.0, 0.75, ProceduralSynth.note_to_hz(46), 0.46, 0.06, 0.18, 0.45, MIX_RATE)
	ProceduralSynth.add_brass_note(buf, 0.0, 0.75, ProceduralSynth.note_to_hz(53), 0.36, 0.06, 0.18, 0.40, MIX_RATE)
	ProceduralSynth.add_brass_note(buf, 0.68, 0.75, ProceduralSynth.note_to_hz(48), 0.50, 0.06, 0.18, 0.50, MIX_RATE)
	ProceduralSynth.add_brass_note(buf, 0.68, 0.75, ProceduralSynth.note_to_hz(55), 0.40, 0.06, 0.18, 0.45, MIX_RATE)
	# Triumphant D major chord
	ProceduralSynth.add_brass_note(buf, 1.36, 2.25, ProceduralSynth.note_to_hz(38), 0.60, 0.08, 0.90, 0.55, MIX_RATE)
	ProceduralSynth.add_brass_note(buf, 1.36, 2.25, ProceduralSynth.note_to_hz(45), 0.46, 0.08, 0.90, 0.50, MIX_RATE)
	ProceduralSynth.add_brass_note(buf, 1.36, 2.25, ProceduralSynth.note_to_hz(54), 0.40, 0.10, 0.95, 0.40, MIX_RATE)
	ProceduralSynth.add_choir_note(buf, 1.34, 2.30, ProceduralSynth.note_to_hz(62), "AH", 0.46, 0.18, 1.0, MIX_RATE)
	ProceduralSynth.add_choir_note(buf, 1.34, 2.30, ProceduralSynth.note_to_hz(66), "OH", 0.36, 0.22, 1.0, MIX_RATE)
	ProceduralSynth.add_fm_bell(buf, 1.36, 2.35, ProceduralSynth.note_to_hz(74), 2.0, 1.4, 0.42, 1.95, 0.65, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 1.36, 1.15, 118.0, 38.0, 0.72, 0.85, 0.55, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.38, 0.70, MIX_RATE)
	return _finalize_track(buf, false, 0.92, 1.25)


## DEATH (non-looping ~3.4s): bleak tolling iron bell & falling dissonant choir groan.
func _build_death_stinger() -> AudioStreamWAV:
	var dur: float = 3.4
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(dur, MIX_RATE)
	ProceduralSynth.add_fm_bell(buf, 0.0, 3.1, ProceduralSynth.note_to_hz(38), 2.756, 2.9, 0.80, 2.6, 0.9, MIX_RATE)
	ProceduralSynth.add_fm_bell(buf, 0.05, 2.8, ProceduralSynth.note_to_hz(44), 1.498, 2.0, 0.36, 2.2, 0.7, MIX_RATE)
	ProceduralSynth.add_timpani(buf, 0.0, 1.25, 108.0, 26.0, 0.74, 0.95, 0.55, MIX_RATE)
	ProceduralSynth.add_choir_note(buf, 0.12, 2.95, ProceduralSynth.note_to_hz(50), "OO", 0.48, 0.24, 1.35, MIX_RATE)
	ProceduralSynth.add_choir_note(buf, 0.18, 2.85, ProceduralSynth.note_to_hz(49), "OO", 0.36, 0.30, 1.35, MIX_RATE)
	ProceduralSynth.add_tone_sweep(buf, 0.0, 2.4, 92.0, 46.0, 0.32, 2.1, MIX_RATE)
	ProceduralSynth.apply_comb_reverb(buf, 0.42, 0.74, MIX_RATE)
	return _finalize_track(buf, false, 0.88, 1.3)


## KRAMPUS_PACK (~4.8s seamless loop): Alpine war drums, rattling cowbells, ominous contrabass & dissonant horn stabs.
func _build_krampus_pack_loop() -> AudioStreamWAV:
	var dur: float = 4.8
	var bar_dur: float = 1.2
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(dur, MIX_RATE)
	var bass_prog: Array[int] = [34, 33, 31, 33] # Bb1, A1, G1, A1 (dark Alpine tritone stomp)
	for bar in range(4):
		var t0: float = float(bar) * bar_dur
		var r: int = bass_prog[bar]
		ProceduralSynth.add_brass_note(buf, t0, 0.45, ProceduralSynth.note_to_hz(r), 0.48, 0.02, 0.14, 0.78, MIX_RATE, true)
		ProceduralSynth.add_brass_note(buf, t0 + 0.60, 0.50, ProceduralSynth.note_to_hz(r + 6), 0.32, 0.03, 0.14, 0.72, MIX_RATE, true)
		var step: float = bar_dur / 6.0
		for beat in range(6):
			var bt: float = t0 + float(beat) * step
			var heavy: bool = (beat == 0 or beat == 3)
			ProceduralSynth.add_timpani(buf, bt, 0.34 if heavy else 0.20, 118.0 if heavy else 152.0, 34.0 if heavy else 50.0, 0.68 if heavy else 0.38, 0.22, 0.72, MIX_RATE, true)
			ProceduralSynth.add_sleigh_bell_hit(buf, bt + 0.02, 0.24 if heavy else 0.18, 2200.0 + float(beat % 3) * 420.0, 6100 + bar * 31 + beat * 11, MIX_RATE, true)
		ProceduralSynth.add_string_note(buf, t0, bar_dur * 0.92, ProceduralSynth.note_to_hz(r + 12), 0.26, 0.03, 0.10, 0.01, 0.65, MIX_RATE, true)
	ProceduralSynth.apply_comb_reverb(buf, 0.30, 0.60, MIX_RATE, true)
	return _finalize_track(buf, true, 0.90, 1.45)


## KRAMPUS_DUEL (~4.0s seamless loop): Thunderous cathedral organ, double timpani, iron bell tremolo & dark choir.
func _build_krampus_duel_loop() -> AudioStreamWAV:
	var dur: float = 4.0
	var bar_dur: float = 1.0
	var buf: PackedFloat32Array = ProceduralSynth.make_buffer(dur, MIX_RATE)
	var bass_prog: Array[int] = [31, 32, 34, 31] # G1, Ab1, Bb1, G1 (relentless Phrygian finale)
	var choir_top: Array[int] = [67, 68, 70, 66] # G4, Ab4, Bb4, F#4
	for bar in range(4):
		var t0: float = float(bar) * bar_dur
		var r: int = bass_prog[bar]
		ProceduralSynth.add_organ_note(buf, t0, bar_dur * 0.98, ProceduralSynth.note_to_hz(r + 12), 0.38, 0.02, 0.08, MIX_RATE, true)
		ProceduralSynth.add_organ_note(buf, t0, bar_dur * 0.98, ProceduralSynth.note_to_hz(r + 19), 0.30, 0.02, 0.08, MIX_RATE, true)
		ProceduralSynth.add_brass_note(buf, t0, bar_dur * 0.95, ProceduralSynth.note_to_hz(r), 0.50, 0.02, 0.08, 0.92, MIX_RATE, true)
		ProceduralSynth.add_choir_note(buf, t0, bar_dur * 0.96, ProceduralSynth.note_to_hz(choir_top[bar]), "OH", 0.44, 0.05, 0.14, MIX_RATE, true)
		ProceduralSynth.add_fm_bell(buf, t0, 1.25, ProceduralSynth.note_to_hz(r + 24), 2.756, 2.5, 0.34, 1.0, 0.42, MIX_RATE, true)
		var step: float = bar_dur / 8.0
		for beat in range(8):
			var bt: float = t0 + float(beat) * step
			var heavy: bool = (beat % 2 == 0)
			ProceduralSynth.add_timpani(buf, bt, 0.24 if heavy else 0.14, 126.0 if heavy else 158.0, 32.0 if heavy else 54.0, 0.72 if heavy else 0.40, 0.18, 0.80, MIX_RATE, true)
			if beat % 2 == 1:
				ProceduralSynth.add_sleigh_bell_hit(buf, bt, 0.22, 1950.0 + float(beat % 3) * 350.0, 7200 + bar * 19 + beat * 13, MIX_RATE, true)
	ProceduralSynth.apply_comb_reverb(buf, 0.28, 0.62, MIX_RATE, true)
	return _finalize_track(buf, true, 0.93, 1.55)
