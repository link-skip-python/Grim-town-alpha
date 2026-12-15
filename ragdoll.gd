class_name Ragdoll
extends PhysicalBoneSimulator3D
## A physics body for every limb of a person, jointed like a real one. It takes over from the
## animation in whatever pose the person is in.

const LAYER := 16
const WORLD := 1 | 8          # walls and props, and the ground

## bone: [where it ends (a bone, or an offset from its joint), radius, mass, joint, limits in degrees]
## CONE limits are [swing, twist]; HINGE limits are [lower, upper] about the left-right axis (elbows up, knees down).
const PARTS := {
	"pelvis": ["spine", 0.12, 14.0, "", []],
	"spine": ["chest", 0.12, 10.0, "CONE", [22.0, 12.0]],
	"chest": ["neck", 0.13, 16.0, "CONE", [18.0, 12.0]],
	"head": [Vector3(0, 0.17, 0.01), 0.09, 5.0, "CONE", [38.0, 35.0]],
	"upper_arm_L": ["forearm_L", 0.045, 2.5, "CONE", [80.0, 40.0]],
	"upper_arm_R": ["forearm_R", 0.045, 2.5, "CONE", [80.0, 40.0]],
	"forearm_L": ["hand_L", 0.036, 1.8, "HINGE", [-3.0, 135.0]],
	"forearm_R": ["hand_R", 0.036, 1.8, "HINGE", [-3.0, 135.0]],
	"thigh_L": ["shin_L", 0.07, 8.0, "CONE", [55.0, 18.0]],
	"thigh_R": ["shin_R", 0.07, 8.0, "CONE", [55.0, 18.0]],
	"shin_L": ["foot_L", 0.05, 4.0, "HINGE", [-130.0, 3.0]],
	"shin_R": ["foot_R", 0.05, 4.0, "HINGE", [-130.0, 3.0]],
	"foot_L": [Vector3(0, -0.05, 0.13), 0.035, 1.2, "HINGE", [-35.0, 25.0]],
	"foot_R": [Vector3(0, -0.05, 0.13), 0.035, 1.2, "HINGE", [-35.0, 25.0]],
}


## Let go of `skeleton`: it keeps moving at `velocity`, and the limb nearest `at` gets `impulse`.
static func start(skeleton: Skeleton3D, velocity: Vector3, at: Vector3, impulse: Vector3) -> Ragdoll:
	var doll := Ragdoll.new()
	# joints measure their limits from the pose they are made in, so make them in the rest pose
	var pose: Array[Transform3D] = []
	for b in skeleton.get_bone_count():
		pose.append(skeleton.get_bone_pose(b))
	skeleton.reset_bone_poses()
	skeleton.force_update_all_bone_transforms()
	skeleton.add_child(doll)
	for bone: String in PARTS:
		doll._add_part(skeleton, bone)
	for b in skeleton.get_bone_count():
		skeleton.set_bone_pose(b, pose[b])
	skeleton.force_update_all_bone_transforms()
	doll.physical_bones_start_simulation()

	var nearest: PhysicalBone3D = null
	for part: PhysicalBone3D in doll.get_children():
		part.linear_velocity = velocity
		if nearest == null or part.global_position.distance_to(at) < nearest.global_position.distance_to(at):
			nearest = part
	nearest.apply_impulse(impulse * 0.6, at - nearest.global_position)
	(doll.get_node("chest") as PhysicalBone3D).apply_central_impulse(impulse * 0.4)
	return doll


## What is beyond this bone's break has come off: it must no longer bump into things.
func lose(bone: String) -> void:
	var side := bone.right(2)
	for part: String in {"neck": ["head"], "upper_arm": ["forearm"], "thigh": ["shin", "foot"], "shin": ["foot"]}.get(bone.trim_suffix("_L").trim_suffix("_R"), []):
		var lost: PhysicalBone3D = get_node(part if part == "head" else part + side)
		lost.collision_layer = 0
		lost.collision_mask = 0
		lost.mass = 0.2


## Pushed away from an explosion.
func blast(center: Vector3, strength: float) -> void:
	for part: PhysicalBone3D in get_children():
		var away := part.global_position - center
		var push := strength / (1.0 + away.length_squared() * 0.35)
		part.linear_velocity += (away.normalized() + Vector3.UP * 0.55).normalized() * push * randf_range(0.8, 1.2)
		part.angular_velocity += Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * push * 0.5


## Muscles cramping from an electric shock.
func twitch(amount: float) -> void:
	for part: PhysicalBone3D in get_children():
		if randf() < 0.5:
			part.apply_impulse(Vector3(randfn(0, 1), randfn(0.15, 1), randfn(0, 1)) * part.mass * amount, part.global_basis.y * 0.1)


func _add_part(skeleton: Skeleton3D, bone: String) -> void:
	var spec: Array = PARTS[bone]
	var joint_at := skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
	var end: Vector3 = spec[0] if spec[0] is Vector3 else \
		skeleton.get_bone_global_rest(skeleton.find_bone(spec[0])).origin - joint_at
	if bone.begins_with("forearm"):
		end *= 1.5       # reach over the hand, which has no body of its own
	var along := end.normalized()
	var side := along.cross(Vector3.BACK if absf(along.z) < 0.7 else Vector3.UP).normalized()

	var part := PhysicalBone3D.new()
	part.name = bone
	part.bone_name = bone
	part.mass = spec[2]
	part.friction = 0.9
	part.bounce = 0.0
	part.linear_damp = 0.15
	part.angular_damp = 2.5
	part.collision_layer = LAYER
	part.collision_mask = WORLD
	part.can_sleep = true
	# bones have no rotation of their own at rest; the body's Y runs along the limb
	var body := Transform3D(Basis(side, along, side.cross(along)), end / 2)
	part.body_offset = body
	if spec[3] == "CONE":       # twists about X: along the limb
		part.joint_offset = body.affine_inverse() * Transform3D(Basis(along, side, along.cross(side)), Vector3.ZERO)
		part.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
		part.set("joint_constraints/swing_span", spec[4][0])
		part.set("joint_constraints/twist_span", spec[4][1])
	elif spec[3] == "HINGE":    # turns about Z: the person's left-right axis
		part.joint_offset = body.affine_inverse() * Transform3D(Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT), Vector3.ZERO)
		part.joint_type = PhysicalBone3D.JOINT_TYPE_HINGE
		part.set("joint_constraints/angular_limit_enabled", true)
		part.set("joint_constraints/angular_limit_lower", spec[4][0])
		part.set("joint_constraints/angular_limit_upper", spec[4][1])

	var shape := CollisionShape3D.new()
	if bone in ["pelvis", "spine", "chest"]:
		var box := BoxShape3D.new()
		box.size = Vector3(0.3 if bone != "spine" else 0.26, end.length(), 0.19)
		shape.shape = box
	else:
		var capsule := CapsuleShape3D.new()
		capsule.radius = spec[1]
		capsule.height = maxf(end.length(), spec[1] * 2.0)
		shape.shape = capsule
	part.add_child(shape)
	add_child(part)
