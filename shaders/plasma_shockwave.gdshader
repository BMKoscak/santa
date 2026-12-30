shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 plasma_color : source_color = vec4(1.0, 0.52, 0.16, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.92, 0.72, 1.0);
uniform vec4 frost_color : source_color = vec4(0.42, 0.78, 0.90, 1.0);
uniform float intensity : hint_range(0.0, 4.0) = 1.65;
uniform float opacity : hint_range(0.0, 1.0) = 0.68;
uniform float frost_strength : hint_range(0.0, 1.0) = 0.78;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform int mode : hint_range(0, 1) = 0; // 0=radial flat disc ring, 1=fresnel dome shell

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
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
	float fade = pow(1.0 - clamp(progress, 0.0, 1.0), 1.45);
	float alpha = 0.0;
	float core_mask = 0.0;
	float ice_facet = 0.0;

	if (mode == 0) {
		// Feathered plasma shockwave ring on PlaneMesh (UV 0..1 -> radial disc)
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float ang = atan(p.y, p.x);
		float n_turb = noise2(vec2(ang * 3.8 + TIME * 1.4, r * 6.5 - TIME * 4.5));
		float n_fine = noise2(vec2(ang * 9.5 - TIME * 2.2, r * 12.0));
		float ring_r = 0.78 + (n_turb - 0.5) * 0.06;

		// Razor leading edge, wispy trailing plasma plume inward
		float leading = exp(-pow((r - ring_r) / 0.055, 2.0));
		float trail = smoothstep(ring_r - 0.36, ring_r - 0.02, r) * (1.0 - smoothstep(ring_r, ring_r + 0.06, r));
		float wisps = mix(0.45, 1.15, n_turb * 0.65 + n_fine * 0.45);
		float edge_kill = 1.0 - smoothstep(0.90, 0.99, r);

		core_mask = leading * edge_kill;
		alpha = (leading * 0.92 + trail * wisps * 0.48) * edge_kill * fade * opacity;
	} else {
		// Fresnel-feathered shockwave dome shell on SphereMesh (never hides silhouette inside!)
		float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
		float fresnel = pow(1.0 - ndv, 3.2);
		float n_sh = noise2(UV * vec2(8.0, 6.0) + vec2(TIME * 0.8, -TIME * 1.9));
		ice_facet = smoothstep(0.34, 0.82, n_sh);
		core_mask = pow(1.0 - ndv, 5.2);
		alpha = fresnel * (0.52 + 0.38 * n_sh + 0.10 * ice_facet) * fade * opacity;
	}

	vec3 col = mix(plasma_color.rgb, core_color.rgb, clamp(core_mask * 0.72, 0.0, 1.0));
	if (mode == 1) {
		col = mix(col, frost_color.rgb * (0.82 + 0.24 * ice_facet), frost_strength);
	}
	// Additive layers stack, so keep each one below clipping.
	ALBEDO = col * intensity * 0.32;
	ALPHA = clamp(alpha * COLOR.a, 0.0, 1.0);
}
