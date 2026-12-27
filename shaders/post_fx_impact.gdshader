shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform vec2 shock_center = vec2(0.5, 0.5);
uniform float shock_progress : hint_range(0.0, 1.0) = 0.0;
uniform float shock_strength : hint_range(0.0, 2.0) = 0.0;
uniform float chromatic_strength : hint_range(0.0, 2.0) = 0.0;
uniform float vignette_intensity : hint_range(0.0, 2.0) = 0.0;
uniform vec4 vignette_color : source_color = vec4(0.55, 0.04, 0.06, 1.0);
uniform vec4 ring_color : source_color = vec4(0.92, 0.96, 1.0, 1.0);
uniform float ring_glow : hint_range(0.0, 2.0) = 0.0;

void fragment() {
	float total_fx = abs(shock_strength) + abs(chromatic_strength) + abs(vignette_intensity) + abs(ring_glow);
	if (total_fx <= 0.0005) {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	} else {
		float aspect_x = SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 1e-6);
		vec2 aspect = vec2(aspect_x, 1.0);
		vec2 delta = (SCREEN_UV - shock_center) * aspect;
		float dist = max(length(delta), 1e-5);
		vec2 dir_aspect = delta / dist;
		vec2 dir_uv = dir_aspect / aspect;

		// Radial shockwave displacement
		float ease_p = 1.0 - pow(1.0 - clamp(shock_progress, 0.0, 1.0), 2.2);
		float ring_radius = mix(0.03, 0.95, ease_p);
		float ring_width = mix(0.055, 0.14, shock_progress);
		float ring_fade = sin(clamp(shock_progress, 0.0, 1.0) * 3.14159265);
		float band = exp(-pow((dist - ring_radius) / max(ring_width * 0.45, 0.001), 2.0));
		float wave_env = band * ring_fade * shock_strength;

		// Slight secondary ripple inside the leading front
		float ripple = sin((dist - ring_radius) * 48.0) * exp(-pow((dist - ring_radius) / max(ring_width * 0.85, 0.001), 2.0));
		vec2 distorted_uv = SCREEN_UV - dir_uv * (wave_env * 0.042 + ripple * ring_fade * shock_strength * 0.008);
		distorted_uv = clamp(distorted_uv, vec2(0.001), vec2(0.999));

		// Chromatic aberration strongest around shock band and screen edges
		vec2 edge_delta = (SCREEN_UV - vec2(0.5)) * 2.0;
		float edge_dist = length(edge_delta);
		float ca_amount = (chromatic_strength * 0.0065 * (0.35 + edge_dist * 0.75)) + (wave_env * 0.011);

		// Soft anamorphic horizontal star-flare centered on shock_center
		float flare_env = ring_glow * exp(-shock_progress * 3.4);
		float anamorphic_h = exp(-abs(delta.y) * 58.0) * exp(-abs(delta.x) * 3.2);
		float anamorphic_core = exp(-dist * 11.0);
		vec3 flare_col = ring_color.rgb * (anamorphic_h * 0.42 + anamorphic_core * 0.28) * flare_env;

		bool need_screen = (shock_strength > 0.0005) || (chromatic_strength > 0.0005);
		vec3 final_col = vec3(0.0);
		float final_alpha = 0.0;

		if (need_screen) {
			vec2 ca_offset = dir_uv * ca_amount;
			float r = texture(screen_texture, clamp(distorted_uv + ca_offset, vec2(0.001), vec2(0.999))).r;
			float g = texture(screen_texture, distorted_uv).g;
			float b = texture(screen_texture, clamp(distorted_uv - ca_offset, vec2(0.001), vec2(0.999))).b;
			final_col = vec3(r, g, b);

			// Feathered plasma shockwave ring sheen + anamorphic flare
			float sharp_ring = exp(-pow((dist - ring_radius) / 0.016, 2.0)) * ring_fade;
			float glow_add = sharp_ring * (shock_strength * 0.24 + ring_glow * 0.46);
			final_col += ring_color.rgb * glow_add + flare_col;
			final_alpha = 1.0;
		}

		// Vignette overlay (damage blood flash / parry golden flash)
		if (vignette_intensity > 0.0005) {
			float vig = smoothstep(0.32, 1.30, edge_dist);
			float vig_alpha = clamp(vig * vignette_intensity * vignette_color.a, 0.0, 0.88);
			if (need_screen) {
				final_col = mix(final_col, vignette_color.rgb + final_col * 0.32, vig_alpha);
			} else {
				final_col = vignette_color.rgb;
				final_alpha = vig_alpha;
			}
			if (!need_screen && ring_glow > 0.0005) {
				float sharp_ring = exp(-pow((dist - ring_radius) / 0.022, 2.0)) * ring_fade * ring_glow * 0.55;
				float f_luma = max(flare_col.r, max(flare_col.g, flare_col.b));
				final_col = mix(final_col, ring_color.rgb, clamp(sharp_ring + f_luma, 0.0, 1.0));
				final_alpha = clamp(max(final_alpha, sharp_ring + f_luma * 0.8), 0.0, 0.92);
			}
		}

		COLOR = vec4(final_col, final_alpha);
	}
}
