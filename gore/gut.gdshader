shader_type spatial;
// Guts: wet pink flesh with folds, veins and blood in the creases. UV.x goes around, UV.y along, in metres.

uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 at = vec2(abs(UV.x - 0.5) * 0.08, UV.y) + seed;
	float big = noise(at * 45.0);
	float fine = noise(at * 260.0) * 0.6 + noise(at * 700.0) * 0.4;
	float vein = 1.0 - smoothstep(0.0, 0.09, abs(noise(at * vec2(150.0, 90.0)) - 0.5));
	vec3 flesh = mix(vec3(0.46, 0.15, 0.12), vec3(0.34, 0.07, 0.06), big);
	flesh = mix(flesh, vec3(0.20, 0.012, 0.018), vein * 0.55);
	flesh *= 0.75 + 0.4 * fine;
	float coat = smoothstep(0.42, 0.72, big * 0.6 + fine * 0.25 + (1.0 - COLOR.r) * 0.45);
	ALBEDO = mix(flesh, vec3(0.13, 0.004, 0.003), coat * 0.85);
	ROUGHNESS = mix(0.46, 0.24, coat) + 0.14 * fine;
	SPECULAR = 0.4;
	SSS_STRENGTH = 0.25;
}
