extends Node
func _ready() -> void:
	var game = load("res://main.tscn").instantiate()
	add_child(game)
	while game.people.is_empty():
		await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().create_timer(1.0).timeout
	var p: Npc = game.people[0]
	p.state = Npc.State.IDLE
	var hits := p.body.trace(p.middle_of() + Vector3(0, 0, 2), Vector3(0, 0, -1), 5.0)
	print("hits ", hits.size(), " groups ", hits.map(func(h): return h.group))
	p.shot(hits[0], Vector3(0, 0, -1))
	print("voice ", p._voice.playing, " voices ", Npc._voices, " state ", p.state)
	game._on_shot(p.global_position, 45.0)
	print("voices ", Npc._voices)
	for i in 8:
		await get_tree().create_timer(0.15).timeout
		print(Npc._voices, " ", p._voice.playing, " ", game.people.filter(func(q): return q._voice.playing).size())
	get_tree().quit()
