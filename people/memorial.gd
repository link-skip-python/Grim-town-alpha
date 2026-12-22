class_name Memorial
extends Node3D
## Flowers, candles and a picture where somebody died.

static var all: Array[Memorial] = []

var who := ""                   # whose

var _flames: Array[MeshInstance3D] = []
var _light := OmniLight3D.new()


static func at(place: Vector3, who: String, parent: Node3D) -> void:
	if all.size() >= 6:
		all.pop_front().queue_free()
	var out := Memorial.new()
	parent.add_child(out)
	out.global_position = place
	out.rotation.y = hash(who) % 628 / 100.0
	out.who = who
	out._build(who)
	all.append(out)


func _exit_tree() -> void:
	all.erase(self)


func _build(who: String) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(who)
	var wax := Room.plain(Color(0.55, 0.50, 0.40), 0.5, 0.0, true)
	wax.subsurf_scatter_enabled = true
	wax.subsurf_scatter_strength = 0.5
	var fire := Room.glow(Color(1.0, 0.62, 0.18), 4.0)
	for i in 7:
		var tall := dice.randf_range(0.06, 0.16)
		var spot := Vector3(sin(i * 0.9 - 2.7) * dice.randf_range(0.34, 0.5), 0, cos(i * 0.9 - 2.7) * 0.28 + 0.1)
		var candle := _add(Belongings._tube(0.024, 0.025, tall, spot + Vector3(0, tall / 2, 0), wax))
		candle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var flame := SphereMesh.new()
		flame.radius = 0.007
		flame.height = 0.034
		flame.radial_segments = 8
		flame.rings = 5
		_flames.append(_add([flame, fire, Transform3D(Basis.IDENTITY, spot + Vector3(0, tall + 0.018, 0))]))
	# bunches of flowers in paper
	var green := Room.plain(Color(0.06, 0.16, 0.04), 0.9, 0.0, true)
	var paper := Room.plain(Color(0.34, 0.30, 0.22), 0.9, 0.0, true)
	for bunch in 4:
		var n := Node3D.new()
		n.position = Vector3(-0.40 + bunch * 0.2, 0.05, dice.randf_range(-0.02, 0.1))
		n.rotation = Vector3(-1.25, dice.randf_range(-0.6, 0.6), 0, )
		add_child(n)
		_add(Belongings._tube(0.07, 0.018, 0.26, Vector3(0, -0.04, 0), paper), n)
		var petals := Room.plain([Color(0.72, 0.04, 0.05), Color(0.9, 0.88, 0.84), Color(0.85, 0.55, 0.05), Color(0.62, 0.20, 0.45)][dice.randi() % 4], 0.75, 0.0, true)
		for k in 13:
			var a := k * 2.4
			var off := Vector3(sin(a), 0, cos(a)) * 0.026 * sqrt(float(k))
			var ball := SphereMesh.new()
			ball.radius = dice.randf_range(0.024, 0.032)
			ball.height = ball.radius * 1.4
			ball.radial_segments = 10
			ball.rings = 5
			_add([ball, petals, Transform3D(Basis.IDENTITY, off + Vector3(0, 0.135 - off.length() * 0.5, 0))], n)
			_add(Belongings._tube(0.002, 0.002, 0.12, off * 0.7 + Vector3(0, 0.06, 0), green), n)
	# the picture
	var frame := Node3D.new()
	frame.position = Vector3(0, 0.20, -0.16)
	frame.rotation.x = -0.28
	add_child(frame)
	_add(Belongings._box(Vector3(0.30, 0.25, 0.018), Vector3.ZERO, Room.plain(Color(0.03, 0.022, 0.016), 0.4, 0.0, true)), frame)
	_add(Belongings._box(Vector3(0.26, 0.21, 0.004), Vector3(0, 0, 0.009), Room.plain(Color(0.50, 0.48, 0.44), 0.8, 0.0, true)), frame)
	for line: Array in [[who, 0.035, 46, Color(0.06, 0.05, 0.05)], ["forever in our hearts", -0.045, 20, Color(0.25, 0.22, 0.2)]]:
		var text := Label3D.new()
		text.text = line[0]
		text.font_size = line[2] * 2
		text.pixel_size = 0.0006
		text.modulate = line[3]
		text.outline_size = 0
		text.position = Vector3(0, line[1], 0.0125)
		text.shaded = true
		frame.add_child(text)
	_light.light_color = Color(1.0, 0.6, 0.25)
	_light.omni_range = 2.4
	_light.position = Vector3(0, 0.35, 0.25)
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 22.0
	add_child(_light)


func _add(part: Array, parent: Node3D = self) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = part[0]
	m.material_override = part[1]
	m.transform = part[2]
	m.visibility_range_end = 45.0
	parent.add_child(m)
	return m


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	_light.light_energy = 0.28 + 0.07 * sin(t * 9.0) + 0.05 * sin(t * 23.0)
	for i in _flames.size():
		_flames[i].scale = Vector3(1, 1.0 + 0.22 * sin(t * 11.0 + i * 2.0), 1)
