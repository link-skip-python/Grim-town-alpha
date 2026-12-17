shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// Specks and drops of blood on something that can move or that is drawn many times.
uniform vec4 spots[8];          // where (in the world, or on the thing itself), and how wide
uniform int count = 0;
uniform bool moves = false;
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
	at = moves ? VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)) : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float most = 0.0;
	for (int i = 0; i < count; i++) {
		most = max(most, 1.0 - smoothstep(0.1, 1.0, distance(at, spots[i].xyz) / spots[i].w));
	}
	if (most <= 0.0) {
		discard;
	}
	vec3 p = at + 20.0;
	float specks = noise(p * 95.0) * 0.55 + noise(p * 210.0) * 0.2 + noise(p * 31.0) * 0.25;
	float cover = smoothstep(0.80 - 0.42 * most, 0.86 - 0.42 * most, specks);
	// long runs downwards
	float run = noise(vec3(p.x * 70.0, p.y * 5.0, p.z * 70.0));
	cover = max(cover, smoothstep(0.86 - 0.22 * most, 0.90 - 0.22 * most, run) * step(0.15, most));
	if (cover < 0.02) {
		discard;
	}
	ALBEDO = mix(vec3(0.060, 0.0022, 0.0016), vec3(0.016, 0.0005, 0.0004), noise(p * 60.0));
	ALPHA = cover * 0.95;
	ROUGHNESS = 0.22;
	SPECULAR = 0.45;
}
