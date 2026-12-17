class_name Face
extends RefCounted
## What somebody's face does: it blinks, looks at things, talks, and shows fear and pain. Only close by.

const NEAR := 16.0

var body: Body
var fear := 0.0                 # what it should show, 0 to 1
var pain := 0.0
var smile := 0.0
var dead := false
var eyes_shut := false          # asleep
var mouth := 0.0                # how open it is right now, from the voice
var watching := Vector3.ZERO    # what they look at, in the world (ZERO: nothing)

var _look := Vector2.ZERO
var _dart := Vector2.ZERO
var _dart_in := 0.0
var _blink_in := randf_range(0.5, 4.0)
var _blink := 0.0
var _shut := 0.0
var _open := 0.0
var _mood := Vector4.ZERO
var _limp := randf_range(0.2, 0.65)        # how far the jaw drops, and where the eyes stop, once dead
var _last := Vector2(randfn(0, 0.2), randfn(-0.05, 0.15))
var _lids := randf_range(0.0, 0.55)
var _on := false
var _lain := 0.0


func _init(p_body: Body) -> void:
	body = p_body


## Every frame for whoever is close and in view.
func tick(delta: float) -> void:
	if body.face_of().is_empty() or body.cut.has(0):
		return
	_on = true
	var s := body.skeleton
	var place := s.get_global_transform_interpolated()
	var b := s.find_bone("head")
	var head: Transform3D
	if body.doll:
		var part: PhysicalBone3D = body.doll.get_node_or_null("head")
		if part == null:
			return
		if dead and part.linear_velocity.length_squared() < 0.0004:
			_lain += delta
			if _lain > 4.0:
				return                     # nothing moves there any more
		else:
			_lain = 0.0
		head = place.affine_inverse() * part.global_transform * part.body_offset.affine_inverse()
	else:
		head = body.bent[b] if body.bent else s.get_bone_global_pose(b)
	var view := body.mesh
	var q := head.basis.get_rotation_quaternion()
	view.set_instance_shader_parameter("head_turn", Vector4(q.x, q.y, q.z, q.w))
	if dead:
		_look = _look.lerp(_last, 1.0 - exp(-3.0 * delta))
		_shut = move_toward(_shut, _lids, delta * 0.8)
		_open = move_toward(_open, _limp, delta * 0.7)
		_mood = _mood.lerp(Vector4.ZERO, 1.0 - exp(-1.2 * delta))
	else:
		var want := Vector2.ZERO
		if watching != Vector3.ZERO:
			var to := (place * head).affine_inverse() * watching - Vector3(0, 0.1, 0.08)
			if to.z > 0.0:
				want = Vector2(clampf(atan2(to.x, to.z), -0.62, 0.62), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.42, 0.36))
		_dart_in -= delta
		if _dart_in < 0.0:                     # eyes never rest
			_dart_in = randf_range(0.15, 0.6) if fear > 0.3 else randf_range(0.4, 2.2)
			_dart = Vector2(randfn(0, 1), randfn(0, 0.5)) * (0.03 if watching != Vector3.ZERO else 0.16 + fear * 0.1)
		_look = _look.lerp(want + _dart, 1.0 - exp(-28.0 * delta))
		_blink_in -= delta
		if _blink_in < 0.0:
			_blink_in = randf_range(0.8, 2.4) if fear > 0.4 else randf_range(1.8, 6.0)
			_blink = 0.17
		_blink = maxf(_blink - delta, 0.0)
		_shut = maxf(sin(_blink / 0.17 * PI), move_toward(_shut, 1.0, delta * 2.0) if eyes_shut else 0.0)
		_open = lerpf(_open, maxf(mouth, maxf(fear * 0.16, pain * 0.22)), 1.0 - exp(-26.0 * delta))
		_mood = _mood.lerp(Vector4(fear, pain, smile, mouth * 0.35 if fear + pain < 0.4 else 0.0), 1.0 - exp(-9.0 * delta))
	view.set_instance_shader_parameter("gaze", Vector4(_look.x, _look.y, _shut, _open))
	view.set_instance_shader_parameter("mood", _mood)


## Back to a plain face, where nobody sees the difference.
func rest() -> void:
	if not _on:
		return
	_on = false
	for what: String in ["gaze", "mood"]:
		body.mesh.set_instance_shader_parameter(what, Vector4.ZERO)
