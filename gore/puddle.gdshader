shader_type spatial;
// Blood lying on the ground or a wall: a thick wet film with a rounded edge that mirrors what is around it.
uniform sampler2D shape : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float seed = 0.0;
uniform float born = 0.0;                  // when it was spilled, in seconds
uniform float amount = 1.0;                // a footprint leaves less and less
varying vec3 world;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float a = texture(shape, UV).a;
	float worn = amount < 1.0 ? noise(world.xz * 160.0 + seed) * 0.7 + noise(world.xz * 60.0) * 0.5 : 0.0;
	if (a < 0.45 + worn * (1.0 - amount) * 0.9) {
		discard;
	}
	float thick = smoothstep(0.45, 1.0, textureLod(shape, UV, 4.5).a);
	vec2 p = (world.xz + world.y + seed) * 22.0;
	float clots = noise(p * 2.0) * 0.6 + noise(p * 5.0) * 0.4;
	// thin blood is bright red, deep blood nearly black
	ALBEDO = mix(vec3(0.23, 0.006, 0.004), vec3(0.028, 0.0008, 0.0008), clamp(thick * 0.85 + clots * 0.12, 0.0, 1.0));
	vec3 n = texture(bumps, UV).xyz;
	n.xy += (vec2(noise(p), noise(p + 37.0)) - 0.5) * 0.02;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 1.1;
	// dries from the edges inwards, and cracks a little where it was thin
	float age = max(0.0, TIME - born);
	float dry = smoothstep(0.0, 0.35, age / 150.0 - thick * 0.75 - clots * 0.12) * (1.0 - step(age, 0.0));
	ALBEDO = mix(ALBEDO, mix(vec3(0.075, 0.012, 0.007), vec3(0.035, 0.006, 0.004), clots), dry);
	ROUGHNESS = mix(mix(0.1, 0.02, thick) + 0.04 * clots * clots, 0.72, dry);
	SPECULAR = mix(0.55, 0.3, dry);
}
