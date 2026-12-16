shader_type spatial;
render_mode cull_disabled;
// Organs, bones, stumps and loose bits: vertex colours under a wet coat of blood. Organs sit in the
// body at rest, so the same shots go through them as through the skin.

uniform int wound_count = 0;
uniform vec4 wound_a[16];
uniform vec4 wound_b[16];
uniform float bite = 1.0;                  // how much of a big hole is also missing here
uniform float near = 0.0;                  // > 0: only there this close to a wound
uniform float shine = 0.45;                // less deep inside, where no sky is to be mirrored
uniform float blood = 0.45;
uniform float grain = 1.0;
uniform bool both = false;                // seen from both sides
uniform vec3 offset = vec3(0.0);            // where the model's origin is on the body at rest

varying vec3 rest;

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
	rest = VERTEX + offset;
}

void fragment() {
	vec3 p = rest + 10.0;
	float fine = noise(p * 190.0 * grain) * 0.6 + noise(p * 470.0 * grain) * 0.4;
	float wide = noise(p * 42.0 * grain) * 0.6 + noise(p * 105.0 * grain) * 0.4;
	float torn = 0.0;
	float away = 1.0;
	for (int i = 0; i < wound_count; i++) {
		vec3 a = wound_a[i].xyz;
		vec3 ab = wound_b[i].xyz - a;
		float t = clamp(dot(rest - a, ab) / max(dot(ab, ab), 1e-8), 0.0, 1.0);
		float size = mix(wound_a[i].w, wound_b[i].w, t);
		float r = (size > 0.03 ? size * bite : size) * (0.7 + 0.6 * mix(fine, wide, 0.5));
		float d = distance(rest, a + ab * t);
		if (d < r) {
			discard;
		}
		away = min(away, d - size);
		torn = max(torn, 1.0 - smoothstep(r, r + 0.012, d));
	}
	if (near > 0.0 && away > near) {
		discard;
	}
	vec3 color = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float coat = smoothstep(0.0, 0.16, wide * 0.7 + fine * 0.3 - 1.0 + blood * mix(0.35, 1.0, COLOR.a) + torn * 0.5);
	color = mix(color * mix(vec3(0.75, 0.42, 0.38), vec3(1.0), 0.35 + 0.65 * fine), mix(vec3(0.050, 0.0012, 0.0009), vec3(0.010, 0.0004, 0.0004), fine), coat * 0.9);
	if (!FRONT_FACING && !both) {
		color = mix(vec3(0.07, 0.004, 0.003), vec3(0.02, 0.0009, 0.0009), wide);
	}
	ALBEDO = color;
	ROUGHNESS = mix(0.42, 0.16, coat) + 0.16 * wide + (0.45 - shine) * 0.9;
	SPECULAR = shine;
}
