// Finds the light of one side of a box (lane/light.gd).
uniform sampler2D places : filter_nearest, repeat_disable;         // where each side is in the pictures, in pixels: x, y, wide, high
uniform sampler2D sky_light : filter_linear, repeat_disable;
uniform sampler2D sun_light : filter_linear, repeat_disable;
global uniform vec3 sky_now;               // how bright the sky is now, against the one it was worked out with
global uniform vec3 sun_now;               // the sun's colour times its strength
varying flat vec4 place;
varying vec2 on_side;

int side_of(vec3 n) {
	vec3 a = abs(n);
	return a.x > a.y && a.x > a.z ? (n.x > 0.0 ? 0 : 1) : a.y > a.z ? (n.y > 0.0 ? 2 : 3) : (n.z > 0.0 ? 4 : 5);
}

vec2 place_on(vec3 v, vec3 n) {
	int side = side_of(n);
	return (side < 2 ? v.zy : side < 4 ? v.xz : v.xy) + 0.5;
}

// goes into vertex()
#define FIND_LIGHT place = INSTANCE_CUSTOM.x < -0.5 ? vec4(0.0) : texelFetch(places, ivec2(side_of(NORMAL), int(INSTANCE_CUSTOM.x + 0.5)), 0); on_side = place_on(VERTEX, NORMAL);

vec3 baked_light() {
	if (place.z < 0.5) {
		return 0.35 * sky_now;
	}
	vec2 at = (place.xy + clamp(on_side * place.zw, vec2(0.5), place.zw - 0.5)) / vec2(textureSize(sky_light, 0));
	return textureLod(sky_light, at, 0.0).rgb * sky_now + textureLod(sun_light, at, 0.0).rgb * sun_now;
}
