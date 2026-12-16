#[compute]
#version 450
// What the game has to know: how deep the blood is in each square of 16 by 16 cells.
layout(local_size_x = 8, local_size_y = 8) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2DArray field;
layout(set = 0, binding = 1, std430) restrict writeonly buffer Out { float deep[]; };
layout(push_constant) uniform P {
	int layer;
	float now;
	vec2 pad;
};

void main() {
	ivec2 s = ivec2(gl_GlobalInvocationID.xy);
	float most = 0.0;
	for (int i = 0; i < 64; i++) {
		vec4 c = imageLoad(field, ivec3(s * 16 + ivec2(i % 8, i / 8) * 2, layer));
		most = max(most, now - c.b < 60.0 + 60.0 * c.r ? c.r : 0.0);
	}
	deep[layer * 1024 + s.y * 32 + s.x] = most;
}
