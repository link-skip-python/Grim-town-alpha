class_name PoseBlend
extends SkeletonModifier3D
## Eases a skeleton out of a pose it was left in (lying limp on the ground) into its animation.

var from: Array[Transform3D] = []      # each bone relative to its parent
var left := 0.0
var _time := 1.0


func begin(pose: Array[Transform3D], time: float) -> void:
	from = pose
	_time = time
	left = time
	active = true


func _process_modification_with_delta(delta: float) -> void:
	left -= delta
	if left <= 0.0:
		active = false
		return
	var amount := smoothstep(0.0, 1.0, left / _time)
	var skeleton := get_skeleton()
	for b in from.size():
		skeleton.set_bone_pose(b, skeleton.get_bone_pose(b).interpolate_with(from[b], amount))
