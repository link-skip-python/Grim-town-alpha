shader_type spatial;
render_mode cull_disabled;
// House walls: bricks that stick out of their joints, dirt that gathers low down, and no two spots worn alike.
// The pictures lie flat against the world, so bricks line up across panels and round corners.

uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D map : filter_linear_mipmap_anisotropic, repeat_enable;        // height, roughness, shade
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float size = 2.0;                 // metres per tile
uniform vec3 tint = vec3(1.0);
uniform float depth = 0.02;               // metres from the face of the bricks to the joints
global uniform float depth_now;           // 0 on the lowest presets: no depth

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
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 out_ = normalize(facing);
	vec3 a = abs(out_);
	vec3 right = a.x > a.z && a.x > a.y ? vec3(0, 0, 1) : vec3(1, 0, 0);
	vec3 up = a.y > a.x && a.y > a.z ? vec3(0, 0, 1) : vec3(0, 1, 0);
	vec3 dxw = dFdx(world);
	vec3 dyw = dFdy(world);
	vec2 flip = vec2(1.0, -1.0) / size;
	vec2 uv = vec2(dot(world, right), dot(world, up)) * flip;
	vec2 dx = vec2(dot(dxw, right), dot(dxw, up)) * flip;
	vec2 dy = vec2(dot(dyw, right), dot(dyw, up)) * flip;
	float far = length(VERTEX);
	float fade = depth_now * (1.0 - smoothstep(6.0, 11.0, far));
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	if (fade > 0.0) {
		float facing_me = abs(dot(v, out_));
		vec2 across = -vec2(dot(v, right), dot(v, up)) * flip / max(facing_me, 0.18) * depth * fade;
		float steps = floor(mix(20.0, 8.0, facing_me));
		float level = 1.0;
		float high = textureGrad(map, uv, dx, dy).r;
		float before = 0.0;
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
	vec2 p = vec2(dot(world, right), dot(world, up));
	float patches = noise(p * 0.45) * 0.6 + noise(p * 1.7 + 7.0) * 0.4;
	c *= (0.80 + 0.40 * patches) * mix(1.0, m.b, 0.7);
	float streaks = smoothstep(0.55, 0.95, noise(vec2(p.x * 3.1, p.y * 0.22)));     // rain has run down here
	c *= 1.0 - 0.28 * streaks;
	float low = 1.0 - smoothstep(0.1, 0.5 + 0.7 * noise(p * 1.1 + 3.0), world.y);    // splashes from the street
	c *= 1.0 - 0.38 * low * a.x - 0.38 * low * a.z;
	vec3 n = textureGrad(bumps, uv, dx, dy).xyz * 2.0 - 1.0;
	n.xy *= 1.0 - 0.75 * smoothstep(12.0, 40.0, far);       // bumps smaller than a pixel only flicker
	n.z = sqrt(max(1.0 - dot(n.xy, n.xy), 0.05));
	ALBEDO = c;
	ROUGHNESS = clamp(m.g, 0.45, 1.0);
	SPECULAR = 0.35;
	AO = m.b;
	AO_LIGHT_AFFECT = 0.4;
	vec3 side = FRONT_FACING ? out_ : -out_;
	NORMAL = normalize((VIEW_MATRIX * vec4(right * n.x + up * n.y + side * n.z, 0.0)).xyz);
}
