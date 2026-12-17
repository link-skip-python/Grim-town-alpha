shader_type spatial;
render_mode cull_disabled;
// Car paint that has been on the road: flakes under clear lacquer, dust on top, dirt thrown up from the wheels, small scratches.
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool bumpy = false;
uniform vec3 tint : source_color = vec3(1.0);
uniform float dirt = 0.5;                  // how long ago it was washed
uniform float own = 0.0;                   // no two are dirty in the same places
uniform bool burnt = false;
varying vec3 at;
varying vec3 facing;

void vertex() {
	vec3 on_car = VERTEX;
	at = on_car;
	facing = NORMAL;
}

vec3 pick(vec3 p) {
	vec3 a = abs(facing);
	vec2 uv = a.y > a.x && a.y > a.z ? p.xz : a.x > a.z ? p.zy : p.xy;
	return texture(wear, uv + own).rgb;
}

void fragment() {
	vec3 w = pick(at * 0.45);
	vec3 f = pick(at * 2.6);
	vec3 c = texture(colour, UV).rgb * tint;
	float spots = clamp((w.r - 0.86) * 6.0 + 0.5, 0.0, 1.0);
	float height = (MODEL_MATRIX * vec4(at, 1.0)).y;
	float low = smoothstep(0.95, 0.25, height + (spots - 0.5) * 0.35) * dirt;
	float dust = smoothstep(0.35, 0.95, facing.y) * (0.10 + 0.30 * spots) * dirt;
	float scratch = smoothstep(0.80, 0.70, f.r) * 0.35;
	c = mix(c, vec3(0.5), scratch * 0.5);
	c = mix(c, vec3(0.105, 0.088, 0.070), clamp(low * 0.75 + dust * 0.6, 0.0, 0.85));
	float matt = clamp(low + dust * 1.3 + scratch, 0.0, 1.0);
	ALBEDO = burnt ? c * 0.06 + 0.010 : c;
	METALLIC = burnt ? 0.0 : 0.22 * (1.0 - matt);
	ROUGHNESS = burnt ? 0.95 : mix(0.26 + 0.10 * (1.0 - w.r), 0.88, matt);
	SPECULAR = burnt ? 0.2 : 0.5;
	CLEARCOAT = burnt ? 0.0 : 0.9 * (1.0 - matt);
	CLEARCOAT_ROUGHNESS = 0.07 + 0.2 * spots * dirt;
	if (bumpy) {
		NORMAL_MAP = texture(bumps, UV).rgb;
	}
}
