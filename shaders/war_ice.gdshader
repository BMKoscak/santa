shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Old, cloudy ice hammered into a blade: dark in the body, lit along its flaws and cutting edge.
uniform vec4 body_color : source_color = vec4(0.10, 0.22, 0.32, 1.0);
uniform vec4 glow_color : source_color = vec4(0.30, 0.74, 1.0, 1.0);
uniform float glow = 1.0;
uniform float edge_on_u = 1.0; // 1 when UV.x runs from the spine to the cutting edge

varying vec3 local_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x), mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x), mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float cloud = noise3(local_pos * 5.0) * 0.6 + noise3(local_pos * 13.0) * 0.4;
	float flaw = 1.0 - smoothstep(0.0, 0.045, abs(noise3(local_pos * vec3(4.0, 7.0, 4.0) + 9.0) - 0.5));
	float edge = smoothstep(0.80, 1.0, UV.x + (cloud - 0.5) * 0.10) * edge_on_u;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = mix(body_color.rgb * (0.55 + cloud * 0.9), mix(glow_color.rgb, vec3(0.9), 0.6), edge * 0.6 + flaw * 0.18);
	ROUGHNESS = mix(0.10, 0.42, cloud);
	SPECULAR = 0.7;
	EMISSION = glow_color.rgb * glow * (edge * 0.85 + flaw * 0.40 + rim * 0.30 + cloud * 0.06);
}
