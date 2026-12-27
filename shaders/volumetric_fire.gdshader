shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 tint_color : source_color = vec4(1.0, 0.45, 0.12, 1.0);
uniform float intensity : hint_range(0.0, 5.0) = 1.9;
uniform float speed : hint_range(0.1, 4.0) = 1.45;
uniform float flame_scale : hint_range(0.5, 6.0) = 2.8;
uniform float opacity : hint_range(0.0, 1.0) = 0.88;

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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += a * noise2(p);
		p = rot * p * 2.05 + vec2(1.7, 9.2);
		a *= 0.48;
	}
	return v;
}

void vertex() {
	float h = clamp(1.0 - UV.y, 0.0, 1.0); // 0 at base, 1 at top tip
	float t = TIME * speed;
	float billow_x = sin(h * 5.2 - t * 3.4 + UV.x * 4.0) * 0.14 * h * h;
	float billow_z = cos(h * 4.5 - t * 2.8 + UV.x * 2.5) * 0.09 * h;
	VERTEX.x += billow_x;
	VERTEX.z += billow_z;
}

void fragment() {
	float t = TIME * speed;
	// QuadMesh UV: y=1 at bottom base, y=0 at top tip
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	float cx = (UV.x - 0.5) * 2.0;

	// Teardrop silhouette mask: fuller near base, tapering gracefully to licking tips
	float half_width = mix(0.86, 0.18, pow(h, 0.78));
	float side_dist = abs(cx) / max(half_width, 0.05);
	float teardrop = (1.0 - smoothstep(0.35, 1.02, side_dist)) * smoothstep(0.0, 0.12, h) * (1.0 - smoothstep(0.76, 1.0, h));

	// Scrolling upward domain-warped FBM erosion
	vec2 f_uv = vec2(cx * flame_scale * 0.55, h * flame_scale - t * 1.85);
	float warp = fbm(f_uv * 0.85 + vec2(2.3, -t * 0.55));
	float n_main = fbm(f_uv + vec2((warp - 0.5) * 1.15, -t * 0.35));
	float n_detail = noise2(vec2(cx * flame_scale * 1.6 + warp * 1.8, h * flame_scale * 2.2 - t * 3.1));
	float turb = n_main * 0.72 + n_detail * 0.36;

	// Erode flame strongly toward top tips for realistic torn flame wisps
	float erosion_thresh = mix(0.16, 0.76, pow(h, 1.15));
	float flame_body = smoothstep(erosion_thresh - 0.14, erosion_thresh + 0.24, turb * (0.65 + 0.55 * teardrop));
	float density = clamp(teardrop * flame_body * 1.35, 0.0, 1.0);

	// Blackbody temperature ramp: white-yellow core -> gold -> orange -> deep crimson
	float heat = clamp((1.0 - h * 0.88) * (1.0 - side_dist * 0.65) * (0.55 + 0.65 * turb), 0.0, 1.0);
	vec3 c_crimson = vec3(0.72, 0.06, 0.02);
	vec3 c_orange  = vec3(1.00, 0.32, 0.04);
	vec3 c_gold    = vec3(1.00, 0.76, 0.16);
	vec3 c_core    = vec3(1.00, 0.96, 0.76);

	vec3 bb = mix(c_crimson, c_orange, smoothstep(0.10, 0.42, heat));
	bb = mix(bb, c_gold, smoothstep(0.38, 0.68, heat));
	bb = mix(bb, c_core, smoothstep(0.68, 0.96, heat));

	// Tint subtly lets callers push frostfire/crimson/gold moods while preserving blackbody core
	vec3 final_col = mix(bb, bb * tint_color.rgb * 1.55, 0.42);
	float alpha = density * opacity * COLOR.a;

	// Additive layers stack, so keep each one below clipping.
	ALBEDO = final_col * intensity * 0.48;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
