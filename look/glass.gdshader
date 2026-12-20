shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// A window. Whole: float glass with a slight wave in it, dust and smudges, a mirror at a slant and green where it is thick.
// Hit: the cracks between its pieces (each piece tilted a little, so it bends the light its own way), crushed white
// round every hole with faint rings, and the blood that flew against it.
// What is behind is taken from the screen and drawn as light, so the glass itself can stay dark and still reflect.
uniform sampler2D behind : hint_screen_texture, filter_linear_mipmap, repeat_disable;
instance uniform vec2 size = vec2(1.0);
instance uniform float grime = 0.5;          // how dirty this one is
instance uniform float wavy = 1.0;           // old glass is, new glass hardly
uniform vec4 hits[8];            // where, own number, how far it is crushed
uniform int hit_count = 0;
uniform vec4 stains[6];          // where, how wide, when
uniform bool broken = false;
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
	vec3 lean = vec3(0.0);
	float rings = 0.0;
	float glint = 0.0;
	if (broken) {                                  // UV.x: how far to the nearest crack
		// a real crack is a hair wide and not quite straight: thinner than a pixel further off, so only faint there
		float jag = abs(UV.x + (noise(at * 70.0) - 0.5) * 0.0014 + (noise(at * 300.0) - 0.5) * 0.0004);
		float px = max(fwidth(UV.x), 1e-6);
		float near_hole = 0.0;
		for (int i = 0; i < hit_count; i++) {
			near_hole = max(near_hole, exp(-length(at - hits[i].xy) / 0.06));
		}
		float wide = 0.0003 + 0.0011 * near_hole;   // wider where it started
		float line_ = smoothstep(wide + px, max(wide - px, 0.0), jag) * clamp(wide / px, 0.3, 1.0);
		// where the broken edge catches the light it shines; most of it is only a thin dark line
		glint = smoothstep(0.45, 0.85, noise(at * 22.0 + 4.0) * 0.7 + noise(at * 90.0) * 0.3);
		crack = line_ * (0.35 + 0.65 * glint);
		// here and there a little chip has come off the edge, milky
		float chip = smoothstep(0.0035, 0.0, jag) * step(0.8, noise(at * 55.0)) * noise(at * 400.0);
		crack = max(crack, chip * 0.5);
		shard = COLOR.r;
		lean = COLOR.rgb - 0.5;
		for (int i = 0; i < hit_count; i++) {
			vec2 d = at - hits[i].xy;
			float far = length(d);
			float angle = atan(d.y, d.x);
			// crushed white round the hole, with tiny cracks running out of it
			float crushed = smoothstep(hits[i].w, hits[i].w * 0.3, far) * (0.5 + 0.5 * noise(at * 600.0));
			float streaks = smoothstep(0.7, 0.95, noise(vec2(angle * 26.0, hits[i].z * 13.0)) * 0.8 + noise(at * 300.0) * 0.2);
			streaks *= smoothstep(hits[i].w * 2.6, hits[i].w * 0.6, far);
			crack = max(crack, max(crushed, streaks * 0.6));
			// a faint ring or two, only in bits
			for (int k = 1; k <= 2; k++) {
				float r = hits[i].w * (1.5 + float(k) * 1.3) * (0.85 + 0.3 * hash(vec2(hits[i].z, float(k))));
				float ring = smoothstep(px * 1.5, 0.0, abs(far - r - (noise(vec2(angle * 4.0, float(k))) - 0.5) * 0.004));
				rings = max(rings, ring * step(0.55, noise(vec2(angle * 2.6 + float(k) * 7.0, hits[i].z * 9.0))));
			}
		}
		crack = max(crack, rings * 0.3);
	}
	// dust and smudges: more along the bottom and in the corners, where nobody wipes
	vec2 half_ = size * 0.5;
	float low = smoothstep(0.28 * size.y, 0.0, at.y + half_.y);
	float corner = smoothstep(0.12, 0.0, min(half_.x - abs(at.x), half_.y - abs(at.y)));
	float smudge = smoothstep(0.55, 0.85, noise(at * 3.1) * 0.6 + noise(at * 9.0) * 0.4) * 0.6;
	float dust = clamp((low * 0.7 + corner * 0.5 + smudge) * grime * (0.7 + 0.6 * noise(at * 40.0)), 0.0, 1.0);

	float red = 0.0;
	for (int i = 0; i < stain_count; i++) {
		vec2 d = at - stains[i].xy;
		float wide = stains[i].z;
		float most = 1.0 - smoothstep(0.1, 1.0, length(d) / wide);
		most *= 0.75 + 0.5 * noise(normalize(d + 0.0001) * 3.0 + float(i) * 5.0);
		float specks = noise(d * 130.0 + float(i) * 9.0) * 0.45 + noise(d * 300.0) * 0.2 + noise(d * 45.0) * 0.35;
		red = max(red, smoothstep(0.80 - 0.45 * most, 0.86 - 0.45 * most, specks) * step(0.02, most));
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

	vec3 n = normalize(NORMAL + vec3(lean.xy, 0.0) * 0.16);
	float facing = abs(dot(n, VIEW));
	float slant = pow(1.0 - facing, 4.0);
	// what is behind, bent by the wave in the glass and by the tilt of each piece
	vec2 wave = vec2(noise(at * vec2(0.8, 6.0)) - 0.5, noise(at * vec2(6.0, 0.8) + 3.0) - 0.5) * 0.0045 * wavy;
	float away = min(1.0, 2.0 / length(VERTEX));         // the same bend is a smaller piece of the screen further off
	vec2 bend = (wave + lean.xy * 0.035 * (1.0 - crack)) * away;
	vec3 seen = textureLod(behind, SCREEN_UV + bend, 0.0).rgb;
	seen = mix(seen, textureLod(behind, SCREEN_UV + bend, 2.5).rgb, clamp(dust * 0.5 + crack * 0.6, 0.0, 1.0));   // dirt makes it hazy
	vec3 tint = mix(vec3(0.95, 0.99, 0.97), vec3(0.70, 0.86, 0.81), clamp(slant * 1.6 + 0.08, 0.0, 1.0));
	float through = (1.0 - slant * 0.85) * (1.0 - crack * 0.6) * (1.0 - dust * 0.3) * (1.0 - red);

	vec3 white = vec3(0.80, 0.86, 0.85);
	vec3 blood = mix(vec3(0.07, 0.003, 0.002), vec3(0.02, 0.0006, 0.0005), noise(at * 60.0));
	ALBEDO = mix(mix(vec3(0.0), white * 0.6, crack * (0.3 + 0.7 * glint)) + vec3(0.30, 0.29, 0.26) * dust * 0.3, blood, red);
	// the edges of the pieces carry the light along the crack: a bright thread where it glints
	EMISSION = seen * tint * through + seen * crack * glint * 1.3 + vec3(0.5) * crack * glint * slant;
	ALPHA = 1.0;
	ROUGHNESS = mix(mix(mix(0.02, 0.35, dust), 0.25, crack), 0.2, red);
	SPECULAR = 0.5 + 0.3 * rings;
	NORMAL = n;
}
