extends Node
# Test: birds, wind, horns and (in a downpour) thunder play around you; indoors the town turns dull and quiet.
func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var around: Ambience = game.find_children("*", "Ambience", true, false)[0]
	var heard := {}
	around.child_entered_tree.connect(func(n: Node) -> void:
		n.ready.connect(func() -> void:
			var k: String = n.stream.resource_path.get_file().get_slice("_", 0)
			heard[k] = heard.get(k, 0) + 1))
	await get_tree().create_timer(30.0).timeout
	print("30 s of a dry day: ", heard)
	heard.clear()
	game.weather.amount = 1.0
	game.weather._goal = 1.0
	for i in 4:
		around._next.thunder = 0.0
		await get_tree().create_timer(6.0).timeout
	await get_tree().create_timer(14.0).timeout
	print("downpour: ", heard)
	var outside := AudioServer.get_bus_index(&"Outside")
	var dull: AudioEffectLowPassFilter = AudioServer.get_bus_effect(outside, 0)
	print("out: cutoff ", int(dull.cutoff_hz), " Hz, ", snappedf(AudioServer.get_bus_volume_db(outside), 0.1), " dB")
	game.player.weapon._ears._room = 1.0
	game.player.weapon._ears._next = 99.0
	await get_tree().create_timer(3.0).timeout
	print("in: cutoff ", int(dull.cutoff_hz), " Hz, ", snappedf(AudioServer.get_bus_volume_db(outside), 0.1), " dB")
	get_tree().quit()
