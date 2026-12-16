class_name Pour
extends Node3D
## Blood running out of a wound: spurts from an artery, a leak from the belly, and drops at the end.
## The heart races first, gets weaker, and stops when they die.

const EVERY := 1.0 / 40.0

var body: Body
var bone := 0
var heart := 1.0                # how much of it comes in spurts
var soaks := 0.0                # clothes: it takes this long before it comes through
var _also: Node3D               # the second bone that the skin there hangs on
var _share := 0.0
var _time := randf()            # of the heart
var _alive := 1.0
var _age := 0.0
var _lasts := 6.0
var _force := 1.0
var _next := 0.0
var _hole: Transform3D          # the wound, on the body part it belongs to
var _out := Vector3.FORWARD
var _moves := Vector3.ZERO      # how fast the wound itself moves
var _was: Array = []            # place and speed when it last came out
var _saved := 0.0               # ml, for the next drop
var _last_at := Vector3.INF


## `strength`: 1 for a bullet hole, more for something worse. The wound opens towards -Z of this node.
func start(strength: float, seconds: float) -> void:
	_force = strength
	_lasts = seconds * 1.7
	_hole = transform
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_follow(0.0)


func also(holder: Node3D, share: float) -> void:
	_also = holder
	_share = share


## True when it is over: the part of the body it came out of has gone.
func check() -> bool:
	if body and not body.still_there(_hole.origin, bone, _force):
		queue_free()
		return true
	return false


func _follow(delta: float) -> void:
	var at: Transform3D = get_parent().get_global_transform_interpolated() * _hole
	if is_instance_valid(_also):
		at = at.interpolate_with(_also.get_global_transform_interpolated() * _hole, _share)
	if delta > 0.0:
		_moves = _moves.lerp(((at.origin - global_position) / delta).limit_length(8.0), 1.0 - exp(-12.0 * delta))
	_out = -at.basis.z.normalized()
	global_transform = Transform3D(Basis.IDENTITY, at.origin)


func _process(delta: float) -> void:
	_age += delta
	_follow(delta)
	var left := 1.0 - _age / _lasts
	if left <= 0.0:
		queue_free()
		return
	if _age < soaks or not Settings.blood:
		return
	_next -= delta
	if _next > 0.0:
		return
	var span := EVERY - _next
	_next = EVERY
	span = minf(span, 0.08)
	var npc := body.get_parent() as Npc if is_instance_valid(body) else null
	_alive = move_toward(_alive, 0.0 if npc == null or npc.state == Npc.State.DEAD else 1.0, span * 0.3)
	_time += span * lerpf(0.8, 2.2, left)
	var beat := pow(maxf(0.0, sin(_time * TAU)), 2.5) * _alive * heart
	var ml := _force * left * (1.2 + 2.6 * heart + 20.0 * beat)            # per second
	var push := sqrt(_force) * (0.12 + 0.25 * heart + 2.3 * beat * sqrt(left))
	var speed := _out * push + _moves * 0.9
	var at := global_position + _out * 0.004
	var thick := sqrt(ml * 1e-6 / (PI * maxf(push, 0.3))) * 1.25
	if thick < 0.00085 or _age < soaks + 0.1:       # too little for a stream
		_was.clear()
		_saved += ml * span
		if _saved > 0.06:
			_drip(at, speed)
		return
	if _was and at.distance_to(_was[0]) < 0.5:
		var first: Vector3 = _was[1]
		var land := Drops.here.flight(at, speed)
		Drops.here.fling(_was[0], first, thick, land[0] if land else 1.5, span, 1.0, speed - first, at - _was[0])
		if land:
			_arrive(land, ml * span)
	_was = [at, speed]


func _drip(at: Vector3, speed: Vector3) -> void:
	var size := 0.0011 + 0.0011 * pow(minf(_saved, 1.0), 0.33)
	var ml := _saved
	_saved = 0.0
	var go := speed * 0.5
	var land := Drops.here.flight(at, go)
	Drops.here.fling(at, go, size, land[0] if land else 1.5)
	if land:
		_arrive(land, ml)


func _arrive(land: Array, ml: float) -> void:
	var at: Vector3 = land[1] + Vector3(randfn(0, 0.003), 0, randfn(0, 0.003))
	var fast: Vector3 = land[3]
	var moved := _last_at.distance_to(at)
	_last_at = at
	Drops.here.later(land[0], func() -> void:
		if moved > 0.035 or ml < 0.12:                 # somewhere new: a drop with its splash
			Blood.here.drop(at, land[2], fast, clampf(0.0045 + 0.005 * sqrt(ml * 4.0), 0.004, 0.016), 0.35)
		else:
			Blood.here.pour(at, land[2], ml)
		if fast.length() > 2.0 and randf() < 0.25:     # it jumps up again in tiny drops
			var away := Vector3(randfn(0, 1), 0, randfn(0, 1)).normalized()
			Blood.here.drop(at + away * randf_range(0.015, 0.09), land[2], away * 2.0 + Vector3.DOWN, randf_range(0.0012, 0.003), 0.2)
		if land[0] > 0.2 and randf() < 0.05:
			Gore.here.sound("sounds/drip_%d.wav" % (randi() % 3), at, -7.0, randf_range(0.8, 1.2)))
