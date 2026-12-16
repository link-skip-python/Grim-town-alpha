class_name LowCrawl
extends SkeletonModifier3D
## What the wounded do besides the recorded motion: drag themselves along on their arms with legs that do
## nothing, or press their hands on the hole in their belly.

var body: Body
var amount := 0.0
var want := false
var holding := false            # the hands, at `wound` on the body at rest
var wound := Vector3.ZERO
var _hands := 0.0


func _process_modification_with_delta(delta: float) -> void:
	amount = move_toward(amount, 1.0 if want else 0.0, delta * (1.6 if want else 8.0))
	_hands = move_toward(_hands, 1.0 if holding else 0.0, delta * 3.0)
	var s := get_skeleton()
	if amount <= 0.0:
		body.bent.clear()
		if _hands > 0.0:
			_press(s)
		return
	var ease_ := smoothstep(0.0, 1.0, amount)
	var left := s.get_bone_global_pose(s.find_bone("hand_L")).origin
	var right := s.get_bone_global_pose(s.find_bone("hand_R")).origin
	var hips := s.get_bone_global_pose(0)
	var flat := Vector3(hips.basis.y.x, 0, hips.basis.y.z).normalized()
	if flat == Vector3.ZERO:
		flat = Vector3.BACK
	var low := Transform3D(Basis(Quaternion(Vector3.UP, (flat + Vector3.UP * 0.13).normalized())) * Basis(Vector3.UP, sin(Time.get_ticks_msec() / 260.0) * 0.12), Vector3(hips.origin.x, 0.13, hips.origin.z))
	s.set_bone_global_pose(0, hips.interpolate_with(low, ease_))
	for part: String in ["spine", "chest"]:          # the recorded crawl is on hands and knees: lie down
		var b := s.find_bone(part)
		var pose := s.get_bone_global_pose(b)
		var lift := 0.16 if part == "spine" else 0.34
		var lie := Basis(Quaternion(Vector3.UP, (flat + Vector3.UP * lift).normalized())) * Basis(Vector3.UP, sin(Time.get_ticks_msec() / 260.0) * -0.16)
		s.set_bone_global_pose(b, Transform3D(Basis(pose.basis.get_rotation_quaternion().slerp(lie.get_rotation_quaternion(), ease_)), pose.origin))
	for side: String in ["_L", "_R"]:
		for part: String in ["thigh", "shin", "foot"]:
			var b := s.find_bone(part + side)
			var pose := s.get_bone_global_pose(b)
			var out := 0.14 if side == "_L" else -0.10
			var back := (-flat + Vector3.UP * (-0.05 if part == "thigh" else 0.0) + flat.cross(Vector3.UP) * out).normalized()
			var turn := Basis(Quaternion(Vector3.DOWN, back)) * (Basis(Vector3.RIGHT, 0.9) if part == "foot" else Basis.IDENTITY)
			s.set_bone_global_pose(b, Transform3D(Basis(pose.basis.get_rotation_quaternion().slerp(turn.get_rotation_quaternion(), ease_)), pose.origin))
	var head := s.find_bone("head")
	var h := s.get_bone_global_pose(head)
	h.basis = Basis(flat.cross(Vector3.UP), 0.5 * ease_) * h.basis
	s.set_bone_global_pose(head, h)
	var across := flat.cross(Vector3.UP)
	_reach(s, "_L", Vector3(left.x, maxf(left.y, 0.035), left.z) + flat * 0.30, -across * 0.9 + Vector3.UP * 0.6, ease_)
	_reach(s, "_R", Vector3(right.x, maxf(right.y, 0.035), right.z) + flat * 0.30, across * 0.9 + Vector3.UP * 0.6, ease_)
	for side: String in ["_L", "_R"]:             # palms on the ground, fingers ahead
		var hand := s.find_bone("hand" + side)
		var pose := s.get_bone_global_pose(hand)
		var x := Vector3.UP if side == "_L" else Vector3.DOWN
		var y := -(flat + Vector3.DOWN * 0.1).normalized()
		x = (x - y * x.dot(y)).normalized()
		s.set_bone_global_pose(hand, Transform3D(Basis(pose.basis.get_rotation_quaternion().slerp(Basis(x, y, x.cross(y)).get_rotation_quaternion(), ease_)), pose.origin))
	body.keep_pose()


func _press(s: Skeleton3D) -> void:
	var chest := s.find_bone("spine")
	var at := s.get_bone_global_pose(chest) * (wound - s.get_bone_global_rest(chest).origin)
	var pose := s.get_bone_global_pose(chest).basis
	for side: float in [-1.0, 1.0]:
		# the skeleton has the hands end at the wrist: keep the palm, not the wrist, on the wound
		_reach(s, "_R" if side < 0.0 else "_L", at + pose * Vector3(side * 0.075, -0.03 + side * 0.02, 0.045), pose * Vector3(side, -0.2, -0.5), smoothstep(0.0, 1.0, _hands))
		var hand := s.find_bone("hand_R" if side < 0.0 else "hand_L")
		var h := s.get_bone_global_pose(hand)
		h.basis = Basis(h.basis.get_rotation_quaternion().slerp((pose * Basis(Quaternion(Vector3.DOWN, Vector3(-side, -0.1, 0).normalized()))).get_rotation_quaternion(), _hands))
		s.set_bone_global_pose(hand, h)
	body.keep_pose()


static func _reach(s: Skeleton3D, side: String, to: Vector3, elbow: Vector3, how_much: float) -> void:
	var h := Hold.new()
	h.amount = how_much
	h._reach(s, side, to, elbow)
	h.free()
