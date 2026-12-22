extends "res://tools/gore_test.gd"
# Test: how people take a shooting: far off unsure at first, then running; with their friends; copying the
# others; not feeling a hit at first; helping once it is quiet; shaken afterwards.
#   godot --headless --path . res://tools/psych_test.tscn -- <output folder>


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(11)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	await wait(1.5)
	var from: Vector3 = pl.global_position
	var street: Array = game.people.filter(func(p: Npc) -> bool: return p.home == null and not p.officer and p.visible)
	print("people outside ", street.size())
	var close_pairs := []
	for p: Npc in street:
		if p.mate and p.mate in street and p.get_instance_id() < p.mate.get_instance_id() and p.global_position.distance_to(p.mate.global_position) < 25.0:
			close_pairs.append(p)
	if close_pairs.is_empty():             # put a couple together, to see what they do
		for p: Npc in street:
			if p.mate and p.mate in street and p.global_position.distance_to(from) > 12.0:
				p.mate.global_position = p.global_position + Vector3(1.0, 0, 0)
				p.mate.reset_physics_interpolation()
				close_pairs.append(p)
				if close_pairs.size() >= 3:
					break
	game._on_shot(from, 70.0)
	await wait(2.5)
	_bands("after one shot", street, from)
	game._on_shot(from, 70.0)
	await wait(2.5)
	_bands("after the second", street, from)
	var picks := {}
	for p: Npc in street:
		if p.mind.reacted != "":
			picks[p.mind.reacted] = picks.get(p.mind.reacted, 0) + 1
	print("what they did: ", picks)
	var pairs := 0
	var together := 0
	for p: Npc in close_pairs:
		print("  pair: ", p.mind.reacted, " / ", p.mate.mind.reacted, ", apart ", snappedf(p.global_position.distance_to(p.mate.global_position), 0.1), " m")
		if p.state == Npc.State.FLEE and p.mate.state == Npc.State.FLEE:
			pairs += 1
			if p._agent.target_position.distance_to(p.mate._agent.target_position) < 4.0:
				together += 1
	print("friends both running: ", pairs, ", the same way: ", together)
	# hit while running for their life
	var numb := 0
	var tried := 0
	for p: Npc in street:
		if tried >= 12 or p.state != Npc.State.FLEE or p.wounded or p.body.doll:
			continue
		var at := p.body.pose()[p.body.skeleton.find_bone("thigh_L")] * Vector3(0, -0.15, 0)
		var hits := p.body.trace(at + Vector3(0, 0, -2), Vector3(0, 0, 1), 4.0)
		if hits.is_empty():
			continue
		tried += 1
		p.shot(hits[0], Vector3(0, 0, 1))
		await wait(0.5)
		if p.wounded == "" and p.state == Npc.State.FLEE:
			numb += 1
	print("hit in the leg while running: ", tried, ", still running without noticing after 0.5 s: ", numb)
	await wait(6.0)
	print("   after 6.5 s, noticed now: ", street.filter(func(p: Npc) -> bool: return p.wounded != "").size())
	# quiet now, and the shooter far away: does anybody come to help?
	pl.global_position = from + Vector3(80, 0, 80)
	var bleeding: Array = street.filter(func(p: Npc) -> bool: return p.bleeding > 0.0 and p.state != Npc.State.DEAD)
	print("bleeding: ", bleeding.size())
	var helpers := 0
	# one of them bleeds in the middle of a few who are fine
	var victim: Npc = bleeding[0] if bleeding else null
	if victim:
		var k := 0
		for p: Npc in street:
			if p != victim and p.wounded == "" and p.bleeding <= 0.0 and p.state != Npc.State.DEAD and k < 6:
				p.global_position = victim.global_position + Vector3(4.0 + k * 1.5, 0, 6.0)
				p.reset_physics_interpolation()
				p._stroll()
				k += 1
		print("calm people placed near a bleeding one: ", k)
	for i in 30:
		await wait(1.0)
		helpers = maxi(helpers, street.filter(func(p: Npc) -> bool: return p._tending != null).size())
		if victim and i % 10 == 0:
			print("  victim bleeding ", snappedf(victim.bleeding, 0.01), " state ", victim.state, " visible ", victim.visible, " quiet ", snappedf(game.quiet_for(), 0.1), " shooter ", snappedf(game.nearest_player(victim.global_position).distance_to(victim.global_position), 0.1))
	print("most at once in 30 s of quiet, people pressing on someone's wound: ", helpers)
	print("shaken: ", street.filter(func(p: Npc) -> bool: return p.mind.shaken > 0.0).size(), " of ", street.size())
	print("crying, sad, staring: ", street.filter(func(p: Npc) -> bool: return p._act in ["cry", "cry_b", "sad", "stand", "look"]).size())
	print("done")
	get_tree().quit()


func _bands(what: String, street: Array, from: Vector3) -> void:
	var far_unsure := 0
	var far_ran := 0
	var far_calm := 0
	var near_ran := 0
	var near := 0
	for p: Npc in street:
		var d: float = p.global_position.distance_to(from)
		if d < 15.0:
			near += 1
			if p.state >= Npc.State.FLEE or p._act_then != "":
				near_ran += 1
		elif d > 25.0 and d < 60.0:
			if p.state >= Npc.State.FLEE or p._act_then == "flee":
				far_ran += 1
			elif p._act == "look":
				far_unsure += 1
			else:
				far_calm += 1
	print(what, ": close by ", near_ran, " of ", near, " reacted; 25-60 m away: looking ", far_unsure, ", running or hiding ", far_ran, ", carrying on ", far_calm)
