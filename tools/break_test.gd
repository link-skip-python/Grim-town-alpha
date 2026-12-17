extends "res://tools/gore_test.gd"
# Test: walls, lamps, benches, bins and hydrants against rockets.
#   godot --path . res://tools/break_test.tscn -- <output folder> [map]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	seed(6)
	if args.size() > 1:
		Settings.map = args[1]
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	add_child(cam)
	cam.fov = 70
	cam.make_current()
	game.hud.visible = false
	for room: Room in Room.all:
		print(room.get_script().get_global_name(), " breakable ", room.breakable.size())
	var tried := 0
	for room: Room in Room.all:
		var big: Array = room.breakable.filter(func(e: Dictionary) -> bool: return maxf(e.size.x, e.size.z) > 2.2 and e.size.y > 2.8)
		if big.is_empty() or tried >= 3:
			continue
		tried += 1
		var e: Dictionary = big[0]
		var thin := Vector3(0, 0, 1) if e.size.x > e.size.z else Vector3(1, 0, 0)
		var at: Vector3 = room.global_transform * (Vector3(e.at.x, 1.1, e.at.z) + thin * 0.3)
		var eye: Vector3 = room.global_transform * (Vector3(e.at.x, 1.6, e.at.z) + thin * 2.7 + Vector3(thin.z, 0, thin.x) * 0.8)
		pl.global_position = room.global_transform * (Vector3(e.at.x, 0.0, e.at.z) + thin * 3.0)
		cam.look_at_from_position(eye, at)
		await wait(0.5)
		await snap("w%d_a" % tried)
		var before := Time.get_ticks_usec()
		game.explode(at, room.global_basis * thin)
		print("wall broke in ", (Time.get_ticks_usec() - before) / 1000.0, " ms, pieces ", room.breakable.size())
		await wait(5.0)
		await snap("w%d_b" % tried)
		var from := at + room.global_basis * thin * 0.7
		from.y = room.global_position.y
		var free := true
		for k in 12:
			free = free and pl._fits(from - room.global_basis * thin * k * 0.12 + Vector3(0, 0.1, 0), 1.6)
		print("room to walk through: ", free)
	if not game.town.inside:
		for view: Array in [["lamp", Vector3(5.2, 0.12, 5.2), Vector3(1.2, 0, 1.0)], ["bench", Vector3(-5.4, 0.12, 8.2), Vector3(0.9, 0, 0.5)], ["hydrant", Vector3(26, 0.12, 6.5), Vector3(-0.9, 0, 0.3)], ["bin", Vector3(31.4, 0.12, -32.35), Vector3(-1.2, 0, 1.2)]]:
			cam.look_at_from_position(view[1] + (view[2] as Vector3).normalized() * 6.5 + Vector3(1.5, 2.0, 0), view[1] + Vector3(0, 1, 0))
			game.explode(view[1] + view[2] + Vector3(0, 0.15, 0), Vector3.UP)
			await wait(0.7)
			await snap(view[0] + "_a")
			await wait(3.5)
			await snap(view[0] + "_b")
	get_tree().quit()
