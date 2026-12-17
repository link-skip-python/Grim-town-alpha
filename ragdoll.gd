class_name Ragdoll
extends PhysicalBoneSimulator3D
## A physics body for every limb of a person, jointed like a real one. It takes over from the
## animation in whatever pose the person is in.

const LAYER := 16
const WORLD := 1 | 8          # walls and props, and the ground
const FRESH := 64             # a body that has only just gone limp

## Parts so close to each other that they always touch, besides those that share a joint.
const CLOSE := [["pelvis", "chest"], ["thigh_L", "spine"], ["thigh_R", "spine"], ["head", "spine"]]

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


var _tick := 0
var _apart: Array[Array] = []        # pairs that overlapped from the start: they collide once they are clear of each other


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
	doll._never_touch()
	doll.physical_bones_start_simulation()

	var nearest: PhysicalBone3D = null
	for part: PhysicalBone3D in doll.get_children():
		part.linear_velocity = velocity
		if nearest == null or part.global_position.distance_to(at) < nearest.global_position.distance_to(at):
			nearest = part
	nearest.apply_impulse(impulse * 0.6, at - nearest.global_position)
	(doll.get_node("chest") as PhysicalBone3D).apply_central_impulse(impulse * 0.4)
	return doll


func _never_touch() -> void:
	var pairs := CLOSE.duplicate()
	for bone: String in PARTS:
		if bone != "pelvis":
			var to: String = {"spine": "pelvis", "chest": "spine", "head": "chest", "upper_arm": "chest", "forearm": "upper_arm",
				"thigh": "pelvis", "shin": "thigh", "foot": "shin"}[bone.trim_suffix("_L").trim_suffix("_R")]
			pairs.append([bone, to + bone.right(2) if to in ["upper_arm", "thigh", "shin"] else to])
	for pair: Array in pairs:
		_ignore(get_node(pair[0]), get_node(pair[1]), true)


static func _ignore(a: PhysicsBody3D, b: PhysicsBody3D, yes: bool) -> void:
	if yes:
		a.add_collision_exception_with(b)
		b.add_collision_exception_with(a)
	else:
		a.remove_collision_exception_with(b)
		b.remove_collision_exception_with(a)


## A moment after going limp the limbs start to collide, with each other and with other bodies. What
## overlaps at that time (a hand on the hip) would be flung apart, so it has to come free first.
func _physics_process(delta: float) -> void:
	_tick += 1
	if _tone > 0.0 and _goal.is_empty():
		_hold_on(delta)
	if _tick == 2:
		for part: PhysicalBone3D in get_children():
			if part.collision_layer == 0:
				continue
			var known := part.get_collision_exceptions()
			for other in _touching(part):
				if other != part and not other in known:
					_ignore(part, other, true)
					_apart.append([part, other])
	elif _tick == 3:              # by now everybody who fell at the same time has looked as well
		for part: PhysicalBone3D in get_children():
			if part.collision_layer != 0:
				part.collision_layer = LAYER
				part.collision_mask = WORLD | LAYER
	elif _tick % 6 == 0 and not _apart.is_empty():
		var touching := {}
		for i in range(_apart.size() - 1, -1, -1):
			var a = _apart[i][0]
			var b = _apart[i][1]
			if not is_instance_valid(b):
				_apart.remove_at(i)
				continue
			if not touching.has(a):
				touching[a] = _touching(a)
			if not b in touching[a]:
				_ignore(a, b, false)
				_apart.remove_at(i)


