shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform float intensity : hint_range(0.5, 4.0) = 2.0;

void fragment() {
	// Ultra-thin hot-forged metal spark streak:
	// UV.x centered at 0.5, UV.y = 0 at leading hot tip, UV.y = 1 at trailing fade
	float cx = abs(UV.x - 0.5) * 2.0;
	float across = exp(-pow(cx / 0.36, 2.0));
	float head_tip = exp(-pow(UV.y / 0.14, 2.0));
	float tail_fade = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.65);

	float mask = across * (head_tip * 0.95 + tail_fade * 0.72);
	// Hot white core at the spark tip cooling smoothly along COLOR from ParticleProcessMaterial
	vec3 col = mix(COLOR.rgb, vec3(1.0, 0.96, 0.82), clamp(head_tip * across * 0.78, 0.0, 1.0));

	ALBEDO = col * intensity;
	ALPHA = clamp(mask * COLOR.a, 0.0, 1.0);
}
