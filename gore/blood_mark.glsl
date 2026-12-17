#[compute]
#version 450
// Something leaves blood: drops, a stream, a smear, a shoe, a hand or a fine mist.
layout(local_size_x = 8, local_size_y = 8) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict image2DArray field;
layout(push_constant) uniform P {
	ivec2 first;         // corner of the part that changes, in cells
	ivec2 last;
	vec2 at;             // mm from the corner of the patch
	vec2 dir;            // which way it went
	float size;          // mm, half the width
	float len;           // mm, half the length (a smear: all of it)
	float amount;        // mm deep, or how bloody
	float seed;
	float now;
	float texel;         // mm
	int kind;
	int layer;
};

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

float pill(vec2 p, vec2 a, vec2 b, float r) {      // distance to a finger
	vec2 ab = b - a;
	return length(p - a - ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0)) - r;
}

float inside(float d) {
	return smoothstep(texel * 0.6, -texel * 0.6, d);
}

void main() {
	ivec2 cell = first + ivec2(gl_GlobalInvocationID.xy);
	if (cell.x > last.x || cell.y > last.y) {
		return;
	}
	vec4 c = imageLoad(field, ivec3(cell, layer));
	if (c.a < -5000.0) {
		return;
	}
	vec2 p = (vec2(cell) + 0.5) * texel - at;
	vec2 q = vec2(dot(p, dir), dot(p, vec2(-dir.y, dir.x)));      // x: the way it went
	if (kind == 6) {        // washed or wiped away: rain, a mop
		float k = smoothstep(1.0, 0.55, length(p) / size) * amount * (0.55 + 0.45 * noise(p * 0.035 + seed * 7.0));
		c.r *= 1.0 - k;
		c.g = max(0.0, c.g * (1.0 - k) - 0.05 * k);
		imageStore(field, ivec3(cell, layer), c);
		return;
	}
	float wet = 0.0;        // liquid that comes
	float film = 0.0;       // stain
	if (kind == 0) {        // a drop: round when it fell straight down, a long tail when it came in flat
		float long_ = max(len, size);
		float x = q.x / long_;
		float lean = clamp(long_ / size - 1.0, 0.0, 1.0);
		float wide = size * sqrt(max(0.0, 1.0 - x * x)) * mix(1.0, x > 0.0 ? 1.0 - 0.75 * x : 1.0, lean);
		float a = atan(q.y, q.x);
		float jag = (noise(vec2(a * 2.6 + seed, seed * 3.0)) - 0.5) * 0.35 + (noise(vec2(a * 7.0, seed)) - 0.5) * 0.18;
		float d = abs(q.y) - wide * (1.0 + jag);
		float body = abs(x) < 1.0 ? inside(d) : 0.0;
		wet = amount * body * (0.55 + 0.45 * smoothstep(0.0, -size * 0.6, d));
		for (int i = 0; i < 4; i++) {          // small ones that jumped on
			float h = hash(vec2(seed * 91.0 + float(i) * 7.3, seed));
			float k = hash(vec2(h * 57.0, float(i)));
			vec2 o = mix(vec2(cos(h * 6.28), sin(h * 6.28)) * size * (1.5 + 1.2 * k), vec2(long_ * (1.15 + 0.9 * k), (h - 0.5) * size * 1.4), lean);
			wet += amount * 0.5 * inside(length((q - o) * vec2(mix(1.0, 0.45, lean), 1.0)) - size * mix(0.08, 0.26, h));
		}
		film = min(wet * 4.0, 0.85);
	} else if (kind == 1) {        // runs in
		wet = amount * smoothstep(1.0, 0.2, length(p) / size * (0.8 + 0.4 * noise(p * 0.08 + seed)));
	} else if (kind == 2) {        // wiped: takes the liquid along and leaves streaks
		float inx = smoothstep(-size * 0.35, 0.0, q.x) * smoothstep(len + size * 0.35, len, q.x);
		float side = 1.0 - smoothstep(0.72, 1.0, abs(q.y) / size + (noise(vec2(q.x * 0.02, seed)) - 0.5) * 0.3);
		float line = dot(vec2(cell) * texel, vec2(-dir.y, dir.x));
		float streak = noise(vec2(line * 0.16, seed)) * 0.5 + noise(vec2(line * 0.45, seed + 9.0)) * 0.35 + noise(vec2(q.x * 0.018 + seed, line * 0.05)) * 0.3;
		float m = inx * side;
		float left = smoothstep(0.75 - 0.6 * amount, 1.0 - 0.45 * amount, streak) * m;
		c.r = mix(c.r, min(c.r, 0.12 + 0.3 * streak), m * 0.75);
		film = left * mix(0.35, 0.9, amount);
		wet = left * 0.16 * amount;
	} else if (kind == 3) {        // a shoe, with its tread
		float side = sign(seed);
		vec2 f = vec2(q.x, q.y * side);
		float sole = length((f - vec2(48.0, 3.0)) / vec2(88.0, 47.0 - 6.0 * step(0.0, f.y - 3.0)));
		float heel = length((f - vec2(-92.0, 0.0)) / vec2(42.0, 33.0));
		float in_ = max(smoothstep(1.0, 0.93, sole), smoothstep(1.0, 0.92, heel) * step(f.x, -62.0));
		float tread = smoothstep(0.32, 0.5, abs(fract(f.x / 15.0 + abs(f.y) * 0.012) - 0.5) * 1.5);
		float worn = noise(f * 0.045 + abs(seed) * 10.0) * 0.6 + noise(f * 0.22 + abs(seed)) * 0.4;
		float left = in_ * mix(tread, 1.0, 0.18) * smoothstep(1.0 - amount * 1.05, 1.25 - amount * 0.85, worn + 0.15);
		film = left * (0.3 + 0.55 * amount);
		wet = left * 0.09 * amount;
	} else if (kind == 4) {        // a hand
		float side = sign(seed);
		vec2 f = vec2(q.x, q.y * side);
		float d = length((f - vec2(-8.0, 0.0)) / vec2(43.0, 37.0)) * 40.0 - 40.0;
		float hollow = smoothstep(26.0, 8.0, length(f - vec2(-6.0, -3.0)));
		d = min(d, pill(f, vec2(34.0, 27.0), vec2(82.0, 36.0), 7.5));
		d = min(d, pill(f, vec2(40.0, 9.0), vec2(98.0, 12.0), 8.0));
		d = min(d, pill(f, vec2(38.0, -9.0), vec2(90.0, -12.0), 7.8));
		d = min(d, pill(f, vec2(30.0, -26.0), vec2(68.0, -35.0), 6.8));
		d = min(d, pill(f, vec2(-12.0, 34.0), vec2(30.0, 62.0), 9.0));
		float worn = noise(f * 0.09 + abs(seed) * 10.0) * 0.6 + noise(f * 0.4) * 0.4;
		float left = inside(d) * (1.0 - hollow * 0.8) * smoothstep(0.75 - amount * 0.7, 1.0 - amount * 0.6, worn + 0.15);
		film = left * (0.4 + 0.5 * amount);
		wet = left * 0.11 * amount;
	} else {                       // mist: hundreds of specks, all pointing away from the shot
		for (int s = 0; s < 2; s++) {
			float g = s == 0 ? 11.0 : 27.0;
			float stretch = clamp(len / size, 1.0, 4.0);
			vec2 w = vec2(q.x / stretch, q.y);
			for (int i = 0; i < 9; i++) {
				vec2 id = floor(w / g) + vec2(i % 3 - 1, i / 3 - 1);
				float h = hash(id + seed * 37.0);
				float k = hash(id.yx * 1.7 + seed * 11.0);
				vec2 o = (id + 0.2 + 0.6 * vec2(k, hash(id + 5.0))) * g;
				float far = length(o) / size;
				if (h < amount * exp(-far * far * 3.0)) {
					float r = g * mix(0.05, 0.2, k * k);
					vec2 e = w - o;
					wet += (s == 0 ? 0.10 : 0.22) * smoothstep(r + texel * 0.7, max(0.0, r - texel * 0.5), length(e)) * min(1.0, r / texel * 1.4);
				}
			}
		}
		film = min(wet * 4.0, 0.8);
	}
	if (wet <= 0.0 && film <= 0.0) {
		imageStore(field, ivec3(cell, layer), c);
		return;
	}
	c.r += wet;
	c.g = max(c.g, film);
	c.b = now;
	imageStore(field, ivec3(cell, layer), c);
}
