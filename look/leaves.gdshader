shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Leaves that move in the wind and let the sun through.

#include "res://look/near.gdshaderinc"
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 scale = vec3(1.0);
uniform vec3 offset = vec3(0.0);
uniform vec3 tint = vec3(1.0);

varying float own;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = 0.55 + 0.45 * sin(TIME * 0.45 + world.x * 0.09 + world.z * 0.07);
	float sway = sin(TIME * 1.3 + world.x * 0.6 + world.y * 0.8) * 0.018 * gust;
	float flutter = sin(TIME * 7.0 + dot(world, vec3(23.0, 31.0, 19.0))) * 0.011 * gust;
	VERTEX += vec3(sway + flutter * 0.6, flutter, sway * 0.7 - flutter * 0.5);
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 way = made_way(vec3(mix(world.xz, root.xz, 0.8), world.y).xzy, 0.7) * 0.30 * smoothstep(0.05, 0.6, world.y - root.y);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * way;
	own = fract(sin(dot(floor(world * 3.0), vec3(12.9, 78.2, 37.7))) * 4375.5);
	UV = UV * scale.xy + offset.xy;
}

void fragment() {
	vec4 c = texture(colour, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALBEDO = c.rgb * tint * mix(vec3(0.86, 0.95, 0.8), vec3(1.14, 1.04, 0.9), own);
	NORMAL_MAP = texture(bumps, UV).xyz;
	ROUGHNESS = 0.7;
	SPECULAR = 0.3;
	BACKLIGHT = ALBEDO * vec3(0.85, 0.95, 0.25);
}
