shader_type spatial;
// Triplanar masonry with snow settled on every ledge.
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(0.34, 0.37, 0.46, 1.0);
uniform float scale = 0.22;
uniform float snow_amount : hint_range(0.0, 1.0) = 1.0;
varying vec3 v_wp;
varying vec3 v_wn;
void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 n = normalize(v_wn);
	vec3 b = pow(abs(n), vec3(6.0));
	b /= b.x + b.y + b.z;
	vec3 p = v_wp * scale;
	vec3 c = texture(albedo_tex, p.zy * vec2(1, -1)).rgb * b.x + texture(albedo_tex, p.xz).rgb * b.y + texture(albedo_tex, p.xy * vec2(1, -1)).rgb * b.z;
	c = mix(vec3(dot(c, vec3(0.33))), c, 0.14) * 2.3 + 0.03; // weathered grey, a hint of the brick
	vec2 nx = texture(normal_tex, p.zy * vec2(1, -1)).xy * 2.0 - 1.0;
	vec2 nz = texture(normal_tex, p.xy * vec2(1, -1)).xy * 2.0 - 1.0;
	n = normalize(n + vec3(0.0, nx.y, nx.x) * b.x * 0.9 + vec3(nz.x, nz.y, 0.0) * b.z * 0.9);
	float s = smoothstep(0.42, 0.70, n.y + (c.g - 0.35) * 0.35) * snow_amount;
	ALBEDO = mix(c * tint.rgb, vec3(0.74, 0.82, 0.95), s);
	ROUGHNESS = mix(0.88, 0.75, s);
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
