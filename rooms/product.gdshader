shader_type spatial;
// Groceries: 16 labels in one picture. Vertex alpha 0 is bare metal or a cap.
uniform sampler2D labels : source_color, filter_linear_mipmap_anisotropic;
uniform float label = -1.0;
varying flat float which;

void vertex() {
	which = label >= 0.0 ? label : INSTANCE_CUSTOM.x;
}

void fragment() {
	vec2 tile = vec2(mod(which, 4.0), floor(which / 4.0));
	vec2 uv = clamp(UV, 0.012, 0.988);
	vec3 c = texture(labels, (tile + uv) / 4.0).rgb;
	ALBEDO = mix(vec3(0.55), c, COLOR.a);
	METALLIC = 0.9 * (1.0 - COLOR.a);
	ROUGHNESS = mix(0.35, 0.5, COLOR.a);
	SPECULAR = 0.4;
}
