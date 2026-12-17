// A face that moves. The colours of the head say what belongs to what (tools/add_faces.py): red the jaw, green the
// eyelids (upper above the middle, lower below), blue the brows (above) and the corners of the mouth (below), alpha the eyes.
// The bones have already been applied here, so `head_turn` brings the movement to where the head is.

uniform bool face = false;
uniform vec3 eye_at = vec3(0.032, 1.687, 0.104);
uniform vec3 mouth_at = vec3(0.0, 1.615, 0.131);
instance uniform vec4 head_turn : instance_index(0) = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform vec4 gaze : instance_index(1) = vec4(0.0);      // eyes left/right and up/down, how closed, how open the mouth is
instance uniform vec4 mood : instance_index(2) = vec4(0.0);      // fear, pain, smile, lips rounded

vec3 face_spin(vec3 v, float yaw, float pitch) {
	float c = cos(pitch), s = sin(pitch);
	v = vec3(v.x, v.y * c - v.z * s, v.y * s + v.z * c);
	c = cos(yaw);
	s = sin(yaw);
	return vec3(v.x * c + v.z * s, v.y, v.z * c - v.x * s);
}

// How far the face moves a vertex that is at `at` when the body is at rest.
vec3 face_moves(vec3 at, vec4 of) {
	float lid = (of.g - 0.502) * 2.0;
	float brow = (of.b - 0.502) * 2.0;
	if (of.r + of.a + abs(lid) + abs(brow) < 0.02) {
		return vec3(0.0);
	}
	vec3 p = at;
	float side = sign(at.x);
	vec3 eye = vec3(eye_at.x * side, eye_at.yz);
	if (of.a > 0.5) {
		p = eye + face_spin(p - eye, gaze.x, -gaze.y);
	}
	float down = lid > 0.0 ? lid * (gaze.z * 0.92 + mood.y * 0.16 - mood.x * 0.17 - gaze.y * 0.45) : lid * (gaze.z * 0.20 + mood.y * 0.14 + gaze.y * 0.12);
	if (abs(lid) > 0.02) {
		p = eye + face_spin(p - eye, 0.0, down) * (1.0 + 0.04 * abs(lid) * gaze.z);
	}
	float up = max(brow, 0.0);
	p.y += up * (mood.x * 0.0065 - mood.y * 0.0055 + mood.z * 0.001);
	p.x -= side * up * (mood.y * 0.0025 + mood.x * 0.001);
	float corner = max(-brow, 0.0);
	p.x += side * corner * (mood.y * 0.0055 + mood.x * 0.003 + mood.z * 0.0045 - mood.w * 0.006);
	p.y += corner * (mood.z * 0.0045 + mood.y * 0.002 - mood.x * 0.0035);
	p.z += corner * (mood.w * 0.003 - mood.z * 0.002);
	if (of.r > 0.01) {
		vec3 hinge = vec3(0.0, mouth_at.y + 0.022, mouth_at.z - 0.104);
		p = hinge + face_spin(p - hinge, 0.0, of.r * gaze.w * 0.30);
	}
	vec3 d = p - at;
	return d + 2.0 * cross(head_turn.xyz, cross(head_turn.xyz, d) + head_turn.w * d);
}
