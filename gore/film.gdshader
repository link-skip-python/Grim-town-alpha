shader_type spatial;
render_mode depth_draw_never;
// Blood on a wall, a window or a bench: a thin sheet in front of it.
#include "res://gore/blood.gdshaderinc"
uniform float layer = 0.0;
uniform float size = 1.6;
uniform bool mirror = false;

void fragment() {
	vec3 through;
	vec3 paint;
	vec2 slope;
	float cover;
	float rough;
	float shine;
	vec2 uv = mirror ? vec2(1.0 - UV.x, UV.y) : UV;
	if (!blood_at(uv, layer, uv * size + layer * 3.7, size * 1000.0 / 512.0, length(VERTEX), through, paint, slope, cover, rough, shine)) {
		discard;
	}
	float a = 1.0 - dot(through, vec3(0.34, 0.33, 0.33));
	ALBEDO = paint / max(a, 0.02);
	ALPHA = a;
	ROUGHNESS = rough;
	SPECULAR = shine;
	slope.x *= mirror ? -1.0 : 1.0;
	NORMAL_MAP = vec3(0.5 + slope * vec2(0.5, -0.5), 1.0);
	NORMAL_MAP_DEPTH = 1.0;
}
