shader_type spatial;
// Terrain and mountains: snow on gentle slopes, streaked rock on steep ones.
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 snow_color : source_color = vec4(0.72, 0.80, 0.93, 1.0);
uniform vec4 rock_color : source_color = vec4(0.060, 0.070, 0.095, 1.0);
uniform float slope_start = 0.55;
uniform float slope_end = 0.80;
uniform float detail_scale = 0.35;
varying vec3 v_wp;
varying vec3 v_wn;
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return n2(p) * 0.5 + n2(p * 2.1) * 0.28 + n2(p * 4.3) * 0.14 + n2(p * 8.7) * 0.08; }
void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 p = v_wp.xz * detail_scale;
	float a = fbm(p);
	float ax = fbm(p + vec2(0.12, 0.0));
	float az = fbm(p + vec2(0.0, 0.12));
	vec3 n = normalize(normalize(v_wn) + vec3((a - ax), 0.0, (a - az)) * 1.6);
	float streak = fbm(vec2(v_wp.x + v_wp.z, v_wp.y * 0.35) * detail_scale * 1.4);
	float s = smoothstep(slope_start, slope_end, n.y + (streak - 0.5) * 0.55);
	ALBEDO = mix(rock_color.rgb * mix(0.55, 1.6, streak), snow_color.rgb * mix(0.80, 1.05, a), s);
	ROUGHNESS = mix(0.92, 0.70, s);
	SPECULAR = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
