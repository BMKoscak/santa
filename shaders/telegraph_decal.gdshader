shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform int shape_mode : hint_range(0, 3) = 0; // 0=circle, 1=line, 2=cone, 3=ring
uniform float fill_progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 base_color : source_color = vec4(0.35, 0.85, 1.0, 1.0);
uniform float cone_angle_rad : hint_range(0.1, 6.283) = 1.15;
uniform float ring_thickness : hint_range(0.04, 0.45) = 0.20;
uniform float border_width : hint_range(0.005, 0.10) = 0.032;
uniform float pulse_speed = 9.0;
uniform float emission_strength : hint_range(0.5, 6.0) = 2.6;

void fragment() {
	// UV.y = 1 is +Z (origin/tail), UV.y = 0 is -Z (forward tip) on Godot PlaneMesh
	vec2 p = UV * 2.0 - 1.0;
	float prog = clamp(fill_progress, 0.0, 1.0);
	float pulse = 0.86 + 0.14 * sin(TIME * pulse_speed);
	// Bright anticipation flash in the final 15% of fill
	float final_flash = smoothstep(0.84, 1.0, prog) * (0.65 + 0.35 * sin(TIME * 38.0));
	float mask_border = 0.0;
	float mask_fill = 0.0;
	float mask_wave = 0.0;
	float mask_accent = 0.0;

	if (shape_mode == 0) {
		// CIRCLE — Gothic astrolabe sigil with double outer rim & 12 clock ticks
		float r = length(p);
		float outer_r = 0.94;
		float inner_rim = 0.86;
		float inside = 1.0 - smoothstep(outer_r - 0.015, outer_r + 0.015, r);
		float b1 = 1.0 - smoothstep(border_width * 0.35, border_width * 0.90, abs(r - outer_r));
		float b2 = (1.0 - smoothstep(border_width * 0.20, border_width * 0.48, abs(r - inner_rim))) * 0.58;
		mask_border = max(b1, b2) * 1.15;
		float fill_r = mix(0.04, outer_r, prog);
		mask_fill = (1.0 - smoothstep(fill_r - 0.02, fill_r + 0.02, r)) * inside * (0.14 + 0.20 * prog) * smoothstep(0.0, 0.65, r / max(fill_r, 0.05));
		mask_wave = exp(-pow((r - fill_r) / 0.030, 2.0)) * inside * 1.25;
		float angle = atan(p.y, p.x);
		float ticks = pow(max(0.0, abs(cos(angle * 6.0))), 36.0) * smoothstep(0.76, 0.82, r) * (1.0 - smoothstep(0.92, 0.95, r));
		float cross_spokes = pow(max(0.0, abs(cos(angle * 2.0))), 40.0) * inside * 0.16;
		mask_accent = ticks * 0.65 + cross_spokes;
	} else if (shape_mode == 1) {
		// LINE (fills from +Z origin [p.y = +1] forward toward -Z [p.y = -1])
		float half_w = 0.86;
		float len_mask = (1.0 - smoothstep(0.95, 1.0, abs(p.y))) * (1.0 - smoothstep(half_w - 0.02, half_w + 0.02, abs(p.x)));
		float side_edge = (1.0 - smoothstep(border_width * 0.35, border_width * 0.95, abs(abs(p.x) - half_w))) * (1.0 - smoothstep(0.96, 1.0, abs(p.y)));
		float cap_edge = (1.0 - smoothstep(border_width * 0.35, border_width * 0.95, abs(abs(p.y) - 0.96))) * (1.0 - smoothstep(half_w, half_w + 0.02, abs(p.x)));
		mask_border = max(side_edge, cap_edge) * 1.15;

		float t_along = 1.0 - UV.y; // 0 at origin (+Z), 1 at tip (-Z)
		float fill_edge = smoothstep(prog + 0.03, prog - 0.03, t_along);
		mask_fill = fill_edge * len_mask * (0.14 + 0.20 * prog);
		mask_wave = exp(-pow((t_along - prog) / 0.034, 2.0)) * len_mask * 1.3;
		float chev = sin((t_along * 10.0 - abs(p.x) * 2.8) - TIME * 7.5);
		mask_accent = smoothstep(0.62, 0.96, chev) * len_mask * 0.22;
	} else if (shape_mode == 2) {
		// CONE (apex near p.y = 0.90, fanning forward along -Z [p.y decreasing])
		vec2 origin = vec2(0.0, 0.90);
		vec2 d = p - origin;
		float dist = length(d);
		float max_r = 1.82;
		float ang = abs(atan(d.x, -d.y));
		float half_ang = clamp(cone_angle_rad * 0.5, 0.08, 3.12);
		float in_ang = 1.0 - smoothstep(half_ang - 0.025, half_ang + 0.025, ang);
		float in_dist = (1.0 - smoothstep(max_r - 0.02, max_r + 0.02, dist)) * smoothstep(0.01, 0.05, dist);
		float inside = in_ang * in_dist;

		float arc_edge = (1.0 - smoothstep(border_width * 0.42, border_width * 1.15, abs(dist - max_r))) * in_ang;
		float side_line_dist = abs(ang - half_ang) * dist;
		float side_edge = (1.0 - smoothstep(border_width * 0.35, border_width * 0.95, side_line_dist)) * in_dist;
		mask_border = max(arc_edge, side_edge) * 1.15;

		float fill_r = mix(0.06, max_r, prog);
		mask_fill = (1.0 - smoothstep(fill_r - 0.03, fill_r + 0.03, dist)) * inside * (0.14 + 0.19 * prog);
		mask_wave = exp(-pow((dist - fill_r) / 0.044, 2.0)) * inside * 1.25;
		float radial_ticks = smoothstep(0.86, 0.98, cos(ang * 10.0)) * inside * 0.16;
		mask_accent = radial_ticks;
	} else {
		// RING (annular shockwave band with crisp double gothic filigree)
		float r = length(p);
		float outer_r = 0.94;
		float inner_r = max(0.08, outer_r - ring_thickness);
		float in_band = smoothstep(inner_r - 0.015, inner_r + 0.015, r) * (1.0 - smoothstep(outer_r - 0.015, outer_r + 0.015, r));
		float b_out = 1.0 - smoothstep(border_width * 0.30, border_width * 0.85, abs(r - outer_r));
		float b_in = 1.0 - smoothstep(border_width * 0.30, border_width * 0.85, abs(r - inner_r));
		mask_border = max(b_out, b_in) * 1.12;

		float mid_r = mix(inner_r, outer_r, prog);
		mask_wave = exp(-pow((r - mid_r) / 0.028, 2.0)) * in_band * 1.25;
		mask_fill = in_band * (0.11 + 0.22 * prog);
		float angle = atan(p.y, p.x);
		mask_accent = pow(max(0.0, abs(cos(angle * 6.0))), 26.0) * in_band * 0.32;
	}

	float total = (mask_border * 1.0 + mask_fill + mask_wave * 1.25 + mask_accent) * pulse;
	total += (mask_border + mask_fill * 0.8) * final_flash * 0.9;

	vec3 hot_core = mix(base_color.rgb, vec3(1.0, 0.97, 0.92), clamp(mask_wave * 0.65 + mask_border * 0.28 + final_flash * 0.45, 0.0, 1.0));
	float alpha = clamp(total, 0.0, 1.0);

	// Additive layers stack, so keep each one below clipping.
	ALBEDO = hot_core * emission_strength * 0.20;
	ALPHA = alpha;
}
