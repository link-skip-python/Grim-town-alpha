class_name BodyCam
extends CanvasLayer
## The picture as a body camera would record it: off, light or strong, with the date and REC in the corner if you like.

var game: Node3D
var _view := ColorRect.new()
var _mat := ShaderMaterial.new()
var _says := Label.new()
var _red := ColorRect.new()
var _broken := 0.0
var _start := Time.get_ticks_msec()
var _low: AudioEffectBandPassFilter
var _mic: Array[AudioEffect] = []      # the cheap microphone: the band, squashed, clipping on loud bangs


func _ready() -> void:
	layer = -1                    # under the counters, over the world
	_mat.shader = preload("res://look/body_cam.gdshader")
	_view.material = _mat
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_says.add_theme_font_size_override("font_size", 20)
	_says.add_theme_color_override("font_color", Color(0.92, 0.93, 0.90, 0.85))
	_says.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_says.add_theme_constant_override("outline_size", 4)
	_says.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_says)
	_says.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_says.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_says.position.y = 18
	_red.color = Color(0.85, 0.03, 0.03)
	_red.size = Vector2(13, 13)
	add_child(_red)
	Settings.changed.connect(_adjust)
	_adjust()


func _adjust() -> void:
	_view.visible = Settings.body_cam > 0
	_mat.set_shader_parameter("strength", [0.0, 0.45, 1.0][Settings.body_cam])
	_mat.set_shader_parameter("real", 1.0 if Settings.body_cam == 2 else 0.0)
	_says.visible = Settings.cam_text
	var mic: bool = Settings.body_cam == 2
	if mic and _low == null:                      # a small microphone: hardly any bass, nothing very high
		_low = AudioEffectBandPassFilter.new()
		_low.cutoff_hz = 1500.0
		_low.resonance = 0.12
		var squash := AudioEffectCompressor.new()      # quiet things come up, loud ones get pushed down hard
		squash.threshold = -26.0
		squash.ratio = 12.0
		squash.attack_us = 200.0
		squash.release_ms = 120.0
		squash.gain = 7.0
		var clip := AudioEffectDistortion.new()        # and the loudest still clip
		clip.mode = AudioEffectDistortion.MODE_CLIP
		clip.pre_gain = 4.0
		clip.drive = 0.35
		clip.post_gain = -5.0
		_mic = [_low, squash, clip]
		for e: AudioEffect in _mic:
			AudioServer.add_bus_effect(AudioServer.get_bus_index(&"World"), e)
	elif not mic:
		_drop()


func _drop() -> void:
	if _low:
		var world := AudioServer.get_bus_index(&"World")
		for i in range(AudioServer.get_bus_effect_count(world) - 1, -1, -1):
			if AudioServer.get_bus_effect(world, i) in _mic:
				AudioServer.remove_bus_effect(world, i)
		_mic.clear()
		_low = null


func _exit_tree() -> void:
	_drop()


## It was hit: the picture tears for a moment.
func glitch(hard := 1.0) -> void:
	_broken = maxf(_broken, hard)


func _process(delta: float) -> void:
	_broken = move_toward(_broken, 0.0, delta * 2.2)
	if _view.visible:
		var size := _view.size
		_mat.set_shader_parameter("shape", size.x / maxf(size.y, 1.0))
		_mat.set_shader_parameter("broken", _broken)
	var since := (Time.get_ticks_msec() - _start) / 1000
	_red.visible = _says.visible and since % 2 == 0
	if _says.visible and Engine.get_process_frames() % 10 == 0:
		var now := Time.get_datetime_dict_from_system()
		_says.text = "REC  %02d:%02d:%02d     %04d-%02d-%02d  %02d:%02d:%02d     CAM 04" % [since / 3600, since / 60 % 60, since % 60, now.year, now.month, now.day, now.hour, now.minute, now.second]
	_red.position = _says.position + Vector2(-22, 8)
