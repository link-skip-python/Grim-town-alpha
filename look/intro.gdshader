shader_type canvas_item;
// HUMAN BRUTALISING SIMULATOR, carved into stone blow by blow, then blood finds its way down over it. See tools/make_intro.py.

uniform sampler2D wall : filter_linear;
uniform sampler2D carved : filter_linear;
uniform sampler2D blood : filter_nearest;
uniform sampler2D blood_soft : filter_linear;
uniform float hits[8];                     // seconds since the blow that cut each letter, below 0: not yet
uniform float run = 0.0;                   // how far the blood is, 0 to 1
uniform float light = 0.0;
uniform vec2 lamp = vec2(0.3, 0.2);
uniform vec2 at = vec2(0.5);               // what is in the middle, and how near
uniform float zoom = 1.0;
uniform float shape = 1.7778;

void fragment() {
	vec2 uv = (UV - 0.5) / zoom * vec2(min(1.0, shape / 1.7778), min(1.0, 1.7778 / shape)) + at;
	int letter = int(texture(blood, uv).r * 8.0 + 0.5);
	float ago = hits[clamp(letter, 0, 7)];
	vec3 a = texture(wall, uv).rgb;
	vec3 b = texture(carved, uv).rgb;
	float in_it = ago < 0.0 ? 0.0 : 1.0;
	vec3 s = mix(a, b, in_it);
	vec2 bump = (s.rg - 0.502) * 2.0;

	vec3 red = texture(blood_soft, uv).rgb;
	float there = smoothstep(0.0, 0.02, run - red.g) * smoothstep(0.10, 0.22, red.b) * step(0.001, run) * in_it;
	vec2 px = vec2(1.0 / 1920.0, 1.0 / 1080.0) * 1.5;
	float young = smoothstep(0.0, 0.02, run - texture(blood_soft, uv + vec2(px.x, 0.0)).g);
	float right = texture(blood_soft, uv + vec2(px.x, 0.0)).b * young - texture(blood_soft, uv - vec2(px.x, 0.0)).b * smoothstep(0.0, 0.02, run - texture(blood_soft, uv - vec2(px.x, 0.0)).g);
	float down = texture(blood_soft, uv + vec2(0.0, px.y)).b * smoothstep(0.0, 0.02, run - texture(blood_soft, uv + vec2(0.0, px.y)).g)
		- texture(blood_soft, uv - vec2(0.0, px.y)).b * smoothstep(0.0, 0.02, run - texture(blood_soft, uv - vec2(0.0, px.y)).g);
	vec2 round = clamp(-vec2(right, down) * 2.2, vec2(-0.85), vec2(0.85));

	vec2 n2 = mix(bump, bump * 0.35 + round, there);
	vec3 n = normalize(vec3(n2, sqrt(max(0.05, 1.0 - dot(n2, n2)))));
	vec3 place = vec3((uv.x - 0.5) * 1.7778, uv.y - 0.5, 0.0);
	vec3 torch = vec3((lamp.x - 0.5) * 1.7778, lamp.y - 0.5, 0.34);
	vec3 to = torch - place;
	float far = length(to);
	to /= far;
	float fall = 1.0 / (1.0 + 5.5 * far * far);
	float lit = max(dot(n, to), 0.0);
	vec3 rim = normalize(vec3(0.9, -0.35, 0.28));                       // a cold light from the other side
	float cold = max(dot(n, rim), 0.0);
	vec3 stone = mix(vec3(0.30, 0.275, 0.25), vec3(0.42, 0.40, 0.375), s.b) * s.b;
	stone *= mix(1.0, 1.55, in_it * exp(-max(ago, 0.0) * 1.3) * smoothstep(0.04, 0.16, length(a - b)));       // fresh stone is paler
	vec3 color = stone * (vec3(1.0, 0.74, 0.48) * lit * fall * 1.9 + vec3(0.30, 0.42, 0.55) * cold * 0.20 + 0.012);

	float deep = red.b;
	vec3 body = mix(vec3(0.115, 0.0035, 0.0025), vec3(0.045, 0.001, 0.0007), smoothstep(0.2, 0.9, deep));
	vec3 half_way = normalize(to + vec3(0.0, 0.0, 1.0));
	float gleam = pow(max(dot(n, half_way), 0.0), 90.0) * 1.5 + pow(max(dot(n, half_way), 0.0), 18.0) * 0.10;
	float gleam_cold = pow(max(dot(n, normalize(rim + vec3(0.0, 0.0, 1.0))), 0.0), 60.0) * 0.35;
	vec3 wet = body * (vec3(1.0, 0.8, 0.65) * lit * fall * 4.0 + 0.06) + vec3(1.0, 0.82, 0.66) * gleam * fall * 1.6 + vec3(0.5, 0.65, 0.8) * gleam_cold;
	color = mix(color, wet, there);
	color *= light;
	vec2 edge = UV - 0.5;
	color *= 1.0 - smoothstep(0.35, 0.95, length(edge) * 1.25) * 0.85;
	color = color * (2.51 * color + 0.03) / (color * (2.43 * color + 0.59) + 0.14);
	color = pow(clamp(color, 0.0, 1.0), vec3(1.0 / 2.2));
	float grain = fract(sin(dot(FRAGCOORD.xy + fract(TIME) * 91.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	COLOR = vec4(color + grain * 0.022 * light, 1.0);
}
