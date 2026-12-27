shader_type spatial;
// Candle flames and string-light bulbs, each with its own flicker.
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.62, 0.22, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.90, 0.62, 1.0);
uniform float energy = 3.0;
uniform float flicker = 0.35;
uniform float dim = 1.0;
varying float v_r;
void vertex() {
	v_r = INSTANCE_CUSTOM.x;
	VERTEX.x += sin(TIME * 5.0 + v_r * 40.0) * 0.12 * flicker * UV.y * UV.y * 0.2;
}
void fragment() {
	float f = 1.0 - flicker * (0.5 + 0.5 * sin(TIME * (5.0 + v_r * 6.0) + v_r * 50.0)) * 0.7;
	ALBEDO = mix(hot_color.rgb, color.rgb, clamp(UV.y * 1.2, 0.0, 1.0)) * energy * f * dim;
}
