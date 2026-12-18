extends Node
# Test: the first kill starts your song at 0:11.
func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	print("song test")
	print("choices ", Song.choices().map(func(c: Array) -> String: return c[0]))
	print("before ", Song.here.playing)
	Net.score(Net.me, "kills")
	await get_tree().create_timer(2.5, true, false, true).timeout
	print("world db ", snappedf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"World")), 0.1), " gore bus ", Gore.here.sound("sounds/kick.wav", Vector3.ZERO).bus)
	print("playing ", Song.here._playing, " ", Song.here.playing, " at ", snappedf(Song.here.get_playback_position(), 0.1), " len ", snappedf(Song.here.stream.get_length(), 0.1))
	Settings.music = 3
	Settings.changed.emit()
	await get_tree().create_timer(0.5, true, false, true).timeout
	print("switched ", Song.here._playing, " at ", snappedf(Song.here.get_playback_position(), 0.1))
	Settings.music = 1
	get_tree().quit()
