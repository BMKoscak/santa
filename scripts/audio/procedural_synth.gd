class_name ProceduralSynth
extends RefCounted

## Fast pure-GDScript procedural DSP helpers returning 16-bit PCM AudioStreamWAV.
## Designed to synthesize an entire gothic Souls soundtrack & SFX bank quickly at startup.

const DEFAULT_MIX_RATE: int = 22050
const LUT_SIZE: int = 2048
const LUT_MASK: int = 2047

static var _sin_lut: PackedFloat32Array = PackedFloat32Array()


static func _ensure_luts() -> void:
	if _sin_lut.size() == LUT_SIZE:
		return
	_sin_lut.resize(LUT_SIZE)
	var step: float = TAU / float(LUT_SIZE)
	for i in range(LUT_SIZE):
		_sin_lut[i] = sin(float(i) * step)


static func get_sin_lut() -> PackedFloat32Array:
	if _sin_lut.size() != LUT_SIZE:
		_ensure_luts()
	return _sin_lut


static func note_to_hz(midi_note: float) -> float:
	return 440.0 * pow(2.0, (midi_note - 69.0) / 12.0)


static func make_buffer(duration_sec: float, mix_rate: int = DEFAULT_MIX_RATE) -> PackedFloat32Array:
	var n: int = maxi(1, int(round(duration_sec * float(mix_rate))))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	return buf


static func make_wav(samples: PackedFloat32Array, mix_rate: int = DEFAULT_MIX_RATE, loop: bool = false) -> AudioStreamWAV:
	var count: int = samples.size()
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var s: float = samples[i]
		if s > 1.0:
			s = 1.0
		elif s < -1.0:
			s = -1.0
		var iv: int = int(s * 32767.0)
		if iv < 0:
			iv += 65536
		var o: int = i * 2
		bytes[o] = iv & 255
		bytes[o + 1] = (iv >> 8) & 255

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = count
	else:
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return wav


static func make_white_noise(duration_sec: float, rng_seed: int = 1337, mix_rate: int = DEFAULT_MIX_RATE) -> PackedFloat32Array:
	var buf: PackedFloat32Array = make_buffer(duration_sec, mix_rate)
	var n: int = buf.size()
	var st: int = rng_seed & 0x7FFFFFFF
	if st == 0:
		st = 1337
	const INV_MAX: float = 1.0 / 1073741824.0
	for i in range(n):
		st ^= (st << 13) & 0x7FFFFFFF
		st ^= (st >> 17) & 0x7FFFFFFF
		st ^= (st << 5) & 0x7FFFFFFF
		buf[i] = float(st) * INV_MAX - 1.0
	return buf


static func make_pink_noise(duration_sec: float, rng_seed: int = 4242, mix_rate: int = DEFAULT_MIX_RATE) -> PackedFloat32Array:
	var buf: PackedFloat32Array = make_buffer(duration_sec, mix_rate)
	var n: int = buf.size()
	var st: int = rng_seed & 0x7FFFFFFF
	if st == 0:
		st = 4242
	const INV_MAX: float = 1.0 / 1073741824.0
	var b0: float = 0.0
	var b1: float = 0.0
	var b2: float = 0.0
	for i in range(n):
		st ^= (st << 13) & 0x7FFFFFFF
		st ^= (st >> 17) & 0x7FFFFFFF
		st ^= (st << 5) & 0x7FFFFFFF
		var w: float = float(st) * INV_MAX - 1.0
		b0 = 0.997 * b0 + w * 0.029
		b1 = 0.985 * b1 + w * 0.032
		b2 = 0.950 * b2 + w * 0.048
		buf[i] = (b0 + b1 + b2 + w * 0.18) * 1.4
	return buf


static func lowpass_1pole(buf: PackedFloat32Array, cutoff_hz: float, mix_rate: int = DEFAULT_MIX_RATE) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var dt: float = 1.0 / float(mix_rate)
	var rc: float = 1.0 / maxf(1.0, TAU * cutoff_hz)
	var alpha: float = clampf(dt / (rc + dt), 0.001, 1.0)
	var y: float = 0.0
	for i in range(n):
		y += alpha * (buf[i] - y)
		buf[i] = y


static func highpass_1pole(buf: PackedFloat32Array, cutoff_hz: float, mix_rate: int = DEFAULT_MIX_RATE) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var dt: float = 1.0 / float(mix_rate)
	var rc: float = 1.0 / maxf(1.0, TAU * cutoff_hz)
	var alpha: float = clampf(rc / (rc + dt), 0.001, 0.999)
	var y: float = 0.0
	var prev_x: float = 0.0
	for i in range(n):
		var x: float = buf[i]
		y = alpha * (y + x - prev_x)
		prev_x = x
		buf[i] = y


