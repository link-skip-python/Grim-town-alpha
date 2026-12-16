shader_type spatial;
render_mode world_vertex_coords, shadows_disabled, cull_disabled;
// Blood in the air. Every instance is a short thread; its flight is worked out here, from what
// gore/drops.gd put in its transform:  x: speed, y: born, life, radius, z: length in time, seed, beads.
uniform float now = 0.0;
varying vec3 side;

vec3 place(mat4 m, vec3 more_speed, vec3 more_place, float s, float t) {
	return m[3].xyz + more_place * s + (m[0].xyz + more_speed * s) * t + vec3(0.0, -4.9, 0.0) * t * t;
}

void vertex() {
	mat4 m = MODEL_MATRIX;
	float s = UV.x;
	float born = m[1].x + m[2].x * s;
	float life = m[1].y;
	float age = now - born;
	float t = clamp(age, 0.0, life);
	vec3 dv = INSTANCE_CUSTOM.xyz;
	vec3 dp = COLOR.xyz;
	vec3 at = place(m, dv, dp, s, t);
	float e = 0.02;
	float t2 = clamp(now - m[1].x - m[2].x * (s + e), 0.0, life);
	vec3 along = at - place(m, dv, dp, s + e, t2);
	vec3 speed = m[0].xyz + dv * s + vec3(0.0, -9.8, 0.0) * t;
	along = dot(along, along) > 1e-12 ? normalize(along) : normalize(speed + vec3(0.0, 1e-4, 0.0));
	float beads = m[2].z;
	float radius = m[1].z;
	float shape = sqrt(max(0.0, 1.0 - (2.0 * s - 1.0) * (2.0 * s - 1.0)));
	if (beads > 0.0) {                 // a stream: thinner as it falls faster, then it breaks into drops
		float first = max(length(m[0].xyz), 0.35);
		radius *= sqrt(first / max(length(speed), first));
		float broken = smoothstep(0.04, 0.30, t) * beads;
		float wave = sin(born * 250.0 + sin(born * 71.0) * 1.7);
		radius *= mix(1.0, 1.55 * max(0.0, wave * 0.75 + 0.35), broken);
		shape = mix(1.0, shape, broken * 0.3);
	} else {
		at -= along * (s - 0.5) * 2.0 * radius;     // a drop
	}
	if (age <= 0.0 || now > m[1].x + life + m[2].x) {
		radius = 0.0;
	}
	vec3 a = normalize(cross(along, abs(along.y) < 0.9 ? vec3(0, 1, 0) : vec3(1, 0, 0)));
	vec3 b = cross(a, along);
	float angle = UV.y * TAU;
	vec3 out_ = a * cos(angle) + b * sin(angle);
	// never thinner than a pixel or so, or it flickers
	float far = distance(at, CAMERA_POSITION_WORLD);
	radius = radius > 0.0 ? max(radius, far * 0.00035) : 0.0;
	VERTEX = at + out_ * radius * shape;
	NORMAL = normalize(out_ + along * (0.5 - s) * 1.2);
}

void fragment() {
	ALBEDO = vec3(0.115, 0.0016, 0.0013);
	ROUGHNESS = 0.5;
	SPECULAR = 0.10;
}
