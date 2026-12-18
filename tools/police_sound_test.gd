extends Node
# Test: officers' radios crackle near you, orders go through the megaphone, sirens and engines follow doppler.
func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var cop: Officer = game.police.cops[0]
	cop.global_position = game.player.global_position + Vector3(4, 0, 0)
	cop.visible = true
	cop.duty = true
	cop.process_mode = Node.PROCESS_MODE_INHERIT
	cop._radio = 0.0
	await get_tree().create_timer(0.5).timeout
	var radio := cop.find_children("*", "AudioStreamPlayer3D", true, false).filter(func(n: Node) -> bool: return n.stream and "radio_chatter" in n.stream.resource_path)
	print("radio crackles ", radio.size(), " processing ", cop.is_physics_processing(), " fit ", cop.fit(), " state ", cop.state, " police ", cop.police != null,  " left ", cop._radio, " duty ", cop.duty, " visible ", cop.visible, " ", cop.process_mode)
	var through := 0
	for i in 20:
		cop._words.hush()
		cop._speak("cop_stop", 0, 6.0, -1)
		through += int(cop._words.bus == &"Megaphone")
	print("megaphone ", through, " of 20, bus there ", AudioServer.get_bus_index(&"Megaphone") >= 0)
	print("camera doppler ", game.player.camera.doppler_tracking)
	get_tree().quit()
