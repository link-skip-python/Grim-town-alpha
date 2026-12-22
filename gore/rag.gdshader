shader_type spatial;
render_mode cull_disabled;
// A torn strip of clothing: the cloth of their clothes, ragged edges, loose threads at the end, and
// blood soaked in from the wound. UV: where on their clothes. UV2.x across (0 to 1), UV2.y along
// (0 at the body, 1 at the end).

uniform sampler2D cloth : source_color, filter_linear_mipmap, repeat_enable;
uniform float seed = 0.0;
uniform float blood = 1.0;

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
	float across = UV2.x;
	float along = UV2.y;
	float edge = abs(across * 2.0 - 1.0);
	// torn, not cut: the edges go in and out
	float ragged = noise(vec2(along * 30.0, seed)) * 0.5 + noise(vec2(along * 110.0, seed + 7.0)) * 0.3;
	if (edge > 1.0 - ragged * 0.6) {
		discard;
	}
	// the end comes apart into threads of different length
	float row = floor(across * 11.0);
	float thread = abs(fract(across * 11.0) - 0.5);
	float cloth_ends = 0.6 + 0.18 * noise(vec2(across * 5.0, seed + 3.0));
	float thread_ends = cloth_ends + 0.4 * hash(vec2(row, seed));
	if (along > cloth_ends && (thread > 0.2 || along > thread_ends)) {
		discard;
	}
	vec3 c = texture(cloth, UV).rgb;
	float wet = noise(UV2 * vec2(6.0, 14.0) + seed) * 0.4;
	float soak = blood * clamp(1.0 - smoothstep(0.1, 0.85, along + wet - edge * 0.2), 0.0, 1.0);
	ALBEDO = mix(c, c * vec3(0.3, 0.025, 0.02) + vec3(0.05, 0.0, 0.0), soak * 0.9);
	ROUGHNESS = mix(0.88, 0.42, soak);
	SPECULAR = 0.3;
}
