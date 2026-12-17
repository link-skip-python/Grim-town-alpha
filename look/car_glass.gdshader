shader_type spatial;
render_mode cull_disabled;
// The glass of a car. The windscreen: webs of cracks that stay together. The other windows: crazed all over at once,
// then it crumbles away from where it was hit.
uniform vec4 hits[8];            // where, own number
uniform int hit_count = 0;
uniform vec3 flat_to = vec3(0.0, 0.5, -0.8);
uniform float crazed = 0.0;
uniform float front = -1.0;      // how far it has crumbled, in metres
varying vec3 at;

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

// how far to the edge of the nearest grain, and which one it is
vec2 grains(vec2 p) {
	vec2 cell = floor(p);
	float one = 9.0;
	float two = 9.0;
	float own = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			float d = length(c + 0.15 + 0.7 * vec2(hash(c), hash(c + 7.7)) - p);
			if (d < one) {
				two = one;
				one = d;
				own = hash(c + 3.1);
			} else if (d < two) {
				two = d;
			}
		}
	}
	return vec2(two - one, own);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 n = normalize(flat_to);
	vec3 u = normalize(cross(abs(n.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), n));
	vec3 v = cross(n, u);
	vec2 p = vec2(dot(at, u), dot(at, v)) + 10.0;
	float away = length(VERTEX);
	float fine = away * 0.0006 + 0.0004;
	float crack = 0.0;
	float own = 0.5;
	for (int i = 0; i < hit_count; i++) {
		vec2 d = p - vec2(dot(hits[i].xyz, u), dot(hits[i].xyz, v)) - 10.0;
		float far = length(d);
		float seed = hits[i].w;
		if (front >= 0.0) {
			if (far < front + 0.05 * noise(p * 40.0)) {
				discard;
			}
			continue;
		}
		if (far < 0.0055 + 0.002 * noise(d * 300.0)) {
			discard;
		}
		float turn = atan(d.y, d.x) / TAU + 0.5;
		float bend = (noise(d * 14.0 + seed * 9.0) - 0.5) * 0.05 * smoothstep(0.0, 0.2, far);
		float rays = 17.0 + floor(seed * 8.0);
		float cell = floor((turn + bend) * rays);
		float to_ray = abs(fract((turn + bend) * rays) - 0.5 - (hash(vec2(cell, seed * 9.0)) - 0.5) * 0.5) / rays * TAU * far;
		float reach = 0.10 + 0.42 * pow(hash(vec2(cell + 3.0, seed)), 2.0);
		crack = max(crack, smoothstep(fine * 2.0, fine * 0.4, to_ray) * step(far, reach) * 0.9);
		float ring = pow(far, 0.6) * 26.0 + (noise(vec2(turn * 30.0, seed)) - 0.5) * 0.9;
		float to_ring = abs(fract(ring) - 0.5) / 26.0 * pow(far, 0.4) / 0.6;
		crack = max(crack, smoothstep(fine * 2.0, fine * 0.4, to_ring) * smoothstep(0.20, 0.05, far) * step(0.3, hash(vec2(floor(ring), cell))));
		crack = max(crack, smoothstep(0.032, 0.010, far) * (0.55 + 0.45 * noise(p * 500.0)));
		own = mix(own, hash(vec2(cell, floor(ring))), step(far, 0.2));
	}
	if (crazed > 0.0) {
		vec2 g = grains(p * 85.0 + (noise(p * 30.0) - 0.5));
		float line = smoothstep(0.22 + fine * 60.0, 0.02, g.x);
		crack = max(crack, crazed * mix(line * 0.8, 0.45, smoothstep(2.0, 9.0, away)));
		own = g.y;
	}
	ALBEDO = mix(vec3(0.07, 0.09, 0.09), vec3(0.80, 0.90, 0.88), crack);
	ALPHA = mix(0.42, 0.88, crack);
	ROUGHNESS = mix(0.03, 0.35, crack);
	SPECULAR = 0.8;
	if (hit_count > 0) {
		NORMAL = normalize(NORMAL + vec3(own - 0.5, fract(own * 7.0) - 0.5, 0.0) * 0.12);
	}
}