static func lowpass_biquad(buf: PackedFloat32Array, cutoff_hz: float, q: float = 0.707, mix_rate: int = DEFAULT_MIX_RATE) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var w0: float = TAU * clampf(cutoff_hz, 20.0, float(mix_rate) * 0.45) / float(mix_rate)
	var cw: float = cos(w0)
	var alpha: float = sin(w0) / (2.0 * maxf(0.1, q))
	var inv_a0: float = 1.0 / (1.0 + alpha)
	var b0: float = ((1.0 - cw) * 0.5) * inv_a0
	var b1: float = (1.0 - cw) * inv_a0
	var b2: float = b0
	var a1: float = (-2.0 * cw) * inv_a0
	var a2: float = (1.0 - alpha) * inv_a0
	var x1: float = 0.0
	var x2: float = 0.0
	var y1: float = 0.0
	var y2: float = 0.0
	for i in range(n):
		var x0: float = buf[i]
		var y0: float = b0 * x0 + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x0
		y2 = y1
		y1 = y0
		buf[i] = y0


static func highpass_biquad(buf: PackedFloat32Array, cutoff_hz: float, q: float = 0.707, mix_rate: int = DEFAULT_MIX_RATE) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var w0: float = TAU * clampf(cutoff_hz, 20.0, float(mix_rate) * 0.45) / float(mix_rate)
	var cw: float = cos(w0)
	var alpha: float = sin(w0) / (2.0 * maxf(0.1, q))
	var inv_a0: float = 1.0 / (1.0 + alpha)
	var b0: float = ((1.0 + cw) * 0.5) * inv_a0
	var b1: float = (-(1.0 + cw)) * inv_a0
	var b2: float = b0
	var a1: float = (-2.0 * cw) * inv_a0
	var a2: float = (1.0 - alpha) * inv_a0
	var x1: float = 0.0
	var x2: float = 0.0
	var y1: float = 0.0
	var y2: float = 0.0
	for i in range(n):
		var x0: float = buf[i]
		var y0: float = b0 * x0 + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x0
		y2 = y1
		y1 = y0
		buf[i] = y0


static func bandpass_biquad(buf: PackedFloat32Array, center_hz: float, q: float = 1.5, mix_rate: int = DEFAULT_MIX_RATE) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var w0: float = TAU * clampf(center_hz, 20.0, float(mix_rate) * 0.45) / float(mix_rate)
	var cw: float = cos(w0)
	var alpha: float = sin(w0) / (2.0 * maxf(0.1, q))
	var inv_a0: float = 1.0 / (1.0 + alpha)
	var b0: float = alpha * inv_a0
	var b2: float = -alpha * inv_a0
	var a1: float = (-2.0 * cw) * inv_a0
	var a2: float = (1.0 - alpha) * inv_a0
	var x1: float = 0.0
	var x2: float = 0.0
	var y1: float = 0.0
	var y2: float = 0.0
	for i in range(n):
		var x0: float = buf[i]
		var y0: float = b0 * x0 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x0
		y2 = y1
		y1 = y0
		buf[i] = y0


static func soft_clip(buf: PackedFloat32Array, drive: float = 1.5) -> void:
	var n: int = buf.size()
	var norm: float = 1.0 / maxf(0.01, tanh(drive))
	for i in range(n):
		buf[i] = tanh(buf[i] * drive) * norm


static func normalize_buf(buf: PackedFloat32Array, peak: float = 0.9) -> void:
	var n: int = buf.size()
	var max_abs: float = 0.0
	for i in range(n):
		var a: float = absf(buf[i])
		if a > max_abs:
			max_abs = a
	if max_abs < 0.0001:
		return
	var scale: float = peak / max_abs
	for i in range(n):
		buf[i] *= scale


static func fade_edges(buf: PackedFloat32Array, fade_in_sec: float, fade_out_sec: float, mix_rate: int = DEFAULT_MIX_RATE) -> void:
	var n: int = buf.size()
	var fi: int = mini(n, int(fade_in_sec * float(mix_rate)))
	var fo: int = mini(n, int(fade_out_sec * float(mix_rate)))
	if fi > 1:
		var inv_fi: float = 1.0 / float(fi)
		for i in range(fi):
			buf[i] *= float(i) * inv_fi
	if fo > 1:
		var inv_fo: float = 1.0 / float(fo)
		var start: int = n - fo
		for i in range(fo):
			buf[start + i] *= float(fo - i) * inv_fo


