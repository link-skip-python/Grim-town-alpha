extends Node
# Test: a scream, breaking glass and a car alarm make people nearby look, and some of them run.
func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout
	var out_: Array = game.people.filter(func(p: Npc) -> bool: return p.visible and not p.home and not p.officer and not p.cleaner)
	for what: Array in [["scream", 22.0, 0.45], ["glass", 18.0, 0.35], ["alarm", 25.0, 0.15]]:
		var at: Vector3 = out_[randi() % out_.size()].global_position + Vector3(3, 0, 0)
		var near := out_.filter(func(p: Npc) -> bool: return p.global_position.distance_to(at) < what[1] and p.state < Npc.State.FLEE)
		game.noticed(at, what[1], what[2])
		await get_tree().create_timer(1.5).timeout
		var looked := near.filter(func(p: Npc) -> bool: return p._face == at).size()
		var ran := near.filter(func(p: Npc) -> bool: return p.state >= Npc.State.FLEE).size()
		print(what[0], ": ", near.size(), " near, ", looked, " looked, ", ran, " ran")
		await get_tree().create_timer(8.0).timeout
	get_tree().quit()
