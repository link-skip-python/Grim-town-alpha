extends "res://tools/gore_test.gd"
# Test: do the police find their way around their own car?


func _ready() -> void:
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var police: Police = game.police
	for place: Vector3 in [Vector3(8, 0, 12), Vector3(-14, 0, -6), Vector3(5, 0, -16)]:
		await _one(police, place)
	get_tree().quit()


func _one(police: Police, place: Vector3) -> void:
	print("-- ", place)
	var t := Time.get_ticks_usec()
	police._call_car("cop1", place)
	print("choosing ms ", (Time.get_ticks_usec() - t) / 1000.0)
	police.rides.cop1.speed = 15.0
	while not police.rides.cop1.done:
		await get_tree().process_frame
	police.rides.cop1.out = true
	var car: Car = police.rides.cop1.car
	var half := car.long_() / 2
	var good := 0
	print("stands at ", car.global_position, " in the way ", police._in_the_way(police.rides.cop1.curve, police.rides.cop1.goal), " from the place ", car.global_position.distance_to(place))
	for i in 8:
		var turn := TAU * i / 8.0
		var from := car.global_transform * Vector3(sin(turn) * 2.6, 0, cos(turn) * (half + 1.6))
		var to := car.global_transform * Vector3(-sin(turn) * 2.6, 0, -cos(turn) * (half + 1.6))
		var ok := true
		for p: Vector3 in [from, to]:
			var on := NavigationServer3D.map_get_closest_point(game.get_world_3d().navigation_map, p + Vector3(0, 0.28, 0))
			ok = ok and Vector2(on.x - p.x, on.z - p.z).length() < 0.4
		if not ok:
			good += 1
			print(i, " nobody can stand there")
			continue
		var cop := police.cops[0]
		cop.send(from)
		cop.police = null                     # only walking, no thinking
		cop.go(to, true)
		var time := 0.0
		while time < 9.0 and cop.global_position.distance_to(to) > 1.2:
			await get_tree().physics_frame
			time += 1.0 / 60.0
			if fmod(time, 0.75) < 1.0 / 60.0:
				var l := car.global_transform.affine_inverse() * cop.global_position
				var g := car.global_transform.affine_inverse() * to
				print("   at %.1f %.1f to %.1f %.1f y %.2f state %d speed %.1f leave %s" % [l.x, l.z, g.x, g.z, cop.global_position.y, cop.state, cop.velocity.length(), cop._leave])
		good += int(time < 9.0)
		print(i, " left ", cop.global_position.distance_to(to), " after ", time)
		cop.police = police
	print("around the car ", good, " of 8")
