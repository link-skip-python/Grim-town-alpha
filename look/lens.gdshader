shader_type canvas_item;
render_mode blend_add, unshaded;
// What bright sun does to a lens: a glow with faint rays, ghosts across the picture, and lit dust.

uniform vec2 sun = vec2(0.5);
uniform float strength = 0.0;
uniform float shape = 1.78;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float ghost(vec2 uv, float where_, float size) {
	vec2 middle = mix(sun, vec2(1.0) - sun, where_);
	float d = length((uv - middle) * vec2(shape, 1.0));
	return (1.0 - smoothstep(size * 0.86, size, d)) * (0.35 + 0.65 * smoothstep(size * 0.3, size, d));
}

void fragment() {
	vec2 off = (UV - sun) * vec2(shape, 1.0);
	float d = length(off);
	float a = atan(off.y, off.x);
	vec3 c = vec3(1.0, 0.86, 0.68) * (0.16 * exp(-d * 5.0) + 0.05 * exp(-d * 1.8));
	c += vec3(1.0, 0.9, 0.75) * 0.10 * exp(-d * 7.0) * pow(0.5 + 0.5 * sin(a * 11.0 + sin(a * 3.0) * 2.0), 5.0);
	c += vec3(0.10, 0.22, 0.14) * 0.12 * ghost(UV, 0.62, 0.045);
	c += vec3(0.24, 0.14, 0.06) * 0.12 * ghost(UV, 0.85, 0.085);
	c += vec3(0.08, 0.14, 0.26) * 0.11 * ghost(UV, 1.25, 0.15);
	c += vec3(0.22, 0.08, 0.12) * 0.12 * ghost(UV, 0.38, 0.022);
	vec2 p = UV * vec2(shape, 1.0);
	float dirt = 0.0;
	for (int i = 0; i < 2; i++) {           // specks and smears
		float s = 14.0 + float(i) * 17.0;
		vec2 cell = floor(p * s);
		vec2 at = fract(p * s) - 0.5 - (vec2(hash(cell), hash(cell + 9.0)) - 0.5) * 0.6;
		float r = 0.05 + 0.20 * hash(cell + 4.0);
		dirt += step(0.72, hash(cell + 2.0)) * (1.0 - smoothstep(r * 0.5, r, length(at))) * 0.5;
	}
	dirt += smoothstep(0.55, 0.9, noise(p * vec2(3.0, 9.0) + noise(p * 5.0))) * 0.35;
	c += vec3(1.0, 0.88, 0.7) * dirt * 0.10 * exp(-d * 2.4);
	COLOR = vec4(c * strength, 1.0);
}
