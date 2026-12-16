shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// One tongue of fire: a soft shape eaten away by rising noise, white hot when young and dark red when old.

uniform sampler2D depth : hint_depth_texture, filter_nearest;
uniform float heat = 1.15;
uniform float tall = 1.0;

varying float age;
varying float own;
varying float thick;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	age = INSTANCE_CUSTOM.y;
	own = fract(float(INSTANCE_ID) * 0.6180339);
	thick = COLOR.a;
	float size = length(MODEL_MATRIX[0].xyz);
	float turn = (own - 0.5) * 1.1;
	mat3 eye = mat3(INV_VIEW_MATRIX);
	vec2 at = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (VERTEX.xy * vec2(1.0, tall)) * size;
	vec3 world = MODEL_MATRIX[3].xyz + eye[0] * at.x + eye[1] * at.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);        // y: 0 at the foot, 1 at the tip
	float n = noise(vec2(p.x * 2.2 + own * 70.0, p.y * 2.0 - TIME * 2.6 - own * 9.0)) * 0.65
			+ noise(vec2(p.x * 5.5 + own * 30.0, p.y * 4.5 - TIME * 4.5)) * 0.35;
	float wide = mix(0.85, 0.15, p.y * p.y) * smoothstep(-0.05, 0.12, p.y);
	float shape = 1.0 - smoothstep(0.1, 1.0, abs(p.x + (n - 0.5) * 0.7 * p.y) / max(wide, 0.02));
	float body = shape * smoothstep(1.0, 0.55, p.y);
	float fire = clamp(body * 1.5 - n * (0.55 + age * 1.1), 0.0, 1.0);
	vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	fire *= smoothstep(0.0, 0.16, VERTEX.z - there.z / there.w);
	vec3 color = mix(vec3(0.85, 0.10, 0.01), vec3(1.0, 0.30, 0.035), smoothstep(0.0, 0.5, fire));
	color = mix(color, vec3(1.0, 0.62, 0.22), smoothstep(0.45, 1.0, fire * (1.15 - age)));
	ALBEDO = color * heat;
	ALPHA = clamp(fire * 0.85, 0.0, 0.6) * thick;
}
