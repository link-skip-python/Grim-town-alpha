extends "res://tools/gore_test.gd"
# Test: looks into the flats, kicks doors in and watches what people at home do.
#   godot --path . res://tools/raid_test.tscn -- <output folder>

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(4)
	Settings.use_preset(Settings.Level.FULL)
	var t := Time.get_ticks_msec()
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	print("ready ms ", Time.get_ticks_msec() - t, " flats ", game.town.flats.size(), " people ", game.people.size())
	pl = game.player
	add_child(cam)
	cam.fov = 60
	game.hud.visible = false
	await wait(1.0)
	var homes: Array = game.people.filter(func(p: Npc) -> bool: return p.home != null)
	if OS.get_cmdline_user_args().size() < 2:
		await _spots(homes)
	else:
		await _raid(homes)
	get_tree().quit()


func _spots(homes: Array) -> void:
	var seen := {}
	for flat: Flat in game.town.flats:
		for spot in flat.spots:
			var key_: String = spot.move + (" %.2f" % spot.seat if spot.seat > 0 else "")
			if seen.has(key_):
				continue
			seen[key_] = true
			var p: Npc = homes[seen.size() % homes.size()]
			p.home = flat
			p._spot = spot
			p.global_position = spot.at
			p._settle()
			p._timer = 90.0
			p.global_position = p._seat
			p.rotation.y = p._seat_yaw
			cam.make_current()
			var f: Vector3 = Basis(Vector3.UP, spot.yaw) * Vector3(0, 0, -1)
			var side := f.cross(Vector3.UP)
			var eye: Vector3 = spot.at + f * 1.2 + side * (0.6 if spot.seat == 0.5 else 1.3) + Vector3(0, 1.5, 0)
			cam.look_at_from_position(eye, spot.at + Vector3(0, 0.75, 0))
			await wait(0.6)
			await snap("spot_%d" % seen.size())
			print("spot_", seen.size(), " ", key_, " seat ", p._seat, " anim ", p._anim.assigned_animation)
	print("fps ", Engine.get_frames_per_second())


func draws(n: String) -> void:
	for i in 20:
		await get_tree().process_frame
	print(n, ": draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " cpu ms ", snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000, 0.1), " physics ", snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000, 0.1), " gpu ", snappedf(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), 0.1), " fps ", Engine.get_frames_per_second())


func _raid(homes: Array) -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	game.hud.visible = true
	await draws("start")
	for p: Npc in homes:
		print(p.person_name, " ", state(p), " ", p._spot.get("move"), " flat ", game.town.flats.find(p.home), " inside ", p.inside())
	var shown := 0
	for flat: Flat in game.town.flats:
		if flat.people.is_empty() or shown > 5:
			continue
		shown += 1
		var room: Room = flat.room
		var door: Dictionary = room.doors.filter(func(d: Dictionary) -> bool: return d.flat == flat)[0]
		var lock: Thing = door.thing
		var inward: Vector3 = (room.global_transform * room.p(flat.area.get_center().x, 3.5) - door.node.global_position).normalized()
		pl.camera.make_current()
		pl.global_position = (door.node.global_position - inward * 1.1) * Vector3(1, 0, 1) + Vector3(0, 0.12, 0)
		pl.reset_physics_interpolation()
		await wait(0.4)
		pl.look_toward(lock.global_position)
		await wait(0.3)
		print("--- flat ", shown, " hint ", game._hint.text, " locked ", door.to == 0.0)
		if shown == 1:
			await snap("r1_door")
		key(KEY_E)
		await wait(0.5)
		if shown % 2:
			key(KEY_E)
		else:
			click()
		await wait(0.16)
		await snap("r%d_open" % shown)
		await wait(0.5)
		print("open ", flat.open, " people ", flat.people.map(func(p: Npc) -> String: return state(p)))
		pl.look_toward(flat.people[0].global_position + Vector3(0, 1.1, 0))
		await snap("r%d_first" % shown)
		pl.global_position = door.node.global_position * Vector3(1, 0, 1) + inward * 1.0 + Vector3(0, 0.12, 0)
		pl.reset_physics_interpolation()
		await wait(0.5)
		pl.look_toward(flat.people[0].middle_of())
		await wait(0.1)
		await snap("r%d_in" % shown)
		await wait(3.0)
		print("3 s later ", flat.people.map(func(p: Npc) -> String: return state(p) + (" hands up" if p._begging else "") + (" inside" if p.inside() else " out")))
		pl.look_toward(flat.people[0].middle_of())
		await wait(0.1)
		await snap("r%d_later" % shown)
		await draws("in flat")
		for p in flat.people:
			if p._begging and p.inside():
				cam.make_current()
				var f: Vector3 = -p.global_basis.z
				cam.look_at_from_position(p.global_position + f * 1.7 + Vector3(0, 1.4, 0), p.global_position + Vector3(0, 1.1, 0))
				await snap("r%d_hands" % shown)
	# shoot somebody on their sofa or in bed
	var v: Npc = null
	for p: Npc in homes:
		if p.state == Npc.State.HOME and p._spot.seat > 0.0:
			v = p
	if v:
		v._timer = 99.0
		print("victim ", v._spot.move)
		var f2: Vector3 = -v.global_basis.z
		var at := v.body.pose()[v.body.skeleton.find_bone("chest")].origin
		v.shot(v.body.trace(at + Vector3(0.3, 1.0, 0.2) + f2, (at - (at + Vector3(0.3, 1.0, 0.2) + f2)).normalized(), 4.0)[0], -f2)
		v.die(at, Vector3.ZERO)
		cam.make_current()
		for i in 3:
			await wait([0.3, 2.0, 5.0][i])
			var lies := v.middle_of()
			cam.look_at_from_position(lies + f2 * 1.3 + Vector3(0.5, 0.9, 0.3), lies)
			await snap("sofa_%d" % i)
	await wait(25.0)
	print("later ", homes.map(func(p: Npc) -> String: return state(p) + (" in" if p.inside() else " out")))
	print("fps ", Engine.get_frames_per_second())
