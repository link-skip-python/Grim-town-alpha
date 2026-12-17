class_name Wheel
extends Control
## Hold Q: all weapons in a ring. Push the mouse towards one and let go.

const OUTER := 330.0
const INNER := 120.0

var weapon: Weapon
var open := false
var _pointing := Vector2.ZERO
var _over := -1
var _shown := 0.0
var _pictures: Array[Texture2D] = []
var _font: Font


func setup(p_weapon: Weapon) -> void:
	weapon = p_weapon
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_font = ThemeDB.fallback_font
	for i in Weapon.COUNT:
		_pictures.append(load("res://weapon/icons/%s.png" % (Weapon.FILES[i] if i else "pistol")))


func show_up() -> void:
	open = true
	_pointing = Vector2.ZERO
	_over = -1
	visible = true


## The mouse moves the choice instead of the view.
func point(by: Vector2) -> void:
	_pointing = (_pointing + by).limit_length(160.0)
	_over = -1
	if _pointing.length() > 34.0:
		var turn := fposmod(_pointing.angle() + PI / 2 + PI / Weapon.COUNT, TAU)
		_over = int(turn / TAU * Weapon.COUNT) % Weapon.COUNT
		if not weapon.allowed(_over):
			_over = -1


func choose() -> void:
	open = false
	if _over >= 0 and (_over != weapon._next or weapon.away):
		weapon.select(_over)


func _process(delta: float) -> void:
	_shown = move_toward(_shown, 1.0 if open else 0.0, delta * 9.0)
	visible = _shown > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	var all := get_viewport_rect().size
	var middle := all / 2 - global_position
	var big := minf(all.y / 1080.0, 1.4) * lerpf(0.9, 1.0, _shown)
	var fade := _shown
	var step := TAU / Weapon.COUNT
	for i in Weapon.COUNT:
		var from := i * step - PI / 2 - step / 2 + 0.012
		var to := from + step - 0.024
		var points := PackedVector2Array()
		for k in 9:
			points.append(middle + Vector2.from_angle(lerpf(from, to, k / 8.0)) * OUTER * big)
		for k in range(8, -1, -1):
			points.append(middle + Vector2.from_angle(lerpf(from, to, k / 8.0)) * INNER * big)
		var on := i == _over
		var can := weapon.allowed(i)
		draw_colored_polygon(points, Color(0.42, 0.03, 0.03, 0.82 * fade) if on else Color(0.13, 0.13, 0.14, 0.80 * fade))
		var at := middle + Vector2.from_angle(i * step - PI / 2) * lerpf(INNER, OUTER, 0.60) * big
		var wide := Vector2(104, 58.5) * big * (1.18 if on else 1.0)
		draw_texture_rect(_pictures[i], Rect2(at - wide / 2, wide), false, Color(2.4, 2.4, 2.4, fade * (1.0 if can else 0.15)))
	var which := _over if _over >= 0 else weapon.current
	var text: String = Weapon.NAMES[which]
	var letters := maxi(8, int(24 * big))
	var long := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	draw_string(_font, middle + Vector2(-long / 2, 8 * big), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color(0.95, 0.93, 0.9, fade))
