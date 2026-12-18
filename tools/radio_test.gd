extends Node
# Test: a radio playing when it is shot slurs down and crackles out.
func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var radios := Thing.all.filter(func(t: Thing) -> bool: return is_instance_valid(t) and t.says[0] == "Turn the radio on")
	print("radios ", radios.size())
	var r: Thing = radios[0]
	r.turn(true)
	await get_tree().create_timer(0.5).timeout
	var tune: AudioStreamPlayer3D = r.get_parent().find_children("*", "AudioStreamPlayer3D", false, false).filter(func(s: AudioStreamPlayer3D) -> bool: return "radio.wav" in s.stream.resource_path and s.playing)[0]
	r.shatter()
	await get_tree().process_frame
	var crackle := Gore.here.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer3D and n.stream and "radio_dies" in n.stream.resource_path).size()
	print("after the shot: playing ", tune.playing, " pitch ", snappedf(tune.pitch_scale, 0.01), " crackle ", crackle)
	await get_tree().create_timer(1.0).timeout
	print("a second later: playing ", tune.playing, " pitch ", snappedf(tune.pitch_scale, 0.01))
	get_tree().quit()
