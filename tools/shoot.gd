extends Node
# Test: runs the game, saves pictures from several cameras and reports how people move.
#   godot --path . res://tools/shoot.tscn -- <output folder>

var out: String


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	var game = load("res://main.tscn").instantiate()
	var t0 := Time.get_ticks_msec()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("ready ms ", Time.get_ticks_msec() - t0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 60
	await wait(8)
	await snap("player")
	cam.make_current()
	cam.look_at_from_position(Vector3(-15, 7, 24), Vector3(4, 1, -6))
	await snap("wide")
	cam.look_at_from_position(Vector3(0, 48, 34), Vector3(0, 0, 2))
	await snap("top")
	cam.look_at_from_position(Vector3(20, 2, 27), Vector3(8, 3, 33))
	await snap("street")

	var spread: Array = game.people.map(func(p): return snappedf(Vector2(p.global_position.x, p.global_position.z).length(), 1.0))
	print("distance from the centre ", spread)
	var start: Array = game.people.map(func(p): return p.global_position)
	var close := 0
	var samples := 0
	var states := {}
	cam.fov = 40
	for i in 6:
		var walkers: Array = game.people.filter(func(q): return q.state == Npc.State.WALK and q.velocity.length() > 0.8)
		var p = walkers.pick_random()
		var f: Vector3 = -p.global_basis.z
		cam.look_at_from_position(p.global_position + f * 3.6 + f.cross(Vector3.UP) * 1.2 + Vector3(0, 1.5, 0), p.global_position + Vector3(0, 0.95, 0))
		await snap("person%d" % i)
		for k in 8:
			await wait(0.5)
			for a in game.people:
				var s: String = Npc.State.keys()[a.state]
				states[s] = states.get(s, 0) + 1
				for b in game.people:
					if a.get_index() < b.get_index():
						samples += 1
						if a.global_position.distance_to(b.global_position) < 0.4:
							close += 1
	for p in game.people:
		if p.state == Npc.State.CHAT:
			var m: Vector3 = (p.global_position + p.partner.global_position) / 2
			var side: Vector3 = (p.partner.global_position - p.global_position).cross(Vector3.UP).normalized()
			cam.look_at_from_position(m + side * 3.4 + Vector3(0, 1.6, 0), m + Vector3(0, 1.0, 0))
			await snap("chat")
			break
	var moved := 0.0
	for i in game.people.size():
		moved += game.people[i].global_position.distance_to(start[i])

	# drive the player with real input events
	var pl: Player = game.player
	pl.camera.make_current()
	var from: Vector3 = pl.global_position
	key(KEY_W, true)
	await wait(1.5)
	await snap("player_walk")
	key(KEY_W, false)
	print("player walked ", from.distance_to(pl.global_position))
	var g: Npc = null
	for q in game.people:
		if q.partner == null and q.state < Npc.State.MEET:
			g = q
	g.global_position = pl.global_position - pl.camera.global_basis.z * 2.0
	g.reset_physics_interpolation()
	await wait(0.1)
	key(KEY_E, true)
	key(KEY_E, false)
	await wait(1.2)
	await snap("greet")

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await wait(0.1)
	pl.look_toward(g.global_position + Vector3(0, 1.2, 0))
	mouse(MOUSE_BUTTON_LEFT, true)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + "/fire.jpg", 0.9)
	await wait(0.6)
	print("after 1 body shot: health ", g.health, " state ", Npc.State.keys()[g.state])
	mouse(MOUSE_BUTTON_RIGHT, true)
	await wait(0.5)
	pl.look_toward(g.global_position + Vector3(0, 1.2, 0))
	await snap("aim")
	mouse(MOUSE_BUTTON_LEFT, true)
	await wait(0.45)
	await snap("falling")
	mouse(MOUSE_BUTTON_RIGHT, false)
	await wait(1.6)
	await snap("down")
	print("after 2: health ", g.health, " state ", Npc.State.keys()[g.state])
	var after := {}
	for q in game.people:
		var n: String = Npc.State.keys()[q.state]
		after[n] = after.get(n, 0) + 1
	print("town after the shots ", after)
	for q in game.people:
		if q.state == Npc.State.COWER:
			cam.make_current()
			cam.look_at_from_position(q.global_position - q.global_basis.z * 3.0 + Vector3(0, 1.3, 0), q.global_position + Vector3(0, 0.6, 0))
			await snap("cower")
			break
	pl.camera.make_current()
	pl.global_position = Vector3(4.2, 0.12, 30.6)
	pl.reset_physics_interpolation()
	await wait(0.2)
	pl.look_toward(Vector3(5, 1.9, 33))
	for n in 8:
		mouse(MOUSE_BUTTON_LEFT, true)
		await wait(0.2)
	await snap("wall")
	print("ammo ", pl.weapon.ammo)
	key(KEY_R, true)
	key(KEY_R, false)
	await wait(1.6)
	print("ammo after reload ", pl.weapon.ammo)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await wait(25)
	print("later: health ", g.health, " state ", Npc.State.keys()[g.state])
	print("states ", states, " overlaps ", close, "/", samples, " mean displacement ", moved / game.people.size(), " fps ", Engine.get_frames_per_second())
	get_tree().quit()


func mouse(button: MouseButton, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = Vector2(800, 450)
	Input.parse_input_event(e)


func key(code: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func snap(n: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + "/" + n + ".jpg", 0.9)
