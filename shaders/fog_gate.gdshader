shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform float locked_tint : hint_range(0.0, 1.0) = 0.0;
uniform float time_scale : hint_range(0.1, 3.0) = 1.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.86;
uniform vec4 mist_color_unlocked : source_color = vec4(0.56, 0.82, 0.94, 1.0);
uniform vec4 rim_color_unlocked : source_color = vec4(0.86, 0.97, 1.0, 1.0);
uniform vec4 mist_color_locked : source_color = vec4(0.24, 0.07, 0.13, 1.0);
uniform vec4 rim_color_locked : source_color = vec4(0.82, 0.20, 0.26, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += amp * noise2(p);
		p = rot * p * 2.05 + vec2(1.7, 9.2);
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	float t = TIME * time_scale;
	float edge_pin = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x) * smoothstep(0.0, 0.18, 1.0 - UV.y);
	float sway = sin(UV.y * 5.0 - t * 1.4 + UV.x * 3.0) * 0.12 + cos(UV.x * 6.5 + t * 0.9) * 0.06;
	VERTEX.z += sway * edge_pin;
}

void fragment() {
	float t = TIME * time_scale;
	vec2 uv = UV;

	// Flowing vertical cathedral mist wisps with domain warping
	vec2 flow_uv = vec2(uv.x * 3.4, uv.y * 2.2 - t * 0.22);
	float warp_x = fbm(flow_uv + vec2(0.0, -t * 0.14));
	float warp_y = fbm(flow_uv * 1.3 + vec2(4.2, t * 0.18));
	vec2 warped = flow_uv + vec2(warp_x - 0.5, warp_y - 0.5) * 1.45;

	float wisp_main = fbm(warped);
	float wisp_fine = fbm(vec2(uv.x * 6.5 - t * 0.12, uv.y * 5.0 + t * 0.35) + warp_x * 0.8);
	float streaks = smoothstep(0.28, 0.82, wisp_main * 0.72 + wisp_fine * 0.38);

	// Soft vertical pillar-like curtains
	float curtain = 0.55 + 0.45 * sin((uv.x * 10.0 + wisp_main * 3.5) + t * 0.4);
	float density = mix(0.45, 1.0, streaks * curtain);

	// Cathedral arch border framing + ground pool mist
	float side_dist = min(uv.x, 1.0 - uv.x);
	float bottom_pool = smoothstep(0.28, 0.0, 1.0 - uv.y);
	float top_fade = smoothstep(0.0, 0.10, uv.y);
	float border_glow = smoothstep(0.20, 0.0, side_dist) + smoothstep(0.18, 0.0, uv.y) * 0.7;

	// View-angle fresnel sheen
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.4);

	// Subtle spectral runes/shimmer when locked
	float lock_pulse = 0.5 + 0.5 * sin(t * 2.8 + uv.y * 12.0);
	float lock_veins = smoothstep(0.62, 0.88, wisp_fine) * locked_tint * (0.45 + 0.55 * lock_pulse);

	vec3 base_mist = mix(mist_color_unlocked.rgb, mist_color_locked.rgb, locked_tint);
	vec3 edge_rim = mix(rim_color_unlocked.rgb, rim_color_locked.rgb, locked_tint);

	vec3 col = base_mist * (0.58 + streaks * 0.85);
	col += edge_rim * (fresnel * 0.85 + border_glow * 0.52 + bottom_pool * 0.25);
	col += rim_color_locked.rgb * lock_veins * 0.9;

	// Ethereal silver-white highlight cores when unlocked
	float core_shimmer = pow(clamp(streaks, 0.0, 1.0), 2.2) * (1.0 - locked_tint * 0.65);
	col += rim_color_unlocked.rgb * core_shimmer * 0.55;

	float edge_mask = smoothstep(0.0, 0.04, side_dist) * top_fade;
	float alpha = clamp((density * 0.72 + border_glow * 0.35 + bottom_pool * 0.32 + locked_tint * 0.16) * opacity, 0.0, 0.96);
	alpha *= mix(0.65, 1.0, edge_mask);
	alpha *= smoothstep(1.5, 6.0, length(VERTEX)); // never a white wall in front of the camera

	ALBEDO = col;
	ALPHA = alpha;
}