## Fast lightweight multi-tap comb reverb with optional damping and circular wrap for loops.
static func apply_comb_reverb(buf: PackedFloat32Array, mix: float = 0.24, feedback: float = 0.52, mix_rate: int = DEFAULT_MIX_RATE, wrap_loop: bool = false) -> void:
	var n: int = buf.size()
	if n < 64 or mix <= 0.0:
		return
	var scale: float = float(mix_rate) / 22050.0
	var d1: int = maxi(16, int(1051.0 * scale))
	var d2: int = maxi(16, int(1579.0 * scale))
	var d3: int = maxi(16, int(2333.0 * scale))
	if d1 >= n or d2 >= n or d3 >= n:
		return
	var c1: PackedFloat32Array = PackedFloat32Array()
	var c2: PackedFloat32Array = PackedFloat32Array()
	var c3: PackedFloat32Array = PackedFloat32Array()
	c1.resize(d1)
	c2.resize(d2)
	c3.resize(d3)
	var i1: int = 0
	var i2: int = 0
	var i3: int = 0
	var fb: float = clampf(feedback, 0.0, 0.85)
	var damp1: float = 0.0
	var damp2: float = 0.0
	var damp3: float = 0.0
	var dry_mix: float = 1.0 - mix * 0.45
	var wet_gain: float = mix * 0.36

	# Prime comb lines with the tail of a looping buffer so the loop seam rings cleanly.
	if wrap_loop:
		var warm: int = mini(n, d3 * 2)
		var start_w: int = n - warm
		for k in range(warm):
			var xw: float = buf[start_w + k]
			damp1 = damp1 * 0.35 + c1[i1] * 0.65
			c1[i1] = xw + damp1 * fb
			damp2 = damp2 * 0.40 + c2[i2] * 0.60
			c2[i2] = xw + damp2 * fb
			damp3 = damp3 * 0.45 + c3[i3] * 0.55
			c3[i3] = xw + damp3 * fb
			i1 += 1
			if i1 == d1:
				i1 = 0
			i2 += 1
			if i2 == d2:
				i2 = 0
			i3 += 1
			if i3 == d3:
				i3 = 0

	for i in range(n):
		var x: float = buf[i]
		var o1: float = c1[i1]
		var o2: float = c2[i2]
		var o3: float = c3[i3]
		damp1 = damp1 * 0.35 + o1 * 0.65
		damp2 = damp2 * 0.40 + o2 * 0.60
		damp3 = damp3 * 0.45 + o3 * 0.55
		c1[i1] = x + damp1 * fb
		c2[i2] = x + damp2 * fb
		c3[i3] = x + damp3 * fb
		i1 += 1
		if i1 == d1:
			i1 = 0
		i2 += 1
		if i2 == d2:
			i2 = 0
		i3 += 1
		if i3 == d3:
			i3 = 0
		buf[i] = x * dry_mix + (o1 + o2 + o3) * wet_gain


static func mix_into(dst: PackedFloat32Array, src: PackedFloat32Array, start_sec: float, gain: float = 1.0, mix_rate: int = DEFAULT_MIX_RATE, wrap_loop: bool = false) -> void:
	var n: int = dst.size()
	var m: int = src.size()
	if n == 0 or m == 0:
		return
	var start_idx: int = int(start_sec * float(mix_rate))
	if wrap_loop:
		var idx: int = start_idx % n
		if idx < 0:
			idx += n
		for i in range(m):
			dst[idx] += src[i] * gain
			idx += 1
			if idx == n:
				idx = 0
	else:
		if start_idx >= n:
			return
		var src_off: int = 0
		if start_idx < 0:
			src_off = -start_idx
			start_idx = 0
		var count: int = mini(m - src_off, n - start_idx)
		for i in range(count):
			dst[start_idx + i] += src[src_off + i] * gain


static func add_white_noise(buf: PackedFloat32Array, start_sec: float, dur_sec: float, amp: float, attack_sec: float, decay_rate: float, rng_seed: int = 1337, mix_rate: int = DEFAULT_MIX_RATE, wrap_loop: bool = false) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var count: int = maxi(1, int(dur_sec * float(mix_rate)))
	var atk: int = maxi(1, int(attack_sec * float(mix_rate)))
	var start_idx: int = int(start_sec * float(mix_rate))
	var decay_mul: float = exp(-decay_rate / float(mix_rate))
	var inv_atk: float = 1.0 / float(atk)
	var env: float = 1.0
	var st: int = rng_seed & 0x7FFFFFFF
	if st == 0:
		st = 1337
	const INV_MAX: float = 1.0 / 1073741824.0
	if wrap_loop:
		var idx: int = start_idx % n
		if idx < 0:
			idx += n
		for i in range(count):
			st ^= (st << 13) & 0x7FFFFFFF
			st ^= (st >> 17) & 0x7FFFFFFF
			st ^= (st << 5) & 0x7FFFFFFF
			var w: float = float(st) * INV_MAX - 1.0
			var a_env: float = float(i) * inv_atk if i < atk else env
			buf[idx] += w * a_env * amp
			if i >= atk:
				env *= decay_mul
			idx += 1
			if idx == n:
				idx = 0
	else:
		if start_idx >= n or start_idx < 0:
			return
		count = mini(count, n - start_idx)
		for i in range(count):
			st ^= (st << 13) & 0x7FFFFFFF
			st ^= (st >> 17) & 0x7FFFFFFF
			st ^= (st << 5) & 0x7FFFFFFF
			var w: float = float(st) * INV_MAX - 1.0
			var a_env: float = float(i) * inv_atk if i < atk else env
			buf[start_idx + i] += w * a_env * amp
			if i >= atk:
				env *= decay_mul


