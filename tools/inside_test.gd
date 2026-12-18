extends Node
# Test: in the café, a shop and a block of flats you hear that place; outside nothing of it.
func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var bs: BuildingSounds = game.find_children("*", "BuildingSounds", true, false)[0]
	var heard := {}
	Gore.here.child_entered_tree.connect(func(n: Node) -> void:
		n.ready.connect(func() -> void:
			if n is AudioStreamPlayer3D and n.stream:
				var f: String = n.stream.resource_path.get_file().get_basename().rstrip("0123456789_")
				heard[f] = heard.get(f, 0) + 1))
	for kind in ["Cafe", "Grocery", "Apartments"]:
		var room: Room = Room.all.filter(func(r: Room) -> bool: return r.get_script().get_global_name() == kind)[0]
		game.player.global_position = room.to_global(Vector3(room.wide / 2.0, 0.1, -room.deep / 2.0))
		game.player.reset_physics_interpolation()
		heard.clear()
		await get_tree().create_timer(20.0).timeout
		print(kind, ": in ", bs._room.get_script().get_global_name() if bs._room else "nothing", ", tone ", bs._tone.stream.resource_path.get_file() if bs._tone else "-", ", heard ", heard.keys().filter(func(k: String) -> bool: return k in ["clink", "steam", "beep", "wood", "television", "flush", "door"]).map(func(k: String) -> String: return k + " " + str(heard[k])))
	get_tree().quit()
