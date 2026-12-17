class_name MenuRoom
extends Node3D
## What is behind the main menu: the bathroom, seen by somebody who breathes.

var _eye := Camera3D.new()
var _time := 0.0
var _turn := Vector2.ZERO
var _ready_at := 0.0


func _ready() -> void:
	Town.kind = "bathroom"
	var town: Town = load("res://maps/bathroom.gd").new()
	var look := Look.new()
	add_child(look)
	add_child(town)
	Room.game = null
	_eye.fov = 62
	_eye.position = Vector3(1.9, 1.72, 2.2)
	add_child(_eye)
	_eye.make_current()
	await town.build()
	add_child(Gore.new())                 # it wants to know the floors
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_inside_tree():
		town.stains()


func _process(delta: float) -> void:
	_time += delta
	var view := get_viewport()
	var mouse := (view.get_mouse_position() / view.get_visible_rect().size - Vector2(0.5, 0.5)).clampf(-0.5, 0.5)
	_turn = _turn.lerp(mouse, 1.0 - exp(-2.5 * delta))
	var breath := Vector3(sin(_time * 0.31) * 0.05, sin(_time * 1.25) * 0.012, sin(_time * 0.23) * 0.04)
	_eye.transform = Transform3D(Basis.IDENTITY, Vector3(2.3, 1.62, 2.25) + breath).looking_at(Vector3(-1.15 + _turn.x * 0.7, 1.12 - _turn.y * 0.45, -2.3))
	_eye.rotate_object_local(Vector3.BACK, sin(_time * 0.4) * 0.008)
