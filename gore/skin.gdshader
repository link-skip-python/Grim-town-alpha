shader_type spatial;
render_mode cull_disabled, sss_mode_skin;
// A person's skin and clothes once they have been hurt. Everything is worked out on the body at rest
// (CUSTOM0.xyz, written by tools/export_people.py), so that wounds stay put however the body moves.

uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(1.0);             // with the vertex colours: skin that matches a borrowed head
uniform float skin = 0.0;                  // how much light goes through: the head, not the clothes
uniform bool cutout = false;               // hair
uniform int wound_count = 0;
uniform vec4 wound_a[16];                  // where a shot went in, and the size of the hole
uniform vec4 wound_b[16];                  // where it came out
uniform vec4 flow[16];                    // which way is down for it, and how long it has been bleeding
uniform vec4 cuts[5];                      // head, arms, legs: everything beyond this plane is gone
uniform vec4 waist = vec4(0.0);             // torn in half: beyond this plane only the arms are left
uniform vec4 keep = vec4(0.0, 0.0, 0.0, -1.0);   // a severed limb: only what is beyond this plane
uniform float blood : hint_range(0, 1) = 0.0;
uniform float soot : hint_range(0, 1) = 0.0;
uniform float charred : hint_range(0, 1) = 0.0;   // burned: black skin with raw cracks
uniform float ember = 0.0;                 // still glowing
uniform bool show_blood = true;
uniform vec4 mouth = vec4(0.0);             // the avatar's own mouth is left out when the w is set

varying vec3 rest;
varying float head;
varying vec4 limbs;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	rest = CUSTOM0.xyz;
	head = CUSTOM0.w;
	limbs = CUSTOM1;
}

