shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float phase_mix : hint_range(0.0, 2.0) = 0.0; // 0=frost, 1=ash/ember cracks, 2=crimson rune pulse
uniform float world_scale : hint_range(0.02, 1.0) = 0.16;
uniform float frost_amount : hint_range(0.0, 1.0) = 0.62;
uniform float crack_intensity : hint_range(0.0, 4.0) = 1.6;
uniform float puddle_strength : hint_range(0.0, 1.0) = 0.72;

// Optional Poly Haven PBR textures (anisotropic repeat)
uniform float has_pbr_textures : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D stone_albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 slate_color : source_color = vec4(0.14, 0.16, 0.21, 1.0);
uniform vec4 mortar_color : source_color = vec4(0.04, 0.05, 0.07, 1.0);
uniform vec4 frost_color : source_color = vec4(0.72, 0.85, 0.96, 1.0);
uniform vec4 ember_color : source_color = vec4(1.0, 0.36, 0.05, 1.0);
uniform vec4 rune_color : source_color = vec4(0.95, 0.09, 0.16, 1.0);

// Snow blanket, CPU-stamped tracks (0.5 = untouched, darker = pressed) and the written List
uniform float snow_cover : hint_range(0.0, 1.0) = 1.0;
uniform vec3 melt = vec3(0.0); // x, z, radius of ground kept bare by a fire
uniform float has_footprint_tex : hint_range(0.0, 1.0) = 0.0;
uniform float footprint_extent = 25.8;
uniform sampler2D snow_footprint_tex : hint_default_white, filter_linear, repeat_disable;
uniform sampler2D writing_tex : hint_default_black, filter_linear, repeat_enable;

varying vec3 v_world_pos;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * noise2(p);
		p *= 2.04;
		a *= 0.5;
	}
	return v;
}

vec2 voronoi_edge(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
			}
		}
	}
	float edge = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			if (dot(mr - r, mr - r) > 0.00001) {
				edge = min(edge, dot(0.5 * (mr + r), normalize(r - mr)));
			}
		}
	}
	return vec2(edge, sqrt(md));
}

float track(vec2 wp) {
	return mix(0.0, (texture(snow_footprint_tex, wp / (footprint_extent * 2.0) + 0.5).r - 0.502) * 2.0, has_footprint_tex);
}

float drift(vec2 wp) {
	return fbm(wp * 0.22 + vec2(3.7, 9.1));
}

// Relief in metres: wind ripples, drifts and tracks.
float snow_relief(vec2 wp) {
	return noise2(wp * 0.55) * 0.10 + noise2(wp * vec2(1.4, 3.6)) * 0.022 + noise2(wp * 9.0) * 0.006 + track(wp) * 0.075;
}

