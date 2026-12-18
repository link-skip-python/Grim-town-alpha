extends "res://tools/gore_test.gd"
# Test: a controller walks, looks, jumps and shoots (faked stick and button events).


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await wait(1.0)
	var start := pl.global_position
	var yaw: float = pl._yaw
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	_axis(JOY_AXIS_RIGHT_X, 0.8)
	for i in 6:
		await wait(0.25)
		print("t ", i, " yaw ", snappedf(pl._yaw, 0.01), " W ", Input.is_physical_key_pressed(KEY_W), " fps ", Engine.get_frames_per_second(), " moves ", _moves, " px ", snappedf(_px, 1), " mouse ", Settings.mouse)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	print("walked ", snappedf(pl.global_position.distance_to(start), 0.01), " m, turned ", snappedf(absf(pl._yaw - yaw), 0.01))
	var ammo: int = pl.weapon.ammo[pl.weapon.current] if "ammo" in pl.weapon else -1
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await wait(0.2)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await wait(0.3)
	print("ammo before ", ammo, " after ", pl.weapon.ammo[pl.weapon.current] if "ammo" in pl.weapon else -1)
	var y := pl.global_position.y
	_button(JOY_BUTTON_A, true)
	await wait(0.15)
	_button(JOY_BUTTON_A, false)
	print("jumped ", snappedf(pl.global_position.y - y, 0.01))
	print("done")
	get_tree().quit()


var _moves := 0
var _px := 0.0


func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_moves += 1
		_px += e.relative.x


func _axis(axis: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = axis
	e.axis_value = v
	Input.parse_input_event(e)


func _button(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)
