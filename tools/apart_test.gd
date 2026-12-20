extends "res://tools/gore_test.gd"
# Test: people who crouch or stand in the same place move apart, and then keep still.
#   godot --headless --path . res://tools/apart_test.tscn -- <output folder>


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(5)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	await wait(1.0)
	var all: Array = game.people.filter(func(p: Npc) -> bool: return p.home == null and not p.officer)
	for state: int in [Npc.State.COWER, Npc.State.IDLE]:
		var sets := []
		for g in 5:
			var four: Array = all.slice(g * 4, g * 4 + 4)
			if four.size() < 4:
				break
			var spot: Vector3 = game.random_place()
			spot.y = game.ground_height(spot)
			for k in 4:
				var p: Npc = four[k]
				if p.partner:
					p.end_chat()
				p._stroll()
				p.state = state
				p._timer = 60.0
				p.velocity = Vector3.ZERO
				p.global_position = spot + Vector3(0.1 * (k % 2), 0, 0)      # two pairs exactly alike
			sets.append(four)
		for t in 5:
			var least := []
			for four: Array in sets:
				var near := INF
				for a in 4:
					for b in a:
						if four[a].state == state and four[b].state == state:
							near = minf(near, four[a].global_position.distance_to(four[b].global_position))
				least.append(snappedf(near, 0.01))
			print("state ", state, " after ", t * 2, " s, nearest two of each four: ", least)
			if t < 4:
				await wait(2.0)
		var moved := 0.0
		var was := {}
		for four: Array in sets:
			for p: Npc in four:
				was[p] = p.global_position
		for i in 60:
			await get_tree().physics_frame
			for p: Npc in was:
				if p.state == state:
					moved = maxf(moved, (p.global_position - was[p]).length())
				was[p] = p.global_position
		print("largest step in a frame once settled: ", snappedf(moved, 0.0001), " m")
	# do they choose different places to hide?
	for p: Npc in all:
		p._stroll()
	await wait(1.0)
	var hiders := []
	for p: Npc in all:
		if p.mind.hide():
			hiders.append(p)
	var close := 0
	for a in hiders.size():
		for b in a:
			if hiders[a]._agent.target_position.distance_to(hiders[b]._agent.target_position) < 0.95:
				close += 1
	print("hiding: ", hiders.size(), " people, pairs on the same spot: ", close)
	var start := Time.get_ticks_usec()
	for i in 100:
		for p: Npc in game.people:
			p._make_room()
	print("cost of one round for ", game.people.size(), " people: ", (Time.get_ticks_usec() - start) / 100, " us")
	print("done")
	get_tree().quit()