## FM bell synthesizer (inharmonic ratios give authentic tubular bells, celesta, & sword shimmer).
static func add_fm_bell(buf: PackedFloat32Array, start_sec: float, dur_sec: float, freq_hz: float, mod_ratio: float, mod_index: float, amp: float, decay_sec: float, mod_decay_sec: float = 0.4, mix_rate: int = DEFAULT_MIX_RATE, wrap_loop: bool = false) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var lut: PackedFloat32Array = get_sin_lut()
	var sr: float = float(mix_rate)
	var count: int = maxi(1, int(dur_sec * sr))
	var start_idx: int = int(start_sec * sr)
	var c_inc: float = freq_hz * float(LUT_SIZE) / sr
	var m_inc: float = freq_hz * mod_ratio * float(LUT_SIZE) / sr
	var c_phase: float = 0.0
	var m_phase: float = 0.0
	var env: float = 1.0
	var m_env: float = 1.0
	var env_mul: float = exp(-4.5 / maxf(0.01, decay_sec * sr))
	var m_mul: float = exp(-4.5 / maxf(0.01, mod_decay_sec * sr))
	var idx_scale: float = mod_index * (float(LUT_SIZE) / TAU)
	var atk: int = maxi(1, int(0.004 * sr))
	var inv_atk: float = 1.0 / float(atk)

	if wrap_loop:
		var idx: int = start_idx % n
		if idx < 0:
			idx += n
		for i in range(count):
			var mod_v: float = lut[int(m_phase) & LUT_MASK] * m_env * idx_scale
			var sample: float = lut[int(c_phase + mod_v) & LUT_MASK]
			var e: float = env * amp
			if i < atk:
				e *= float(i) * inv_atk
			buf[idx] += sample * e
			c_phase += c_inc
			m_phase += m_inc
			env *= env_mul
			m_env *= m_mul
			idx += 1
			if idx == n:
				idx = 0
	else:
		if start_idx >= n or start_idx < 0:
			return
		count = mini(count, n - start_idx)
		for i in range(count):
			var mod_v: float = lut[int(m_phase) & LUT_MASK] * m_env * idx_scale
			var sample: float = lut[int(c_phase + mod_v) & LUT_MASK]
			var e: float = env * amp
			if i < atk:
				e *= float(i) * inv_atk
			buf[start_idx + i] += sample * e
			c_phase += c_inc
			m_phase += m_inc
			env *= env_mul
			m_env *= m_mul


## Modal metallic resonator stack for steel clashes, armor clangs, & cathedral iron rings.
static func add_metallic_ring(buf: PackedFloat32Array, start_sec: float, dur_sec: float, base_hz: float, amp: float, decay_sec: float, brightness: float = 1.0, mix_rate: int = DEFAULT_MIX_RATE, wrap_loop: bool = false) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var lut: PackedFloat32Array = get_sin_lut()
	var sr: float = float(mix_rate)
	var count: int = maxi(1, int(dur_sec * sr))
	var start_idx: int = int(start_sec * sr)
	var ratios: Array[float] = [1.0, 1.497, 2.091, 2.756, 3.613, 4.789]
	var gains: Array[float] = [1.0, 0.72, 0.56 * brightness, 0.44 * brightness, 0.30 * brightness, 0.18 * brightness]
	var phases: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	var incs: PackedFloat32Array = PackedFloat32Array()
	var envs: PackedFloat32Array = PackedFloat32Array()
	var muls: PackedFloat32Array = PackedFloat32Array()
	incs.resize(6)
	envs.resize(6)
	muls.resize(6)
	for k in range(6):
		incs[k] = base_hz * ratios[k] * float(LUT_SIZE) / sr
		envs[k] = gains[k]
		var mode_dec: float = decay_sec / (1.0 + float(k) * 0.42)
		muls[k] = exp(-4.6 / maxf(0.01, mode_dec * sr))

	var atk: int = maxi(1, int(0.002 * sr))
	var inv_atk: float = 1.0 / float(atk)
	var scale: float = amp * 0.32

	if wrap_loop:
		var idx: int = start_idx % n
		if idx < 0:
			idx += n
		for i in range(count):
			var sum: float = 0.0
			for k in range(6):
				sum += lut[int(phases[k]) & LUT_MASK] * envs[k]
				phases[k] += incs[k]
				envs[k] *= muls[k]
			if i < atk:
				sum *= float(i) * inv_atk
			buf[idx] += sum * scale
			idx += 1
			if idx == n:
				idx = 0
	else:
		if start_idx >= n or start_idx < 0:
			return
		count = mini(count, n - start_idx)
		for i in range(count):
			var sum: float = 0.0
			for k in range(6):
				sum += lut[int(phases[k]) & LUT_MASK] * envs[k]
				phases[k] += incs[k]
				envs[k] *= muls[k]
			if i < atk:
				sum *= float(i) * inv_atk
			buf[start_idx + i] += sum * scale


