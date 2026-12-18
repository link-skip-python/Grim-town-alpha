extends Node
# Test: the real body cam puts the cheap microphone on the world's sound, and taking it off removes all of it.
func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var world := AudioServer.get_bus_index(&"World")
	var plain := AudioServer.get_bus_effect_count(world)
	Settings.body_cam = 2
	Settings.changed.emit()
	await get_tree().process_frame
	var on := []
	for i in AudioServer.get_bus_effect_count(world):
		on.append(AudioServer.get_bus_effect(world, i).get_class())
	Settings.body_cam = 0
	Settings.changed.emit()
	await get_tree().process_frame
	print("plain ", plain, " body cam ", on, " off again ", AudioServer.get_bus_effect_count(world))
	get_tree().quit()
