shader_type spatial;
// Snowflake rose window that doubles as the midnight clock.
render_mode unshaded, cull_disabled;
uniform vec4 glow_a : source_color = vec4(1.0, 0.42, 0.10, 1.0);
uniform vec4 glow_b : source_color = vec4(1.0, 0.76, 0.34, 1.0);
uniform float energy = 1.5;
float seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)); }
float h(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.5); }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0) discard;
	float a = atan(p.x, -p.y);
	float k = 6.28318 / 6.0;
	float fa = abs(mod(a + k * 0.5, k) - k * 0.5);
	vec2 q = vec2(sin(fa), cos(fa)) * r;
	// Six-armed snowflake tracery
	float d = seg(q, vec2(0.0), vec2(0.0, 0.70)) - 0.018;
	d = min(d, seg(q, vec2(0.0, 0.24), vec2(0.13, 0.37)) - 0.014);
	d = min(d, seg(q, vec2(0.0, 0.40), vec2(0.15, 0.55)) - 0.013);
	d = min(d, seg(q, vec2(0.0, 0.55), vec2(0.09, 0.64)) - 0.011);
	d = min(d, abs(r - 0.16) - 0.012);
	d = min(d, abs(r - 0.72) - 0.016);
	d = min(d, abs(r - 0.965) - 0.035);
	vec2 c = vec2(sin(k * 0.5), cos(k * 0.5)) * 0.54;
	d = min(d, abs(length(q - c) - 0.135) - 0.010);
	float aa = fwidth(d) + 0.002;
	float glass = smoothstep(0.0, aa, d);
	vec2 cell = floor(vec2(a * 9.55, r * 11.0));
	float tint = h(cell);
	vec3 col = mix(glow_a.rgb, glow_b.rgb, tint * 0.6 + (1.0 - r) * 0.5);
	col *= 0.55 + 0.75 * exp(-r * 1.7) + tint * 0.22;
	// Darkened numeral band
	float band = smoothstep(0.73, 0.75, r) * (1.0 - smoothstep(0.92, 0.935, r));
	col = mix(col, vec3(0.045, 0.022, 0.018), band * 0.93);
	ALBEDO = mix(vec3(0.012, 0.010, 0.012), col * energy, glass);
}
