// How blood lies on something. Needs blood_tiles; the patches are made in gore/blood.gd.
uniform sampler2DArray blood_tiles : filter_linear, repeat_disable;
uniform float blood_now = 0.0;

float b_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 43.7);
}

float b_noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(b_hash(i), b_hash(i + vec2(1, 0)), f.x), mix(b_hash(i + vec2(0, 1)), b_hash(i + vec2(1, 1)), f.x), f.y);
}

// uv: in the patch, p: place in metres for the noise, texel: mm per cell.
// `through`: how much of what is below still shows, `paint`: the colour of the blood itself.
// slope: how the surface of the blood leans. cover: 1 where it hides the surface's own shape.
bool blood_at(vec2 uv, float layer, vec2 p, float texel, float far,
		out vec3 through, out vec3 paint, out vec2 slope, out float cover, out float rough, out float shine) {
	vec4 c = texture(blood_tiles, vec3(uv, layer));
	const float e = 1.0 / 512.0;
	vec2 l = texture(blood_tiles, vec3(uv - vec2(e, 0.0), layer)).rg;
	vec2 r = texture(blood_tiles, vec3(uv + vec2(e, 0.0), layer)).rg;
	vec2 u = texture(blood_tiles, vec3(uv - vec2(0.0, e), layer)).rg;
	vec2 d = texture(blood_tiles, vec3(uv + vec2(0.0, e), layer)).rg;
	through = vec3(1.0);
	if (c.r + c.g + l.r + r.r + u.r + d.r < 0.004) {
		return false;
	}
	float grain = b_noise(p * 700.0) * 0.55 + b_noise(p * 1900.0) * 0.45;
	float spots = b_noise(p * 90.0) * 0.6 + b_noise(p * 240.0) * 0.4;
	float depth = (c.r * 2.0 + l.r + r.r + u.r + d.r) / 6.0;
	float wide = 0.0;                       // is this part of something big?
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785;
		wide += texture(blood_tiles, vec3(uv + vec2(cos(a), sin(a)) * e * (i % 2 == 0 ? 9.0 : 20.0), layer)).r;
	}
	wide *= 0.125;
	float age = max(0.0, blood_now - c.b);
	// a sharp edge, finer than the cells
	float liquid = smoothstep(0.035, 0.11, depth + (spots - 0.5) * 0.03);
	float film = smoothstep(0.02, 0.75, c.g + (grain - 0.5) * 0.35 * (1.0 - c.g)) * 0.16;
	float thick = max(film, liquid * (0.10 + depth));
	// dries from the thin edges inwards, over a few minutes
	float dry = smoothstep(0.0, 1.0, (age - 22.0 - min(depth, 2.5) * 95.0 + (spots - 0.5) * 24.0) / 45.0);
	float clot = smoothstep(0.50, 0.68, b_noise(p * 26.0) * 0.6 + b_noise(p * 61.0) * 0.4) * smoothstep(0.55, 1.3, depth) * smoothstep(25.0, 80.0, age);
	// light that goes into it comes back red, or not at all
	through = exp(-thick * vec3(11.0, 38.0, 42.0));
	paint = mix(vec3(0.024, 0.0007, 0.0005), vec3(0.0016, 0.00005, 0.00005), smoothstep(0.06, 1.3, thick + clot * 0.6));
	paint *= 1.0 - through;
	vec3 old = mix(vec3(0.013, 0.0028, 0.0018), vec3(0.0042, 0.0012, 0.0009), smoothstep(0.1, 0.9, thick + (spots - 0.5) * 0.2));
	paint = mix(paint, old * (1.0 - through), dry);
	// the clear part comes out at the edge of big puddles
	float serum = smoothstep(0.35, 0.8, wide) * smoothstep(0.55, 0.25, depth) * smoothstep(35.0, 90.0, age) * (1.0 - dry);
	through = mix(through, vec3(0.80, 0.62, 0.30), serum * 0.45);
	paint = mix(paint, vec3(0.025, 0.012, 0.003), serum * 0.45);
	vec2 lean = vec2(l.r - r.r, u.r - d.r) / (2.0 * texel);
	slope = lean * 2.4 * (1.0 - 0.6 * dry);
	slope += (vec2(b_noise(p * 7.0), b_noise(p * 7.0 + 19.0)) - 0.5) * 0.10 * liquid;      // never a perfect mirror
	float lumps = clot * 0.5 + dry * liquid * 0.35;
	slope += (vec2(b_noise(p * 60.0), b_noise(p * 60.0 + 31.0)) - 0.5) * lumps;
	cover = smoothstep(0.05, 0.7, depth) * (1.0 - 0.45 * dry);
	float there = max(liquid, film * 4.0);
	rough = mix(mix(0.30, 0.15, smoothstep(0.1, 0.6, depth)) + clot * 0.1, 0.70 + 0.1 * grain, dry);
	rough = mix(0.9, rough, there);
	shine = mix(0.36, 0.26, dry) * step(0.02, there);
	float off = smoothstep(16.0, 30.0, far);
	rough = mix(rough, max(rough, 0.35), off);       // no glitter far away
	return true;
}
