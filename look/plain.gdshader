shader_type spatial;
// Kerbs and painted lines: one colour, and the blood that lies on them.
#include "res://gore/blood.gdshaderinc"
uniform vec3 colour = vec3(0.6);
uniform float rough_ = 0.8;
uniform sampler2D blood_map : filter_nearest, repeat_disable;
varying vec3 world;
varying vec3 facing;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 t = abs(facing.x) > 0.5 ? vec3(0, 0, 1) : vec3(1, 0, 0);
	TANGENT = normalize((inverse(MODEL_MATRIX) * vec4(t, 0.0)).xyz);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}

void fragment() {
	ALBEDO = colour;
	ROUGHNESS = rough_;
	if (facing.y > 0.5) {
		vec2 tile = world.xz / 2.0 + 32.0;
		float layer = texelFetch(blood_map, ivec2(floor(tile)) + ivec2(0, world.y > 2.0 ? 64 * int(floor((world.y + 0.2) / 3.2)) : 0), 0).r - 1.0;
		vec3 through;
		vec3 paint;
		vec2 slope;
		float cover;
		float rough;
		float shine;
		if (layer >= 0.0 && blood_at(fract(tile), layer, world.xz, 3.90625, length(VERTEX), through, paint, slope, cover, rough, shine)) {
			float a = 1.0 - through.g;
			ALBEDO = colour * through + paint;
			ROUGHNESS = mix(rough_, rough, a);
			SPECULAR = mix(0.5, shine, a);
			NORMAL_MAP = vec3(0.5 + slope * vec2(0.5, -0.5), 1.0);
			NORMAL_MAP_DEPTH = 1.0;
		}
	}
}
