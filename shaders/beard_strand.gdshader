shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled;

uniform float ember_tip : hint_range(0.0, 2.0) = 0.0;
uniform float char_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 root_color : source_color = vec4(0.46, 0.45, 0.48, 1.0);
uniform vec4 tip_color : source_color = vec4(0.93, 0.94, 0.97, 1.0);
uniform vec4 ember_color : source_color = vec4(1.0, 0.34, 0.06, 1.0);
uniform float sway_strength : hint_range(0.0, 0.12) = 0.024;
uniform float strand_count = 11.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void vertex() {
	float v = clamp(UV.y, 0.0, 1.0); // 0=pinned at jaw root, 1=fluttering tip
	float w = v * v;
	float seed = INSTANCE_CUSTOM.x;
	float joint_0 = (INSTANCE_CUSTOM.y * 2.0 - 1.0) * smoothstep(0.0, 0.42, v);
	float joint_1 = (INSTANCE_CUSTOM.z * 2.0 - 1.0) * smoothstep(0.27, 0.72, v);
	float joint_2 = (INSTANCE_CUSTOM.w * 2.0 - 1.0) * smoothstep(0.60, 1.0, v);
	float bend = joint_0 + joint_1 + joint_2;
	VERTEX.z += sin(bend) * v * 0.34;
	VERTEX.y -= (1.0 - cos(bend)) * v * 0.14;
	float t = TIME;
	float wave_x = sin(t * 2.2 + seed * 6.2831 + v * 3.8) * sway_strength * w;
	float wave_z = cos(t * 1.8 + seed * 10.1 + v * 3.1) * sway_strength * 0.7 * w;
	VERTEX.x += wave_x;
	VERTEX.z += wave_z;
}

void fragment() {
	float u = UV.x;
	float v = clamp(UV.y, 0.0, 1.0);

	// Taper silhouette from root width down to wispy beard lock tips
	float card_half_w = mix(0.48, 0.16, pow(v, 1.25));
	float cx = abs(u - 0.5);
	float taper = 1.0 - smoothstep(card_half_w * 0.65, card_half_w, cx);

	// Fibrous multi-strand grooves along UV.x with per-strand length variation
	float s_id = floor(u * strand_count);
	float s_local = fract(u * strand_count) - 0.5;
	float s_rnd = hash11(s_id * 17.3 + 1.1);
	float s_len = mix(0.68, 1.0, s_rnd);
	float fiber = 1.0 - smoothstep(0.18, 0.48, abs(s_local));
	float tip_fade = smoothstep(s_len, s_len - 0.28, v);
	float alpha = clamp(taper * mix(0.32, 1.0, fiber) * tip_fade, 0.0, 1.0);
	if (v < 0.08) {
		alpha = max(alpha, taper * 0.92);
	}

	// Root-to-tip ivory/silver hair shading with subtle fiber depth
	vec3 hair_col = mix(root_color.rgb, tip_color.rgb, smoothstep(0.06, 0.85, v));
	hair_col *= mix(0.76, 1.10, fiber * (0.45 + 0.55 * s_rnd));

	// Anisotropic frost/silver sheen band across mid-beard
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float sheen = pow(1.0 - ndv, 2.2) * 0.35 + exp(-pow((v - 0.45) / 0.22, 2.0)) * 0.14;
	hair_col += vec3(0.78, 0.86, 0.98) * sheen * (1.0 - clamp(ember_tip * 0.5, 0.0, 0.6));

	// Smoldering coal-orange/crimson tips in Phase 2 & 3!
	float pulse = 0.78 + 0.22 * sin(TIME * 5.2 + s_rnd * 6.28 + v * 4.5);
	float tip_mask = smoothstep(0.56, 0.98, v) * clamp(ember_tip, 0.0, 2.0) * (0.65 + 0.35 * fiber);
	vec3 ash_col = mix(hair_col, vec3(0.14, 0.10, 0.09), clamp(smoothstep(0.52, 0.85, v) * ember_tip * 0.68, 0.0, 0.82));
	ash_col = mix(ash_col, vec3(0.055, 0.047, 0.046), clamp(char_amount * smoothstep(0.2, 0.82, v), 0.0, 0.9));
	vec3 final_em = mix(ember_color.rgb, vec3(1.0, 0.82, 0.30), smoothstep(0.84, 1.0, v)) * tip_mask * pulse * 1.65;

	ALBEDO = ash_col;
	ROUGHNESS = mix(0.76, 0.42, sheen);
	METALLIC = 0.05;
	EMISSION = final_em;
	ALPHA = alpha;
}
