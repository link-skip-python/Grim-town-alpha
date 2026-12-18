shader_type canvas_item;
render_mode unshaded;
// What a cheap wide camera on a chest makes of the world: bent edges, colours that part, grain, dark corners, and tears when it is hit.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength = 0.5;
uniform float broken = 0.0;
uniform float shape = 1.78;
uniform float real = 0.0;     // 1: like a real police camera (Bodycam)

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void fragment() {
	vec2 off = (UV - 0.5) * vec2(shape, 1.0);
	float r2 = dot(off, off);
	float corner = 0.25 * (shape * shape + 1.0);
	float bend = 0.26 * strength + 0.5 * real;      // a real wide body camera: round, but not a fish eye
	vec2 to = off * (1.0 + bend * r2) / (1.0 + bend * corner);      // the corners stay where they are
	vec2 uv = to / vec2(shape, 1.0) + 0.5;
	float tick = floor(TIME * 18.0);
	if (broken > 0.0) {
		float band = floor(UV.y * mix(60.0, 14.0, hash(vec2(tick, 3.0))));
		float torn = step(1.0 - broken * 0.45, hash(vec2(band, tick)));
		uv.x += torn * (hash(vec2(band + 7.0, tick)) - 0.5) * 0.12 * broken;
	}
	vec2 part = (UV - 0.5) * r2 * 0.010 * strength + vec2(0.012 * broken, 0.0);
	vec3 c = vec3(texture(screen, uv + part).r, texture(screen, uv).g, texture(screen, uv - part).b);
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(grey), 0.20 * strength + 0.18 * real);
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.35 * strength);
	if (real > 0.0) {
		vec3 lit = 1.0 - pow(max(1.0 - c, vec3(0.0)), vec3(1.35));            // the camera opens up: bright things burn to white
		lit = max(lit - 0.045, vec3(0.0)) / 0.955;                             // and the shadows go black
		lit = mix(lit, lit * lit * (3.0 - 2.0 * lit), 0.45);
		lit *= vec3(0.97, 0.99, 1.02);                                         // a grey, cold day
		c = mix(c, clamp(lit, 0.0, 1.0), real);
		grey = dot(c, vec3(0.3, 0.59, 0.11));
	}
	float grain = hash(floor(UV * vec2(shape, 1.0) * 620.0) + fract(TIME * 7.31) * 911.0) - 0.5;
	c += grain * (0.035 + 0.055 * (1.0 - grey)) * strength;
	c *= 1.0 - strength * 0.75 * smoothstep(0.35, 1.25, sqrt(r2) * 1.1);
	if (real > 0.0) {
		float round_ = length((UV - 0.5) * vec2(shape, 1.0)) / (0.5 * shape);     // 1 at the left and right edge
				c *= 1.0 - real * smoothstep(0.80, 1.18, round_);                          // the round picture of the lens
	}
	c += broken * 0.10 * (hash(vec2(floor(UV.y * 300.0), tick)) - 0.5);
	COLOR = vec4(c, 1.0);
}
