extends "res://tools/gore_test.gd"
# Test: do surfaces have depth? Walls, shop fronts, trim, rooms, clothes, faces, sleeves.


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(9)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	pl.set_process_unhandled_input(false)
	await wait(2.5)
	pl.look_toward(Vector3(8, 2.0, -20))
	await snap("a_hands")
	pl.weapon.visible = false
	game.hud.visible = false
	add_child(cam)
	cam.fov = 60
	cam.make_current()
	for v: Array in [["b_front", Vector3(3.5, 1.7, -28.5), Vector3(6.5, 1.7, -33)], ["c_wall", Vector3(-12.0, 1.6, -31.2), Vector3(-13.0, 1.9, -33)],
			["d_street", Vector3(-18, 1.7, -27), Vector3(8, 3.5, -33)], ["e_room", Vector3(5.2, 1.6, -34.2), Vector3(3.0, 1.2, -40.0)], ["f_square", Vector3(0, 1.7, 12), Vector3(0, 2.5, -10)]]:
		cam.look_at_from_position(v[1], v[2])
		await wait(0.8)
		await snap(v[0])
		print(v[0], " fps ", Engine.get_frames_per_second(), " gpu ms ", RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	var n_ := 0
	for c: Car in Car.all.slice(0, 4):
		n_ += 1
		var side := c.global_basis.x * (1.0 if c.global_basis.x.dot(-c.global_position) > 0.0 else -1.0)
		cam.look_at_from_position(c.global_position + side * 3.2 + c.global_basis.z * 2.6 + Vector3(0, 1.5, 0), c.global_position + Vector3(0, 0.6, 0))
		await snap("car%d" % n_)
	cam.look_at_from_position(Vector3(3, 1.7, 20), Vector3(12, 0.0, 24))
	await snap("g_road")
	Settings.body_cam = 2
	Settings.cam_text = true
	Settings.changed.emit()
	game.hud.visible = true
	pl.weapon.visible = true
	pl.camera.make_current()
	pl.look_toward(Vector3(8, 2.0, -20))
	await wait(0.6)
	await snap("h_bodycam")
	game.cam.glitch()
	await wait(0.05)
	await snap("h_glitch")
	Settings.body_cam = 1
	Settings.changed.emit()
	await snap("h_light")
	cam.make_current()
	game.hud.visible = false
	var i := 0
	for n: String in ["Male_Adult_02", "Female_Adult_05", "Business_Male_01"]:
		var p := who(n, Vector3(-1.0 + i, 0.12, 15.0), 0.4)
		i += 1
		await wait(0.5)
		freeze(p)
		var h: Vector3 = p.body.pose()[p.body.skeleton.find_bone("head")].origin
		var f := -p.global_basis.z
		cam.fov = 40
		cam.look_at_from_position(h + f * 1.5 + f.cross(Vector3.UP) * 0.5 + Vector3(0, -0.1, 0), h + Vector3(0, -0.3, 0))
		await snap("p%d_a" % i)
		cam.look_at_from_position(h + f * 0.62 + f.cross(Vector3.UP) * 0.25 + Vector3(0, 0.08, 0), h + Vector3(0, 0.06, 0))
		await snap("p%d_b" % i)
		if i == 3:
			p.body.splash(0.2)
			await wait(0.2)
			await snap("p%d_c_bloody" % i)
	print("done")
	get_tree().quit()
