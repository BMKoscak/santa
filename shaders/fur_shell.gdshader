shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled;

uniform float shell_index : hint_range(0.0, 1.0) = 0.0;
uniform float fur_density = 46.0;
uniform float strand_length : hint_range(0.0, 0.25) = 0.06;
uniform vec4 undercoat_color : source_color = vec4(0.14, 0.10, 0.08, 1.0);
uniform vec4 tip_color : source_color = vec4(0.84, 0.86, 0.90, 1.0);
uniform vec4 frost_rim_color : source_color = vec4(0.76, 0.88, 1.0, 1.0);
uniform float wind_strength : hint_range(0.0, 0.08) = 0.014;
uniform float frost_rim : hint_range(0.0, 2.0) = 0.88;

varying float v_height;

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

void vertex() {
	float h = clamp(shell_index, 0.0, 1.0);
	v_height = h;
	float h2 = h * h;
	// Gentle curl droop + arctic wind sway weighted strongly toward fur tips
	float sway_x = sin(TIME * 2.1 + VERTEX.x * 4.5 + VERTEX.z * 3.8) * wind_strength * h2;
	float sway_z = cos(TIME * 1.7 + VERTEX.y * 3.2 - VERTEX.x * 2.8) * wind_strength * 0.7 * h2;
	float droop_y = -strand_length * 0.32 * h2;
	VERTEX += vec3(sway_x, droop_y, sway_z);
}

void fragment() {
	float h = clamp(v_height, 0.0, 1.0);

	// Curl-hair displacement increasing with shell height
	vec2 curl = vec2(
		sin(UV.y * 19.0 + h * 4.2) * 0.012,
		cos(UV.x * 16.0 - h * 3.6) * 0.012
	) * h;
	vec2 f_uv = (UV + curl) * fur_density;

	vec2 cell = floor(f_uv);
	vec2 local = fract(f_uv) - 0.5;
	float rnd = hash21(cell);
	// Clump strands gently for lush wolf/bear pelt tufts
	float clump = noise2(UV * (fur_density * 0.22));
	float max_h = clamp(0.28 + rnd * 0.58 + (clump - 0.5) * 0.28, 0.15, 1.0);

	float dist = length(local);
	float thickness = mix(0.56, 0.08, h / max(max_h, 0.15));
	float strand_mask = 1.0 - smoothstep(thickness * 0.55, max(thickness, 0.05), dist);
	if (h > max_h) {
		strand_mask = 0.0;
	}
	// Base shell is solid undercoat so zero skin/background gaps appear
	float alpha = (h <= 0.02) ? 1.0 : strand_mask * smoothstep(1.02, 0.72, h / max(max_h, 0.15));

	// Warm dark-brown/charcoal undercoat AO -> frosted silver-ivory hair tips
	float shade_t = pow(h, 0.75);
	vec3 fur_col = mix(undercoat_color.rgb, tip_color.rgb, shade_t);
	// Darken crevices slightly between tufts
	fur_col *= mix(0.62, 1.08, clump);
	// Subtle frosty dusting on outer tuft tips
	float frost_tip = smoothstep(0.55, 0.96, h) * smoothstep(0.35, 0.85, clump);
	fur_col = mix(fur_col, frost_rim_color.rgb, frost_tip * 0.42);

	// Kajiya-Kay style anisotropic backlit rim sheen
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.5) * frost_rim * (0.28 + 0.72 * h);

	ALBEDO = fur_col;
	ROUGHNESS = mix(0.92, 0.58, h);
	METALLIC = 0.04;
	EMISSION = frost_rim_color.rgb * rim * 0.22;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
