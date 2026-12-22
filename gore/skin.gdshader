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
uniform vec4 torn[16];                     // how far the cloth is torn where it went in and out, burnt powder, how ragged
uniform int bruise_count = 0;
uniform vec4 bruises[8];                   // where they were hit with something blunt, and how big
uniform vec4 bruise_is[8];                 // seconds ago, how hard
uniform vec4 under = vec4(0.0);            // where on the texture their own skin is (a hand), for under torn clothes
uniform vec3 under_tint = vec3(1.0);
uniform vec4 cuts[5];                      // head, arms, legs: everything beyond this plane is gone
uniform vec4 waist = vec4(0.0);             // torn in half: beyond this plane only the arms are left
uniform vec4 keep = vec4(0.0, 0.0, 0.0, -1.0);   // a severed limb: only what is beyond this plane
uniform float blood : hint_range(0, 1) = 0.0;
uniform float soot : hint_range(0, 1) = 0.0;
uniform float charred : hint_range(0, 1) = 0.0;   // burned: black skin with raw cracks
uniform float ember = 0.0;                 // still glowing
uniform bool show_blood = true;
uniform float shoes = 0.0;
uniform float pale : hint_range(0, 1) = 0.0;     // no blood left, and cold
uniform float rot : hint_range(0, 1) = 0.0;      // dead and walking: grey dead skin, veins, sunken eyes, filthy torn clothes
uniform vec3 rot_eye = vec3(0.0);             // where an eye is (the other one is across), for the sunken sockets
uniform vec3 rot_mouth = vec3(0.0);           // where the mouth is: the dried blood runs down from it
uniform vec4 palm_l = vec4(0.0);           // where the hands are, and how bloody
uniform vec4 palm_r = vec4(0.0);
uniform vec4 lies = vec4(0.0);           // lying in blood: where in the world, and how much
uniform vec4 mouth = vec4(0.0);             // the avatar's own mouth is left out when the w is set

#include "res://gore/face.gdshaderinc"
#include "res://look/relief.gdshaderinc"

varying vec3 rest;
varying float eyeball;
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
	eyeball = 0.0;
	if (face) {
		eyeball = COLOR.a;
		VERTEX += face_moves(rest, COLOR);
		COLOR = vec4(1.0);
	}
	for (int i = 0; i < bruise_count; i++) {          // it swells
		float far = distance(rest, bruises[i].xyz) / bruises[i].w;
		VERTEX += NORMAL * 0.005 * bruise_is[i].y * (1.0 - smoothstep(0.0, 1.0, far)) * smoothstep(0.0, 25.0, bruise_is[i].x);
	}
}

