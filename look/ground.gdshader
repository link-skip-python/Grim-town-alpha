shader_type spatial;
// Paving, asphalt and lawns: stones with real depth between them, and puddles that stand in the low spots.

uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D map : filter_linear_mipmap_anisotropic, repeat_enable;        // height, roughness, shade
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float size = 2.0;                 // metres per tile
uniform vec3 tint = vec3(1.0);
uniform float depth = 0.0;                // metres from the top of the stones to the joints
uniform float puddles = 0.0;              // 0 none, 1 many
uniform float bump = 1.0;
uniform float specular = 0.5;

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
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 t = abs(facing.x) > 0.5 ? vec3(0, 0, 1) : vec3(1, 0, 0);
	TANGENT = normalize((inverse(MODEL_MATRIX) * vec4(t, 0.0)).xyz);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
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
	if (puddles > 0.0 && top) {
		vec2 p = world.xz;
		float low = noise(p * 0.22 + 3.1) * 0.62 + noise(p * 0.75 + 11.0) * 0.28 + noise(p * 2.6) * 0.10;
		float water = smoothstep(0.70 - 0.14 * puddles, 0.82 - 0.10 * puddles, low) * 1.3;
		float wet = smoothstep(0.62 - 0.14 * puddles, 0.72 - 0.12 * puddles, low);
		float under = smoothstep(-0.10, 0.14, water - m.r * 0.75) * step(0.001, water);
		c *= mix(1.0, 0.62, wet);
		rough = mix(rough, rough * 0.6, wet);
		vec2 ripple = vec2(noise(p * 9.0 + TIME * 0.7), noise(p * 9.0 - TIME * 0.6 + 40.0)) - 0.5;
		n = mix(n, vec3(0.5 + ripple * 0.012, 1.0), under);
		c = mix(c, c * 0.62, under);
		rough = mix(rough, 0.03, under);
		shine = mix(shine, 0.5, under);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = shine;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = bump;
}
