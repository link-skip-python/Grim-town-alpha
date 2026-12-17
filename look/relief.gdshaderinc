// Folds, seams and pores out of the colours of a picture: the avatars come without a map of their bumps.
// Two sizes: folds you see from across the street, and the grain of skin and cloth up close.

float relief_high(sampler2D map, vec2 uv, float lod) {
	return sqrt(max(dot(textureLod(map, uv, lod).rgb, vec3(0.35, 0.5, 0.15)), 0.0));
}

// xyz: the normal, w: how light or dark the hollows are.
vec4 relief(sampler2D map, vec2 uv, vec3 at, vec3 normal, float folds, float grain) {
	float far = length(at);
	if (far > 16.0) {
		return vec4(normal, 1.0);
	}
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec3 sx = dFdx(at);
	vec3 sy = dFdy(at);
	vec2 size = vec2(textureSize(map, 0));
	float now = max(0.0, 0.5 * log2(max(dot(dx * size, dx * size), dot(dy * size, dy * size)) + 1e-9));
	float wide = max(now, log2(size.x / 1024.0) + 2.0);
	float fine = max(now, log2(size.x / 2048.0) + 0.6);
	vec2 a = exp2(wide) * 0.8 / size;
	vec2 b = exp2(fine) * 0.8 / size;
	vec2 high = vec2(relief_high(map, uv + vec2(a.x, 0.0), wide) - relief_high(map, uv - vec2(a.x, 0.0), wide),
		relief_high(map, uv + vec2(0.0, a.y), wide) - relief_high(map, uv - vec2(0.0, a.y), wide)) / (2.0 * a) * folds;
	if (far < 5.0) {
		high += vec2(relief_high(map, uv + vec2(b.x, 0.0), fine) - relief_high(map, uv - vec2(b.x, 0.0), fine),
			relief_high(map, uv + vec2(0.0, b.y), fine) - relief_high(map, uv - vec2(0.0, b.y), fine)) / (2.0 * b) * grain * (1.0 - smoothstep(3.0, 5.0, far));
	}
	vec3 rx = cross(sy, normal);
	vec3 ry = cross(normal, sx);
	float det = dot(sx, rx);
	vec3 slope = sign(det) * (dot(high, dx) * rx + dot(high, dy) * ry) * (1.0 - smoothstep(11.0, 16.0, far));
	slope *= min(1.0, 0.75 * abs(det) / max(length(slope), 1e-14));        // a printed stripe is no cliff
	vec3 bent = abs(det) * normal - slope;
	float hollow = relief_high(map, uv, now) / max(relief_high(map, uv, wide + 2.5), 0.03);
	return vec4(dot(bent, bent) > 1e-24 ? normalize(bent) : normal, mix(1.0, clamp(hollow, 0.6, 1.25), 0.45));
}
