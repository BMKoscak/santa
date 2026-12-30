shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform vec4 trail_color : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 8.0) = 2.6;
uniform float noise_scale = 6.0;
uniform float breakup_strength : hint_range(0.0, 1.0) = 0.45;
uniform float motion_blur_strength : hint_range(0.0, 1.0) = 0.62;
uniform float time_offset = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	// V = 1.0 at blade edge/tip, V = 0.0 fading out to trail tail; feather the leading edge too
	float v_fade = pow(clamp(UV.y, 0.0, 1.0), 1.65) * smoothstep(1.0, 0.86, UV.y);
	// U = 0.0 base -> U = 1.0 tip (bright razor ribbon along tip edge)
	float tip_boost = smoothstep(0.50, 1.0, UV.x) * 0.34;
	float razor_edge = exp(-pow((1.0 - UV.x) / 0.05, 2.0)) * 0.8 * pow(clamp(UV.y, 0.0, 1.0), 0.7) * smoothstep(1.0, 0.90, UV.y);

	// Analytical frost/ember breakup streaks flowing backward along trail
	vec2 n_uv = vec2(UV.x * noise_scale * 0.7, UV.y * noise_scale * 1.4 - (TIME + time_offset) * 3.5);
	float n1 = noise2(n_uv);
	float n2 = noise2(n_uv * 2.2 + vec2(3.1, -1.7));
	float n_val = n1 * 0.65 + n2 * 0.35;

	float breakup = mix(1.0, smoothstep(0.18, 0.86, n_val + UV.y * 0.35), breakup_strength);
	float sparks = smoothstep(0.76, 0.96, n2) * v_fade * tip_boost;
	float soft_smear = smoothstep(0.20, 0.88, n_val) * v_fade * motion_blur_strength * 0.18;

	// Keep the inner shaft near the grip clear so swings carve a razor outer crescent arc
	float blade_mask = smoothstep(0.56, 0.84, UV.x);
	float alpha = clamp((v_fade * tip_boost * breakup + soft_smear + razor_edge) * blade_mask * COLOR.a, 0.0, 1.0);
	vec3 tint = trail_color.rgb * COLOR.rgb;
	vec3 col = mix(tint, vec3(1.0, 0.97, 0.92), clamp(razor_edge * 0.8 + sparks * 0.65, 0.0, 1.0));

	ALBEDO = col * min(intensity, 3.0) * 0.6;
	ALPHA = alpha;
}