## Warm detuned saw/triangle string ensemble note with built-in gentle lowpass warmth.
static func add_string_note(buf: PackedFloat32Array, start_sec: float, dur_sec: float, freq_hz: float, amp: float, attack_sec: float = 0.08, release_sec: float = 0.16, detune: float = 0.004, brightness: float = 0.5, mix_rate: int = DEFAULT_MIX_RATE, wrap_loop: bool = false) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var sr: float = float(mix_rate)
	var count: int = maxi(1, int(dur_sec * sr))
	var start_idx: int = int(start_sec * sr)
	var atk: int = maxi(1, int(attack_sec * sr))
	var rel: int = maxi(1, int(release_sec * sr))
	var rel_start: int = maxi(atk, count - rel)
	var inv_atk: float = 1.0 / float(atk)
	var inv_rel: float = 1.0 / float(rel)
	var inc1: float = freq_hz * (1.0 - detune) / sr
	var inc2: float = freq_hz * (1.0 + detune) / sr
	var inc3: float = (freq_hz * 0.5) / sr
	var p1: float = 0.0
	var p2: float = 0.37
	var p3: float = 0.11
	var lp: float = 0.0
	var lp_a: float = clampf(0.06 + brightness * 0.38, 0.04, 0.65)
	var scale: float = amp * 0.36

	var idx: int = start_idx
	if wrap_loop:
		idx = start_idx % n
		if idx < 0:
			idx += n
	else:
		if start_idx >= n or start_idx < 0:
			return
		count = mini(count, n - start_idx)

	for i in range(count):
		var env: float = 1.0
		if i < atk:
			env = float(i) * inv_atk
		elif i >= rel_start:
			env = float(count - i) * inv_rel
		var s1: float = p1 * 2.0 - 1.0
		var s2: float = p2 * 2.0 - 1.0
		var tri: float = 1.0 - 4.0 * absf(p3 - 0.5)
		var raw: float = s1 + s2 + tri * 0.85
		lp += lp_a * (raw - lp)
		buf[idx] += lp * env * scale
		p1 += inc1
		if p1 >= 1.0:
			p1 -= 1.0
		p2 += inc2
		if p2 >= 1.0:
			p2 -= 1.0
		p3 += inc3
		if p3 >= 1.0:
			p3 -= 1.0
		idx += 1
		if wrap_loop and idx == n:
			idx = 0


## Dark low-brass horn/trombone stack with harmonic bite and slight swell.
static func add_brass_note(buf: PackedFloat32Array, start_sec: float, dur_sec: float, freq_hz: float, amp: float, attack_sec: float = 0.05, release_sec: float = 0.12, grit: float = 0.5, mix_rate: int = DEFAULT_MIX_RATE, wrap_loop: bool = false) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var sr: float = float(mix_rate)
	var count: int = maxi(1, int(dur_sec * sr))
	var start_idx: int = int(start_sec * sr)
	var atk: int = maxi(1, int(attack_sec * sr))
	var rel: int = maxi(1, int(release_sec * sr))
	var rel_start: int = maxi(atk, count - rel)
	var inv_atk: float = 1.0 / float(atk)
	var inv_rel: float = 1.0 / float(rel)
	var inc1: float = freq_hz / sr
	var inc2: float = (freq_hz * 1.003) / sr
	var p1: float = 0.0
	var p2: float = 0.25
	var lp: float = 0.0
	var drive: float = 1.1 + grit * 1.3
	var scale: float = amp * 0.42

	var idx: int = start_idx
	if wrap_loop:
		idx = start_idx % n
		if idx < 0:
			idx += n
	else:
		if start_idx >= n or start_idx < 0:
			return
		count = mini(count, n - start_idx)

	for i in range(count):
		var env: float = 1.0
		if i < atk:
			env = float(i) * inv_atk
		elif i >= rel_start:
			env = float(count - i) * inv_rel
		var s: float = (p1 * 2.0 - 1.0) * 0.55 + (p2 * 2.0 - 1.0) * 0.55
		var br: float = 0.08 + env * (0.28 + grit * 0.22)
		lp += clampf(br, 0.06, 0.72) * (s - lp)
		buf[idx] += tanh(lp * drive) * env * scale
		p1 += inc1
		if p1 >= 1.0:
			p1 -= 1.0
		p2 += inc2
		if p2 >= 1.0:
			p2 -= 1.0
		idx += 1
		if wrap_loop and idx == n:
			idx = 0


## Gothic cathedral organ drawbar voice.
static func add_organ_note(buf: PackedFloat32Array, start_sec: float, dur_sec: float, freq_hz: float, amp: float, attack_sec: float = 0.02, release_sec: float = 0.14, mix_rate: int = DEFAULT_MIX_RATE, wrap_loop: bool = false) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var lut: PackedFloat32Array = get_sin_lut()
	var sr: float = float(mix_rate)
	var count: int = maxi(1, int(dur_sec * sr))
	var start_idx: int = int(start_sec * sr)
	var atk: int = maxi(1, int(attack_sec * sr))
	var rel: int = maxi(1, int(release_sec * sr))
	var rel_start: int = maxi(atk, count - rel)
	var inv_atk: float = 1.0 / float(atk)
	var inv_rel: float = 1.0 / float(rel)
	var inc: float = freq_hz * float(LUT_SIZE) / sr
	var p: float = 0.0
	var scale: float = amp * 0.34

	var idx: int = start_idx
	if wrap_loop:
		idx = start_idx % n
		if idx < 0:
			idx += n
	else:
		if start_idx >= n or start_idx < 0:
			return
		count = mini(count, n - start_idx)

	for i in range(count):
		var env: float = 1.0
		if i < atk:
			env = float(i) * inv_atk
		elif i >= rel_start:
			env = float(count - i) * inv_rel
		var s: float = (
			lut[int(p * 0.5) & LUT_MASK] * 0.55
			+ lut[int(p) & LUT_MASK] * 0.85
			+ lut[int(p * 2.0) & LUT_MASK] * 0.52
			+ lut[int(p * 3.0) & LUT_MASK] * 0.32
			+ lut[int(p * 4.0) & LUT_MASK] * 0.22
		)
		buf[idx] += s * env * scale
		p += inc
		idx += 1
		if wrap_loop and idx == n:
			idx = 0


