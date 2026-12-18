shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Hot air over a fire: what is behind it wavers.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 x) {
	vec2 i = floor(x), f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);   // faces the camera
}

void fragment() {
	vec2 uv = UV;
	float edge = smoothstep(0.0, 0.3, uv.x) * smoothstep(1.0, 0.7, uv.x) * smoothstep(0.0, 0.25, uv.y) * smoothstep(1.0, 0.55, uv.y);
	vec2 wobble = vec2(noise(uv * vec2(6.0, 3.0) + vec2(0.0, TIME * 2.2)), noise(uv * vec2(6.0, 3.0) + vec2(5.0, TIME * 2.6))) - 0.5;
	vec2 at = SCREEN_UV + wobble * 0.0045 * strength * edge;
	ALBEDO = textureLod(screen, at, 0.0).rgb;
	ALPHA = edge;
}
