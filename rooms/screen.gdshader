shader_type spatial;
render_mode unshaded;
// A television: somebody reads the news, with the lines and the noise of an old tube.
uniform float on = 0.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = TIME + seed * 17.0;
	float shot = floor(t / 7.0);
	float kind = hash(vec2(shot, seed));
	vec3 c;
	if (kind < 0.55) {           // a head and shoulders in front of a map
		c = mix(vec3(0.05, 0.12, 0.30), vec3(0.10, 0.30, 0.42), step(0.5, hash(floor(p * vec2(7.0, 5.0)) + shot)));
		vec2 h = p - vec2(0.02 * sin(t * 2.1), 0.02 * sin(t * 3.4));
		c = mix(c, vec3(0.10, 0.10, 0.14), step(length((h - vec2(0.0, 1.0)) * vec2(1.0, 1.25)), 0.62));
		c = mix(c, vec3(0.62, 0.42, 0.33), step(length((h - vec2(0.0, -0.05)) * vec2(1.35, 1.0)), 0.36));
		c = mix(c, vec3(0.08, 0.05, 0.04), step(length((h - vec2(0.0, -0.24)) * vec2(1.2, 1.5)), 0.30));
		c = mix(c, vec3(0.25, 0.05, 0.05), step(length((h - vec2(0.0, 0.14)) * vec2(1.0, 2.2)), 0.03 + 0.05 * abs(sin(t * 11.0)) * step(0.0, sin(t * 1.7))));
		c = mix(c, vec3(0.55, 0.06, 0.05), step(0.62, p.y) * step(p.y, 0.84));
		c = mix(c, vec3(0.9), step(0.69, p.y) * step(p.y, 0.77) * step(0.45, hash(vec2(floor(p.x * 18.0 + t * 3.0), 3.0))));
	} else if (kind < 0.8) {     // a road at sunset
		c = mix(vec3(0.9, 0.45, 0.15), vec3(0.15, 0.12, 0.30), clamp(-p.y * 0.9 + 0.2, 0.0, 1.0));
		float far = max(p.y, 0.02);
		c = p.y > 0.0 ? mix(vec3(0.08, 0.12, 0.06), vec3(0.10), step(abs(p.x), far * 0.9)) : c;
		c = p.y > 0.0 && abs(p.x) < far * 0.04 && fract(0.6 / far + t * 3.0) > 0.5 ? vec3(0.8) : c;
	} else {                     // football
		c = mix(vec3(0.07, 0.26, 0.06), vec3(0.09, 0.33, 0.08), step(0.5, fract(p.x * 3.0 + t * 0.2)));
		for (float i = 0.0; i < 7.0; i += 1.0) {
			vec2 at = vec2(sin(t * 0.5 + i * 2.3) * 0.8, cos(t * 0.37 + i * 1.7) * 0.6);
			c = mix(c, mod(i, 2.0) < 1.0 ? vec3(0.8, 0.1, 0.1) : vec3(0.85), step(length((p - at) * vec2(1.6, 0.8)), 0.06));
		}
	}
	c += (hash(UV * 700.0 + fract(TIME) * 60.0) - 0.5) * 0.10;
	c *= 0.82 + 0.18 * sin(UV.y * 480.0);
	c *= smoothstep(1.25, 0.7, length(p));
	ALBEDO = mix(vec3(0.012, 0.014, 0.014), c * 1.9, on);
}
