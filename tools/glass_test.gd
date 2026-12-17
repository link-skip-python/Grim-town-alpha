extends "res://tools/gore_test.gd"
# Test: windows that crack, lose pieces and come down; car windows that crumble.


func shoot(from: Vector3, to: Vector3) -> void:
	var t := Time.get_ticks_usec()
	Room.shot_along(from, from + (to - from) * 1.4)
	Car.shot_along(from, from + (to - from) * 1.4)
	print("shot us ", Time.get_ticks_usec() - t)


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(4)
	Settings.use_preset(Settings.Level.FULL)
	Settings.police = false
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	Settings.cant_die = true
	cam = Camera3D.new()
	add_child(cam)
	cam.fov = 60
	cam.current = true
	var cafe: Room = Room.all.filter(func(r: Room) -> bool: return r.panes.size() > 2 and not r is Apartments)[0]
	var pane: Pane = cafe.panes[1]
	var front := pane.global_basis.z * signf((Vector3.ZERO - pane.global_position).dot(pane.global_basis.z))
	var side := front.cross(Vector3.UP)
	var mid := pane.global_position
	print("pane ", pane.size, " at ", mid)
	cam.look_at_from_position(mid + front * 2.3 + side * 0.5 + Vector3(0, 0.15, 0), mid + Vector3(0, -0.15, 0))
	await wait(1.0)
	shoot(mid + front * 3.0 + side * 0.15, mid + side * 0.15 + Vector3(0, 0.1, 0))
	await wait(0.25)
	print("bits ", pane._bits.size())
	await snap("a_one")
	shoot(mid + front * 3.0 - side * 0.3, mid - side * 0.3 + Vector3(0, -0.3, 0))
	await wait(0.2)
	await snap("b_two")
	var n := 2
	while pane.whole and n < 12:
		shoot(mid + front * 3.0, mid + side * randf_range(-0.5, 0.5) * pane.size.x * 0.8 + Vector3(0, randf_range(-0.4, 0.4) * pane.size.y, 0))
		await get_tree().process_frame
		await get_tree().process_frame
		n += 1
	print("down after ", n, " moving ", Shards.get_here()._moving.size())
	for i in 4:
		await wait(0.13)
		print("moving ", Shards.get_here()._moving.size(), " ms ", Shards.get_here().cost / 1000.0)
		await snap("c_fall%d" % i)
	var worst := 0.0
	for i in 90:
		await get_tree().process_frame
		worst = maxf(worst, Shards.get_here().cost)
	print("worst shards ms ", worst / 1000.0)
	await wait(2.5)
	print("still moving ", Shards.get_here()._moving.size(), " heaps ", Shards.get_here()._heaps.size())
	await snap("d_after")
	cam.look_at_from_position(mid + front * 1.3 + Vector3(0, -0.3, 0), mid - Vector3(0, pane.size.y * 0.5 + 0.6, 0) + front * 0.1)
	await snap("e_floor")
	# a blast
	var other: Pane = cafe.panes[0]
	cam.look_at_from_position(other.global_position + front * 3.2 + side * 1.0, other.global_position)
	var t := Time.get_ticks_usec()
	other.burst(front, 5.0)
	print("burst us ", Time.get_ticks_usec() - t)
	await wait(0.2)
	await snap("f_blast")
	await wait(3.0)
	await snap("g_blast")
	# a car
	var car: Car = null
	for c in Car.all:
		if not c.kind in ["cop", "ambulance", "van"] and not c.driving and (car == null or c.global_position.length() < car.global_position.length()):
			car = c
	print("car ", car.kind, " ", car.parts.keys())
	var x := car.global_basis.x
	var z := -car.global_basis.z
	var up := Vector3.UP
	var c := car.global_position
	cam.look_at_from_position(c + z * 3.0 + x * 0.9 + up * 1.9, c + up * 0.95 + z * 0.4)
	await wait(0.5)
	print("before ", car.parts.keys())
	for k in 3:
		shoot(c + z * 4.0 + up * 1.7 + x * (k * 0.35 - 0.3), c + z * 0.6 + up * (1.12 + 0.06 * k) + x * (k * 0.35 - 0.3))
	await wait(0.2)
	await snap("h_screen")
	for k in 8:
		shoot(c + z * 4.0 + up * 1.7 + x * randf_range(-0.5, 0.5), c + z * 0.6 + up * randf_range(1.08, 1.25) + x * randf_range(-0.5, 0.5))
	await wait(0.2)
	await snap("i_screen")
	print("after ", car.parts.keys())
	for g: String in car.parts.keys():
		if "glass" in g.to_lower():
			print(g, " ", car.parts[g].transform * car.parts[g].mesh.get_aabb())
	cam.look_at_from_position(c + x * 2.6 + up * 1.5 + z * 0.6, c + up * 0.8)
	await wait(0.2)
	await snap("j_side")
	shoot(c + x * 3.0 + up * 1.6 + z * 0.4, c + up * 1.4 + z * 0.35)
	for i in 5:
		await wait(0.09)
		await snap("k_side%d" % i)
	print("now ", car.parts.keys())
	await wait(2.0)
	await snap("l_side")
	cam.look_at_from_position(c + x * 1.9 + up * 1.2, c + x * 1.05)
	await snap("m_road")
	print("fps ", Engine.get_frames_per_second())
	print("all seen")
	get_tree().quit()
