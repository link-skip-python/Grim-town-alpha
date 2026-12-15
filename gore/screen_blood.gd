class_name ScreenBlood
extends ColorRect
## Drops that hit your face: they bend what is behind them, run down, and fade.

const MOST := 24

var _drops: Array[Vector4] = []          # x, y, size, age
var _look := ShaderMaterial.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_look.shader = load("res://gore/screen_blood.gdshader")
	material = _look
	visible = false


func splash(amount: int) -> void:
	if not Settings.blood or not Settings.screen_blood:
		return
	for i in amount:
		if _drops.size() >= MOST:
			_drops.pop_front()
		_drops.append(Vector4(randf(), randf_range(0.0, 0.85), randf_range(0.008, 0.034) * (2.0 if randf() < 0.1 else 1.0), randf_range(0.0, 0.15)))
	visible = true


func clear() -> void:
	_drops.clear()


func _process(delta: float) -> void:
	for i in range(_drops.size() - 1, -1, -1):
		_drops[i].w += delta
		if _drops[i].w > 9.0:
			_drops.remove_at(i)
	visible = not _drops.is_empty()
	if visible:
		_look.set_shader_parameter("count", _drops.size())
		_look.set_shader_parameter("drops", PackedVector4Array(_drops))
		_look.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
