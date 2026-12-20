shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Blades of grass. They bend with the wind, and shrink into the lawn far away.

#include "res://look/near.gdshaderinc"
global uniform float grass_far;
varying float tip;
varying float own;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	tip = UV.y;
	own = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5);
	float away = distance(root, CAMERA_POSITION_WORLD);
	float size = 1.0 - smoothstep(grass_far * 0.55, grass_far, away + own * 4.0);
	VERTEX *= vec3(1.0, size, 1.0);
	float wind = sin(TIME * 1.7 + root.x * 0.9 + root.z * 0.7) * 0.6 + sin(TIME * 4.3 + root.x * 3.1) * 0.25;
	vec3 push = vec3(0.016, 0.0, 0.010) * wind * tip * tip * size;
	if (size > 0.02) {
		push += made_way(root + vec3(0.0, 0.02, 0.0), 0.42) * 0.055 * tip;
	}
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * push);
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0) + NORMAL * 0.35);
	if (size < 0.02) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec3 low = vec3(0.020, 0.036, 0.008);
	vec3 high = mix(vec3(0.085, 0.135, 0.028), vec3(0.16, 0.165, 0.055), own * own);
	ALBEDO = mix(low, high, tip);
	ROUGHNESS = 0.7;
	SPECULAR = 0.2 * tip;
	BACKLIGHT = ALBEDO * 0.6 * tip;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
