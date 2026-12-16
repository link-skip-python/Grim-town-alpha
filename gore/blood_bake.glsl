#[compute]
#version 450
// A new patch: how high the surface is under every point (mm), or -9999 where there is nothing.
layout(local_size_x = 8, local_size_y = 8) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2DArray a;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2DArray b;
layout(set = 0, binding = 2) uniform sampler2D maps[4];      // plaza, road, pavement, grass
layout(set = 0, binding = 3, std430) restrict readonly buffer Mask { float mask[]; };
layout(push_constant) uniform P {
	vec2 corner;         // of the patch in the world, m
	float size;          // of the patch, m
	int layer;
	int ground;
	int grid;            // of the mask
	float seed;
	float pad;
};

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

// The same numbers as in town.gd
float ground_height(vec2 p) {
	vec2 q = abs(p);
	float r = max(q.x, q.y);
	// the rain puddles of look/ground.gdshader stand in the low spots: blood runs there as well
	float low = noise(p * 0.22 + 3.1) * 0.62 + noise(p * 0.75 + 11.0) * 0.28 + noise(p * 2.6) * 0.10;
	float h = -low * 34.0;
	if (r > 33.0) {              // indoors: flat
		return -low * 5.0;
	}
	vec2 l = abs(q - 10.5);
	float lawn = max(l.x, l.y);
	if (lawn < 4.5) {
		return h + 80.0 + textureLod(maps[3], p / 2.0, 0.0).r * 4.0;
	}
	if (lawn < 4.65) {
		return h + 62.0;
	}
	if ((r > 17.8 && r <= 18.0) || (r >= 25.0 && r < 25.2)) {
		return h + 8.0;
	}
	if (r < 18.0) {
		return h + textureLod(maps[0], p / 2.4, 0.0).r * 3.2;
	}
	if (r < 25.0) {
		return h - 120.0 + textureLod(maps[1], p / 3.0, 0.0).r * 1.3;
	}
	return h + textureLod(maps[2], p / 2.2, 0.0).r * 3.2;
}

void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy);
	vec2 uv = (vec2(at) + 0.5) / vec2(imageSize(a).xy);
	float h;
	if (ground == 1) {
		h = ground_height(corner + uv * size);
	} else {
		vec2 g = clamp(uv * float(grid) - 0.5, vec2(0.0), vec2(float(grid) - 1.001));
		ivec2 i = ivec2(g);
		vec2 f = fract(g);
		float m = mix(mix(mask[i.y * grid + i.x], mask[i.y * grid + i.x + 1], f.x), mix(mask[(i.y + 1) * grid + i.x], mask[(i.y + 1) * grid + i.x + 1], f.x), f.y);
		h = m > 0.5 ? noise(uv * size * 160.0 + seed) * 0.25 : -9999.0;
	}
	imageStore(a, ivec3(at, layer), vec4(0.0, 0.0, 0.0, h));
	imageStore(b, ivec3(at, layer), vec4(0.0, 0.0, 0.0, h));
}
