extends "res://tools/gore_test.gd"
# Test: the side streets and the cars.


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(6)
	Settings.use_preset(Settings.Level.FULL)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	add_child(cam)
	cam.fov = 65
	cam.make_current()
	await wait(2.0)
	for view: Array in [["mouth", Vector3(21, 1.7, -20), Vector3(22, 2, -40)], ["street", Vector3(22.5, 1.7, -42), Vector3(24, 2, -70)], ["lot", Vector3(29, 1.7, -50), Vector3(45, 1.5, -62)], ["gas", Vector3(30, 1.7, -59), Vector3(42, 1.8, -69)], ["cars", Vector3(40, 1.7, -57), Vector3(46, 0.7, -51)], ["carfront", Vector3(43.0, 1.5, -55.5), Vector3(40.5, 0.7, -51.5)], ["end", Vector3(22.5, 1.7, -80), Vector3(12, 2, -97)], ["alley_in", Vector3(-22, 1.7, 22), Vector3(-22.5, 2, 45)], ["alley", Vector3(-22, 1.7, 40), Vector3(-23, 1.6, 60)], ["alley_b", Vector3(-25, 1.7, 59), Vector3(-42, 1.2, 58)], ["square", Vector3(19, 1.7, 13), Vector3(24, 0.8, 20)], ["top", Vector3(0, 95, 60), Vector3(0, 0, -10)]]:
		cam.look_at_from_position(view[1], view[2])
		await wait(1.0)
		print(view[0], " fps ", Engine.get_frames_per_second(), " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		await snap(view[0])
	var car: Car = Car.all.filter(func(c: Car) -> bool: return c.global_position.z < -45.0)[1]
	print(car.kind, " ", car.global_position)
	var at := car.global_position
	var view := at + Vector3(-3.6, 1.6, -4.2)
	cam.look_at_from_position(view, at + Vector3(0, 0.6, 0))
	for k in 3:
		Car.shot_along(view, car.global_transform * Vector3(0.2 * k, 1.15, -0.5))
	Car.shot_along(at + Vector3(-4, 0.3, 0), car.parts.WheelFL.global_position)
	Car.shot_along(view + Vector3(0, 0, 3), car.global_transform * Vector3(0, 1.1, 0.2))
	await wait(2.0)
	await snap("x_shot")
	game.explode(at + Vector3(-1.5, 0.3, 1.0), Vector3.UP)
	await wait(0.35)
	await snap("x_boom")
	await wait(3.0)
	await snap("x_wreck")
	game.town.get_tree().quit()
