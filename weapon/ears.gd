class_name Ears
extends Node
## What a shot does to your hearing: an echo that fits the room, and a ringing when it is loud indoors.

var _tone := AudioStreamPlayer.new()
var _echo: AudioEffectReverb
var _muffle: AudioEffectLowPassFilter
var _at := -1
var _room := 0.0                # 0 outside, 1 in a small room
var _ring := 0.0
var _next := 0.0


func _ready() -> void:
	_tone.stream = load("res://weapon/ringing.wav")
	_tone.volume_db = -80.0
	add_child(_tone)
	_tone.finished.connect(func() -> void:
		if _ring > 0.0:
			_tone.play())
	_echo = AudioServer.get_bus_effect(AudioServer.get_bus_index("Guns"), 0)
	_muffle = AudioEffectLowPassFilter.new()
	_at = AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, _muffle)
	AudioServer.set_bus_effect_enabled(0, _at, false)


func _exit_tree() -> void:
	for i in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
		if AudioServer.get_bus_effect(0, i) == _muffle:
			AudioServer.remove_bus_effect(0, i)


func indoors() -> float:
	return _room


func shot(loud: float) -> void:
	if loud < 30.0:
		return
	_ring = minf(1.0, _ring + _room * loud / 60.0 * 0.16)
	if _ring > 0.15 and not _tone.playing:
		_tone.play()


func run(delta: float, cam: Camera3D) -> void:
	_next -= delta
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
	_tone.volume_db = linear_to_db(maxf(0.0001, on * 0.10))
	if _ring <= 0.0 and _tone.playing:
		_tone.stop()
	var where := -1
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _muffle:
			where = i
	if where >= 0:
		AudioServer.set_bus_effect_enabled(0, where, on > 0.0)
	_muffle.cutoff_hz = lerpf(16000.0, 1500.0, on)
