shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;
// The bay: dark, cold water with small waves that move with the wind.

uniform sampler2D waves_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D waves_b : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 a = texture(waves_a, world.xz * 0.045 + TIME * vec2(0.010, 0.006)).rgb;
	vec3 b = texture(waves_b, world.xz * 0.11 - TIME * vec2(0.007, 0.012)).rgb;
	NORMAL_MAP = normalize(mix(a, b, 0.5));
	NORMAL_MAP_DEPTH = 0.7;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(0.030, 0.040, 0.042), vec3(0.012, 0.020, 0.024), facing);
	ROUGHNESS = 0.07;
	SPECULAR = 0.65;
	METALLIC = 0.0;
}