## Formant vowel choir pad ("AH", "OO", "EH", "OH") using dual resonant state-variable filters.
static func add_choir_note(buf: PackedFloat32Array, start_sec: float, dur_sec: float, freq_hz: float, vowel: String, amp: float, attack_sec: float = 0.16, release_sec: float = 0.24, mix_rate: int = DEFAULT_MIX_RATE, wrap_loop: bool = false) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var sr: float = float(mix_rate)
	var count: int = maxi(1, int(dur_sec * sr))
	var start_idx: int = int(start_sec * sr)
	var atk: int = maxi(1, int(attack_sec * sr))
	var rel: int = maxi(1, int(release_sec * sr))
	var rel_start: int = maxi(atk, count - rel)
	var inv_atk: float = 1.0 / float(atk)
	var inv_rel: float = 1.0 / float(rel)

	var f1_hz: float = 700.0
	var f2_hz: float = 1220.0
	match vowel.to_upper():
		"OO":
			f1_hz = 320.0
			f2_hz = 800.0
		"OH":
			f1_hz = 460.0
			f2_hz = 880.0
		"EH":
			f1_hz = 560.0
			f2_hz = 1850.0
		_:
			f1_hz = 710.0
			f2_hz = 1180.0

	var f1: float = clampf(2.0 * sin(PI * f1_hz / sr), 0.02, 0.95)
	var f2: float = clampf(2.0 * sin(PI * f2_hz / sr), 0.02, 0.95)
	var q_damp: float = 0.16
	var lp1: float = 0.0
	var bp1: float = 0.0
	var lp2: float = 0.0
	var bp2: float = 0.0

	var lut: PackedFloat32Array = get_sin_lut()
	var inc1: float = freq_hz * 0.996 / sr
	var inc2: float = freq_hz * 1.004 / sr
	var vib_inc: float = 5.1 * float(LUT_SIZE) / sr
	var vib_p: float = 0.0
	var p1: float = 0.0
	var p2: float = 0.43
	var scale: float = amp * 0.30

	var idx: int = start_idx
	if wrap_loop:
		idx = start_idx % n
		if idx < 0:
			idx += n
	else:
		if start_idx >= n or start_idx < 0:
			return
		count = mini(count, n - start_idx)

	for i in range(count):
		var env: float = 1.0
		if i < atk:
			env = float(i) * inv_atk
		elif i >= rel_start:
			env = float(count - i) * inv_rel
		var vib: float = 1.0 + lut[int(vib_p) & LUT_MASK] * 0.0045
		vib_p += vib_inc
		var exc: float = (p1 * 2.0 - 1.0) + (p2 * 2.0 - 1.0)
		p1 += inc1 * vib
		if p1 >= 1.0:
			p1 -= 1.0
		p2 += inc2 * vib
		if p2 >= 1.0:
			p2 -= 1.0

		var hp1: float = exc - lp1 - q_damp * bp1
		bp1 += f1 * hp1
		lp1 += f1 * bp1
		var hp2: float = exc - lp2 - q_damp * bp2
		bp2 += f2 * hp2
		lp2 += f2 * bp2

		buf[idx] += (bp1 * 0.85 + bp2 * 0.55) * env * scale
		idx += 1
		if wrap_loop and idx == n:
			idx = 0


## Pitch-drop timpani / taiko war drum with optional skin slap transient.
static func add_timpani(buf: PackedFloat32Array, start_sec: float, dur_sec: float, start_hz: float, end_hz: float, amp: float, decay_sec: float = 0.35, punch: float = 0.4, mix_rate: int = DEFAULT_MIX_RATE, wrap_loop: bool = false) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var lut: PackedFloat32Array = get_sin_lut()
	var sr: float = float(mix_rate)
	var count: int = maxi(1, int(dur_sec * sr))
	var start_idx: int = int(start_sec * sr)
	var phase: float = 0.0
	var env: float = 1.0
	var p_env: float = 1.0
	var env_mul: float = exp(-4.5 / maxf(0.01, decay_sec * sr))
	var pitch_mul: float = exp(-12.0 / maxf(0.02, decay_sec * sr))
	var hit_env: float = 1.0
	var hit_mul: float = exp(-1.0 / maxf(0.002, 0.012 * sr))
	var st: int = 8191
	const INV_MAX: float = 1.0 / 1073741824.0
	var lut_scale: float = float(LUT_SIZE) / sr
	var df: float = start_hz - end_hz

	var idx: int = start_idx
	if wrap_loop:
		idx = start_idx % n
		if idx < 0:
			idx += n
	else:
		if start_idx >= n or start_idx < 0:
			return
		count = mini(count, n - start_idx)

	for i in range(count):
		var hz: float = end_hz + df * p_env
		phase += hz * lut_scale
		var body: float = lut[int(phase) & LUT_MASK] + lut[int(phase * 1.59) & LUT_MASK] * 0.20
		st ^= (st << 13) & 0x7FFFFFFF
		st ^= (st >> 17) & 0x7FFFFFFF
		st ^= (st << 5) & 0x7FFFFFFF
		var slap: float = (float(st) * INV_MAX - 1.0) * hit_env * punch
		buf[idx] += (body * env + slap) * amp
		env *= env_mul
		p_env *= pitch_mul
		hit_env *= hit_mul
		idx += 1
		if wrap_loop and idx == n:
			idx = 0