func _touching(part: PhysicalBone3D) -> Array[PhysicsBody3D]:
	var shape: CollisionShape3D = part.get_child(0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.transform = shape.global_transform
	query.collision_mask = LAYER | FRESH
	query.margin = 0.004
	var out: Array[PhysicsBody3D] = []
	for hit in part.get_world_3d().direct_space_state.intersect_shape(query, 48):
		if hit.collider is PhysicsBody3D:
			out.append(hit.collider)
	return out


# -- the last bit of strength ------------------------------------------------------------------------------

## Nobody drops like a puppet: for a moment the muscles still hold, the knees give way first.
const HOLDS := {"spine": ["pelvis", 1.0], "chest": ["spine", 1.0], "head": ["chest", 0.8], "upper_arm_L": ["chest", 0.6], "upper_arm_R": ["chest", 0.6],
	"forearm_L": ["upper_arm_L", 0.7], "forearm_R": ["upper_arm_R", 0.7], "thigh_L": ["pelvis", 0.35], "thigh_R": ["pelvis", 0.35], "shin_L": ["thigh_L", 0.22], "shin_R": ["thigh_R", 0.22],
	"foot_L": ["shin_L", 0.5], "foot_R": ["shin_R", 0.5]}
var _tone := 0.0
var _tone_time := 0.8
var _bent := {}


func tense(time: float) -> void:
	_tone_time = time
	_tone = time
	for bone: String in HOLDS:
		var part: PhysicalBone3D = get_node(bone)
		var to: PhysicalBone3D = get_node(HOLDS[bone][0])
		_bent[bone] = to.global_basis.orthonormalized().inverse() * part.global_basis.orthonormalized()


func _hold_on(delta: float) -> void:
	_tone -= delta
	var left := clampf(_tone / _tone_time, 0.0, 1.0)
	for bone: String in HOLDS:
		var part: PhysicalBone3D = get_node(bone)
		var to: PhysicalBone3D = get_node(HOLDS[bone][0])
		if part.collision_layer == 0 or to.collision_layer == 0:
			continue
		var turn := (to.global_basis.orthonormalized() * (_bent[bone] as Basis) * part.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
		if turn.w < 0.0:
			turn = -turn
		var want := to.angular_velocity
		if turn.get_angle() > 0.01:
			want += turn.get_axis() * minf(turn.get_angle() * 9.0, 6.0)
		part.angular_velocity = part.angular_velocity.lerp(want, left * float(HOLDS[bone][1]) * 0.35)


var _goal: Array[Transform3D] = []      # where the host says every bone is


func aim_for(goal: Array[Transform3D]) -> void:
	_goal = goal


## Let physics carry the body to where it is on the host's PC.
func follow(skeleton: Skeleton3D) -> void:
	if _goal.is_empty() or _tick < 2:
		return
	var far := 0.0
	for part: PhysicalBone3D in get_children():
		far = maxf(far, part.global_position.distance_to((_goal[skeleton.find_bone(part.bone_name)] * part.body_offset).origin))
	if far < 0.015:
		return
	for part: PhysicalBone3D in get_children():
		if part.collision_layer == 0:
			continue
		var goal := _goal[skeleton.find_bone(part.bone_name)] * part.body_offset
		var off := goal.origin - part.global_position
		if far > 1.5:
			part.global_transform = goal
			part.linear_velocity = Vector3.ZERO
			part.angular_velocity = Vector3.ZERO
			continue
		var turn := (goal.basis.orthonormalized() * part.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
		if turn.w < 0.0:
			turn = -turn
		part.linear_velocity = off * 18.0
		part.angular_velocity = turn.get_axis() * turn.get_angle() * 18.0 if turn.get_angle() > 0.01 else Vector3.ZERO


## What is beyond this bone's break has come off: it must no longer bump into things.
func lose(bone: String) -> void:
	var side := bone.right(2)
	for part: String in {"neck": ["head"], "upper_arm": ["forearm"], "thigh": ["shin", "foot"], "shin": ["foot"]}.get(bone.trim_suffix("_L").trim_suffix("_R"), []):
		var lost: PhysicalBone3D = get_node(part if part == "head" else part + side)
		lost.collision_layer = 0
		lost.collision_mask = 0
		lost.mass = 0.2


## Torn in half: only these parts still count.
func keep_only(bones: Array) -> void:
	for part: PhysicalBone3D in get_children():
		if not String(part.name) in bones:
			part.collision_layer = 0
			part.collision_mask = 0
			part.mass = 0.2
			part.gravity_scale = 0.2


## A broken leg or arm bends where it should not.
func snap(bone: String) -> void:
	var part: PhysicalBone3D = get_node_or_null(bone)
	if part and part.joint_type == PhysicalBone3D.JOINT_TYPE_HINGE:
		part.set("joint_constraints/angular_limit_lower", -140.0)
		part.set("joint_constraints/angular_limit_upper", 140.0)
	elif part and part.joint_type == PhysicalBone3D.JOINT_TYPE_CONE:
		part.set("joint_constraints/swing_span", 120.0)


## Hours go by quickly here: a body that has been dead for a while gets stiff.
func stiffen(amount: float) -> void:
	for part: PhysicalBone3D in get_children():
		part.angular_damp = lerpf(2.5, 26.0, amount)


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


## Rolling over the ground, about the spine.
func roll(speed: float) -> void:
	var hips := get_node_or_null("pelvis") as PhysicalBone3D
	var chest := get_node_or_null("chest") as PhysicalBone3D
	if hips == null or chest == null:
		return
	var along := (chest.global_position - hips.global_position).normalized()
	var over := along.cross(Vector3.UP) * -1.0
	for bone: String in ["pelvis", "spine", "chest"]:
		var part := get_node_or_null(bone) as PhysicalBone3D
		if part and part.collision_layer != 0:
			part.angular_velocity = part.angular_velocity.lerp(along * speed, 0.35)
			part.linear_velocity = part.linear_velocity.lerp(over * speed * 0.14 + Vector3.UP * minf(part.linear_velocity.y, 0.6), 0.2)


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
	part.collision_layer = FRESH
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
