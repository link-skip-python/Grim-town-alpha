class_name Pour
extends CPUParticles3D
## Blood running out of a wound in pulses, weaker and weaker. It feeds puddles where it lands.

var _age := 0.0
var _lasts := 6.0
var _force := 1.0
var _next := 0.25
var _puddle: Node3D
var _puddle_at := Vector3.INF
var _hole: Transform3D          # the wound, on the body part it belongs to
var _out := Vector3.FORWARD
var _speed := 0.0               # of the body, over the ground


## `strength`: 1 for a bullet hole, more for something worse. The wound opens towards -Z of this node.
func start(strength: float, seconds: float) -> void:
	_force = strength
	_lasts = seconds
	# The blood keeps the speed of the body it came from, so it falls next to somebody who runs
	# instead of hanging in the air behind them. Only the place follows, not the turning: down stays down.
	_hole = transform
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_follow(0.0)
	amount = int(170 * sqrt(strength))
	lifetime = 0.75
	fixed_fps = 90                        # an even stream, also when the game runs slowly
	local_coords = true
	spread = 2.5
	gravity = Vector3(0, -9.8, 0)
	emission_shape = EMISSION_SHAPE_SPHERE
	emission_sphere_radius = 0.0012 * strength
	scale_amount_min = 0.75
	scale_amount_max = 1.15
	particle_flag_align_y = true
	split_scale = true                    # the faster it falls the longer and thinner it gets
	scale_curve_x = _line(1.0, 0.55)
	scale_curve_y = _line(0.8, 5.0)
	scale_curve_z = _line(1.0, 0.55)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var drop := CapsuleMesh.new()         # drawn out along the way they fall: together they make a stream
	drop.radius = 0.0023 * sqrt(strength)
	drop.height = 0.036
	drop.radial_segments = 6
	drop.rings = 2
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.27, 0.006, 0.005)
	red.roughness = 0.22
	red.metallic_specular = 0.35
	drop.material = red
	mesh = drop


func _line(from: float, to: float) -> Curve:
	var c := Curve.new()
	c.max_value = maxf(from, to)
	c.add_point(Vector2(0, from), 0, to - from, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	c.add_point(Vector2(1, to), to - from, 0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	return c


func _follow(delta: float) -> void:
	var at: Transform3D = get_parent().get_global_transform_interpolated() * _hole
	if delta > 0.0:
		var moved := (at.origin - global_position) / delta
		_speed = lerpf(_speed, Vector2(moved.x, moved.z).length(), 1.0 - exp(-8.0 * delta))
	_out = -at.basis.z.normalized()
	global_transform = Transform3D(Basis.IDENTITY, at.origin)
	direction = _out


func _process(delta: float) -> void:
	_age += delta
	_follow(delta)
	var left := 1.0 - _age / _lasts
	if left <= 0.0:
		emitting = false
		if _age > _lasts + 1.0:
			queue_free()
		return
	var beat := pow(maxf(0.0, sin(_age * TAU * 1.35)), 3.0)        # the heart
	var run := clampf(_speed / 1.5, 0.0, 1.0)           # on the run: small drops close to the body
	scale_amount_min = lerpf(0.75, 0.2, run)
	scale_amount_max = lerpf(1.15, 0.45, run)
	var push := left * sqrt(_force) * (1.0 - 0.8 * run)
	initial_velocity_min = (0.4 + 0.9 * beat) * push
	initial_velocity_max = (0.5 + 1.15 * beat) * push
	_next -= delta
	if _next < 0.0:
		_next = 0.12
		_feed(left)


func _feed(left: float) -> void:
	if _speed < 0.4 and randf() < 0.12 and left < 0.8:
		Gore.here.sound("sounds/drip_%d.wav" % (randi() % 3), global_position, -6.0, randf_range(0.8, 1.2))
	var out := _out
	var from := global_position + Vector3(out.x, 0, out.z) * randf_range(0.02, 0.3) * left
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, Ragdoll.WORLD))
	if hit.is_empty():
		return
	if is_instance_valid(_puddle) and _puddle_at.distance_to(hit.position) < 0.28:
		var most := 0.55 * sqrt(_force)
		var grown := minf(most, _puddle.scale.x + 0.02 * left * _force)
		_puddle.scale = Vector3(maxf(_puddle.scale.x, grown), 1, maxf(_puddle.scale.z, grown))
		return
	# somewhere new: somebody who runs leaves a small spot here and there
	var running := _speed > 0.7
	if running and _puddle_at != Vector3.INF and _puddle_at.distance_to(hit.position) < randf_range(0.8, 1.8):
		return
	_puddle_at = hit.position
	_puddle = Gore.here.stain(hit.position, hit.normal, randf_range(0.04, 0.09) if running else randf_range(0.08, 0.16), "pool" if randf() < 0.5 else "")
