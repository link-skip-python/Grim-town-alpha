// Plants make way for whoever walks through them: the feet of the four people nearest to you, and how fast they go (look/look.gd).
global uniform vec4 walker_0;
global uniform vec4 walker_1;
global uniform vec4 walker_2;
global uniform vec4 walker_3;

// how far a spot in the world is pushed; `reach` from the middle of the body
vec3 made_way(vec3 at, float reach) {
	vec4 all_[4] = { walker_0, walker_1, walker_2, walker_3 };
	vec3 push = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec3 d = at - all_[i].xyz;
		float up = smoothstep(-0.3, 0.0, d.y) * (1.0 - smoothstep(1.5, 1.9, d.y));
		float near = length(d.xz);
		if (up <= 0.0 || near > reach) {
			continue;
		}
		float k = 1.0 - near / reach;
		k = k * k * (3.0 - 2.0 * k) * up;
		push.xz += d.xz / max(near, 0.04) * k;
		push.y -= k * 0.45;
		push.xz += vec2(sin(TIME * 17.0 + at.x * 9.0), cos(TIME * 15.0 + at.z * 9.0)) * k * 0.14 * min(all_[i].w, 3.0);      // they rustle as somebody goes by
	}
	return push;
}