void fragment() {
	vec4 tex = texture(albedo, UV);
	tex.rgb *= tint * COLOR.rgb;
	if (!cutout) {
		vec4 folds = skin > 0.0 ? relief(albedo, UV, VERTEX, NORMAL, 0.006, 0.0022) : relief(albedo, UV, VERTEX, NORMAL, 0.030, 0.006);
		if (eyeball < 0.6) {
			NORMAL = FRONT_FACING ? folds.xyz : NORMAL;
			tex.rgb *= folds.w;
		}
	}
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
	float lip = 0.0;                        // swollen around a hole
	float bruise = 0.0;
	float thick = 0.0;                      // a layer of blood on top of what it soaked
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

	// bare skin does not soak it up: it stays near the wound and runs
	vec3 tone = texture(albedo, UV).rgb;
	float bare = head > 0.3 ? 1.0 : smoothstep(0.3, 0.6, limbs.x + limbs.y + limbs.z + limbs.w) * step(tone.b, tone.g * 1.2) * smoothstep(0.02, 0.10, tone.r - tone.g) * smoothstep(0.10, 0.2, tone.r) * smoothstep(0.75, 0.55, (tone.r - tone.b) / max(tone.r, 0.01));
	vec3 own = vec3(0.40, 0.225, 0.155);
	if (under.z > 0.0) {
		vec3 there = textureLod(albedo, under.xy, 3.0).rgb * tint * under_tint;
		own = mix(own, there, smoothstep(0.01, 0.05, there.r - there.g) * smoothstep(0.04, 0.10, there.r));
	}
	float threads = max(noise(p * vec3(900.0, 70.0, 900.0)), noise(p * vec3(70.0, 900.0, 300.0)));      // cloth comes apart along its threads
	float open = 0.0;                       // no cloth left: skin shows
	float fray = 0.0;                       // loose threads along the edge of it
	float shade = 0.0;                      // under the edge of the cloth
	float powder = 0.0;
	for (int i = 0; i < wound_count; i++) {
		vec3 a = wound_a[i].xyz;
		vec3 ab = wound_b[i].xyz - a;
		float t = clamp(dot(rest - a, ab) / max(dot(ab, ab), 1e-8), 0.0, 1.0);
		float size = mix(wound_a[i].w, wound_b[i].w, t);
		bool leak = size < 0.0;                 // nose or mouth: it only runs out
		size = abs(size);
		float r = size * (0.72 + 0.56 * mix(fine, wide, smoothstep(0.02, 0.06, size)));
		float d = distance(rest, a + ab * t);
		float age = flow[i].w;
		if (!leak) {
		if (d < r) {
			discard;
		}
		float bared = bare;
		float rip = mix(torn[i].x, torn[i].y, t);
		if (rip > 0.0 && bare < 0.5 && !cutout) {
			float star = noise(normalize(rest - a - ab * t + 1e-5) * 2.6 + float(i) * 7.3);          // it rips further to some sides
			float until = r + rip * (0.35 + 1.5 * star * abs(torn[i].w) + 0.35 * wide) + (threads - 0.6) * min(rip * 0.9, 0.012);
			float gone = 1.0 - smoothstep(until - 0.0006, until + 0.0006, d);
			open = max(open, gone);
			shade = max(shade, gone * smoothstep(until - 0.004, until - 0.0004, d));
			fray = max(fray, (1.0 - gone) * (1.0 - smoothstep(until, until + 0.0025 + rip * 0.12, d)));
			bared = max(bared, gone);
		}
		if (torn[i].z > 0.0 && t < 0.5) {              // fired from close by: soot, and grains of powder further out
			float from = distance(rest, a);
			powder = max(powder, torn[i].z * (1.0 - smoothstep(r, r + 0.028, from + (wide - 0.5) * 0.02)));
			powder = max(powder, torn[i].z * step(0.70, noise(p * 520.0)) * (1.0 - smoothstep(0.02, 0.075, from + (wide - 0.5) * 0.03)) * 0.8);
		}
		raw = max(raw, 1.0 - smoothstep(r, r + 0.0012 + size * 0.10, d));
		lip = max(lip, 1.0 - smoothstep(r, r + 0.004 + size * 0.35, d));
		bruise = max(bruise, 1.0 - smoothstep(r, r + 0.004 + size * 0.9, d + (wide - 0.5) * 0.006));
		thick = max(thick, (1.0 - smoothstep(r + size * 0.3, r + min(size * 1.5, 0.03) + 0.005, d + (wide - 0.5) * 0.03)) * smoothstep(0.0, 1.5, age));
		float soaked = 1.0 - exp(-age * 0.45);          // the stain creeps outwards
		float edge = r + mix(size * 2.2 + 0.045, size * 0.9 + 0.006, bared) * soaked;
		edge += (0.03 + size * 2.0) * (1.0 - exp(-age * 0.022)) * (1.0 - bared);      // and goes on creeping through the cloth
		float creep = d + ((wide - 0.5) * 0.045 + (noise(p * 13.0) - 0.5) * 0.05 + (fine - 0.5) * 0.012) * soaked * mix(1.0, 0.22, bared);
		wet = max(wet, (1.0 - smoothstep(edge * 0.80, edge, creep)) * smoothstep(0.0, 0.15, age));
		}
		// runs down from the hole in a few winding trickles, each at its own pace
		vec3 fall = flow[i].xyz;
		vec3 off = rest - (t > 0.5 ? wound_b[i].xyz : a);
		float down = dot(off, fall);
		if (down > 0.0 && down < 0.8) {
			bool slit = torn[i].w < 0.0;                   // a cut lies along the skin, a shot goes through it
			if (slit) {
				off = rest - mix(a, wound_b[i].xyz, 0.5);
				down = dot(off, fall);
			}
			vec3 across = slit ? ab - fall * dot(ab, fall) : cross(fall, dot(ab, ab) > 1e-6 ? ab : vec3(0.0, 0.0, 1.0));
			if (slit && dot(across, across) < 0.12 * dot(ab, ab)) {
				across = cross(fall, vec3(0.0, 0.0, 1.0));
			}
			across = dot(across, across) > 1e-8 ? normalize(across) : vec3(1.0, 0.0, 0.0);
			float x = dot(off, across);
			float deep = length(off - fall * down - across * x);
			for (int k = 0; k < 4; k++) {
				float own = fract(float(k) * 0.618 + float(i) * 0.377 + 0.21);
				float bend = sin(down * 23.0 + own * 40.0) * 0.005 + sin(down * 61.0 + own * 90.0) * 0.002;
				float middle = (float(k) - 1.5) * (size * 0.55 + down * (leak ? 0.012 : 0.035)) + bend * smoothstep(0.0, 0.06, down);
				if (leak && k > 1) {
					break;
				}
				float reach = (leak ? 0.05 + 0.05 * own : 0.16 + 0.55 * own) * (1.0 - exp(-age * (0.2 + 0.25 * own)));
				float tip = smoothstep(reach - 0.03, reach - 0.008, down);      // a heavier drop leads
				float width = (0.0026 + 0.0022 * own + 0.0018 * tip) * (0.55 + 0.9 * noise(vec3(down * 60.0, own * 30.0, float(i)))) + (wide - 0.5) * 0.0022 * (1.0 - bare);
				float far = length(vec2(x - middle, max(0.0, down - reach + width)));
				ran = max(ran, (1.0 - smoothstep(width * 0.65, width * 1.15, far)) * (1.0 - smoothstep(0.10, 0.14, deep)));
			}
		}
	}
	if (blood > 0.0) {
		float spots = noise(p * 17.0) * 0.45 + noise(p * 52.0) * 0.35 + fine * 0.2;
		wet = max(wet, smoothstep(0.0, 0.06, spots - 1.0 + blood * 0.9));
	}

	// shoes that walked through it, hands that held the wound, clothes that lie in it
	if (shoes > 0.0 && rest.y < 0.12 && limbs.z + limbs.w > 0.3) {
		wet = max(wet, smoothstep(0.02, 0.0, rest.y - 0.012 - shoes * 0.035 * wide - 0.012 * noise(p * 20.0)) * min(1.0, shoes * 1.6));
	}
	for (int i = 0; i < 2; i++) {
		vec4 palm = i == 0 ? palm_l : palm_r;
		if (palm.w > 0.0) {
			float from = length(rest - palm.xyz);
			float most = smoothstep(0.14, 0.05, from) * palm.w;
			wet = max(wet, smoothstep(0.0, 0.2, most * 1.25 - noise(p * 38.0) * 0.55 - fine * 0.35));
		}
	}
	if (lies.w > 0.0) {
		vec3 from = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz - lies.xyz;
		float near = smoothstep(0.75, 0.45, length(from.xz) + 0.2 * noise(p * 6.0));
		float reach = lies.w * near * (0.035 + 0.05 * noise(p * 18.0) + 0.02 * wide) * mix(1.0, 0.3, bare) - 0.01 * (1.0 - near);
		wet = max(wet, smoothstep(0.008, -0.004, from.y - reach) * near);
	}
	if (pale > 0.0 && !cutout) {
		float grey = dot(tex.rgb, vec3(0.30, 0.55, 0.15));
		tex.rgb = mix(tex.rgb, vec3(0.94, 0.97, 1.0) * (grey * 1.06 + 0.012), pale * bare * 0.62);
	}
	float rip = 0.0;
	if (rot > 0.0 && !cutout) {
		float grey = dot(tex.rgb, vec3(0.30, 0.55, 0.15));
		// dead skin: grey with a sick yellow-green cast, purple where the blood settled, fine dark veins
		float settled = smoothstep(0.45, 0.80, noise(p * 7.0) * 0.6 + noise(p * 19.0) * 0.4);
		vec3 dead = vec3(0.66, 0.68, 0.58) * (grey * 0.75 + 0.10);
		dead = mix(dead, vec3(0.40, 0.30, 0.38) * (grey * 0.8 + 0.06), settled * 0.5);
		float vein = (1.0 - smoothstep(0.0, 0.022, abs(noise(p * vec3(38.0, 60.0, 38.0)) - 0.5))) * 0.8
			+ (1.0 - smoothstep(0.0, 0.016, abs(noise(p * 110.0 + 3.1) - 0.5))) * 0.5;
		dead = mix(dead, vec3(0.13, 0.11, 0.17) * (grey + 0.06), min(vein, 1.0) * 0.55);
		if (rot_eye != vec3(0.0) && head > 0.3) {         // sunken, dark round the eyes
			vec3 e = vec3(abs(rest.x), rest.y, rest.z) - vec3(abs(rot_eye.x), rot_eye.y, rot_eye.z);
			float socket = 1.0 - smoothstep(0.7, 1.7, length(e / vec3(0.024, 0.017, 0.03)));
			dead *= 1.0 - 0.7 * socket;
		}
		tex.rgb = mix(tex.rgb, dead, rot * bare);
		if (eyeball >= 0.6) {                               // milky, unseeing
			tex.rgb = mix(tex.rgb, vec3(0.78, 0.80, 0.72), rot * 0.9);
		}
		// filthy clothes: darker towards the feet, dried blood smeared on, and ripped open here and there
		float low = smoothstep(1.2, 0.1, rest.y);
		vec3 dirty = tex.rgb * mix(vec3(1.0), vec3(0.40, 0.36, 0.28), 0.45 + 0.35 * low + 0.2 * wide) * (0.8 + 0.4 * fine);
		float smear = smoothstep(0.56, 0.68, noise(p * 5.0) * 0.6 + noise(p * 17.0) * 0.3 + fine * 0.1);
		dirty = mix(dirty, vec3(0.16, 0.035, 0.022) * (0.6 + 0.6 * fine), smear * 0.85);
		rip = (1.0 - bare) * smoothstep(0.74, 0.78, noise(p * vec3(9.0, 3.5, 9.0)) * 0.75 + fine * 0.25);
		dirty = mix(dirty, dead * 0.85, rip);                                       // the dead skin under it
		float edge = (1.0 - bare) * smoothstep(0.70, 0.74, noise(p * vec3(9.0, 3.5, 9.0)) * 0.75 + fine * 0.25) * (1.0 - rip);
		dirty = mix(dirty, vec3(0.08, 0.05, 0.04), edge * 0.8);                      // frayed, dark edges
		tex.rgb = mix(tex.rgb, dirty, rot * (1.0 - bare));
		if (rot_mouth != vec3(0.0)) {                       // dried blood from the mouth, down the chin and onto the chest
			vec3 m = rest - rot_mouth;
			float spread = 0.03 + 0.09 * smoothstep(0.0, -0.45, m.y);
			float across = abs(m.x + (noise(p * 4.0) - 0.5) * 0.05) / spread + (noise(p * 26.0) - 0.5) * 0.7;
			float run = smoothstep(0.015, -0.01, m.y) * smoothstep(-0.65 - 0.25 * noise(p * 6.0), -0.15, m.y);
			float lips = 1.0 - smoothstep(0.6, 1.4, length(m / vec3(0.032, 0.022, 0.05)));
			float front = smoothstep(rot_mouth.z - 0.16, rot_mouth.z - 0.10, rest.z);
			float gore_ = max(run * (1.0 - smoothstep(0.5, 1.0, across)), lips) * front;
			tex.rgb = mix(tex.rgb, vec3(0.20, 0.025, 0.015) * (0.6 + 0.7 * fine), gore_ * rot * 0.92);
		}
	}
	vec3 cover = tex.rgb;
	if (open > 0.0 || fray > 0.0) {
		float left = open;
		vec3 pores = own * (0.86 + 0.28 * wide) * mix(vec3(1.0), vec3(1.0, 0.62, 0.58), 0.55 * wide);      // red and sore
		cover = mix(cover * (1.0 + fray * (threads - 0.35) * 1.3), pores * (1.0 - 0.6 * shade), left);
		wet = max(wet, 0.5 * left);
		wet *= 1.0 - 0.5 * left * smoothstep(0.45, 0.7, noise(p * 75.0));          // smeared, not soaked
	}
	if (bruise_count > 0 && !cutout) {
		for (int i = 0; i < bruise_count; i++) {
			float far = distance(rest, bruises[i].xyz) / bruises[i].w + (noise(p * 45.0) - 0.5) * 0.7 + (wide - 0.5) * 0.35;
			float ripe = smoothstep(4.0, 60.0, bruise_is[i].x);             // red at first, then it goes blue
			float full = (1.0 - smoothstep(0.35, 1.15, far)) * bruise_is[i].y * max(bare, open) * smoothstep(0.0, 1.5, bruise_is[i].x);
			vec3 hue = mix(vec3(0.80, 0.34, 0.32), mix(vec3(0.62, 0.36, 0.46), vec3(0.40, 0.27, 0.42), 1.0 - smoothstep(0.0, 0.6, far)), ripe);
			float dots = smoothstep(0.62, 0.75, noise(p * 260.0)) * 0.35;             // burst little veins
			cover *= mix(vec3(1.0), hue * (1.0 - dots * vec3(0.2, 0.9, 0.8)), full);
		}
	}
	cover = mix(cover, vec3(0.012, 0.010, 0.009), min(1.0, powder * 1.25) * 0.93);
	vec3 color = cover * (1.0 - soot * (0.55 + 0.4 * wide));
	float eye = step(0.6, eyeball);
	float rough = mix(0.75, 0.10 + 0.4 * max(pale, rot), eye);         // dead eyes are dull
	float shine = mix(0.4, 0.5, eye);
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
	color = mix(color, color * vec3(0.62, 0.34, 0.36), bruise * 0.8);
	if (show_blood) {
		// soaked: light has to go through the blood twice, so the cloth stays visible underneath
		float full = wet * (0.72 + 0.28 * wide);
		color = color * exp(-full * vec3(2.5, 6.2, 6.6)) + vec3(0.0065, 0.00015, 0.0001) * wet;
		rough = mix(rough, 0.46, wet);
		shine = mix(shine, 0.32, wet);
		vec3 red = mix(vec3(0.020, 0.0006, 0.0004), vec3(0.003, 0.0001, 0.0001), wide);
		float pool = thick * smoothstep(0.25, 0.6, wide + thick * 0.4);
		color = mix(color, red, pool * 0.92);
		rough = mix(rough, 0.27, pool);
		float thin = ran * (1.0 - pool);
		color = mix(color, color * vec3(0.07, 0.01, 0.01) + vec3(0.011, 0.0003, 0.0002), thin * 0.95);
		rough = mix(rough, 0.24, thin);
		shine = mix(shine, 0.36, max(pool, thin) * 0.6);
	}
	color = mix(color, mix(vec3(0.16, 0.020, 0.014), vec3(0.03, 0.0015, 0.0012), fine), raw);
	rough = mix(rough, 0.25, raw);
	if (!FRONT_FACING && !cutout) {          // looking at the inside of the skin
		color = mix(vec3(0.05, 0.003, 0.002), vec3(0.015, 0.0006, 0.0006), wide);
		rough = 0.45;
	}
	// wet blood is uneven: small bumps break up the light on it
	float bump = (wide * 0.7 + fine * 0.3) * max(thick * (show_blood ? 1.0 : 0.0), raw) * 0.0020 + (1.0 - open) * step(0.001, open + fray) * 0.0011 + fray * threads * 0.0012 + lip * 0.0016 + ran * (show_blood ? 0.0009 : 0.0);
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
