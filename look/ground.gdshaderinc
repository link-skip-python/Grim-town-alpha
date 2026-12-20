// Paving, asphalt and lawns: stones with real depth between them, and puddles that stand in the low spots.

#include "res://gore/blood.gdshaderinc"
uniform sampler2D blood_map : filter_nearest, repeat_disable;       // which patch of blood is where
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D map : filter_linear_mipmap_anisotropic, repeat_enable;        // height, roughness, shade
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float size = 2.0;                 // metres per tile
uniform vec3 tint = vec3(1.0);
uniform float depth = 0.0;                // metres from the top of the stones to the joints
uniform float puddles = 0.0;              // 0 none, 1 many
global uniform float rain_now;            // how hard it rains (look/weather.gd): rings in the puddles
uniform float bump = 1.0;
uniform float specular = 0.5;
uniform float road = 0.0;                 // a street that has seen a lot: patches, cracks, oil

varying vec3 world;
varying vec3 facing;
#ifdef BAKED
#include "res://lane/baked.gdshaderinc"
#endif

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
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 t = abs(facing.x) > 0.5 ? vec3(0, 0, 1) : vec3(1, 0, 0);
	TANGENT = normalize((inverse(MODEL_MATRIX) * vec4(t, 0.0)).xyz);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
#ifdef BAKED
	FIND_LIGHT
#endif
}

