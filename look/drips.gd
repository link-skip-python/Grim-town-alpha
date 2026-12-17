class_name Drips
extends Control
## Blood that runs out of the words of a button while the mouse is on it.

var _wet := 0.0
var _runs: Array[Vector4] = []      # where, how wide, how long it gets, how fast


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 11:
		_runs.append(Vector4(randf(), randf_range(1.5, 4.0), randf_range(10, 46), randf_range(0.5, 1.4)))


func _process(delta: float) -> void:
	var b := get_parent() as Button
	var on := b.is_hovered() or b.has_focus()
	var before := _wet
	_wet = move_toward(_wet, 1.6 if on else 0.0, delta * (0.9 if on else 2.4))
	if _wet != before:
		queue_redraw()


func _draw() -> void:
	if _wet <= 0.0:
		return
	var b := get_parent() as Button
	var wide := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
	var red := Color(0.46, 0.012, 0.012)
	var y := size.y * 0.66
	for r in _runs:
		var long := r.z * clampf(_wet * r.w, 0.0, 1.0)
		var x := r.x * wide
		draw_line(Vector2(x, y), Vector2(x, y + long), red, r.y)
		draw_circle(Vector2(x, y + long), r.y * 0.75, red)
