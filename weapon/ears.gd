class_name Ears
extends Node
## What a shot does to your hearing: an echo that fits the room, the bang coming back off the buildings
## around you outdoors, and a ringing when it is loud indoors or something blows up close by.

var _tone := AudioStreamPlayer.new()
var _echo: AudioEffectReverb
var _muffle: AudioEffectLowPassFilter
var _at := -1
var _room := 0.0                # 0 outside, 1 in a small room
var _ring := 0.0
var _next := 0.0
var _walls: Array[Vector3] = []     # where the buildings round you are, for the bang to come back from
var _turn := 0


func _ready() -> void:
	_tone.stream = load("res://weapon/ringing.wav")
	_tone.volume_db = -80.0
	add_child(_tone)
	_tone.finished.connect(func() -> void:
		if _ring > 0.0:
			_tone.play())
	_echo = AudioServer.get_bus_effect(AudioServer.get_bus_index("Guns"), 0)
	_muffle = AudioEffectLowPassFilter.new()
	var world := _world()
	_at = AudioServer.get_bus_effect_count(world)
	AudioServer.add_bus_effect(world, _muffle)
	AudioServer.set_bus_effect_enabled(world, _at, false)
	if AudioServer.get_bus_index(&"Tail") < 0:          # echoes off buildings: dull and a little smeared
		var tail := AudioServer.bus_count
		AudioServer.add_bus(tail)
		AudioServer.set_bus_name(tail, &"Tail")
		AudioServer.set_bus_send(tail, &"Guns")
		var dull := AudioEffectLowPassFilter.new()
		dull.cutoff_hz = 2600.0
		AudioServer.add_bus_effect(tail, dull)


static func _world() -> int:
	return maxi(0, AudioServer.get_bus_index(&"World"))


func _exit_tree() -> void:
	var world := _world()
	for i in range(AudioServer.get_bus_effect_count(world) - 1, -1, -1):
		if AudioServer.get_bus_effect(world, i) == _muffle:
			AudioServer.remove_bus_effect(world, i)


func indoors() -> float:
	return _room


func shot(loud: float) -> void:
	if loud < 30.0 or not Settings.ear_ringing:
		return
	_ring = minf(1.0, _ring + _room * loud / 60.0 * 0.16)
	if _ring > 0.15 and not _tone.playing:
		_tone.play()


## Something blew up `far` metres away.
func blast(far: float) -> void:
	if not Settings.ear_ringing or far > 30.0:
		return
	_ring = minf(1.0, _ring + clampf(1.0 - far / 30.0, 0.0, 1.0) * 1.1)
	if _ring > 0.15 and not _tone.playing:
		_tone.play()


## Outdoors the bang comes back off every building near enough, later and duller the farther it is.
func tail(stream: AudioStream, loud: float, from: Vector3) -> void:
	if _room > 0.6 or stream == null:
		return
	var near := _walls.duplicate()
	near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
	var n := 0
	for wall: Vector3 in near:
		var far := wall.distance_to(from)
		if far < 4.0:
			continue
		var back := AudioStreamPlayer3D.new()
		back.stream = stream
		back.bus = &"Tail"
		back.unit_size = 14.0
		back.max_db = 0.0
		back.volume_db = -4.0 - 16.0 * log(far / 6.0) / log(10.0) + (loud - 60.0) * 0.08
		back.pitch_scale = randf_range(0.96, 1.0)
		add_child(back)
		back.global_position = wall
		get_tree().create_timer(2.0 * far / 343.0, false).timeout.connect(back.play)
		back.finished.connect(back.queue_free)
		n += 1
		if n >= 4:
			break


func run(delta: float, cam: Camera3D) -> void:
	_next -= delta
	_turn += 1
	if _turn % 6 == 0:                                   # the buildings around, a few rays at a time
		var space := cam.get_world_3d().direct_space_state
		var at := cam.global_position
		var found: Array[Vector3] = []
		for k in 12:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 12 + randf() * 0.4)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + dir * 70.0, Ragdoll.WORLD))
			if hit:
				found.append(hit.position as Vector3)
		_walls = found
	if _next <= 0.0:
		_next = 0.4
		var space := cam.get_world_3d().direct_space_state
		var shut := 0.0
		for dir: Vector3 in [Vector3.UP, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var far := 9.0 if dir == Vector3.UP else 12.0
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + dir * far, Ragdoll.WORLD))
			if hit:
				shut += (0.5 if dir == Vector3.UP else 0.125) * lerpf(1.0, 0.6, cam.global_position.distance_to(hit.position) / far)
			elif dir == Vector3.UP:
				shut -= 1.0
		var now := clampf(shut * 1.15, 0.0, 1.0)
		_room = lerpf(_room, now, 0.6)
		_echo.wet = lerpf(0.07, 0.34, _room)
		_echo.room_size = lerpf(0.9, 0.55, _room)
		_echo.damping = lerpf(0.75, 0.35, _room)
	_ring = maxf(0.0, _ring - delta * 0.11)
	var on := smoothstep(0.12, 0.8, _ring)
	var eye := cam.global_position                          # head under the water in the harbour: everything goes dull
	var under := Butcher.on and eye.y < Butcher.SURFACE and Butcher.BAY.has_point(Vector2(eye.x, eye.z))
	_tone.volume_db = linear_to_db(maxf(0.0001, on * 0.10))
	if _ring <= 0.0 and _tone.playing:
		_tone.stop()
	var where := -1
	var world := _world()
	for i in AudioServer.get_bus_effect_count(world):
		if AudioServer.get_bus_effect(world, i) == _muffle:
			where = i
	if where >= 0:
		AudioServer.set_bus_effect_enabled(world, where, on > 0.0 or under)
	_muffle.cutoff_hz = 380.0 if under else lerpf(16000.0, 1500.0, on)
