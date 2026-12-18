class_name Ambience
extends Node3D
## The town around you: birds by day, gusts of wind, car horns a few streets away, and in a downpour lightning
## with its thunder coming later the farther off it struck. All of it goes through the "Outside" bus, which
## turns dull and quiet when you are indoors, together with the city hum and the rain.

var game: Node
var _next := {"birds": 2.0, "wind": 12.0, "horn": 9.0, "thunder": 25.0}
var _outside := -1
var _dull: AudioEffectLowPassFilter
var _flash := 0.0


func _ready() -> void:
	_outside = AudioServer.get_bus_index(&"Outside")
	if _outside < 0:
		_outside = AudioServer.bus_count
		AudioServer.add_bus(_outside)
		AudioServer.set_bus_name(_outside, &"Outside")
		AudioServer.set_bus_send(_outside, &"World")
		_dull = AudioEffectLowPassFilter.new()
		_dull.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(_outside, _dull)
	else:
		_dull = AudioServer.get_bus_effect(_outside, 0)


## In or out: 0 out in the open, 1 deep inside.
func _inside() -> float:
	if game and game.player and game.player.weapon:
		return game.player.weapon._ears.indoors()
	return 0.0


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var inside := _inside()                                   # indoors: muffled, and quieter
	_dull.cutoff_hz = lerpf(_dull.cutoff_hz, lerpf(20000.0, 650.0, inside), 1.0 - exp(-3.0 * delta))
	var goal := -9.0 * inside + linear_to_db(maxf(Settings.town, 0.0001))
	AudioServer.set_bus_volume_db(_outside, lerpf(AudioServer.get_bus_volume_db(_outside), goal, 1.0 - exp(-3.0 * delta)))
	var rain: float = game.weather.amount if game and game.weather else 0.0
	for k: String in _next:
		_next[k] -= delta
	if _next.birds < 0.0:
		_next.birds = randf_range(3.0, 9.0) * (1.0 + rain * 4.0)
		if rain < 0.4:
			_play("birds_%d" % randi_range(0, 5), _around(cam, 12.0, 38.0, randf_range(5.0, 12.0)), -10.0, randf_range(0.9, 1.15))
	if _next.wind < 0.0:
		_next.wind = randf_range(18.0, 45.0) * (1.0 - rain * 0.5)
		var gust := _play("wind_%d" % randi_range(0, 2), Vector3.ZERO, -14.0 + rain * 5.0, randf_range(0.85, 1.1), false)
		gust.name = "wind"
	if _next.horn < 0.0:
		_next.horn = randf_range(14.0, 40.0)
		_play("horn_%d" % randi_range(0, 2), _around(cam, 55.0, 110.0, 1.0), -4.0, randf_range(0.95, 1.05))
	if _next.thunder < 0.0:
		_next.thunder = randf_range(18.0, 50.0)
		if rain > 0.6:
			_strike(cam)
	if _flash > 0.0 and game.look:
		_flash = maxf(0.0, _flash - delta * 6.0)
		game.look.env.background_energy_multiplier = lerpf(game.look.env.background_energy_multiplier, 0.8 + _flash * 3.0, 0.9)


## Lightning somewhere 0.5 to 6 km away; the thunder takes as long to come as the sound needs to get here.
func _strike(cam: Camera3D) -> void:
	var far := randf_range(500.0, 6000.0)
	if far < 2500.0:
		_flash = 1.0 - far / 2500.0
	await get_tree().create_timer(far / 343.0, false).timeout
	_play("thunder_%d" % randi_range(0, 2), Vector3.ZERO, lerpf(-2.0, -20.0, far / 6000.0), randf_range(0.85, 1.1), false)


func _around(cam: Camera3D, near: float, far: float, high: float) -> Vector3:
	var a := randf() * TAU
	return cam.global_position * Vector3(1, 0, 1) + Vector3(cos(a), 0, sin(a)) * randf_range(near, far) + Vector3.UP * high


func _play(file: String, at: Vector3, volume: float, pitch: float, placed := true) -> Node:
	var out: Node
	var stream: AudioStream = load("res://sounds/ambience/%s.wav" % file)
	if placed:
		var p := AudioStreamPlayer3D.new()
		p.stream = stream
		p.volume_db = volume
		p.pitch_scale = pitch
		p.unit_size = 18.0
		p.max_db = 3.0
		p.bus = &"Outside"
		add_child(p)
		p.global_position = at
		p.play()
		out = p
	else:
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.volume_db = volume
		p.pitch_scale = pitch
		p.bus = &"Outside"
		add_child(p)
		p.play()
		out = p
	out.finished.connect(out.queue_free)
	return out
