extends "res://tools/gore_test.gd"
# Test: how long people take to react to a gunshot.
#   godot --path . res://tools/react_test.tscn -- <output folder>

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(9)
	Settings.use_preset(Settings.Level.FULL)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	game.hud.visible = false
	pl.weapon.visible = false
	add_child(cam)
	cam.fov = 40
	cam.make_current()
	await wait(1.0)
	for p: Npc in game.people:
		if p.partner:
			p.end_chat()
		p._stroll()
	var from: Vector3 = pl.global_position
	var left: Array = game.people.filter(func(p: Npc) -> bool: return p.home == null and p.visible)
	var times: Array[float] = []
	for p: Npc in left:
		p.hear(from)
	await wait(0.8)
	# far off, one shot only makes them wonder (people/mind.gd first_bang); the second one, a moment later, settles it
	print("unsure after one shot ", left.filter(func(p: Npc) -> bool: return p.mind.now() < p.mind._unsure_until).size(), " of ", left.size())
	left = left.filter(func(p: Npc) -> bool: return not p.state in [Npc.State.FLEE, Npc.State.COWER])
	var start := Engine.get_physics_frames()
	for p: Npc in left:
		p.hear(from)
	while not left.is_empty() and Engine.get_physics_frames() - start < 120:
		await get_tree().physics_frame
		for p: Npc in left.duplicate():
			if p.state in [Npc.State.FLEE, Npc.State.COWER]:
				left.erase(p)
				times.append((Engine.get_physics_frames() - start) * 1000.0 / Engine.physics_ticks_per_second - p.global_position.distance_to(from) / 0.343)
	var sum := 0.0
	for x in times:
		sum += x
	var doing := {}
	for p: Npc in left:
		var k := "%s %s %dm%s%s" % [p.mind.reacted, Npc.State.keys()[p.state], roundi(p.global_position.distance_to(from) / 10.0) * 10, "" if p.visible else " hidden", " unsure" if p.mind.now() < p.mind._unsure_until else ""]
		doing[k] = doing.get(k, 0) + 1
	print("the others: ", doing)
	print("reacted ", times.size(), " never ", left.size(), " average ms ", roundi(sum / times.size()), " fastest ", roundi(times.min()), " slowest ", roundi(times.max()))
	times.clear()
	for i in 12:
		var hit: Npc = game.people[i]
		hit._stroll()
		await wait(0.3)
		var c := hit.middle_of()
		var f := hit.body.pose()[0].basis.z
		var tick := Engine.get_physics_frames()
		var beside := f.cross(Vector3.UP) * 0.08          # through the middle goes the spine: they would fall
		var hits: Array = hit.body.trace(c + beside + f * 2.0, -f, 4.0)
		if hits.is_empty():
			print("missed ", state(hit))
			continue
		hit.shot(hits[0], -f)
		while not hit.state in [Npc.State.FLEE, Npc.State.COWER] and Engine.get_physics_frames() - tick < 120:
			await get_tree().physics_frame
		times.append((Engine.get_physics_frames() - tick) * 1000.0 / Engine.physics_ticks_per_second)
	print("react when shot, ms: ", times.map(func(x: float) -> int: return roundi(x)), " average ", roundi(times.reduce(func(a: float, b: float) -> float: return a + b) / times.size()))
	get_tree().quit()
