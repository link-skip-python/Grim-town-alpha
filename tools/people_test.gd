extends Node
# Test: what people do in a calm town, and what they do when shots ring out.
var game: Node


func _ready() -> void:
	seed(11)
	Settings.police = false
	Settings.cant_die = true
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var seen := {}
	var out := 0
	for i in 60:                                   # a calm minute
		await get_tree().create_timer(1.0).timeout
		for p: Npc in game.people:
			if p.visible and p._act != "":
				seen[p._act] = seen.get(p._act, 0) + 1
			if p.home and p._out > 0 and not p.inside():
				out += 1
	print("FRAMECHECK_START")
	print("calm acts ", seen.size(), " ", seen)
	print("out of their flats (person-seconds) ", out)
	var errors_before := 0
	var reacted := {}
	for round_ in 3:                               # shots in three places
		var at: Vector3 = game.random_place()
		game.player.global_position = at
		await get_tree().create_timer(0.5).timeout
		for s in 3:
			game.shot_heard(at + Vector3(0, 1.5, 0), 45.0)
			await get_tree().create_timer(0.4).timeout
		await get_tree().create_timer(6.0).timeout
		for p: Npc in game.people:
			if p.mind and p.mind.reacted != "":
				reacted[p.mind.reacted] = reacted.get(p.mind.reacted, 0) + 1
				p.mind.reacted = ""
	print("reactions ", reacted)
	var states := {}
	for p: Npc in game.people:
		states[Npc.State.keys()[p.state]] = states.get(Npc.State.keys()[p.state], 0) + 1
	print("states now ", states, " your health ", game.me.health)
	get_tree().quit()