void vertex() {
	vec3 w0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (noise2(w0.xz * 0.55) - 0.5) * 0.05 + min(textureLod(snow_footprint_tex, w0.xz / (footprint_extent * 2.0) + 0.5, 0.0).r - 0.502, 0.0) * 0.09 * has_footprint_tex;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	vec2 sp = wp * world_scale;

	// Gothic stone flagstone grid
	vec2 grid_uv = fract(sp * 1.45);
	vec2 grid_id = floor(sp * 1.45);
	float tile_tint = (hash21(grid_id) - 0.5) * 0.08;
	vec2 m_dist = min(grid_uv, 1.0 - grid_uv);
	float mortar = 1.0 - smoothstep(0.016, 0.052, min(m_dist.x, m_dist.y));

	float macro_n = fbm(sp * 0.85 + vec2(1.4, 3.2));
	float micro_n = noise2(sp * 6.5);
	vec2 crack_v = voronoi_edge(sp * 1.35 + macro_n * 0.5);
	float cracks = 1.0 - smoothstep(0.002, 0.010, crack_v.x);
	float crack_rim = (1.0 - smoothstep(0.008, 0.045, crack_v.x)) - cracks;

	// Blend weights from phase_mix (0 -> frost, 1 -> ash/embers, 2 -> crimson runes)
	float w_frost = clamp(1.0 - phase_mix, 0.0, 1.0);
	float w_ember = clamp(phase_mix, 0.0, 1.0);
	float w_rune = clamp(phase_mix - 1.0, 0.0, 1.0);

	// Optional world-space tiled PBR textures
	vec2 pbr_uv = wp * (world_scale * 1.25);
	vec3 tex_alb = texture(stone_albedo_tex, pbr_uv).rgb;
	vec3 tex_stone_n = texture(stone_normal_tex, pbr_uv).rgb;
	float tex_rough = texture(stone_rough_tex, pbr_uv).r;
	vec3 tex_snow_n = texture(snow_normal_tex, wp * (world_scale * 1.85)).rgb;

	// Procedural gothic slate base blended seamlessly with PBR stone
	vec3 proc_stone = slate_color.rgb + vec3(tile_tint) + vec3((macro_n - 0.5) * 0.06);
	vec3 stone_col = mix(proc_stone, tex_alb * mix(vec3(0.72, 0.76, 0.84), vec3(0.58, 0.50, 0.48), w_ember * 0.5), has_pbr_textures * 0.82);
	stone_col = mix(stone_col, mortar_color.rgb, mortar * mix(0.82, 0.45, has_pbr_textures));

	float raw_rough = mix(0.78, clamp(tex_rough, 0.35, 0.94), has_pbr_textures * 0.85);
	// Reflective meltwater/ice puddles (ROUGHNESS = 0.08..0.16) tuned for SSR!
	float puddle = smoothstep(0.52, 0.68, macro_n) * (1.0 - mortar) * puddle_strength;
	float puddle_rough = mix(0.08, 0.16, micro_n);
	float base_rough = mix(raw_rough, puddle_rough, puddle);
	stone_col = mix(stone_col, stone_col * 0.62, puddle * 0.75);

	// Phase 1: crystalline frost patches with normal-perturbed facets
	float frost_patch = smoothstep(0.42, 0.76, macro_n * 0.80 + micro_n * 0.32) * frost_amount * (1.0 - 0.35 * mortar) * (1.0 - puddle * 0.65);
	float crystal_facet = smoothstep(0.0, 0.38, crack_v.x) * micro_n;
	float frost_mask = frost_patch * w_frost;
	vec3 col = mix(stone_col, frost_color.rgb * (0.82 + crystal_facet * 0.32), frost_mask);
	float rough = mix(base_rough, 0.24 + (1.0 - crystal_facet) * 0.22, frost_mask);
	float metal = mix(0.06, 0.22, frost_mask);

	// Phase 2: scorched charred rims + recessed glowing magma cracks
	float ash_scorch = w_ember * (0.42 + 0.36 * macro_n);
	col = mix(col, col * vec3(0.52, 0.46, 0.44), ash_scorch * 0.55);
	col = mix(col, vec3(0.04, 0.03, 0.03), clamp(crack_rim, 0.0, 1.0) * w_ember * 0.78);
	float ember_pulse = 0.72 + 0.28 * sin(TIME * 3.4 + macro_n * 8.0 + crack_v.y * 5.0);
	float ember_mask = (1.0 - smoothstep(0.002, 0.012, crack_v.x)) * w_ember * smoothstep(0.20, 0.74, macro_n + w_rune * 0.32);
	vec3 ember_em = mix(ember_color.rgb, vec3(1.0, 0.56, 0.16), smoothstep(0.80, 1.0, cracks)) * ember_mask * ember_pulse * crack_intensity * 0.6;
	rough = mix(rough, 0.88, w_ember * 0.32 * (1.0 - cracks) * (1.0 - puddle));

	// Phase 3: engraved crimson cathedral Judgement sigils radiating from arena center
	float dist_c = length(wp);
	vec3 rune_em;

	// Subtle crystalline frost shimmer in Phase 1
	vec3 frost_em = frost_color.rgb * frost_mask * crystal_facet * 0.06;

	// Snow lies over the flagstones except where wind has swept ice bare
	float tr = track(wp);
	float swept = smoothstep(0.30, 0.42, drift(wp));
	float crack_melt = (cracks + clamp(crack_rim, 0.0, 1.0) * 0.8) * w_ember;
	float snow = clamp(swept * snow_cover - crack_melt, 0.0, 1.0);
	snow *= mix(1.0, smoothstep(melt.z * 0.55, melt.z, distance(wp, melt.xy) + macro_n * 1.4), step(0.01, melt.z));
	snow *= 1.0 - smoothstep(0.35, 0.75, -tr) * 0.30;
	vec3 snow_col = mix(vec3(0.70, 0.78, 0.92), vec3(0.88, 0.92, 0.98), micro_n);
	snow_col *= mix(1.0, 0.52, smoothstep(0.0, 0.7, -tr));
	snow_col = mix(snow_col, vec3(0.26, 0.23, 0.25) * (0.7 + 0.5 * micro_n), w_ember * mix(0.45, 0.9, smoothstep(0.30, 0.65, macro_n)));
	snow_col = mix(snow_col, vec3(0.13, 0.11, 0.12), w_rune * 0.80);
	col = mix(col, snow_col, snow);
	rough = mix(rough, 0.72, snow);
	metal *= 1.0 - snow;

	// Phase 3: the List writes itself across the yard, line by line
	vec2 wuv = vec2(wp.x, wp.y) / 13.0;
	float ink = texture(writing_tex, wuv).r;
	float ink_soft = textureLod(writing_tex, wuv, 0.0).r;
	float reveal = smoothstep(0.0, 1.0, w_rune * 27.0 - dist_c);
	float smoulder = 0.55 + 0.45 * noise2(wp * 1.3 + vec2(TIME * 0.35, 0.0));
	rune_em = mix(vec3(1.0, 0.14, 0.02), vec3(1.0, 0.52, 0.14), ink_soft) * ink * reveal * smoulder * 3.0;
	ember_em *= 1.0 - w_rune * 0.45;
	frost_em *= 1.0 - snow;

	// The floor is flat, so perturb a world-up normal directly
	const float e = 0.05;
	float h0 = snow_relief(wp);
	vec2 slope = vec2(snow_relief(wp + vec2(e, 0.0)) - h0, snow_relief(wp + vec2(0.0, e)) - h0) / e;
	vec2 detail = (tex_snow_n.xy * 2.0 - 1.0) * 0.35 * has_pbr_textures;
	vec2 stone_n = (tex_stone_n.xy * 2.0 - 1.0) * has_pbr_textures * (1.0 - puddle * 0.9);
	vec2 bend = mix(stone_n, -slope + detail, snow);
	vec3 wn = normalize(vec3(bend.x, 1.0, bend.y));

	// Ice-crystal sparkle that shifts with the view
	vec3 view_w = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec2 cell = floor(wp * 42.0);
	float glint = step(0.9965, hash21(cell + floor(view_w.xz * 9.0))) * snow * (1.0 - w_ember) * smoothstep(16.0, 5.0, length(VERTEX));

	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.08, 0.96);
	METALLIC = clamp(metal, 0.0, 0.5);
	SPECULAR = mix(0.35, 0.75, puddle * (1.0 - snow));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = frost_em + ember_em + rune_em + vec3(0.75, 0.88, 1.0) * glint * 1.2;
}
