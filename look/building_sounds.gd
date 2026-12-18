class_name BuildingSounds
extends Node
## What you hear inside a building: in the café people talking, cups clinking and the coffee machine; in the shops
## quiet music, checkout beeps and the fridges; in the flats the neighbours through the walls (a TV, footsteps
## upstairs, a toilet, a door). Only while you are in there, and nothing once the place has emptied in a panic.

var game: Node
var _room: Room
var _tone: AudioStreamPlayer3D         # the sound of the place, looping
var _next := 2.0
var _check := 0.0


func _ready() -> void:
	if AudioServer.get_bus_index(&"Neighbours") < 0:        # through a wall: only the low half gets here
		var b := AudioServer.bus_count
		AudioServer.add_bus(b)
		AudioServer.set_bus_name(b, &"Neighbours")
		AudioServer.set_bus_send(b, &"World")
		var wall := AudioEffectLowPassFilter.new()
		wall.cutoff_hz = 520.0
		AudioServer.add_bus_effect(b, wall)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		var now := _room_of(cam.global_position)
		if now != _room:
			_room = now
			_set_tone()
	if _room == null:
		return
	_next -= delta
	if _next <= 0.0:
		_next = randf_range(2.5, 8.0)
		_now_and_then(cam)


func _room_of(at: Vector3) -> Room:
	for r: Room in Room.all:
		if not is_instance_valid(r):
			continue
		var local := r.to_local(at)
		var high: float = Room.HIGH * ((r.get("floors") + 1) if r is Apartments else 1)
		if local.x > 0.0 and local.x < r.wide and local.z < 0.0 and local.z > -r.deep and local.y > -0.5 and local.y < high:
			return r
	return null


## How busy it is: nobody left inside, no chatter.
func _busy() -> bool:
	var people: Array = _room._people.filter(func(p: Node3D) -> bool: return is_instance_valid(p) and p is Npc and p.state < Npc.State.FLEE) if "_people" in _room else []
	return _room is Apartments or not people.is_empty() or randf() < 0.3


func _set_tone() -> void:
	if _tone:
		_tone.queue_free()
		_tone = null
	if _room == null:
		return
	var file := ""
	var volume := -20.0
	if _room is Cafe:
		file = "sounds/inside/murmur.wav"
		volume = -14.0
	elif _room is Grocery or _room is Pharmacy:
		file = "sounds/mall_music.wav"
		volume = -27.0
	if file == "":
		return
	var s: AudioStreamWAV = load("res://" + file).duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	_tone = AudioStreamPlayer3D.new()
	_tone.stream = s
	_tone.volume_db = volume
	_tone.unit_size = 10.0
	_tone.bus = &"World"
	_room.add_child(_tone)
	_tone.position = Vector3(_room.wide / 2.0, 2.0, -_room.deep / 2.0)
	_tone.play(randf() * 5.0)


func _now_and_then(cam: Camera3D) -> void:
	var near := cam.global_position + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
	if _room is Cafe:
		if not _busy():
			return
		if randf() < 0.7:
			Gore.here.sound("sounds/inside/clink_%d.wav" % randi_range(0, 2), near, -16.0, randf_range(0.9, 1.15), &"World", 3.0)
		else:
			Gore.here.sound("sounds/steam.wav", _room.to_global(Vector3(_room.wide * 0.8, 1.1, -2.0)), -18.0, randf_range(0.95, 1.05), &"World", 3.0)
	elif _room is Grocery or _room is Pharmacy:
		if randf() < 0.6 and _busy():
			var till := _room.to_global(Vector3(_room.wide * 0.25, 1.0, -1.5))
			for i in randi_range(1, 3):                 # somebody's shopping going through the till
				get_tree().create_timer(i * randf_range(0.5, 0.9), false).timeout.connect(func() -> void:
					Gore.here.sound("sounds/inside/beep_%d.wav" % (0 if randf() < 0.8 else 1), till, -20.0, 1.0, &"World", 3.0))
	elif _room is Apartments:
		var up := cam.global_position + Vector3(randf_range(-3, 3), 2.8, randf_range(-3, 3))
		match randi() % 5:
			0, 1:                                   # somebody walking about upstairs
				for i in randi_range(4, 9):
					get_tree().create_timer(i * randf_range(0.5, 0.6), false).timeout.connect(func() -> void:
						Gore.here.sound("sounds/steps/wood_%03d.wav" % randi_range(0, 4), up + Vector3(i * 0.6, 0, 0), -4.0, 0.8, &"Neighbours", 4.0))
			2:
				Gore.here.sound("sounds/television.wav", cam.global_position + Vector3(randf_range(-6, 6), 0.5, randf_range(-6, 6)).normalized() * 6.0, -6.0, 1.0, &"Neighbours", 4.0)
			3:
				Gore.here.sound("sounds/flush.wav", up - Vector3(0, 2.5, 0) + Vector3(4, 0, 0), -6.0, 1.0, &"Neighbours", 4.0)
			4:
				Gore.here.sound("sounds/door.wav", up - Vector3(0, 2.5, 0) + Vector3(-4, 0, 3), -4.0, randf_range(0.85, 1.0), &"Neighbours", 4.0)
