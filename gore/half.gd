class_name Half
extends Node3D
## The legs of somebody who was torn apart at the waist, as a body of their own.

var body := Body.new()


## Take over the lower half of `from`, in the pose `now`.
static func of(from: Body, waist: Vector4, now: Array[Transform3D], velocity: Vector3) -> Half:
	var half := Half.new()
	Gore.here.add_child(half)
	var names := from.avatar.split("+")
	var model := Person.build(names[0], names[-1])
	half.add_child(model)
	var player: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	player.active = false
	half.body.skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	half.add_child(half.body)
	half.body.setup(model, from.avatar)
	var s := half.body.skeleton
	half.global_transform = from.skeleton.get_global_transform_interpolated()
	s.global_transform = half.global_transform
	for b in s.get_bone_count():
		var parent := s.get_bone_parent(b)
		s.set_bone_pose(b, (now[parent] if parent >= 0 else s.global_transform).affine_inverse() * now[b])
	half.body.take_lower(from, waist)
	half.body.doll = Ragdoll.start(s, velocity, now[0].origin, Vector3.ZERO)
	half.body.doll.keep_only(["pelvis", "thigh_L", "thigh_R", "shin_L", "shin_R", "foot_L", "foot_R"])
	for limb: int in from.cut:
		if limb > 2:
			half.body.doll.lose(from.cut[limb])
	return half


func _physics_process(_delta: float) -> void:
	if Net.joined and body.doll:
		body.doll.follow(body.skeleton)
