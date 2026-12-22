class_name LowCrawl
extends SkeletonModifier3D
## What the wounded do besides the recorded motion: drag themselves along on their arms with legs that do
## nothing, or press their hands on the hole in their belly.

var body: Body
var amount := 0.0
var want := false
var holding := false            # the hands, at `wound` on the body at rest
var wound := Vector3.ZERO
var bone := "spine"            # the bone it belongs to
var hands := 0                 # 0 both, -1 only the right one, 1 only the left
var out := Vector3.BACK        # which way the skin faces there
var _hands := 0.0
var heed := Vector3.ZERO        # what they look at, in the world: the head turns that way
var lean := Vector2.ZERO        # into a bend, and into running
var pace := 0.0
var _lean := Vector2.ZERO
var _look := Vector2.ZERO
var _heeds := 0.0
var lurch := Vector3.ZERO      # a zombie (zombies.gd): the head hangs (forward, to the side), and now and then it jerks
var _jerk := Vector3.ZERO
var _jerk_in := 1.0


func _process_modification_with_delta(delta: float) -> void:
	amount = move_toward(amount, 1.0 if want else 0.0, delta * (1.6 if want else 8.0))
	_hands = move_toward(_hands, 1.0 if holding else 0.0, delta * 3.0)
	var s := get_skeleton()
	if amount <= 0.0:
		body.bent.clear()
		_lean = _lean.lerp(lean, 1.0 - exp(-6.0 * delta))
		if _lean.length_squared() > 0.0001:
			var back := s.find_bone("spine")
			var pose := s.get_bone_global_pose(back)
			pose.basis = Basis.from_euler(Vector3(_lean.y, 0, _lean.x)) * pose.basis
			s.set_bone_global_pose(back, pose)
		var turned := _turn_head(s, delta)
		if lurch != Vector3.ZERO:
			_hang(s, delta)
			turned = true
		if _hands > 0.0:
			_press(s)
		elif turned or _lean.length_squared() > 0.0001:
			body.keep_pose()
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


## The head follows the eyes, as far as a neck goes.
## The dead do not hold their heads up: it hangs, rolls with the steps, and snaps round now and then.
func _hang(s: Skeleton3D, delta: float) -> void:
	_jerk_in -= delta
	if _jerk_in <= 0.0:
		_jerk_in = randf_range(1.2, 4.5)
		_jerk = Vector3(randf_range(-0.35, 0.35), randf_range(-0.7, 0.7), randf_range(-0.45, 0.45))
	_jerk = _jerk.move_toward(Vector3.ZERO, delta * 1.6)
	var sway := sin(Time.get_ticks_msec() / 330.0 + lurch.y * 9.0) * 0.12
	for part: Array in [["neck", 0.45], ["head", 0.75]]:
		var b := s.find_bone(part[0])
		var pose := s.get_bone_global_pose(b)
		var hang := Basis.from_euler(Vector3(lurch.x + _jerk.x, lurch.y * 0.3 + _jerk.y, lurch.z + sway + _jerk.z) * float(part[1]))
		pose.basis = pose.basis * hang
		s.set_bone_global_pose(b, pose)


func _turn_head(s: Skeleton3D, delta: float) -> bool:
	var on := 0.0
	var head := s.find_bone("head")
	var chest := s.get_bone_global_pose(s.find_bone("chest")).basis.orthonormalized()
	if heed != Vector3.ZERO:
		var to := chest.inverse() * (s.global_transform.affine_inverse() * heed - s.get_bone_global_pose(head).origin - Vector3(0, 0.08, 0))
		var yaw := atan2(to.x, to.z)
		if absf(yaw) < 2.2:
			on = 0.85
			_look = _look.lerp(Vector2(clampf(yaw, -1.15, 1.15), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.65, 0.5)), 1.0 - exp(-5.5 * delta))
	_heeds = move_toward(_heeds, on, delta * 2.2)
	if _heeds < 0.01:
		_look = Vector2.ZERO
		return false
	var want := chest * Basis.from_euler(Vector3(-_look.y, _look.x, 0))
	for part: Array in [["neck", 0.45], ["head", 1.0]]:
		var b := s.find_bone(part[0])
		var pose := s.get_bone_global_pose(b)
		pose.basis = Basis(pose.basis.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), _heeds * float(part[1])))
		s.set_bone_global_pose(b, pose)
	return true


func _press(s: Skeleton3D) -> void:
	if bone != "spine":
		_clutch(s)
		return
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


## On the neck, the face, an arm or a leg.
func _clutch(s: Skeleton3D) -> void:
	var pose := s.get_bone_global_pose(s.find_bone("chest")).basis.orthonormalized()
	var eased := smoothstep(0.0, 1.0, _hands)
	if hands != 0 and not bone.begins_with("thigh"):      # a hurt arm is held against the belly
		var hurt := "_L" if hands < 0 else "_R"
		var x := 1.0 if hurt == "_L" else -1.0
		_reach(s, hurt, s.get_bone_global_pose(s.find_bone("spine")).origin + pose * Vector3(-x * 0.02, 0.06, 0.24), pose * Vector3(x, -0.6, -0.2), eased)
	var b := s.find_bone(bone)
	var frame := s.get_bone_global_pose(b)
	var at := frame * (wound - s.get_bone_global_rest(b).origin)
	var away := (frame.basis * out).normalized()
	for side: float in [-1.0, 1.0]:
		if hands != 0 and side != hands:
			continue
		var which := "_R" if side < 0.0 else "_L"
		# the hand bone is the wrist: the palm is eight centimetres further on
		var points := (pose * Vector3(-side * 0.7, 1.0, 0.0)).normalized()
		if hands != 0:
			var shoulder := s.get_bone_global_pose(s.find_bone("upper_arm" + which)).origin
			points = (at - shoulder).slide(away).normalized()
		var flat := Vector3(0.0, 0.02 * side, 0.0) if hands == 0 else Vector3.ZERO
		_reach(s, which, at - points * 0.085 + away * (0.03 + 0.012 * maxf(side, 0.0)) + pose * flat, pose * Vector3(side, -0.7, 0.1), eased)
		var hand := s.find_bone("hand" + which)
		var h := s.get_bone_global_pose(hand)
		h.basis = Basis(h.basis.get_rotation_quaternion().slerp(_palm(side, points, away), eased))
		s.set_bone_global_pose(hand, h)
	body.keep_pose()


## A hand with the palm flat on something. `points`: where the fingers go, `away`: from the skin it lies on.
static func _palm(side: float, points: Vector3, away: Vector3) -> Quaternion:
	var y := -points
	var x := (away - y * away.dot(y)).normalized() * side
	return Basis(x, y, x.cross(y)).get_rotation_quaternion()


static func _reach(s: Skeleton3D, side: String, to: Vector3, elbow: Vector3, how_much: float) -> void:
	var h := Hold.new()
	h.amount = how_much
	h._reach(s, side, to, elbow)
	h.free()
