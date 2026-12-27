shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 color_a : source_color = vec4(0.42, 0.025, 0.035, 1.0);
uniform vec4 color_b : source_color = vec4(0.80, 0.78, 0.74, 1.0);
uniform float turns = 1.0;       // stripes around the circumference (integer keeps the seam closed)
uniform float pitch = 6.0;       // stripes along UV.y
uniform float snow_amount : hint_range(0.0, 1.0) = 0.5;
uniform float ember : hint_range(0.0, 1.0) = 0.0;
uniform vec4 shock = vec4(0.0, 0.0, 0.0, 99.0); // x, z, strength, age of the last heavy blow

float shake(vec2 at) {
	float t = shock.w - distance(at, shock.xy) / 34.0;
	return t > 0.0 ? shock.z * exp(-t * 1.7) * sin(t * 13.0) : 0.0;
}
varying vec3 v_wn;
varying vec3 v_wp;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	VERTEX.z += shake(MODEL_MATRIX[3].xz) * 0.0028 * VERTEX.y * VERTEX.y;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float s = fract(UV.x * turns + UV.y * pitch);
	float aa = fwidth(UV.y * pitch) * 1.5 + 0.004;
	float m = smoothstep(0.0, aa, s) * (1.0 - smoothstep(0.55, 0.55 + aa, s));
	float grime = n2(v_wp.xy * 3.1 + v_wp.z) * 0.6 + n2(v_wp.zy * 11.0) * 0.4;
	vec3 c = mix(color_b.rgb, color_a.rgb, m) * mix(0.55, 1.05, grime);
	// Wind-packed snow clings to one side and to upward faces.
	float snow = smoothstep(0.35, 0.8, v_wn.y + v_wn.x * 0.35 + grime * 0.45) * snow_amount;
	ALBEDO = mix(c, vec3(0.80, 0.86, 0.95), snow);
	ROUGHNESS = mix(0.30 + grime * 0.25, 0.85, snow);
	SPECULAR = 0.55;
	EMISSION = color_a.rgb * m * ember * 2.0;
}
