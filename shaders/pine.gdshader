shader_type spatial;
// Fir needles as opaque blades. COLOR: r = snow, g = random, b = bark.
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
uniform vec4 needle_dark : source_color = vec4(0.012, 0.030, 0.026, 1.0);
uniform vec4 needle_tip : source_color = vec4(0.055, 0.115, 0.085, 1.0);
uniform vec4 snow_color : source_color = vec4(0.74, 0.83, 0.96, 1.0);
uniform float snow_amount : hint_range(0.0, 1.0) = 0.75;
uniform float sway = 0.05;
uniform float bough = 0.0; // 1 = mesh is one bough along +Z, 0 = a whole unit-high fir
uniform vec4 shock = vec4(0.0, 0.0, 0.0, 99.0); // x, z, strength, age of the last heavy blow

float shake(vec2 at) {
	float t = shock.w - distance(at, shock.xy) / 34.0;
	return t > 0.0 ? shock.z * exp(-t * 1.7) * sin(t * 13.0) : 0.0;
}
varying vec3 v_n;
void vertex() {
	vec3 o = NODE_POSITION_WORLD + MODEL_MATRIX[3].xyz;
	VERTEX.x += sin(TIME * 1.1 + o.x + VERTEX.y * 0.6) * sway * UV.y;
	float k = shake(o.xz);
	VERTEX.x += k * 0.045 * VERTEX.y * VERTEX.y * (1.0 - bough);
	VERTEX.y += k * 0.02 * VERTEX.z * VERTEX.z * bough;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(v_n, 0.0)).xyz);
	vec3 c = mix(needle_dark.rgb, needle_tip.rgb, UV.y) * mix(0.7, 1.25, COLOR.g);
	c = mix(c, vec3(0.045, 0.030, 0.022), COLOR.b);
	float s = smoothstep(0.34, 0.60, COLOR.r * (0.6 + 0.6 * v_n.y)) * snow_amount * (1.0 - COLOR.b);
	ALBEDO = mix(c, snow_color.rgb, s);
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	AO = mix(0.35, 1.0, UV.y);
	AO_LIGHT_AFFECT = 0.5;
}
