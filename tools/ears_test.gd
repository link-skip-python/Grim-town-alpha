extends Node
# Test: outdoors a shot comes back off the buildings; a close explosion rings the ears; the switch turns ringing off.
func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var pl = game.player
	var ears = pl.weapon._ears
	await get_tree().create_timer(1.0).timeout
	print("walls seen ", ears._walls.size(), " room ", snappedf(ears._room, 0.01))
	var t0 := Time.get_ticks_usec()
	ears.tail(pl.weapon._sounds.values()[0].stream, 80.0, pl.global_position)
	var backs: Array = ears.get_children().filter(func(c: Node) -> bool: return c is AudioStreamPlayer3D)
	print("echoes ", backs.size(), " took us ", Time.get_ticks_usec() - t0)
	for b: AudioStreamPlayer3D in backs:
		print("  at ", snappedf(b.global_position.distance_to(pl.global_position), 0.1), " m  ", snappedf(b.volume_db, 0.1), " dB")
	print("Tail bus ", AudioServer.get_bus_index(&"Tail"), " muffle on World ", AudioServer.get_bus_effect_count(AudioServer.get_bus_index(&"World")))
	ears._ring = 0.0
	game.boom(pl.global_position + Vector3(5, 0, 0), Vector3.UP)
	print("ring after boom at 5 m ", snappedf(ears._ring, 0.01))
	Settings.ear_ringing = false
	ears._ring = 0.0
	game.boom(pl.global_position + Vector3(5, 0, 0), Vector3.UP)
	print("ring with switch off ", snappedf(ears._ring, 0.01))
	Settings.ear_ringing = true
	await get_tree().create_timer(1.0).timeout
	get_tree().quit()
