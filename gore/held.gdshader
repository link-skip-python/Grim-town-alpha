shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// Blood on your own hands and on what is in them.
uniform float amount : hint_range(0, 1) = 0.0;
uniform float clip = 0.25;
varying vec3 at;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	at = VERTEX;
	Z_CLIP_SCALE = clip;
}

void fragment() {
	vec3 p = at + 4.0;
	float drops = noise(p * 190.0) * 0.5 + noise(p * 420.0) * 0.2 + noise(p * 60.0) * 0.3;
	float smear = noise(vec3(p.x * 26.0, p.y * 70.0, p.z * 26.0)) * 0.6 + noise(p * 120.0) * 0.4;
	float cover = smoothstep(0.83 - 0.40 * amount, 0.88 - 0.40 * amount, drops);
	cover = max(cover, smoothstep(1.08 - 0.45 * amount, 1.20 - 0.45 * amount, smear) * 0.85);
	if (cover < 0.02) {
		discard;
	}
	ALBEDO = mix(vec3(0.060, 0.0020, 0.0015), vec3(0.018, 0.0005, 0.0004), noise(p * 60.0));
	ALPHA = cover * 0.93;
	ROUGHNESS = 0.24;
	SPECULAR = 0.45;
}
