shader_type spatial;
// Walls, wood, stone: what town._material() and worn() look like, with light that was worked out ahead.
#include "res://lane/baked.gdshaderinc"
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D rough_map : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform float rough = 1.0;
uniform vec4 rough_channel = vec4(0.0, 1.0, 0.0, 0.0);
uniform float bump = 1.0;
uniform float size = 1.0;
uniform float weather = 0.0;           // rain has run down it
uniform float uneven = 0.0;            // painted by hand
varying vec3 world;
varying vec3 facing;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 43.7);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * (NORMAL / max(vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz)), vec3(1e-8))));
	FIND_LIGHT
}

void fragment() {
	vec3 out_ = normalize(facing);
	vec3 a = abs(out_);
	vec3 right = a.x > a.z && a.x > a.y ? vec3(0, 0, 1) : vec3(1, 0, 0);
	vec3 up = a.y > a.x && a.y > a.z ? vec3(0, 0, 1) : vec3(0, 1, 0);
	vec2 uv = vec2(dot(world, right), -dot(world, up)) / size;
	vec3 c = texture(colour, uv).rgb * tint;
	vec3 n = texture(bumps, uv).xyz * 2.0 - 1.0;
	n.xy *= bump;
	if (uneven > 0.0) {
		vec2 p = vec2(dot(world, right), dot(world, up));
		c *= 0.95 + 0.08 * (noise(p * 0.8) * 0.6 + noise(p * 3.7 + 7.0) * 0.4);
		if (weather > 0.0) {
			float streaks = smoothstep(0.55, 1.0, noise(vec2(p.x * 4.1, p.y * 0.25)) * 0.7 + noise(vec2(p.x * 17.0, p.y * 0.6)) * 0.3);
			float low = 1.0 - smoothstep(0.12, 0.35 + 0.45 * noise(p * 1.3 + 3.0), world.y);
			c *= 1.0 - (0.16 * streaks + 0.30 * low * step(a.y, 0.5)) * vec3(0.85, 0.95, 1.1);
		}
	}
	ALBEDO = c;
	ROUGHNESS = clamp(dot(texture(rough_map, uv), rough_channel) * rough, 0.04, 1.0);
	EMISSION = c * baked_light();
	AO = 0.0;                              // no second helping from the sky
	NORMAL = normalize((VIEW_MATRIX * vec4(right * n.x + up * n.y + out_ * max(n.z, 0.2), 0.0)).xyz);
}
