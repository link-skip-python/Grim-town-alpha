shader_type canvas_item;
// Letters that look scratched into a wall: worn away in streaks.

uniform float worn = 0.5;
varying flat vec2 origin;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 43.7);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = FRAGCOORD.xy;
	float n = noise(p * vec2(0.55, 0.16) + 7.0) * 0.5 + noise(vec2(p.x + p.y * 0.35, p.y - p.x * 0.2) * vec2(0.05, 0.9)) * 0.35 + noise(p * 0.9) * 0.15;
	COLOR.a *= smoothstep(worn - 0.16, worn + 0.10, n + 0.13);
}
