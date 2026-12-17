class_name BloodBar
extends Control
## How far the loading is: a glass tube that fills with blood, which leaks out below.

var value := 0.0                 # 0 to 1
var _shown := 0.0
var _time := 0.0
var _drips: Array[Dictionary] = []


func _init() -> void:
	custom_minimum_size = Vector2(620, 190)
	for i in 15:
		_drips.append({"at": (i + 0.5) / 15.0 + randf_range(-0.02, 0.02), "wide": randf_range(2.5, 6.5), "long": 0.0, "most": randf_range(18, 95), "slow": randf_range(5, 20), "drop": -1.0})


func _process(delta: float) -> void:
	_time += delta
	_shown = move_toward(lerpf(_shown, value, 1.0 - exp(-5.0 * delta)), value, delta * 0.02)
	for d in _drips:
		if d.at < _shown:
			d.long = move_toward(d.long, d.most, d.slow * delta * (1.0 + sin(_time * 1.3 + d.at * 40.0) * 0.7))
		if d.drop >= 0.0:
			d.drop += delta
			if d.drop > 0.8:
				d.drop = -1.0
		elif d.long > d.most * 0.9 and randf() < delta * 0.5:
			d.drop = 0.0
	queue_redraw()


func _draw() -> void:
	const TALL := 34.0
	var dark := Color(0.20, 0.004, 0.006)
	var red := Color(0.42, 0.008, 0.012)
	var shine := Color(0.85, 0.25, 0.22, 0.55)
	draw_rect(Rect2(0, 0, size.x, TALL), Color(0.05, 0.045, 0.04))
	var full := _shown * size.x
	if full > 2.0:
		var edge := PackedVector2Array([Vector2(0, 2)])
		for i in 9:                       # the front swells and sinks
			var y := 2.0 + (TALL - 4.0) * i / 8.0
			edge.append(Vector2(clampf(full + sin(_time * 2.1 + i * 0.9) * 3.0 + 5.0 * sin(PI * i / 8.0), 1.0, size.x), y))
		edge.append(Vector2(0, TALL - 2.0))
		draw_colored_polygon(edge, red)
		draw_rect(Rect2(0, TALL * 0.62, maxf(full - 4.0, 0.0), TALL * 0.32), Color(dark, 0.55))
		draw_rect(Rect2(6, 7, maxf(full - 16.0, 0.0), 2.5), shine)
	for d in _drips:
		if d.long < 1.0:
			continue
		var x: float = d.at * size.x
		var w: float = d.wide
		var end: float = TALL + d.long
		draw_colored_polygon(PackedVector2Array([Vector2(x - w * 1.9, TALL - 1), Vector2(x + w * 1.9, TALL - 1), Vector2(x + w * 0.6, TALL + minf(9.0, d.long)), Vector2(x + w * 0.42, end), Vector2(x - w * 0.42, end), Vector2(x - w * 0.6, TALL + minf(9.0, d.long))]), red)
		draw_circle(Vector2(x, end), w * 0.75, red)
		draw_circle(Vector2(x - w * 0.22, end - w * 0.2), w * 0.18, shine)
		if d.drop >= 0.0:
			draw_circle(Vector2(x, end + 260.0 * d.drop * d.drop), w * 0.55, red)
	draw_rect(Rect2(0, 0, size.x, TALL), Color(0.45, 0.42, 0.38, 0.7), false, 2.0)
