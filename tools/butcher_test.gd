extends Node
# Test: the Grimtown Butcher from the syringe to the bay, headless.
#   godot --headless --path . res://tools/butcher_test.tscn

var game: Node3D


func _ready() -> void:
	Butcher.on = true
	Settings.map = "town"
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var b: Butcher = null
	for c in game.get_children():
		if c is Butcher:
			b = c
	print("butcher node ", b != null, "  quay height ", Town.height_at(Vector3(-20, 0, -90)), "  bay height ", Town.height_at(Vector3(-20, 0, -120)))
	var pl: Player = game.player
	await get_tree().create_timer(2.0).timeout
	var who: Npc = null
	for p: Npc in game.people:
		if p.state == Npc.State.WALK and not p.officer and not p.cleaner and p.home == null:
			who = p
			break
	# behind them, looking at them
	var back := who.global_basis.z.normalized()
	pl.global_position = who.global_position + back * 0.9
	pl._yaw = atan2(back.x, back.z)
	pl._pitch = -0.25
	who.state = Npc.State.IDLE
	await get_tree().process_frame
	b._hold_syringe(true)
	await get_tree().process_frame
	var eye := pl.camera.global_position
	var to := who.middle_of() + Vector3(0, 0.35, 0) - eye
	print("aim: far ", snappedf(to.length(), 0.01), " dot ", snappedf(to.normalized().dot(-pl.camera.global_basis.z), 0.01), " state ", who.state, " eye ", eye, " who ", who.global_position)
	b._inject()
	await get_tree().create_timer(1.5).timeout
	print("sedated: asleep ", who.asleep, " state ", who.state, " limp ", who.body.doll != null)
	b._lay_on_table(who)
	await get_tree().create_timer(1.0).timeout
	print("on table near ", snappedf(who.middle_of().distance_to(Butcher.TABLE), 0.01))
	b._finish(who)
	print("finished: asleep ", who.asleep, " kills ", b.finished)
	b._bag(who)
	await get_tree().create_timer(1.0).timeout
	print("bags ", b._bags.size(), " stashed ", who.stashed)
	pl.global_position = Butcher._boat_node.global_position + Vector3(0, 0, 2.2) * Vector3(1, 0, 1) + Vector3(0, Town.CURB, 0)
	for bag in b._bags.duplicate():
		b._pick_up(bag)
		await get_tree().process_frame
		b._put_down()
	print("in boat ", b._in_boat.size())
	b._board()
	for i in 240:                       # full speed, straight out
		Input.action_press("ui_up")
		b._speed = 7.0
		b._boat_node.global_position += Vector3(0, 0, -7.0 / 60.0)
		await get_tree().physics_frame
	print("boat at z ", int(b._boat_node.global_position.z), " player z ", int(pl.global_position.z))
	b._throw_bag()
	b._throw_bag()
	await get_tree().create_timer(14.0).timeout
	print("dumped ", b.dumped, " left in water ", b._bags.size())
	b._leave_boat()
	await get_tree().create_timer(1.0).timeout
	print("swimming: y ", snappedf(pl.global_position.y, 0.01), " slow ", pl.slow)
	print("goal: ", b._goal.text.replace("\n", " | "))
	# a second one wakes up again
	var other: Npc = null
	for p: Npc in game.people:
		if p.state == Npc.State.WALK and not p.officer and not p.cleaner and p.home == null and p != who:
			other = p
			break
	other.sedate(other.global_position + other.global_basis.z)
	b._asleep[other] = 3.0
	await get_tree().create_timer(5.0).timeout
	print("second: asleep ", other.asleep, " state ", other.state)
	await get_tree().create_timer(4.0).timeout
	print("second later: state ", other.state, " (8 = FLEE)")
	get_tree().quit()
