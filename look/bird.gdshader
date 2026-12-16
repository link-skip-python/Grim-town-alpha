shader_type spatial;
render_mode cull_disabled;
// INSTANCE_CUSTOM: x wings open 0..1, y where it is in the wing beat, z how strongly it flaps.
// UV.x is how far out on a wing a point is (0 for the body).

void vertex() {
	if (UV.x > 0.0) {
		float side = sign(VERTEX.x);
		float root = 0.035 * side;
		float out_ = abs(VERTEX.x) - 0.035;
		float beat = sin(INSTANCE_CUSTOM.y) * 0.9 * INSTANCE_CUSTOM.z + 0.12;
		float bend = beat + sin(INSTANCE_CUSTOM.y - 0.9) * 0.5 * INSTANCE_CUSTOM.z * UV.x;
		vec3 open = vec3(root + cos(bend) * out_ * side, VERTEX.y + sin(bend) * out_, VERTEX.z);
		float back_ = VERTEX.z > 0.0 ? 0.0 : 1.0;
		vec3 closed = vec3(side * (0.053 - 0.032 * UV.x), 0.128 - back_ * 0.045 * (1.0 - UV.x) - UV.x * 0.026, 0.045 - out_ * 0.62 - back_ * 0.02);
		VERTEX = mix(closed, open, INSTANCE_CUSTOM.x);
		NORMAL = normalize(mix(vec3(side, 0.4, 0.0), vec3(-sin(bend) * side, cos(bend), 0.0), INSTANCE_CUSTOM.x));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
