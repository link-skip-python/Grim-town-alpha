extends Node
# Test: zombies mode. They come out of sight, close in, bite, die and are counted, and the next wave comes.
#   godot --path . res://tools/zombies_test.tscn -- <output folder>   (pictures only with a window)

var game: Node3D


func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else ""
	Zombies.on = true
	Settings.map = "town"
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var z: Zombies = null
	for c in game.get_children():
		if c is Zombies:
			z = c
	print("zombies node ", z != null, "  police on ", Police.on())
	game.me.health = 100000                 # it should not end before the test does
	await get_tree().create_timer(14.0).timeout
	var pl: Vector3 = game.player.global_position
	print("wave ", z.wave, " alive ", z._alive.size(), " to come ", z._to_come, " board: ", z._board.text)
	var start := {}
	for one in z._alive:
		start[one] = one.global_position.distance_to(pl)
	print("start distances ", start.values().map(func(d: float) -> int: return roundi(d)))
	print("gaits ", z._alive.map(func(n: Npc) -> String: return "%s %.2f" % [n._gaits[n._gait][0].get_file(), n._speed]))
	for step in 4:
		await get_tree().create_timer(10.0).timeout
		print("  after ", (step + 1) * 10, " s: ", start.keys().map(func(n: Npc) -> String: return "%d%s" % [roundi(n.global_position.distance_to(pl)), "" if n._prey == null else "*"]))
	var closer := 0
	for one in start:
		if is_instance_valid(one) and one.state != Npc.State.DEAD and one.global_position.distance_to(pl) < start[one] - 3.0:
			closer += 1
		else:
			print("  not closer: ", roundi(start[one]), " -> ", roundi(one.global_position.distance_to(pl)), " state ", Npc.State.keys()[one.state], " wounded '", one.wounded, "' prey ", one._prey, " path done ", one._agent.is_navigation_finished(), " vel ", one.velocity.length(), " anim ", one._anim.assigned_animation)
	print("closer after 10 s: ", closer, " of ", start.size())
	# bring one right up to me: does it bite?
	var near: Npc = z._alive[0]
	near.global_position = pl + Vector3(1.0, 0, 0)
	near.reset_physics_interpolation()
	var before: int = game.me.health
	await get_tree().create_timer(4.0).timeout
	print("bitten: health ", before, " -> ", game.me.health, "  act ", near._act, " anim ", near._anim.assigned_animation)
	if out and DisplayServer.get_name() != "headless":
		var cam := Camera3D.new()
		add_child(cam)
		cam.look_at_from_position(pl + Vector3(-2.5, 1.7, 2.5), near.global_position + Vector3(0, 1.2, 0))
		cam.make_current()
		await get_tree().create_timer(0.5).timeout
		get_viewport().get_texture().get_image().save_jpg(out + "/bite.jpg")
	# kill them all
	for one in z._alive.duplicate():
		one.die(one.middle_of(), Vector3(0, 2, 0))
	await get_tree().create_timer(1.0).timeout
	print("after killing: kills ", z.kills, " alive ", z._alive.size(), " to come ", z._to_come, " board: ", z._board.text)
	var waited := 0.0
	while z.wave < 2 and waited < 60.0:
		await get_tree().create_timer(1.0).timeout
		waited += 1.0
		for one in z._alive.duplicate():
			one.die(one.middle_of(), Vector3(0, 2, 0))
	print("wave ", z.wave, " after ", waited, " s; townspeople still alive ", game.people.filter(func(p: Npc) -> bool: return not p.zombie and p.state != Npc.State.DEAD and p.visible and not p.officer).size())
	# and the end
	game.me.health = 5
	var last: Npc = null
	while last == null:
		await get_tree().create_timer(0.5).timeout
		if z._alive.size():
			last = z._alive[0]
	last.global_position = game.player.global_position + Vector3(0.9, 0, 0)
	last.reset_physics_interpolation()
	await get_tree().create_timer(4.0).timeout
	print("dead: ", game.me.down(), "  over ", z._over)
	get_tree().quit()
