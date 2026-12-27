shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform float cross_angle : hint_range(0.0, 3.1416) = 0.0; // 0.0 = '+' gold parry star, 0.7854 = 'X' crimson perilous cross
uniform vec4 glint_color : source_color = vec4(1.0, 0.86, 0.36, 1.0);
uniform float intensity : hint_range(0.0, 5.0) = 2.4;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float core_size : hint_range(0.04, 0.40) = 0.14;

void vertex() {
	// Camera-facing billboard preserving object scale
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(INV_VIEW_MATRIX[0].xyz) * sx, 0.0),
		vec4(normalize(INV_VIEW_MATRIX[1].xyz) * sy, 0.0),
		vec4(normalize(INV_VIEW_MATRIX[2].xyz) * sz, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float c = cos(cross_angle);
	float s = sin(cross_angle);
	vec2 rp = vec2(c * p.x - s * p.y, s * p.x + c * p.y);

	float r = length(p);
	float edge_kill = 1.0 - smoothstep(0.86, 1.0, r);

	// Razor-sharp 4-point optical star/cross spikes
	float spike_h = exp(-abs(rp.y) * 34.0) * exp(-abs(rp.x) * 2.3);
	float spike_v = exp(-abs(rp.x) * 34.0) * exp(-abs(rp.y) * 2.3);
	float tight_h = exp(-abs(rp.y) * 85.0) * exp(-abs(rp.x) * 1.6);
	float tight_v = exp(-abs(rp.x) * 85.0) * exp(-abs(rp.y) * 1.6);

	// Delicate diamond core + soft radial halo
	float core = exp(-pow(r / max(core_size, 0.02), 2.0));
	float halo = exp(-r * 4.5) * 0.34;
	float rays = max(spike_h, spike_v) * 0.92 + max(tight_h, tight_v) * 1.15;

	float mask = (rays + core * 1.15 + halo) * edge_kill;
	vec3 col = mix(glint_color.rgb, vec3(1.0, 0.98, 0.90), clamp(core * 0.85 + max(tight_h, tight_v) * 0.55, 0.0, 1.0));
	float alpha = clamp(mask * opacity * COLOR.a, 0.0, 1.0);

	ALBEDO = col * intensity;
	ALPHA = alpha;
}
