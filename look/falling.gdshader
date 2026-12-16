shader_type spatial;
render_mode cull_disabled;
// One falling leaf: tumbles, and is shaped like a leaf.

varying float own;

void vertex() {
	own = fract(float(INSTANCE_ID) * 0.618);
	float a = TIME * (1.8 + own * 2.5) + own * 40.0;
	float b = TIME * (1.1 + own) + own * 17.0;
	mat3 spin = mat3(vec3(cos(a), 0, -sin(a)), vec3(0, 1, 0), vec3(sin(a), 0, cos(a))) * mat3(vec3(1, 0, 0), vec3(0, cos(b), sin(b)), vec3(0, -sin(b), cos(b)));
	VERTEX = spin * VERTEX;
	NORMAL = spin * NORMAL;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = 0.95 * sqrt(max(0.0, 1.0 - p.y * p.y)) * (1.0 - 0.35 * p.y);
	if (abs(p.x) > edge) {
		discard;
	}
	float vein = 1.0 - smoothstep(0.02, 0.08, abs(p.x));
	ALBEDO = mix(mix(vec3(0.10, 0.15, 0.03), vec3(0.26, 0.18, 0.03), own), vec3(0.3, 0.3, 0.12), vein * 0.4);
	BACKLIGHT = ALBEDO;
	ROUGHNESS = 0.7;
}