void fragment() {
	bool top = facing.y > 0.5;
	vec2 uv = (top ? world.xz : abs(facing.x) > 0.5 ? world.zy : world.xy) / size;
	float far = length(VERTEX);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	float fade = 1.0 - smoothstep(7.0, 13.0, far);
	if (depth > 0.0 && top && fade > 0.0) {
		vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec2 across = -v.xz / max(v.y, 0.12) * depth * fade / size;
		float steps = mix(18.0, 6.0, v.y);
		float level = 1.0;
		float high = textureGrad(map, uv, dx, dy).r;
		float before = high;
		vec2 at = uv;
		for (float i = 0.0; i < steps && high < level; i += 1.0) {
			before = high - level;
			level -= 1.0 / steps;
			at += across / steps;
			high = textureGrad(map, at, dx, dy).r;
		}
		if (level < 1.0) {
			float after = high - level;
			at -= across / steps * clamp(after / max(after - before, 1e-4), 0.0, 1.0);
		}
		uv = at;
	}
	vec3 m = textureGrad(map, uv, dx, dy).rgb;
	vec3 c = textureGrad(colour, uv, dx, dy).rgb * tint;
	float patches = noise(world.xz * 0.35) * 0.6 + noise(world.xz * 1.3 + 7.0) * 0.4;
	c *= (0.86 + 0.28 * patches) * mix(1.0, m.b, 0.65);          // no two spots are worn alike
	vec3 n = textureGrad(bumps, uv, dx, dy).xyz;
	float rough = m.g;
	float shine = specular;
	if (road > 0.0 && top) {
		vec2 p = world.xz;
		vec2 warp = p + vec2(noise(p * 1.7), noise(p * 1.7 + 31.0)) * 0.9;
		float wide = fwidth(p.x) + fwidth(p.y);
		float line = abs(noise(warp * 0.55) - 0.5);
		float small = abs(noise(warp * 1.9 + 9.0) - 0.5);
		float where_ = smoothstep(0.45, 0.65, noise(p * 0.16 + 5.0));
		float crack = (1.0 - smoothstep(0.004, 0.010 + wide * 0.4, line)) + (1.0 - smoothstep(0.010, 0.022 + wide, small)) * where_;
		crack = clamp(crack, 0.0, 1.0) * (1.0 - smoothstep(14.0, 30.0, far)) * road;
		vec2 slab = floor(p / vec2(3.7, 2.9));                 // dug up and filled in again
		vec2 in_slab = abs(fract(p / vec2(3.7, 2.9)) - 0.5) * vec2(3.7, 2.9);
		vec2 half_ = vec2(0.5, 0.45) + vec2(hash(slab + 3.0), hash(slab + 8.0)) * vec2(1.1, 0.8);
		float edge = max(in_slab.x - half_.x, in_slab.y - half_.y) + (noise(p * 6.0) - 0.5) * 0.04;
		float patch_ = step(0.80, hash(slab + 1.0)) * road;
		c *= mix(1.0, 0.62, patch_ * smoothstep(0.01, -0.01, edge));
		c *= 1.0 - 0.65 * patch_ * (1.0 - smoothstep(0.015, 0.035 + wide, abs(edge)));
		float oil = smoothstep(0.74, 0.86, noise(p * 0.8 + 70.0) * 0.8 + noise(p * 4.0) * 0.2) * road;
		c *= 1.0 - 0.55 * oil;
		rough = mix(rough, rough * 0.55, oil);
		c *= 1.0 - 0.8 * crack;
		rough = mix(rough, 1.0, crack);
	}
	if (puddles > 0.0 && top) {
		vec2 p = world.xz;
		float low = noise(p * 0.22 + 3.1) * 0.62 + noise(p * 0.75 + 11.0) * 0.28 + noise(p * 2.6) * 0.10;
		float water = smoothstep(0.70 - 0.14 * puddles, 0.82 - 0.10 * puddles, low) * 1.3;
		float wet = smoothstep(0.62 - 0.14 * puddles, 0.72 - 0.12 * puddles, low);
		float under = smoothstep(-0.10, 0.14, water - m.r * 0.75) * step(0.001, water);
		c *= mix(1.0, 0.62, wet);
		rough = mix(rough, rough * 0.6, wet);
		vec2 ripple = vec2(noise(p * 9.0 + TIME * 0.7), noise(p * 9.0 - TIME * 0.6 + 40.0)) - 0.5;
		vec2 rings = vec2(0.0);
		if (rain_now > 0.02) {                  // drops landing: rings that spread and fade, a few per cell
			for (int k = 0; k < 2; k++) {
				vec2 g = p * 3.2 + float(k) * 0.5;
				vec2 cell = floor(g);
				float r = hash(cell + float(k) * 7.0);
				float t = fract(TIME * (0.9 + 0.6 * r) + r * 13.0);
				vec2 d = g - cell - vec2(0.25 + 0.5 * hash(cell + 1.7), 0.25 + 0.5 * hash(cell + 4.3));
				float l = length(d);
				float ring = smoothstep(0.05, 0.0, abs(l - t * 0.45)) * (1.0 - t) * step(r, rain_now);
				rings += d / max(l, 0.001) * ring;
			}
		}
		n = mix(n, vec3(0.5 + ripple * 0.012 + rings * 0.25, 1.0), under);
		c = mix(c, c * 0.62, under);
		rough = mix(rough, 0.03, under);
		shine = mix(shine, 0.5, under);
	}
	if (top) {
		vec2 spot = uv * size;             // where the ray ends up between the stones
		vec2 tile = spot / 2.0 + 32.0;
		float layer = texelFetch(blood_map, ivec2(floor(tile)) + ivec2(0, world.y > 2.0 ? 64 * int(floor((world.y + 0.2) / 3.2)) : 0), 0).r - 1.0;
		vec3 through;
		vec3 paint;
		vec2 slope;
		float cover;
		float b_rough;
		float b_shine;
		if (layer >= 0.0 && blood_at(fract(tile), layer, spot, 3.90625, far, through, paint, slope, cover, b_rough, b_shine)) {
			float a = 1.0 - through.g;
			c = c * through + paint;
			rough = mix(rough, b_rough, a);
			shine = mix(shine, b_shine, a);
			n = mix(n, vec3(0.5, 0.5, 1.0), cover);
			n.xy += slope * vec2(0.5, -0.5);
		}
	}
	ALBEDO = c;
#ifdef BAKED
	EMISSION = c * baked_light();
	AO = 0.0;
#endif
	ROUGHNESS = rough;
	SPECULAR = shine;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = bump;
}
