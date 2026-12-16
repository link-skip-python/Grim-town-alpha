#[compute]
#version 450
// Blood as a thin, thick-flowing liquid. r: depth of the liquid (mm), g: what it stained (0 to 1),
// b: when it was last wet (s), a: height of the surface (mm). What one cell gives, the next one gets.
layout(local_size_x = 8, local_size_y = 8) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2DArray from;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2DArray to;
layout(push_constant) uniform P {
	ivec4 near;          // layers of the patches to the left, right, above and below, -1: none
	ivec2 base;          // where this patch starts in the whole grid, in cells
	vec2 down;           // which way gravity pulls along the surface (0 on the ground)
	int layer;
	float now;
	float texel;         // mm
	float soak;          // mm per step that goes into the ground
};

const int N = 512;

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

vec4 cell(ivec2 p) {
	int l = layer;
	if (p.x < 0) { l = near.x; p.x += N; }
	else if (p.x >= N) { l = near.y; p.x -= N; }
	else if (p.y < 0) { l = near.z; p.y += N; }
	else if (p.y >= N) { l = near.w; p.y -= N; }
	return l < 0 ? vec4(0.0, 0.0, 0.0, -20000.0) : imageLoad(from, ivec3(p, l));
}

// How much runs from s into o, whose place in the grid is `at`.
float run(vec4 s, vec4 o, vec2 at, float pull) {
	bool wall = dot(down, down) > 0.0;
	if (o.a < -15000.0) {
		return 0.0;                      // no patch there yet
	}
	float spare = s.r - (wall ? 0.045 : 0.06);       // a film always stays behind
	if (spare <= 0.0 || s.a < -5000.0) {
		return 0.0;
	}
	float thick = s.r * s.r;
	if (o.a < -5000.0) {                 // over the edge
		return pull > 0.0 ? spare * 0.1 * min(thick * 4.0, 1.0) : 0.0;
	}
	float head = (s.a + s.r) - (o.a + o.r) + pull * texel;
	if (head <= 0.0) {
		return 0.0;
	}
	if (o.r < 0.03) {                    // a dry spot holds it back until it bulges over
		float rough = noise(at * 0.21) * 0.3 + noise(at * 0.045 + 7.0) * 0.7;
		float hold = wall ? mix(0.09, 0.50, rough) : mix(0.40, 1.0, rough) * (o.g > 0.2 ? 0.5 : 1.0);
		if (s.r + (wall ? 0.0 : clamp(s.a - o.a, 0.0, 1.0)) < hold) {
			return 0.0;
		}
	}
	float clot = exp(-max(0.0, now - s.b - 25.0) / 30.0);      // it sets
	float ease = wall ? min(0.22, thick * 1.5) : min(0.21, 0.02 + thick * 0.3);
	return min(head * ease, spare * (wall ? min(0.24, thick * 2.2) : 0.21)) * clot;
}

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	vec4 me = cell(p);
	if (me.a < -5000.0) {
		imageStore(to, ivec3(p, layer), me);
		return;
	}
	vec2 at = vec2(base + p);
	float depth = me.r;
	float when = me.b;
	const ivec2 sides[4] = ivec2[](ivec2(-1, 0), ivec2(1, 0), ivec2(0, -1), ivec2(0, 1));
	for (int i = 0; i < 4; i++) {
		vec4 o = cell(p + sides[i]);
		float pull = dot(vec2(sides[i]), down);
		float gone = run(me, o, at + vec2(sides[i]), pull);
		float came = o.a < -5000.0 ? 0.0 : run(o, me, at, -pull);
		depth += came - gone;
		if (came > 0.0005) {
			when = max(when, o.b);
		}
	}
	depth = max(0.0, depth - soak * step(0.02, depth));
	me.g = max(me.g, min(depth * 5.0, 0.9));
	imageStore(to, ivec3(p, layer), vec4(depth, me.g, when, me.a));
}