## Ominous metallic sleigh-bell jingle hit (cluster of bright inharmonic partials + crisp shimmer).
static func add_sleigh_bell_hit(buf: PackedFloat32Array, start_sec: float, amp: float, bright_hz: float = 4200.0, rng_seed: int = 777, mix_rate: int = DEFAULT_MIX_RATE, wrap_loop: bool = false) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var lut: PackedFloat32Array = get_sin_lut()
	var sr: float = float(mix_rate)
	var count: int = maxi(1, int(0.11 * sr))
	var start_idx: int = int(start_sec * sr)
	var st: int = rng_seed & 0x7FFFFFFF
	if st == 0:
		st = 777
	const INV_MAX: float = 1.0 / 1073741824.0
	var lut_scale: float = float(LUT_SIZE) / sr
	var i1: float = (bright_hz * 0.89) * lut_scale
	var i2: float = (bright_hz * 1.13) * lut_scale
	var i3: float = (bright_hz * 1.47) * lut_scale
	var i4: float = (bright_hz * 1.81) * lut_scale
	var p1: float = 0.0
	var p2: float = 0.0
	var p3: float = 0.0
	var p4: float = 0.0
	var env: float = 1.0
	var env_mul: float = exp(-4.8 / maxf(0.01, 0.095 * sr))
	var atk: int = maxi(1, int(0.004 * sr))
	var inv_atk: float = 1.0 / float(atk)

	var idx: int = start_idx
	if wrap_loop:
		idx = start_idx % n
		if idx < 0:
			idx += n
	else:
		if start_idx >= n or start_idx < 0:
			return
		count = mini(count, n - start_idx)

	for i in range(count):
		st ^= (st << 13) & 0x7FFFFFFF
		st ^= (st >> 17) & 0x7FFFFFFF
		st ^= (st << 5) & 0x7FFFFFFF
		var shimmer: float = (float(st) * INV_MAX - 1.0) * 0.25
		var bells: float = (
			lut[int(p1) & LUT_MASK] * 0.36
			+ lut[int(p2) & LUT_MASK] * 0.30
			+ lut[int(p3) & LUT_MASK] * 0.24
			+ lut[int(p4) & LUT_MASK] * 0.16
		)
		var e: float = env * amp
		if i < atk:
			e *= float(i) * inv_atk
		buf[idx] += (bells + shimmer) * e
		p1 += i1
		p2 += i2
		p3 += i3
		p4 += i4
		env *= env_mul
		idx += 1
		if wrap_loop and idx == n:
			idx = 0


## Swept resonant noise whoosh for blade swings, fire surges, and rushing frost wind.
static func add_whoosh(buf: PackedFloat32Array, start_sec: float, dur_sec: float, f_start: float, f_end: float, q: float, amp: float, peak_pos: float = 0.42, rng_seed: int = 999, mix_rate: int = DEFAULT_MIX_RATE, wrap_loop: bool = false) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var sr: float = float(mix_rate)
	var count: int = maxi(1, int(dur_sec * sr))
	var start_idx: int = int(start_sec * sr)
	var lp: float = 0.0
	var bp: float = 0.0
	var damp: float = clampf(1.0 / maxf(0.4, q), 0.22, 1.2)
	var st: int = rng_seed & 0x7FFFFFFF
	if st == 0:
		st = 999
	const INV_MAX: float = 1.0 / 1073741824.0
	var inv_c: float = 1.0 / float(count)
	var pk: float = clampf(peak_pos, 0.05, 0.95)
	var inv_pk: float = 1.0 / pk
	var inv_tail: float = 1.0 / (1.0 - pk)

	var idx: int = start_idx
	if wrap_loop:
		idx = start_idx % n
		if idx < 0:
			idx += n
	else:
		if start_idx >= n or start_idx < 0:
			return
		count = mini(count, n - start_idx)

	for i in range(count):
		var t: float = float(i) * inv_c
		var env: float = (t * inv_pk) if t < pk else ((1.0 - t) * inv_tail)
		env = env * env * (3.0 - 2.0 * env)
		var hz: float = lerpf(f_start, f_end, t)
		var f: float = clampf(2.0 * sin(PI * clampf(hz, 40.0, sr * 0.42) / sr), 0.02, 1.15)
		st ^= (st << 13) & 0x7FFFFFFF
		st ^= (st >> 17) & 0x7FFFFFFF
		st ^= (st << 5) & 0x7FFFFFFF
		var x: float = float(st) * INV_MAX - 1.0
		var hp: float = x - lp - damp * bp
		bp += f * hp
		lp += f * bp
		buf[idx] += bp * env * amp
		idx += 1
		if wrap_loop and idx == n:
			idx = 0


