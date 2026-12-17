shader_type spatial;
render_mode cull_disabled;
// Every fly has its own way round; now and then it sits down.
void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	float t = TIME * (0.7 + own.x * 0.9) + own.y * 60.0;
	float sits = smoothstep(0.35, 0.5, sin(t * 0.31 + own.z * 20.0));
	vec3 way = vec3(sin(t * 3.1 + own.z * 7.0) * 0.30 + sin(t * 7.7) * 0.10, 0.22 + sin(t * 4.3 + own.x * 5.0) * 0.16 + sin(t * 11.0) * 0.04, cos(t * 2.7 + own.w * 9.0) * 0.30 + cos(t * 8.9) * 0.09);
	vec3 seat = vec3((own.x - 0.5) * 0.36, -0.02, (own.w - 0.5) * 0.36);
	VERTEX = VERTEX.xzy + mix(way, seat, sits);
}

void fragment() {
	ALBEDO = vec3(0.006, 0.008, 0.008);
	ROUGHNESS = 0.3;
	SPECULAR = 0.6;
}
