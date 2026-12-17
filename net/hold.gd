class_name Hold
extends SkeletonModifier3D
## Arms that hold a weapon where somebody is looking, or that are up in the air.

var weapon := 0
var aim := Vector3.FORWARD           # where they look, in the world
var ready_amount := 0.0              # 0: pointed at the ground, 1: at what they look at
var up_amount := 0.0                 # hands up
var amount := 1.0                    # 0 leaves the arms to the animation
var body: Body
var gun: Node3D                      # moves along with the right hand
var kick := 0.0


func _process_modification_with_delta(_delta: float) -> void:
	var s := get_skeleton()
	var look := (s.global_basis.inverse() * aim).normalized()
	var flat := Vector3(look.x, 0, look.z).normalized()
	if flat == Vector3.ZERO:
		flat = Vector3.BACK
	var left := Vector3.UP.cross(flat)
	var pitch := asin(clampf(look.y, -1.0, 1.0))
	_turn(s, "chest", Basis(left, -pitch * 0.35 * amount))
	_turn(s, "head", Basis(left, -pitch * 0.35))
	if amount < 0.01:
		body.keep_pose()
		return
	var dir := flat.rotated(left, -lerpf(-0.95, pitch, ready_amount)).normalized()
	var top := dir.cross(left).normalized()
	var shoulder_r := s.get_bone_global_pose(s.find_bone("upper_arm_R")).origin
	var shoulder_l := s.get_bone_global_pose(s.find_bone("upper_arm_L")).origin
	var middle := (shoulder_r + shoulder_l) / 2.0
	var right_at := middle + dir * (0.47 - kick * 0.05) + Vector3.UP * lerpf(-0.06, 0.04, ready_amount) + top * kick * 0.04
	var left_at := right_at + left * 0.035 - top * 0.035 - dir * 0.01
	if weapon in Weapon.LONG:         # the stock against the shoulder
		right_at = shoulder_r + dir * (0.27 - kick * 0.05) - top * 0.09 + left * 0.07
		left_at = right_at + dir * (0.40 if weapon == Weapon.SHOTGUN else 0.30) + top * 0.02 + left * 0.03
	if weapon == Weapon.RPG:
		right_at = shoulder_r + dir * 0.20 - top * 0.02 + left * 0.03
		left_at = shoulder_r + dir * 0.52 + top * 0.02 + left * 0.06
	var high := Vector3.UP * 0.42 + flat * 0.08
	right_at = right_at.lerp(shoulder_r + high - left * 0.16, up_amount)
	left_at = left_at.lerp(shoulder_l + high + left * 0.16, up_amount)
	_reach(s, "_R", right_at, (-Vector3.UP * 0.8 - left * 0.6).lerp(-left - flat * 0.2, up_amount))
	_reach(s, "_L", left_at, (-Vector3.UP * 0.8 + left * 0.5).lerp(left - flat * 0.2, up_amount))
	body.keep_pose()
	if gun and gun.visible:
		var hand := s.get_bone_global_pose(s.find_bone("hand_R"))
		var palm := hand * Vector3(0, -0.07, 0.015)
		var grip: Vector3 = Weapon.GRIPS[weapon] * (Weapon.RPG_SCALE if weapon == Weapon.RPG else 1.0)
		var along := dir if weapon != Weapon.RPG else -dir
		if weapon in [Weapon.KNIFE, Weapon.BAT, Weapon.SPIKED, Weapon.AXE, Weapon.GRENADE]:          # upright in the fist
			var tip := clampf(kick, 0.0, 1.0)
			along = (dir * (0.35 + 1.3 * tip) + top).normalized()
			top = (dir - top * (0.35 + 1.3 * tip)).normalized() * (-1.0 if weapon == Weapon.KNIFE else 1.0)
		var basis_ := Basis(along, top, along.cross(top))
		gun.global_transform = (s.global_transform * Transform3D(basis_, palm - basis_ * grip)).orthonormalized()


func _turn(s: Skeleton3D, bone: String, by: Basis) -> void:
	var b := s.find_bone(bone)
	var pose := s.get_bone_global_pose(b)
	pose.basis = by * pose.basis
	s.set_bone_global_pose(b, pose)


## Two bones and an elbow.
func _reach(s: Skeleton3D, side: String, to: Vector3, elbow: Vector3) -> void:
	var upper := s.find_bone("upper_arm" + side)
	var fore := s.find_bone("forearm" + side)
	var hand := s.find_bone("hand" + side)
	var from := s.get_bone_global_pose(upper).origin
	var rest_a := s.get_bone_rest(fore).origin
	var rest_b := s.get_bone_rest(hand).origin
	var a := rest_a.length()
	var b := rest_b.length()
	var reach := clampf(from.distance_to(to), absf(a - b) + 0.02, a + b - 0.005)
	var dir := (to - from).normalized()
	to = from + dir * reach
	var out := (elbow - dir * elbow.dot(dir)).normalized()
	var along := (a * a - b * b + reach * reach) / (2.0 * reach)
	var joint := from + dir * along + out * sqrt(maxf(0.0, a * a - along * along))
	var first := Basis(Quaternion(rest_a.normalized(), (joint - from).normalized()))
	var second := Basis(Quaternion(rest_b.normalized(), (to - joint).normalized()))
	_place(s, upper, first, from)
	_place(s, fore, second, joint)
	_place(s, hand, second, to)


func _place(s: Skeleton3D, bone: int, turn: Basis, at: Vector3) -> void:
	var old := s.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	s.set_bone_global_pose(bone, Transform3D(Basis(old.slerp(turn.get_rotation_quaternion(), amount)), s.get_bone_global_pose(bone).origin if amount < 0.99 else at))