static func add_tone_sweep(buf: PackedFloat32Array, start_sec: float, dur_sec: float, f_start: float, f_end: float, amp: float, decay_sec: float, mix_rate: int = DEFAULT_MIX_RATE, wrap_loop: bool = false) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var lut: PackedFloat32Array = get_sin_lut()
	var sr: float = float(mix_rate)
	var count: int = maxi(1, int(dur_sec * sr))
	var start_idx: int = int(start_sec * sr)
	var phase: float = 0.0
	var env: float = 1.0
	var env_mul: float = exp(-4.5 / maxf(0.01, decay_sec * sr))
	var lut_scale: float = float(LUT_SIZE) / sr
	var inv_c: float = 1.0 / float(count)
	var atk: int = maxi(1, int(0.003 * sr))
	var inv_atk: float = 1.0 / float(atk)

	var idx: int = start_idx
	if wrap_loop:
		idx = start_idx % n
		if idx < 0:
			idx += n
	else:
		if start_idx >= n or start_idx < 0:
			return
		count = mini(count, n - start_idx)

	for i in range(count):
		var t: float = float(i) * inv_c
		var hz: float = lerpf(f_start, f_end, t)
		phase += hz * lut_scale
		var e: float = env * amp
		if i < atk:
			e *= float(i) * inv_atk
		buf[idx] += lut[int(phase) & LUT_MASK] * e
		env *= env_mul
		idx += 1
		if wrap_loop and idx == n:
			idx = 0


## Deep demonic formant "HO" syllable for Saint Nicholas' booming war-laugh.
static func add_formant_ho(buf: PackedFloat32Array, start_sec: float, dur_sec: float, pitch_start_hz: float, pitch_end_hz: float, amp: float, breath_amp: float = 0.18, rng_seed: int = 666, mix_rate: int = DEFAULT_MIX_RATE, wrap_loop: bool = false) -> void:
	var n: int = buf.size()
	if n == 0:
		return
	var sr: float = float(mix_rate)
	var count: int = maxi(1, int(dur_sec * sr))
	var start_idx: int = int(start_sec * sr)
	var inv_c: float = 1.0 / float(count)
	var p1: float = 0.0
	var p_sub: float = 0.25
	var f1: float = clampf(2.0 * sin(PI * 410.0 / sr), 0.02, 0.9)
	var f2: float = clampf(2.0 * sin(PI * 790.0 / sr), 0.02, 0.9)
	var q_damp: float = 0.14
	var lp1: float = 0.0
	var bp1: float = 0.0
	var lp2: float = 0.0
	var bp2: float = 0.0
	var st: int = rng_seed & 0x7FFFFFFF
	if st == 0:
		st = 666
	const INV_MAX: float = 1.0 / 1073741824.0

	var idx: int = start_idx
	if wrap_loop:
		idx = start_idx % n
		if idx < 0:
			idx += n
	else:
		if start_idx >= n or start_idx < 0:
			return
		count = mini(count, n - start_idx)

	for i in range(count):
		var t: float = float(i) * inv_c
		var hz: float = lerpf(pitch_start_hz, pitch_end_hz, t * t)
		# Voiced glottal pulse train + sub-octave monster growl
		var v_env: float = 0.0
		if t < 0.09:
			v_env = t / 0.09
		elif t < 0.58:
			v_env = 1.0 - (t - 0.09) * 0.18
		else:
			v_env = maxf(0.0, (1.0 - t) / 0.42) * 0.91
		var h_breath: float = maxf(0.0, 1.0 - t * 4.5)
		st ^= (st << 13) & 0x7FFFFFFF
		st ^= (st >> 17) & 0x7FFFFFFF
		st ^= (st << 5) & 0x7FFFFFFF
		var noise: float = float(st) * INV_MAX - 1.0

		var saw: float = (p1 * 2.0 - 1.0) * 0.72 + (p_sub * 2.0 - 1.0) * 0.48
		var exc: float = tanh(saw * 1.9) * v_env + noise * (breath_amp * h_breath + 0.06 * v_env)
		p1 += hz / sr
		if p1 >= 1.0:
			p1 -= 1.0
		p_sub += (hz * 0.5) / sr
		if p_sub >= 1.0:
			p_sub -= 1.0

		var hp1: float = exc - lp1 - q_damp * bp1
		bp1 += f1 * hp1
		lp1 += f1 * bp1
		var hp2: float = exc - lp2 - q_damp * bp2
		bp2 += f2 * hp2
		lp2 += f2 * bp2

		buf[idx] += (bp1 * 0.92 + bp2 * 0.48 + exc * 0.14) * amp
		idx += 1
		if wrap_loop and idx == n:
			idx = 0
