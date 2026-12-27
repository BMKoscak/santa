shader_type spatial;
// Opaque strand geometry (no alpha sorting): fur, beard, brows and garland needles.
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 root_color : source_color = vec4(0.20, 0.19, 0.21, 1.0);
uniform vec4 tip_color : source_color = vec4(0.90, 0.91, 0.94, 1.0);
uniform vec4 ember_color : source_color = vec4(1.0, 0.30, 0.05, 1.0);
uniform float ember_tip : hint_range(0.0, 2.0) = 0.0;
uniform float char_amount : hint_range(0.0, 1.0) = 0.0;
uniform float sway = 0.03;
uniform float backlight_amount : hint_range(0.0, 1.0) = 0.35;

varying float v_t;
varying float v_rnd;

void vertex() {
	v_t = UV.y;
	v_rnd = INSTANCE_CUSTOM.x;
	float w = v_t * v_t * sway;
	float ph = v_rnd * 6.2831 + NODE_POSITION_WORLD.x;
	// Counter instance scale so long and short hairs sway by a similar world distance.
	VERTEX.x += sin(TIME * 2.1 + ph) * w / max(length(MODEL_MATRIX[0].xyz), 0.001) * 0.5;
	VERTEX.z += cos(TIME * 1.6 + ph * 1.7) * w / max(length(MODEL_MATRIX[2].xyz), 0.001) * 0.5;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 c = mix(root_color.rgb, tip_color.rgb, smoothstep(0.0, 0.75, v_t));
	c *= mix(0.72, 1.12, v_rnd);
	c = mix(c, vec3(0.035, 0.028, 0.026), char_amount * smoothstep(0.0, 0.5, v_t + v_rnd * 0.4));
	ALBEDO = c;
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	AO = mix(0.35, 1.0, smoothstep(0.0, 0.55, v_t));
	AO_LIGHT_AFFECT = 0.7;
	BACKLIGHT = tip_color.rgb * backlight_amount * v_t * (1.0 - char_amount);
	float pulse = 0.65 + 0.35 * sin(TIME * 4.0 + v_rnd * 20.0);
	EMISSION = ember_color.rgb * ember_tip * smoothstep(0.62, 1.0, v_t) * step(0.45, v_rnd) * pulse * 2.4;
}
