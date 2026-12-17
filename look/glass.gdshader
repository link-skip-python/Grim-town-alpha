shader_type spatial;
render_mode cull_disabled;
// A window that has been hit: a hole, cracks like a spider's web, and the blood that flew against it.
uniform vec2 size = vec2(1.0);
uniform vec4 hits[4];            // where, own number, how far the cracks go
uniform int hit_count = 0;
uniform vec4 stains[6];          // where, how wide, when
uniform int stain_count = 0;
uniform float now = 0.0;
varying vec2 at;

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

void vertex() {
	at = VERTEX.xy;
}

void fragment() {
	float crack = 0.0;
	float shard = 0.5;
	float fine = length(VERTEX) * 0.00055 + 0.0004;
	for (int i = 0; i < hit_count; i++) {
		vec2 d = at - hits[i].xy;
		float far = length(d);
		float own = hits[i].z;
		if (far < 0.007 + 0.004 * noise(d * 300.0 + own)) {
			discard;
		}
		float a = atan(d.y, d.x) / TAU + 0.5 + (noise(d * 9.0 + own) - 0.5) * 0.012;
		float rays = 13.0 + floor(own * 6.0);
		float cell = floor(a * rays);
		float edge = (hash(vec2(cell, own * 9.0)) - 0.5) * 0.7;
		float to_ray = abs(fract(a * rays) - 0.5 - edge * 0.6) / rays * TAU * far;
		float reach = hits[i].w * (0.35 + 0.9 * hash(vec2(cell + 3.0, own)));
		crack = max(crack, smoothstep(fine * 2.0, fine * 0.5, to_ray) * step(far, reach));
		float ring = log(far * 60.0 + 1.0) * 2.2 + hash(vec2(cell, own + 4.0)) * 0.5;
		float to_ring = abs(fract(ring) - 0.5) * far / 2.2;
		crack = max(crack, smoothstep(fine * 2.0, fine * 0.5, to_ring) * step(far, reach * 0.55) * step(0.35, hash(vec2(floor(ring), cell))));
		crack = max(crack, smoothstep(0.022, 0.008, far) * 0.8);
		shard += (hash(vec2(cell, floor(ring))) - 0.5) * step(far, reach);
	}
	float red = 0.0;
	for (int i = 0; i < stain_count; i++) {
		vec2 d = at - stains[i].xy;
		float wide = stains[i].z;
		float most = 1.0 - smoothstep(0.1, 1.0, length(d) / wide);
		most *= 0.75 + 0.5 * noise(normalize(d + 0.0001) * 3.0 + float(i) * 5.0);
		float specks = noise(d * 130.0 + float(i) * 9.0) * 0.45 + noise(d * 300.0) * 0.2 + noise(d * 45.0) * 0.35;
		red = max(red, smoothstep(0.80 - 0.45 * most, 0.86 - 0.45 * most, specks) * step(0.02, most));
		// what runs down, slower and slower
		float age = now - stains[i].w;
		for (int k = 0; k < 5; k++) {
			float h = hash(vec2(float(k) * 3.1, float(i) + 1.0));
			float x = (float(k) - 2.0) * wide * 0.26 + (h - 0.5) * wide * 0.2 + sin(d.y * 30.0 + h * 9.0) * 0.0025;
			float long_ = (0.10 + 0.5 * h) * (1.0 - exp(-age * (0.12 + 0.2 * h)));
			float thick = 0.0022 + 0.002 * hash(vec2(h, 2.0));
			float down = -d.y;
			float tip = smoothstep(long_ - 0.02, long_, down) * 0.0015;
			red = max(red, smoothstep(thick + tip + fine, thick + tip - fine * 0.5, abs(d.x - x)) * step(0.0, down) * step(down, long_));
		}
	}
	vec3 glass = vec3(0.62, 0.72, 0.70);
	float a = 0.10 + 0.03 * shard;
	ALBEDO = mix(mix(glass, vec3(0.85, 0.93, 0.92), crack), mix(vec3(0.07, 0.003, 0.002), vec3(0.02, 0.0006, 0.0005), noise(at * 60.0)), red);
	ALPHA = max(mix(a, 0.42, crack), red * 0.93);
	ROUGHNESS = mix(mix(0.04, 0.3, crack), 0.2, red);
	SPECULAR = 0.7;
	NORMAL = normalize(NORMAL + (vec3(shard - 0.5, fract(shard * 7.0) - 0.5, 0.0)) * 0.07 * step(0.5, float(hit_count)));
}
