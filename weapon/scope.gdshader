shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Through a scope: the picture, fine cross hairs with dots, and the dark edge that moves when the eye is not behind it.

uniform sampler2D seen : source_color, filter_linear;
uniform float open = 0.0;
uniform vec2 off = vec2(0.0);

void vertex() {
	Z_CLIP_SCALE = 0.25;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	vec2 bent = p * (0.94 + 0.06 * r * r);
	vec3 color = texture(seen, bent * 0.5 + 0.5).rgb * vec3(0.96, 1.0, 0.97);
	vec2 a = abs(p);
	float line = fwidth(p.x) * 0.9;
	float hair = max((1.0 - smoothstep(0.0, line, a.x - 0.0015)), (1.0 - smoothstep(0.0, line, a.y - 0.0015)));
	float thick = max((1.0 - smoothstep(0.0, line, a.x - 0.010)) * step(0.45, a.y), (1.0 - smoothstep(0.0, line, a.y - 0.010)) * step(0.45, a.x));
	float dots = 0.0;
	for (int i = 1; i < 5; i++) {
		dots = max(dots, 1.0 - smoothstep(0.0, line, length(p - vec2(0.0, float(i) * 0.09)) - 0.008));
		dots = max(dots, 1.0 - smoothstep(0.0, line, length(a - vec2(float(i) * 0.09, 0.0)) - 0.008));
	}
	color = mix(color, vec3(0.0), max(max(hair, thick), dots) * 0.96);
	color *= smoothstep(1.0, 0.84, length(p + off)) * smoothstep(1.0, 0.95, r);
	ALBEDO = mix(vec3(0.010, 0.012, 0.016), color, open);
}
