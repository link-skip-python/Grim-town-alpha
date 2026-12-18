shader_type canvas_item;
// Over the world, under everything else: motion blur when the view turns fast, rain drops on the lens, and the
// look presets: 0 realistic (nothing), 1 CCTV, 2 old film, 3 night vision.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform int mode = 0;
uniform vec2 blur = vec2(0.0);      // how far the picture moved on the screen this frame (UV)
uniform float rain = 0.0;           // 0 dry lens, 1 covered in drops
uniform float clock = 0.0;
uniform float daze = 0.0;           // seeing double after a punch or a blast

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// Drops on the lens: cells, each with a drop that comes, sits a while and runs off.
vec2 drops(vec2 uv, float aspect, out float wet) {
	vec2 bend = vec2(0.0);
	wet = 0.0;
	for (int layer = 0; layer < 2; layer++) {
		float size = layer == 0 ? 9.0 : 17.0;
		vec2 g = vec2(uv.x * aspect, uv.y) * size;
		vec2 cell = floor(g);
		float r = hash(cell + float(layer) * 31.0);
		if (r > rain * 0.9) continue;
		float life = fract(clock * (0.08 + 0.1 * r) + r * 7.0);
		vec2 centre = cell + vec2(0.2 + 0.6 * hash(cell + 3.1), 0.2 + 0.6 * hash(cell + 5.7) + life * life * 0.6);
		vec2 d = g - centre;
		d.y *= 1.0 + life;                              // they stretch as they run
		float rad = (0.12 + 0.18 * hash(cell + 9.3)) * (1.0 - smoothstep(0.7, 1.0, life));
		float l = length(d);
		float inside = smoothstep(rad, rad * 0.7, l);
		bend += -d / max(rad, 0.001) * inside * 0.06 / size * 9.0;
		wet = max(wet, inside);
	}
	return bend;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float wet = 0.0;
	if (rain > 0.01) {
		uv += drops(uv, aspect, wet);
	}
	vec3 c = vec3(0.0);
	if (length(blur) > 0.0005) {
		for (int i = 0; i < 8; i++) {
			c += textureLod(screen, uv + blur * (float(i) / 7.0 - 0.5), 0.0).rgb;
		}
		c /= 8.0;
	} else {
		c = textureLod(screen, uv, wet * 1.5).rgb;
	}
	if (daze > 0.001) {
		vec2 apart = vec2(sin(clock * 1.7), cos(clock * 1.3) * 0.4) * 0.018 * daze;
		c = mix(c, textureLod(screen, uv + apart, 0.0).rgb, 0.45 * min(daze * 1.5, 1.0));
	}
	c += vec3(0.06) * wet * wet;                       // a drop catches a little light
	vec2 p = SCREEN_UV - 0.5;
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	if (mode == 1) {           // CCTV: coarse, colourless, a green-grey tint, lines and snow
		vec2 px = floor(SCREEN_UV / SCREEN_PIXEL_SIZE / 3.0) * 3.0 * SCREEN_PIXEL_SIZE;
		grey = dot(textureLod(screen, px, 0.0).rgb, vec3(0.3, 0.59, 0.11));
		grey = floor(grey * 24.0) / 24.0;
		c = vec3(grey) * vec3(0.86, 1.0, 0.9);
		c *= 0.9 + 0.1 * sin(SCREEN_UV.y / SCREEN_PIXEL_SIZE.y * 1.6);
		c += (hash(SCREEN_UV * 731.0 + clock) - 0.5) * 0.07;
		c *= 1.0 - dot(p, p) * 0.9;
	} else if (mode == 2) {    // old film: brown, flickering, worn at the edges, specks and a scratch
		c = vec3(grey) * vec3(1.08, 0.92, 0.70);
		c *= 0.93 + 0.07 * hash(vec2(floor(clock * 18.0)));
		float speck = step(0.9993, hash(floor(SCREEN_UV / SCREEN_PIXEL_SIZE / 2.0) + floor(clock * 18.0)));
		c = mix(c, vec3(0.05), speck);
		float line_x = hash(vec2(floor(clock * 6.0), 2.0));
		c *= 1.0 - 0.35 * smoothstep(0.0015, 0.0, abs(SCREEN_UV.x - line_x)) * step(0.6, hash(vec2(floor(clock * 6.0), 4.0)));
		c *= 1.0 - smoothstep(0.25, 0.75, length(p * vec2(1.0, 1.2)));
	} else if (mode == 3) {    // night vision: the faintest light made bright and green, noisy, in a round eyepiece
		float lum = pow(grey * 1.6, 0.75) * 0.85 + pow(grey * 6.0, 0.6) * 0.15 * step(grey, 0.12);
		c = vec3(0.12, 1.0, 0.28) * lum;
		c += (hash(SCREEN_UV * 917.0 + clock) - 0.5) * 0.12 * vec3(0.2, 1.0, 0.3);
		float ring = length(p * vec2(aspect, 1.0));
		c *= smoothstep(0.62, 0.5, ring);
	}
	COLOR = vec4(c, 1.0);
}
