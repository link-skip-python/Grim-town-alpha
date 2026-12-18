class_name ScreenLook
extends CanvasLayer
## Motion blur (an option), rain drops on the lens when you are out in the rain, and the look presets
## (Realistic, CCTV, Old film, Night vision). See look/screen.gdshader.

var game: Node
var _rect := ColorRect.new()
var _mat := ShaderMaterial.new()
var _was := Basis()
var _rain := 0.0


func _ready() -> void:
	layer = -2                                   # over the world, under the body cam, the lens and the counters
	_mat.shader = preload("res://look/screen.gdshader")
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var blur := Vector2.ZERO
	if cam and Settings.motion_blur:
		var turn := _was.inverse() * cam.global_basis         # how the view turned since the last frame
		var e := turn.get_euler()
		var fov := deg_to_rad(cam.fov)
		blur = Vector2(-e.y, e.x) / fov * 0.5
		if blur.length() > 0.08:
			blur = blur.normalized() * 0.08
		if blur.length() < 0.002:
			blur = Vector2.ZERO
	if cam:
		_was = cam.global_basis
	var goal := 0.0
	if game and game.weather and game.player and cam:
		var out_in_it: float = 1.0 - game.player.weapon._ears.indoors()
		var up := clampf(0.4 - cam.global_basis.z.y, 0.0, 1.0)   # looking up catches more
		goal = game.weather.amount * out_in_it * lerpf(0.5, 1.0, up)
	_rain = move_toward(_rain, goal, delta * (0.15 if goal > _rain else 0.05))
	var dazed: float = game.daze if game else 0.0
	var on := Settings.film > 0 or blur != Vector2.ZERO or _rain > 0.01 or dazed > 0.01
	_rect.visible = on
	if on:
		_mat.set_shader_parameter("mode", Settings.film)
		_mat.set_shader_parameter("blur", blur)
		_mat.set_shader_parameter("rain", _rain)
		_mat.set_shader_parameter("daze", dazed)
		_mat.set_shader_parameter("clock", Time.get_ticks_msec() / 1000.0)
