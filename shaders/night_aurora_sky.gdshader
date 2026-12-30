shader_type sky;

uniform float phase_state : hint_range(0.0, 2.0) = 0.0; // 0=Aurora, 1=Coal Ember Storm, 2=Blood Eclipse
uniform float dawn_mix : hint_range(0.0, 1.0) = 0.0; // 0=Night, 1=Golden Arctic Sunrise
uniform vec3 moon_dir = vec3(0.0, 0.32, -0.95);
uniform float star_density : hint_range(0.2, 2.0) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float hash31(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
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
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += a * noise2(p);
		p = rot * p * 2.03 + vec2(3.1, 7.7);
		a *= 0.5;
	}
	return v;
}

vec3 star_layer(vec3 dir, float scale, float threshold, float t) {
	vec3 cell = floor(dir * scale);
	vec3 local = fract(dir * scale) - 0.5;
	float rnd = hash31(cell);
	if (rnd < threshold) {
		return vec3(0.0);
	}
	vec3 jitter = vec3(hash31(cell + 1.1), hash31(cell + 2.3), hash31(cell + 3.7)) - 0.5;
	float d = length(local - jitter * 0.55);
	float twinkle = 0.72 + 0.28 * sin(t * (1.8 + rnd * 4.0) + rnd * 62.8);
	float core = smoothstep(0.16, 0.02, d) * twinkle;
	vec3 tint = mix(vec3(0.75, 0.86, 1.0), vec3(1.0, 0.92, 0.78), fract(rnd * 17.3));
	return tint * core * (0.45 + 1.15 * fract(rnd * 41.7));
}

