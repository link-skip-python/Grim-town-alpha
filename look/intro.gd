class_name Intro
extends Control
## The first thing anybody ever sees: ten seconds in which HUMAN BRUTALISING SIMULATOR is cut into stone and blood runs over it.
## Any key skips it.

signal done

const HITS := [0.70, 1.08, 1.46, 1.84, 2.22, 2.60, 2.98, 3.42]        # as in sounds/intro.wav
const LONG := 10.0

var time := 0.0
var _wall := ColorRect.new()
var _mat := ShaderMaterial.new()
var _sound := AudioStreamPlayer.new()
var _dust: Array[CPUParticles2D] = []
var _shake := 0.0
var _over := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var black := ColorRect.new()
	black.color = Color.BLACK
	add_child(black)
	black.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_mat.shader = load("res://look/intro.gdshader")
	for part: String in ["wall", "carved", "blood"]:
		_mat.set_shader_parameter(part, load("res://look/intro/%s.png" % part))
	_mat.set_shader_parameter("blood_soft", load("res://look/intro/blood.png"))
	_wall.material = _mat
	add_child(_wall)
	_wall.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for i in HITS.size():
		var p := CPUParticles2D.new()
		p.emitting = false
		p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		p.one_shot = true
		p.amount = 46
		p.lifetime = 1.1
		p.explosiveness = 0.97
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.direction = Vector2(0, -0.4)
		p.spread = 110.0
		p.gravity = Vector2(0, 900)
		p.initial_velocity_min = 60.0
		p.initial_velocity_max = 430.0
		p.scale_amount_min = 1.0
		p.scale_amount_max = 4.5
		p.angular_velocity_max = 500.0
		p.color = Color(0.62, 0.52, 0.42)
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0.9))
		fade.set_color(1, Color(0.5, 0.5, 0.5, 0.0))
		p.color_ramp = fade
		add_child(p)
		_dust.append(p)
	_sound.stream = load("res://sounds/intro.wav")
	_sound.volume_db = 2.0
	add_child(_sound)
	_sound.play()


func _input(event: InputEvent) -> void:
	if time > 0.4 and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed():
		get_viewport().set_input_as_handled()
		_end()


func _process(delta: float) -> void:
	var before := time
	time += minf(delta, 0.05)
	var passed := PackedFloat32Array()
	for i in HITS.size():
		passed.append(time - HITS[i])
		if before < HITS[i] and time >= HITS[i]:
			_shake = 1.0 if i < HITS.size() - 1 else 1.8
			var each := size.x * 0.854 / HITS.size()
			_dust[i].position = Vector2(size.x * 0.5 + (i - 3.5) * each, size.y * 0.47)
			_dust[i].emission_rect_extents = Vector2(each * 0.32, size.y * 0.13)
			_dust[i].emitting = true
	_shake = maxf(0.0, _shake - delta * 5.0)
	var follow := clampf((time - HITS[0]) / (HITS[-1] - HITS[0]), 0.0, 1.0)
	var lamp := Vector2(lerpf(0.12, 0.88, smoothstep(0.0, 1.0, follow)), 0.22)
	lamp = lamp.lerp(Vector2(0.50, 0.15), smoothstep(3.8, 6.5, time))
	var flicker := 1.0 + 0.05 * sin(time * 13.0) * sin(time * 7.3) + 0.12 * _shake
	_mat.set_shader_parameter("hits", passed)
	_mat.set_shader_parameter("run", clampf((time - 4.3) / 4.7, 0.0, 1.0))
	_mat.set_shader_parameter("lamp", lamp)
	_mat.set_shader_parameter("light", smoothstep(0.0, 1.0, time) * smoothstep(LONG, LONG - 0.8, time) * flicker * 1.25)
	_mat.set_shader_parameter("zoom", lerpf(1.10, 1.0, smoothstep(0.0, LONG, time)))
	_mat.set_shader_parameter("at", Vector2(0.5, 0.5) + Vector2(sin(time * 91.0), cos(time * 77.0)) * 0.0022 * _shake)
	_mat.set_shader_parameter("shape", size.x / maxf(size.y, 1.0))
	if time >= LONG:
		_end()


func _end() -> void:
	if _over:
		return
	_over = true
	set_process(false)
	var quiet := create_tween()
	quiet.tween_property(_sound, "volume_db", -50.0, 0.5)
	quiet.parallel().tween_property(self, "modulate", Color.BLACK, 0.35)
	await quiet.finished
	done.emit()
	queue_free()
