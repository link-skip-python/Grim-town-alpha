extends "res://tools/gore_test.gd"
# Test: does anybody pass through a wall, a door or the furniture? Also goes up the stairs, and takes pictures.
#   godot --path . res://tools/walk_test.tscn -- <output folder>

var was := {}
var bad := {}
var frames := 0
var watching := false


func _physics_process(_delta: float) -> void:
	if not watching:
		return
	frames += 1
	var space := get_viewport().find_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.1
	for p: Npc in game.people:
		if not p.visible or p.body.doll or p.state == Npc.State.HOME:
			was.erase(p)
			continue
		var at := p.global_position
		if was.has(p) and was[p].distance_to(at) > 0.005 and was[p].distance_to(at) < 3.0:
			var ray := PhysicsRayQueryParameters3D.create(was[p] + Vector3(0, 1.3, 0), at + Vector3(0, 1.3, 0), 1 | 8)
			var hit := space.intersect_ray(ray)
			if hit:
				note("crossed", p, hit.collider)
		if p._leave == Vector3.ZERO:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = ball
			q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 1.3, 0))
			q.collision_mask = 1
			for hit: Dictionary in space.intersect_shape(q, 1):
				note("inside", p, hit.collider)
		was[p] = at


func note(what: String, p: Npc, with: Node3D) -> void:
	var key_ := "%s %s %s" % [what, state(p), "door" if with is AnimatableBody3D else "solid"]
	if not bad.has(key_):
		bad[key_] = [0, p.person_name, p.global_position.snapped(Vector3.ONE * 0.1), with.global_position.snapped(Vector3.ONE * 0.1)]
	bad[key_][0] += 1


func stand(at: Vector3, to: Vector3) -> void:
	pl.camera.make_current()
	pl.global_position = at
	pl.reset_physics_interpolation()
	await wait(0.4)
	pl.look_toward(to)
	await wait(0.15)


func hold(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(11)
	Settings.use_preset(Settings.Level.FULL)
	var t := Time.get_ticks_msec()
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	print("ready ms ", Time.get_ticks_msec() - t, " flats ", game.town.flats.size(), " people ", game.people.size())
	pl = game.player
	add_child(cam)
	await wait(1.0)
	pl.weapon.visible = false
	var map := get_tree().root.get_world_3d().navigation_map
	for house in Apartments.houses:
		var top: float = house.floors * Town.STOREY
		var a: Vector3 = house.global_transform * house.p(house.mid, 2.0)
		var b: Vector3 = house.global_transform * house.p(house.mid, 2.0, top)
		var path := NavigationServer3D.map_get_path(map, a, b, true)
		print("house ", house.number, " floors ", house.floors, " way up ", path.size(), " ends off ", snappedf(path[-1].distance_to(b), 0.1) if path else 99.0)
	if OS.get_cmdline_user_args().size() < 2:
		var h := Apartments.houses[0]
		cam.fov = 70
		cam.make_current()
		cam.look_at_from_position(h.global_transform * h.p(h.mid, -14.0, 3.0), h.global_transform * h.p(h.mid, 0, 5.0))
		await snap("street")
		await stand(h.global_transform * h.p(h.mid - 0.67, 4.6), h.global_transform * h.p(h.mid, 9.0, 1.9))
		await wait(1.0)
		await snap("stairs")
		var y0 := pl.global_position.y
		for goal: Array in [[-0.67, 10.0, 1.6, "landing"], [0.67, 10.0, 1.6, "turn"], [0.67, 3.9, 3.2, "upstairs"], [0.67, 10.0, 1.6, "down"], [-0.67, 10.0, 1.6, "turn back"], [-0.67, 4.2, 0.0, "below"]]:
			var to: Vector3 = h.global_transform * h.p(h.mid + goal[0], goal[1], goal[2])
			hold(KEY_W, true)
			var left := 5.0
			while left > 0.0 and Vector2(to.x - pl.global_position.x, to.z - pl.global_position.z).length() > 0.3:
				pl.look_toward(to + Vector3(0, 1.6, 0))
				await get_tree().physics_frame
				left -= 1.0 / 60.0
			hold(KEY_W, false)
			print("climb ", goal[3], " height ", snappedf(pl.global_position.y - y0, 0.1), " should be ", goal[2], " time left ", snappedf(left, 0.1), " at ", h.global_transform.affine_inverse() * pl.global_position)
			if goal[3] in ["landing", "upstairs"]:
				await snap(goal[3])
		await stand(h.global_transform * h.p(h.mid, 2.0, 3.2), h.global_transform * h.p(h.mid, 8.0, 4.0))
		print("people upstairs ", game.people.filter(func(p: Npc) -> bool: return p.pooled and p.visible).size())
		var up := h.upstairs[0]
		for flat in up.flats:
			cam.make_current()
			var c := flat.area.get_center()
			cam.look_at_from_position(up.global_transform * up.p(c.x, 6.2, 1.8), up.global_transform * up.p(c.x, 0.5, 0.9))
			await snap("flat_%d" % up.flats.find(flat))
			cam.look_at_from_position(up.global_transform * up.p(c.x, 1.0, 1.8), up.global_transform * up.p(c.x - 0.6, 6.2, 0.9))
			await snap("flatb_%d" % up.flats.find(flat))
		var v := who("Male_Adult_02", up.global_transform * up.p(up.mid, 3.0), 0.0)
		await wait(0.2)
		v.global_position.y = up.global_position.y
		var at := v.middle_of()
		var f := -v.global_basis.z
		v.shot(v.body.trace(at + f * 2.0, -f, 4.0)[0], -f)
		v.die(at, -f * 50.0)
		await wait(9.0)
		var lies := v.middle_of()
		cam.look_at_from_position(lies + Vector3(0.6, 1.6, 0.5), lies)
		await snap("blood_upstairs")
		cam.look_at_from_position(lies + Vector3(0.6, -1.4, 0.5), lies - Vector3(0, 3.2, 0))
		await snap("blood_downstairs")
	else:
		# everybody moves around a lot, then they are scared
		watching = true
		var h := Apartments.houses[1]
		await stand(h.global_transform * h.p(h.mid, 2.0, 3.2), h.global_transform * h.p(h.mid, 8.0, 4.0))
		for i in 8:
			for p: Npc in game.people:
				if p.home and p.state == Npc.State.HOME:
					p._timer = randf_range(0.0, 4.0)
			await wait(6.0)
		print("calm: ", bad, " frames ", frames, " fps ", Engine.get_frames_per_second())
		bad = {}
		for flat: Flat in game.town.flats:
			flat.room.doors.filter(func(d: Dictionary) -> bool: return d.flat == flat)[0].thing.shatter()
		for i in 3:
			game._on_shot(h.global_transform * h.p(h.mid, 2.0, 3.2), 80.0)
			await wait(7.0)
		print("scared: ", bad, " states ", game.people.map(func(p: Npc) -> String: return state(p)))
		print("fps ", Engine.get_frames_per_second())
	get_tree().quit()
