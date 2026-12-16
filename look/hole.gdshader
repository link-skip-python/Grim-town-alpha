shader_type spatial;
render_mode depth_draw_never, cull_back;
// A bullet hole in a wall or the ground: a chipped bowl with a deep dark hole in it, seen from any side.

uniform float seed = 0.0;
uniform vec3 stone = vec3(0.45, 0.42, 0.38);
uniform float born = 0.0;
const float HALF = 0.07;                  // metres from the middle to the edge of the quad

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float chip(vec2 p) {                      // how far the plaster has come off in this direction
	float a = atan(p.y, p.x);
	return 0.020 + 0.016 * noise(vec2(a * 1.6 + 9.0, seed)) + 0.006 * noise(vec2(a * 5.0 + 20.0, seed + 3.0));
}

float depth(vec2 p) {
	float r = length(p);
	float edge = min(chip(p), chip(p * 0.999));
	float bowl = (1.0 - smoothstep(edge * 0.35, edge, r)) * (0.007 + 0.004 * noise(p * 260.0 + seed));
	float hole = 1.0 - smoothstep(0.0042, 0.0062, r + (noise(p * 500.0 + seed) - 0.5) * 0.002);
	return bowl + hole * 0.035;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * HALF;
	vec3 v = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), dot(VIEW, NORMAL));
	vec2 across = vec2(-v.x, v.y) / max(v.z, 0.15);
	float far = length(VERTEX);
	float level = 0.0;
	vec2 at = p;
	if (far < 9.0) {
		for (int i = 0; i < 22; i++) {
			if (depth(at) <= level) {
				break;
			}
			level += 0.0018;
			at = p + across * level;
		}
	}
	float d = max(level, depth(p) * 0.6);
	float e = 0.0012;
	vec2 slope = vec2(depth(at + vec2(e, 0)) - depth(at - vec2(e, 0)), depth(at + vec2(0, e)) - depth(at - vec2(0, e))) / (2.0 * e);
	slope = clamp(slope, -1.6, 1.6);
	NORMAL = normalize(NORMAL + (TANGENT * slope.x - BINORMAL * slope.y) * 0.6);
	float edge = chip(p);
	float r = length(p);
	float inside = 1.0 - smoothstep(edge * 0.93, edge, r);
	float crack = 0.0;
	float a = atan(p.y, p.x);
	for (int k = 0; k < 4; k++) {          // a few thin cracks
		float dir = float(k) * 1.7 + seed * 5.0 + noise(vec2(r * 70.0, float(k) + seed)) * 0.5;
		float off = abs(sin(a - dir)) * r;
		crack = max(crack, step(0.0, cos(a - dir)) * (1.0 - smoothstep(0.0003, 0.0009, off)) * (1.0 - smoothstep(0.02, 0.035 + 0.025 * hash(vec2(float(k), seed)), r)));
	}
	float dust = (1.0 - smoothstep(0.02, 0.066, r + noise(p * 90.0) * 0.02)) * 0.16;
	vec3 c = stone * (0.55 + 0.4 * noise(at * 420.0));
	c *= 1.0 - smoothstep(0.009, 0.018, d) * 0.985;
	c *= 1.0 - 0.35 * smoothstep(0.0, 0.008, d);
	ALBEDO = mix(mix(stone * 1.15, vec3(0.03), crack), c, inside);
	ALPHA = max(max(inside, crack * 0.8), dust);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
