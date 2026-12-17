extends "res://tools/gore_test.gd"
# Test: my own body, crouching, climbing, being hurt, dying.
#   godot --path . res://tools/me_test.tscn -- <output folder>


func put(at: Vector3, yaw: float, pitch: float) -> void:
	pl.global_position = at
	pl.velocity = Vector3.ZERO
	pl._yaw = yaw
	pl._pitch = pitch
	pl.reset_physics_interpolation()


func hold(code: Key, yes: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = yes
	Input.parse_input_event(e)


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(6)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	add_child(cam)
	cam.fov = 45
	pl.weapon.away = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for p: Npc in game.people:
		if not p.home and not p.pooled and not p.cleaner:
			p.global_position.x += 0.0
	await wait(1.5)
	put(Vector3(0, 0.12, 12), 0.0, -1.25)
	await wait(0.5)
	await snap("a_down")
	pl._pitch = -0.7
	hold(KEY_W, true)
	await wait(0.7)
	await snap("a_walk")
	hold(KEY_SHIFT, true)
	await wait(0.6)
	await snap("a_run")
	hold(KEY_SHIFT, false)
	hold(KEY_W, false)
	key(KEY_Q)
	await wait(1.0)
	pl._pitch = -0.9
	await wait(0.2)
	await snap("a_armed")
	cam.look_at_from_position(pl.global_position + Vector3(2, 1.4, -2.2), pl.global_position + Vector3(0, 0.8, 0))
	cam.make_current()
	await snap("a_shadow")
	pl.camera.make_current()
	key(KEY_C)
	await wait(0.6)
	print("crouch eye ", pl.camera.global_position.y - pl.global_position.y, " low ", pl.low())
	await snap("b_low")
	key(KEY_C)
	await wait(0.6)
	print("up eye ", pl.camera.global_position.y - pl.global_position.y)
	key(KEY_SPACE)
	var top := 0.0
	for i in 40:
		await get_tree().physics_frame
		top = maxf(top, pl.global_position.y)
	print("jump ", top - 0.12, " back at ", pl.global_position.y)
	# over things
	for car: Car in Car.all:
		if car.kind == "sedan" and absf(car.global_position.x) > 20.0 and absf(car.global_position.z) < 20.0:
			var side := -signf(car.global_position.x)
			put(car.global_position + Vector3(side * 1.6, 0, 1.75 if car.rotation.y != 0.0 else -1.75), PI / 2 if side > 0 else -PI / 2, -0.2)
			await wait(0.4)
			key(KEY_SPACE)
			var all := []
			for i in 8:
				await wait(0.15)
				all.append(pl.global_position.snapped(Vector3(0.01, 0.01, 0.01)) - car.global_position)
				if i in [1, 3, 5]:
					await snap("c_car%d" % i)
			print("over a car ", all, " on top ", pl._on_top)
			break
	var shapes := get_tree().get_nodes_in_group("x")
	print(shapes.size())
	# hurt
	put(Vector3(0, 0.12, 12), 0.0, 0.0)
	await wait(0.5)
	var f: Friend = game.me
	for i in 4:
		var at := f.body.pose()[f.body.skeleton.find_bone("chest")] * Vector3(0.05 * i, 0.05, 0)
		var from := at + Vector3(0.6, 0.4, -5)
		var hits: Array = f.body.trace(from, (at - from).normalized(), 20.0)
		print("hits ", hits.size(), " health ", f.health)
		if hits:
			hits[0].power = 0.36
			hits[0].distance = 5.0
			f.shot(hits[0], (at - from).normalized(), 1)
		await wait(0.12)
		await snap("d_hurt%d" % i)
		await wait(0.4)
	pl._pitch = -1.0
	await wait(0.3)
	await snap("d_wounds")
	for i in 14:
		await wait(1.0)
		if i % 3 == 0:
			print("healing ", f.health, " wounds ", f.body._wound_a.size())
	key(KEY_L)
	await wait(0.3)
	await snap("e_torch")
	game.died.connect(func() -> void: print("died"))
	game.explode(pl.global_position + Vector3(1.0, 0, -0.5), Vector3.UP)
	for i in 4:
		await wait(0.6)
		await snap("f_dead%d" % i)
	print("state ", f.state, " health ", f.health, " text ", game._state.text)
	await wait(2.0)
	get_tree().quit()