float aurora_curtain(vec2 uv, float t, float freq, float drift, float height_bias) {
	float wave = sin(uv.x * freq + t * drift) * 0.14 + sin(uv.x * (freq * 2.1) - t * drift * 0.7) * 0.06;
	float y_rel = uv.y - (height_bias + wave);
	float base_edge = smoothstep(-0.08, 0.04, y_rel);
	float top_fade = smoothstep(0.62, 0.04, y_rel);
	float ray_n = fbm(vec2(uv.x * 5.2 + t * 0.04, uv.y * 0.85 - t * 0.08));
	float ray_fine = noise2(vec2(uv.x * 22.0 - t * 0.14, uv.y * 1.4));
	float ribbons = smoothstep(0.32, 0.82, ray_n * 0.72 + ray_fine * 0.36);
	return base_edge * top_fade * ribbons;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 m_dir = normalize(moon_dir);
	float t = TIME;

	float w_p2 = clamp(phase_state, 0.0, 1.0);
	float w_p3 = clamp(phase_state - 1.0, 0.0, 1.0);
	float w_p1 = 1.0 - w_p2;

	float elev = clamp(d.y, 0.0, 1.0);
	float horizon = pow(1.0 - elev, 3.2);

	// Base night / ember-storm / blood-eclipse sky gradients
	vec3 zenith_p1 = vec3(0.014, 0.028, 0.072);
	vec3 horiz_p1  = vec3(0.055, 0.115, 0.195);

	vec3 zenith_p2 = vec3(0.060, 0.008, 0.040);
	vec3 horiz_p2  = vec3(0.360, 0.040, 0.095);

	vec3 zenith_p3 = vec3(0.008, 0.003, 0.006);
	vec3 horiz_p3  = vec3(0.085, 0.010, 0.014);

	vec3 col = mix(zenith_p1, horiz_p1, horizon);
	vec3 col_p2 = mix(zenith_p2, horiz_p2, horizon);
	vec3 col_p3 = mix(zenith_p3, horiz_p3, horizon);
	col = mix(col, col_p2, w_p2);
	col = mix(col, col_p3, w_p3);

	// Above horizon sky features
	if (d.y > -0.06) {
		float sky_mask = smoothstep(-0.04, 0.10, d.y);
		vec2 dome_uv = d.xz / (max(d.y, 0.06) + 0.35);

		// Milky Way nebula diagonal band (strongest in Phase 1)
		float mw_coord = dot(d, normalize(vec3(0.65, 0.55, -0.52)));
		float mw_band = exp(-pow(mw_coord / 0.24, 2.0));
		float mw_cloud = fbm(dome_uv * 2.2 + vec2(4.2, -1.7));
		vec3 mw_col = mix(vec3(0.07, 0.12, 0.24), vec3(0.18, 0.14, 0.28), mw_cloud) * mw_band * mw_cloud * 0.55 * sky_mask;
		col += mw_col * mix(1.0, 0.18, w_p2);

		// Multi-scale crisp starfield
		float star_fade = sky_mask * mix(1.0, 0.30, w_p2) * mix(1.0, 0.55, w_p3);
		float th1 = mix(0.992, 0.985, clamp(star_density - 0.2, 0.0, 1.0));
		float th2 = mix(0.996, 0.990, clamp(star_density - 0.2, 0.0, 1.0));
		col += (star_layer(d, 110.0, th1, t) + star_layer(d, 220.0, th2, t) * 0.85) * star_fade;

		// Phase 1: Flowing 3D-curtain Aurora Borealis
		if (w_p1 > 0.01) {
			vec2 aur_uv = vec2(atan(d.x, -d.z) * 0.95, elev);
			float a1 = aurora_curtain(aur_uv, t * 0.26, 3.2, 0.8, 0.14);
			float a2 = aurora_curtain(aur_uv + vec2(1.7, 0.05), t * 0.21, 4.6, -0.65, 0.22);
			vec3 c_teal = vec3(0.10, 0.90, 0.62);
			vec3 c_cyan = vec3(0.16, 0.72, 1.00);
			vec3 c_viol = vec3(0.42, 0.22, 0.78);
			vec3 aur_col = mix(c_teal, c_cyan, smoothstep(0.14, 0.36, elev));
			aur_col = mix(aur_col, c_viol, smoothstep(0.32, 0.56, elev));
			col += aur_col * (a1 * 0.62 + a2 * 0.44) * w_p1 * sky_mask;
		}

		// Phase 2 & 3: Storm clouds lit from below (furnace smoke / crimson storm)
		if (w_p2 > 0.01 || w_p3 > 0.01) {
			vec2 cl_uv = dome_uv * 1.45 + vec2(t * 0.025, -t * 0.018);
			float cl1 = fbm(cl_uv);
			float cl2 = fbm(cl_uv * 2.1 + cl1 * 0.75 + vec2(-t * 0.015, t * 0.022));
			float cloud_mask = smoothstep(0.34, 0.78, cl1 * 0.65 + cl2 * 0.45);
			vec3 lit_p2 = mix(vec3(0.05, 0.008, 0.03), vec3(0.62, 0.075, 0.13), horizon * 0.85 + (1.0 - cl2) * 0.35);
			vec3 lit_p3 = mix(vec3(0.008, 0.003, 0.005), vec3(0.17, 0.016, 0.022), horizon * 0.75 + (1.0 - cl2) * 0.42);
			vec3 cloud_col = mix(lit_p2, lit_p3, w_p3);
			float storm_w = max(w_p2, w_p3);
			col = mix(col, cloud_col, cloud_mask * storm_w * 0.72 * sky_mask);

			// Subtle distant sky embers near horizon in Phase 2
			if (w_p2 > 0.01 && w_p3 < 0.99) {
				float glow_h = pow(1.0 - elev, 4.5) * (0.65 + 0.35 * cl2);
				col += vec3(0.85, 0.12, 0.10) * glow_h * 0.30 * w_p2 * (1.0 - w_p3);
			}
		}

		// Moon / Blood-Eclipse aligned with moon_dir
		float m_dot = dot(d, m_dir);
		float m_ang = acos(clamp(m_dot, -1.0, 1.0));
		float disc_r = 0.052;
		float disc = 1.0 - smoothstep(disc_r - 0.004, disc_r + 0.004, m_ang);

		// Phase 1 silver moon + atmospheric halo
		float halo_p1 = exp(-m_ang * 10.0) * 0.32 + exp(-m_ang * 3.8) * 0.12;
		float crater_n = fbm(d.xy * 42.0 + d.z * 12.0);
		vec3 moon_p1 = vec3(0.86, 0.93, 1.0) * (0.78 + crater_n * 0.32) * disc;
		vec3 moon_sky_p1 = moon_p1 * 1.15 + vec3(0.42, 0.66, 0.96) * halo_p1;

		// Phase 2 furnace-hazed amber moon
		float halo_p2 = exp(-m_ang * 7.5) * 0.44 + exp(-m_ang * 2.8) * 0.16;
		vec3 moon_p2 = vec3(1.0, 0.56, 0.20) * (0.85 + crater_n * 0.22) * disc;
		vec3 moon_sky_p2 = moon_p2 * 1.2 + vec3(0.95, 0.38, 0.09) * halo_p2;

		// Phase 3 Blood Eclipse: pitch-black lunar disc + blazing jagged crimson corona
		float corona_ring = exp(-pow((m_ang - disc_r * 1.06) / 0.013, 2.0));
		float corona_outer = exp(-max(m_ang - disc_r, 0.0) * 9.5);
		float ray_ang = atan(d.y - m_dir.y, d.x - m_dir.x);
		float corona_rays = 0.65 + 0.35 * sin(ray_ang * 9.0 + t * 0.8 + fbm(vec2(ray_ang * 2.0, t * 0.25)) * 4.0);
		vec3 eclipse_corona = vec3(1.0, 0.10, 0.14) * corona_ring * 2.1 + vec3(0.88, 0.06, 0.10) * corona_outer * corona_rays * 0.62;
		vec3 moon_sky_p3 = eclipse_corona;

		vec3 celestial = mix(moon_sky_p1, moon_sky_p2, w_p2);
		if (w_p3 > 0.01) {
			col = mix(col, vec3(0.012, 0.004, 0.010), disc * w_p3);
		}
		celestial = mix(celestial, moon_sky_p3, w_p3);
		col += celestial * sky_mask;
	}

	// Distant dark arctic mountain ridge silhouette & dark ground bounce at EYEDIR.y <= 0
	float azimuth = atan(d.x, -d.z);
	float ridge = 0.0 + fbm(vec2(azimuth * 3.2, 1.5)) * 0.085 + noise2(vec2(azimuth * 11.0, 2.1)) * 0.022;
	float mtn_mask = 1.0 - smoothstep(ridge - 0.008, ridge + 0.012, d.y);
	vec3 mtn_p1 = vec3(0.016, 0.028, 0.052);
	vec3 mtn_p2 = vec3(0.036, 0.016, 0.014);
	vec3 mtn_p3 = vec3(0.028, 0.006, 0.012);
	vec3 mtn_col = mix(mix(mtn_p1, mtn_p2, w_p2), mtn_p3, w_p3);
	col = mix(col, mtn_col, mtn_mask);

	if (d.y < 0.0) {
		float g_fade = clamp(-d.y * 5.0, 0.0, 1.0);
		col = mix(mtn_col, mtn_col * 0.55, g_fade);
	}

	// Golden arctic winter sunrise blend for the Ending cutscene
	if (dawn_mix > 0.001) {
		float d_elev = clamp(d.y, 0.0, 1.0);
		vec3 sun_dir = normalize(vec3(0.32, 0.14, -0.94));
		float s_dot = max(dot(d, sun_dir), 0.0);
		vec3 dawn_zenith = vec3(0.11, 0.22, 0.44);
		vec3 dawn_mid = vec3(0.46, 0.36, 0.48);
		vec3 dawn_horizon = vec3(0.96, 0.58, 0.32);
		vec3 dawn_col = mix(dawn_horizon, dawn_mid, smoothstep(0.0, 0.28, d_elev));
		dawn_col = mix(dawn_col, dawn_zenith, smoothstep(0.22, 0.78, d_elev));
		float sun_halo = pow(s_dot, 8.0) * 0.55 + pow(s_dot, 72.0) * 1.35 + smoothstep(0.9965, 0.9990, s_dot) * 2.4;
		dawn_col += vec3(1.0, 0.80, 0.46) * sun_halo * smoothstep(-0.04, 0.06, d.y);
		// Soft sunlit high cirrus streaks
		vec2 c_uv = d.xz / (max(d.y, 0.08) + 0.32) * 1.3 + vec2(t * 0.008, -t * 0.004);
		float cirrus = smoothstep(0.46, 0.80, fbm(c_uv)) * smoothstep(0.04, 0.20, d_elev) * (1.0 - smoothstep(0.65, 0.98, d_elev));
		dawn_col = mix(dawn_col, vec3(1.0, 0.78, 0.58), cirrus * 0.36);
		// Keep distant mountain silhouette warm slate-violet at sunrise
		dawn_col = mix(dawn_col, vec3(0.24, 0.22, 0.30), mtn_mask * 0.85);
		col = mix(col, dawn_col, dawn_mix);
	}

	COLOR = col;
}
