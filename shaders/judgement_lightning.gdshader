shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 bolt_color : source_color = vec4(1.0, 0.14, 0.20, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.82, 0.56, 1.0);
uniform float intensity : hint_range(0.0, 5.0) = 2.0;
uniform float flicker_speed = 19.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.92;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	float u = f * f * (3.0 - 2.0 * f);
	return mix(hash11(i), hash11(i + 1.0), u);
}

float jagged_arc(float x, float y, float seed, float time_step, float amp, float thickness) {
	float j1 = (noise1(y * 9.0 + seed * 17.3 + time_step * 7.1) - 0.5) * amp;
	float j2 = (noise1(y * 23.0 - seed * 31.7 + time_step * 13.7) - 0.5) * (amp * 0.42);
	float j3 = (noise1(y * 47.0 + seed * 11.1 - time_step * 5.3) - 0.5) * (amp * 0.18);
	float dist = abs(x - (j1 + j2 + j3));
	float core = exp(-pow(dist / max(thickness, 0.002), 2.0));
	float glow = exp(-dist / max(thickness * 4.5, 0.01)) * 0.52;
	return core + glow;
}

void fragment() {
	float t = TIME;
	float step_t = floor(t * flicker_speed) * 0.37;
	float u = UV.x;
	float v = UV.y;

	// Soft fresnel falloff so cylinder never reads with hard geometric edges
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel_soft = pow(ndv, 1.35);

	// Wrap coordinate around cylinder / centered flat card
	float x_centered = sin(u * 6.2831853) * 0.5;
	float bolt_main = jagged_arc(x_centered, v, 1.0, step_t, 0.34, 0.022);
	float bolt_branch1 = jagged_arc(x_centered - 0.11, v * 1.15, 3.7, step_t + 1.9, 0.42, 0.014) * smoothstep(0.05, 0.55, v);
	float bolt_branch2 = jagged_arc(x_centered + 0.13, v * 0.92, 7.2, step_t - 2.3, 0.46, 0.013) * smoothstep(0.10, 0.72, 1.0 - v);

	// Secondary helical plasma filaments spiraling up the column
	float helix1 = sin((u * 6.2831853 * 2.0 + v * 14.0) - t * 9.5 + noise1(v * 8.0 + t * 4.0) * 1.8);
	float helix2 = sin((u * 6.2831853 * 3.0 - v * 18.0) - t * 12.2);
	float filament = pow(max(0.0, helix1), 8.0) * 0.75 + pow(max(0.0, helix2), 10.0) * 0.55;

	// Soft vertical ionization core + crisp base/top taper
	float vertical_env = smoothstep(0.0, 0.06, v) * smoothstep(1.0, 0.92, v);
	float flicker = 0.76 + 0.24 * sin(t * 53.0 + hash11(step_t) * 6.28);
	float plasma = clamp((bolt_main * 1.15 + bolt_branch1 * 0.72 + bolt_branch2 * 0.65 + filament * 0.65), 0.0, 2.2);
	float ion_haze = pow(ndv, 2.6) * 0.26;

	float total = (plasma + ion_haze) * fresnel_soft * vertical_env * flicker;
	vec3 col = mix(bolt_color.rgb, core_color.rgb, clamp(bolt_main * 0.85 + filament * 0.25, 0.0, 1.0));
	float alpha = clamp(total * opacity * COLOR.a, 0.0, 1.0);

	// Additive layers stack, so keep each one below clipping.
	ALBEDO = col * intensity * 0.30;
	ALPHA = alpha;
}
