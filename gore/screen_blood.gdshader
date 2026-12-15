shader_type canvas_item;
uniform int count = 0;
uniform vec4 drops[24];
uniform float aspect = 1.78;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float height(vec2 p) {
	float h = 0.0;
	for (int i = 0; i < count; i++) {
		vec4 d = drops[i];
		float own = hash(vec2(float(i) + floor(d.x * 91.0), d.y * 7.0));
		float run = (0.02 + 0.35 * own * own) * (1.0 - exp(-d.w * (0.15 + 0.5 * own))) * smoothstep(0.011, 0.02, d.z);
		vec2 q = p - vec2(d.x * aspect, d.y);
		float wave = (noise(vec2(d.y * 30.0 + q.y * 26.0, own * 40.0)) - 0.5) * 0.014 * smoothstep(0.0, 0.05, q.y);
		float along = clamp(q.y, 0.0, run);
		float tip = run > 0.001 ? along / run : 1.0;
		float size = d.z * mix(mix(1.0, 0.28, smoothstep(0.0, 0.5, tip)), 0.55, smoothstep(0.85, 1.0, tip));
		float r = length(vec2(q.x - wave, q.y - along)) / max(size * (0.86 + 0.3 * noise(q * 90.0 + own * 50.0)), 0.0001);
		float there = smoothstep(0.0, 0.05, d.w) * (1.0 - smoothstep(5.0, 9.0, d.w));
		h = max(h, sqrt(max(0.0, 1.0 - r * r)) * there);
	}
	return h;
}

void fragment() {
	vec2 p = vec2(UV.x * aspect, UV.y);
	float h = height(p);
	if (h < 0.02) {
		discard;
	}
	vec2 e = vec2(0.0022, 0.0);
	vec2 n = vec2(height(p + e.xy) - height(p - e.xy), height(p + e.yx) - height(p - e.yx));
	vec3 color = mix(vec3(0.40, 0.012, 0.010), vec3(0.13, 0.003, 0.003), h);
	color += vec3(0.16, 0.01, 0.008) * max(0.0, n.y * 2.0);          // light comes through at the bottom
	color += vec3(0.9, 0.75, 0.72) * pow(max(0.0, dot(normalize(vec3(-n * 2.2, 1.0)), normalize(vec3(-0.45, -0.65, 0.62)))), 46.0) * 0.5;
	COLOR = vec4(color, smoothstep(0.02, 0.25, h) * mix(0.72, 0.93, h));
}