void fragment() {
	vec4 tex = texture(albedo, UV);
	tex.rgb *= tint * COLOR.rgb;
	if (cutout && tex.a < 0.4) {
		discard;
	}
	if (mouth.w > 0.0 && head > 0.3 && length((rest - mouth.xyz) / (vec3(0.034, 0.027, 0.060) * mouth.w)) < 1.0) {
		discard;
	}
	vec3 p = rest + 10.0;
	if (cutout && charred > 0.12 + noise(p * 60.0) * 0.6) {       // hair goes first
		discard;
	}
	float fine = noise(p * 130.0) * 0.6 + noise(p * 310.0) * 0.4;
	float wide = noise(p * 34.0) * 0.6 + noise(p * 85.0) * 0.4;
	float raw = 0.0;                        // torn flesh at the edge of a hole
	float wet = 0.0;
	float ran = 0.0;                        // thin trickles: they soak into cloth and shine less

	float part[5] = float[](head, limbs.x, limbs.y, limbs.z, limbs.w);
	float ragged = (fine - 0.5) * 0.012 + (wide - 0.5) * 0.022;
	for (int i = 0; i < 5; i++) {
		if (part[i] > 0.3) {
			float beyond = dot(rest, cuts[i].xyz) - cuts[i].w + ragged;
			if (beyond > 0.0) {
				discard;
			}
			raw = max(raw, smoothstep(-0.007, -0.001, beyond));
			wet = max(wet, smoothstep(-0.16, -0.02, beyond + (wide - 0.5) * 0.16));
		}
	}
	if (waist != vec4(0.0) && limbs.x + limbs.y < 0.3 && head < 0.5) {
		float beyond = dot(rest, waist.xyz) - waist.w + ragged * 1.5;
		if (beyond > 0.0) {
			discard;
		}
		raw = max(raw, smoothstep(-0.010, -0.001, beyond));
		wet = max(wet, smoothstep(-0.22, -0.03, beyond + (wide - 0.5) * 0.2));
	}
	float kept = dot(rest, keep.xyz) - keep.w + ragged;
	if (kept < 0.0) {
		discard;
	}
	raw = max(raw, 1.0 - smoothstep(0.001, 0.007, kept));
	wet = max(wet, 1.0 - smoothstep(0.02, 0.16, kept + (wide - 0.5) * 0.16));

	for (int i = 0; i < wound_count; i++) {
		vec3 a = wound_a[i].xyz;
		vec3 ab = wound_b[i].xyz - a;
		float t = clamp(dot(rest - a, ab) / max(dot(ab, ab), 1e-8), 0.0, 1.0);
		float size = mix(wound_a[i].w, wound_b[i].w, t);
		float r = size * (0.72 + 0.56 * mix(fine, wide, smoothstep(0.02, 0.06, size)));
		float d = distance(rest, a + ab * t);
		if (d < r) {
			discard;
		}
		raw = max(raw, 1.0 - smoothstep(r, r + 0.003 + size * 0.22, d));
		float age = flow[i].w;
		float soaked = 1.0 - exp(-age * 0.45);          // the stain creeps outwards
		float edge = r + (size * 2.2 + 0.045) * soaked;
		wet = max(wet, (1.0 - smoothstep(edge * 0.55, edge, d + (mix(wide, fine, 0.45) - 0.5) * 0.035 * soaked)) * smoothstep(0.0, 0.15, age));
		// runs down from the hole in a few winding trickles, each at its own pace
		vec3 fall = flow[i].xyz;
		vec3 off = rest - (t > 0.5 ? wound_b[i].xyz : a);
		float down = dot(off, fall);
		if (down > 0.0 && down < 0.8) {
			vec3 across = cross(fall, dot(ab, ab) > 1e-6 ? ab : vec3(0.0, 0.0, 1.0));
			across = dot(across, across) > 1e-8 ? normalize(across) : vec3(1.0, 0.0, 0.0);
			float x = dot(off, across);
			float deep = length(off - fall * down - across * x);
			for (int k = 0; k < 4; k++) {
				float own = fract(float(k) * 0.618 + float(i) * 0.377 + 0.21);
				float bend = sin(down * 23.0 + own * 40.0) * 0.005 + sin(down * 61.0 + own * 90.0) * 0.002;
				float middle = (float(k) - 1.5) * (size * 0.55 + down * 0.035) + bend * smoothstep(0.0, 0.06, down);
				float reach = (0.16 + 0.55 * own) * (1.0 - exp(-age * (0.2 + 0.25 * own)));
				float tip = smoothstep(reach - 0.03, reach - 0.008, down);      // a heavier drop leads
				float width = 0.0026 + 0.0022 * own + 0.0018 * tip;
				float far = length(vec2(x - middle, max(0.0, down - reach + width)));
				ran = max(ran, (1.0 - smoothstep(width * 0.65, width * 1.15, far)) * (1.0 - smoothstep(0.10, 0.14, deep)));
			}
		}
	}
	if (blood > 0.0) {
		float spots = noise(p * 17.0) * 0.45 + noise(p * 52.0) * 0.35 + fine * 0.2;
		wet = max(wet, smoothstep(0.0, 0.06, spots - 1.0 + blood * 0.9));
	}

	vec3 color = tex.rgb * (1.0 - soot * (0.55 + 0.4 * wide));
	float rough = 0.75;
	float shine = 0.4;
	float glow = 0.0;
	if (charred > 0.0) {
		float big = noise(p * 11.0);
		float gone = smoothstep(0.0, 0.5, charred * 2.0 - big * 0.8 - wide * 0.7);
		float crack = (1.0 - smoothstep(0.0, 0.055, abs(noise(p * 48.0 + wide) - 0.5))) * smoothstep(0.45, 0.65, big + fine * 0.2) * smoothstep(0.6, 1.0, charred) * gone;
		color = mix(color, mix(vec3(0.006, 0.005, 0.005), vec3(0.055, 0.032, 0.022), fine * wide), gone);
		color = mix(color, vec3(0.26, 0.022, 0.012), crack * 0.75);
		rough = mix(rough, 0.62 - crack * 0.3, gone);
		shine = mix(shine, 0.3, gone);
		glow = max(crack * 0.35, gone * (1.0 - gone) * 1.2) * ember;
	}
	if (show_blood) {
		vec3 red = mix(vec3(0.15, 0.004, 0.003), vec3(0.03, 0.001, 0.001), wide);
		color = mix(color, red, wet * 0.94);
		rough = mix(rough, 0.13 + 0.30 * wide, wet);
		float thin = ran * (1.0 - wet);
		color = mix(color, vec3(0.085, 0.003, 0.002), thin * 0.94);
		rough = mix(rough, 0.5, thin);
		shine = mix(0.4, 0.2, thin);
	}
	color = mix(color, mix(vec3(0.34, 0.03, 0.02), vec3(0.12, 0.004, 0.004), fine), raw);
	rough = mix(rough, 0.2, raw);
	if (!FRONT_FACING && !cutout) {          // looking at the inside of the skin
		color = mix(vec3(0.20, 0.010, 0.008), vec3(0.06, 0.002, 0.002), wide);
		rough = 0.45;
	}
	// wet blood is uneven: small bumps break up the light on it
	float bump = (wide * 0.7 + fine * 0.3) * max(wet * (show_blood ? 1.0 : 0.0), raw) * 0.0022;
	vec3 sx = dFdx(VERTEX);
	vec3 sy = dFdy(VERTEX);
	vec3 rx = cross(sy, NORMAL);
	vec3 ry = cross(NORMAL, sx);
	float det = dot(sx, rx);
	vec3 slope = sign(det) * (dFdx(bump) * rx + dFdy(bump) * ry);
	slope *= min(1.0, 0.5 * abs(det) / max(length(slope), 1e-12));       // no cliffs at sharp edges
	vec3 bent = abs(det) * NORMAL - slope;
	if (dot(bent, bent) > 1e-20) {
		NORMAL = normalize(bent);
	}
	ALBEDO = color;
	EMISSION = vec3(1.0, 0.22, 0.03) * glow * 1.6;
	ROUGHNESS = rough;
	SSS_STRENGTH = skin * (1.0 - wet * 0.7);
	SSS_TRANSMITTANCE_COLOR = vec4(0.65, 0.12, 0.05, 1.0) * step(0.01, skin);
	SSS_TRANSMITTANCE_DEPTH = 0.04;
	SPECULAR = shine;
}
