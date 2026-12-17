shader_type canvas_item;
// Being hurt: red edges that beat with the heart, and colours that fade.

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float hit = 0.0;        // just now
uniform float weak = 0.0;       // 0 healthy, 1 nearly dead
uniform float beat = 0.0;
uniform float black = 0.0;

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(grey), weak * 0.8);
	vec2 p = (UV - 0.5) * 2.0;
	float edge = dot(p * p, vec2(0.52, 0.62));
	float much = weak * (0.55 + 0.35 * beat) + hit;
	float red = smoothstep(1.05 - 0.75 * min(much, 1.0), 1.35, edge + 0.18 * hit) * min(much * 1.3, 0.92);
	c = mix(c, vec3(0.30, 0.0, 0.0) * (0.35 + 0.65 * grey), red);
	COLOR = vec4(c * (1.0 - black), 1.0);
}
