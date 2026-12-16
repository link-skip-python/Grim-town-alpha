extends "res://tools/gore_test.gd"
# Test: walks through every room, photographs it, uses and breaks things and looks whether people can get in.
#   godot --path . res://tools/room_test.tscn -- <output folder>

func see(n: String, room: Room, from: Vector3, to: Vector3) -> void:
	cam.fov = 75
	cam.look_at_from_position(room.global_transform * room.p(from.x, from.y, from.z), room.global_transform * room.p(to.x, to.y, to.z))
	cam.make_current()
	await wait(0.4)
	await snap(n)
	print(n, " fps ", Engine.get_frames_per_second(), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(4)
	Settings.use_preset(Settings.Level.FULL)
	var t := Time.get_ticks_msec()
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	print("ready ms ", Time.get_ticks_msec() - t)
	pl = game.player
	add_child(cam)
	await wait(1.0)
	game.hud.visible = false
	var map := get_tree().root.get_world_3d().navigation_map
	for room in Room.all:
		print("--- ", room.get_script().get_global_name())
		for door in room.doors:
			var at: Vector3 = door.node.global_position
			var side: Vector3 = door.node.global_basis.z
			var path := NavigationServer3D.map_get_path(map, at + side * 1.0, at - side * 1.0, true)
			var long := 0.0
			for i in path.size() - 1:
				long += path[i].distance_to(path[i + 1])
			print("door ", door.node.position, " path ", snappedf(long, 0.1), " end off ", snappedf(path[-1].distance_to(at - side * 1.0), 0.1) if path else 99)
	if OS.get_cmdline_user_args().size() < 2:
		await _rooms()
	await _use_them()
	get_tree().quit()


func _rooms() -> void:
	var c := Room.all[0]
	await see("cafe_street", c, Vector3(7.5, -6.0, 1.7), Vector3(7.5, 3, 1.2))
	await see("cafe_a", c, Vector3(0.6, 0.8, 1.8), Vector3(11, 6, 0.8))
	await see("cafe_b", c, Vector3(14.3, 1.0, 1.8), Vector3(5, 6, 0.9))
	await see("cafe_bar", c, Vector3(10.5, 2.8, 1.7), Vector3(11.2, 8, 1.2))
	await see("cafe_kitchen", c, Vector3(7.2, 6.6, 1.8), Vector3(4, 8.4, 0.7))
	await see("cafe_wc", c, Vector3(2.7, 6.6, 1.7), Vector3(0.8, 8.4, 0.5))
	var g := Room.all[1]
	await see("shop_street", g, Vector3(9, -6, 1.7), Vector3(9, 3, 1.2))
	await see("shop_a", g, Vector3(9.5, 0.8, 1.8), Vector3(3, 7, 0.9))
	await see("shop_b", g, Vector3(9, 3.5, 1.7), Vector3(15, 6, 0.9))
	await see("shop_c", g, Vector3(4.4, 3.0, 1.6), Vector3(4.4, 8, 1.0))
	await see("shop_d", g, Vector3(8, 4.5, 1.7), Vector3(4, 0.6, 0.6))
	await see("shop_store", g, Vector3(14.5, 8.8, 1.7), Vector3(5, 10, 0.8))
	var h := Room.all[2]
	await see("drugs_street", h, Vector3(7.5, -6, 1.7), Vector3(7.5, 3, 1.2))
	await see("drugs_a", h, Vector3(1, 0.8, 1.8), Vector3(10, 5.5, 0.9))
	await see("drugs_b", h, Vector3(13.9, 4.0, 1.7), Vector3(6, 6.5, 1.0))
	await see("drugs_room", h, Vector3(4.2, 5.8, 1.7), Vector3(1, 8, 0.6))
	var a := Room.all[3]
	await see("flat_street", a, Vector3(9, -6, 1.7), Vector3(9, 3, 1.2))
	await see("flat_hall", a, Vector3(10.5, 0.8, 1.7), Vector3(10.5, 8, 1.2))
	await see("flat_living", a, Vector3(5.6, 5.8, 1.7), Vector3(1.8, 1.5, 0.7))
	await see("flat_kitchen", a, Vector3(3.6, 5.6, 1.7), Vector3(7.6, 1.2, 0.7))
	await see("flat_bed", a, Vector3(5.2, 7.0, 1.7), Vector3(1.6, 9.8, 0.6))
	await see("flat_bath", a, Vector3(6.1, 6.9, 1.8), Vector3(8, 9.8, 0.4))
	await see("flat_right", a, Vector3(12.4, 6.5, 1.7), Vector3(16.5, 1.5, 0.7))
	await see("flat_rightbed", a, Vector3(15.0, 7.5, 1.7), Vector3(16.8, 10, 0.6))


## The player stands at [x, d] in a room and looks at [x, d, y].
func stand(room: Room, x: float, d: float, to: Vector3) -> void:
	pl.camera.make_current()
	pl.global_position = room.global_transform * room.p(x, d)
	pl.reset_physics_interpolation()
	await wait(0.25)
	pl.look_toward(room.global_transform * room.p(to.x, to.y, to.z))
	await wait(0.1)


func _use_them() -> void:
	game.hud.visible = true
	var c := Room.all[0]
	var g := Room.all[1]
	var h := Room.all[2]
	var a := Room.all[3]
	# every thing can be used
	var bad := 0
	for thing in Thing.all:
		var was := thing.on
		thing.turn(not was)
		if thing.on == was:
			bad += 1
		thing.turn(was)
	print("things ", Thing.all.size(), " broken ", bad)
	await stand(a, 2.6, 2.0, Vector3(2.6, 0.78, 0.85))
	print("hint: ", game._hint.text)
	await snap("use_tv")
	key(KEY_E)
	await wait(0.4)
	print("after E: ", game._hint.text)
	await stand(a, 10.0, 2.5, Vector3(9.19, 2.5, 1.2))
	print("hint: ", game._hint.text)
	key(KEY_E)
	await wait(0.4)
	await snap("use_light_off")
	key(KEY_E)
	# walk through the front door
	await stand(c, 7.5, -2.5, Vector3(7.5, 4, 1.6))
	hold(KEY_W, true)
	await wait(2.2)
	hold(KEY_W, false)
	var at: Vector3 = c.global_transform.affine_inverse() * pl.global_position
	print("walked in to depth ", snappedf(-at.z, 0.1))
	await snap("walked_in")
	# shoot the window from the street
	await stand(c, 4.5, -5.0, Vector3(5.2, 0.12, 1.3))
	key(KEY_1)
	await wait(0.6)
	slowest = 0
	click()
	await wait(0.12)
	await snap("glass_fly")
	await wait(1.2)
	await snap("glass_after")
	print("panes broken ", c.panes.filter(func(p: Pane) -> bool: return not p.whole).size(), " slowest ", slowest)
	# a shop shelf with the shotgun and the rifle
	await stand(g, 4.4, 5.0, Vector3(5.8, 5.2, 1.1))
	key(KEY_4)
	await wait(0.8)
	slowest = 0
	click()
	await wait(0.9)
	print("goods down ", Goods._fallen.size(), " slowest ", slowest)
	await snap("goods")
	await stand(g, 3.4, 2.6, Vector3(2.2, 1.5, 0.8))
	await wait(0.8)
	click()
	await wait(0.5)
	await snap("fruit")
	# somebody bleeds on the shop floor
	var v := who("Female_Adult_02", g.global_transform * g.p(9.0, 5.0), 0.3)
	await stand(g, 9.0, 2.2, Vector3(9.0, 5.0, 1.2))
	key(KEY_5)
	await wait(0.8)
	await aim_at(v, "chest")
	click()
	await wait(0.3)
	await aim_at(v, "thigh_L")
	click()
	await wait(12.0)
	cam.make_current()
	var lies: Vector3 = v.middle_of()
	cam.look_at_from_position(lies + Vector3(0.5, 1.9, 0.6), lies)
	await snap("indoor_blood")
	# a rocket into the pharmacy
	await stand(h, 7.5, -5.0, Vector3(7.5, 5.0, 1.0))
	key(KEY_3)
	await wait(0.8)
	slowest = 0
	click()
	await wait(0.35)
	await snap("rocket")
	await wait(2.5)
	await snap("rocket_after")
	print("rocket: panes ", h.panes.filter(func(p: Pane) -> bool: return not p.whole).size(), " lamps ", h.lamps.filter(func(l: Dictionary) -> bool: return not l.ok).size(), " slowest ", slowest)
	await see("rocket_inside", h, Vector3(2, 1.5, 1.8), Vector3(10, 6, 0.6))
	# do people come in by themselves?
	var seen_in := {}
	for i in 60:
		await wait(0.5)
		for n: Npc in game.people:
			for room in Room.all:
				if AABB(room.p(0, room.deep), Vector3(room.wide, 3, room.deep)).has_point(room.global_transform.affine_inverse() * n.global_position):
					seen_in[[room.get_script().get_global_name(), n.person_name]] = true
	print("came in: ", seen_in.keys())
	print("fps ", Engine.get_frames_per_second())


func hold(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
