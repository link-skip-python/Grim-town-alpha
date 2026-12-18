extends Node
# Test: break windows and the shape the sound sees is made again without the glass, without a stall.
func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout
	var panes := game.find_children("*", "Pane", true, false).filter(func(p: Pane) -> bool: return p.whole)
	print("acoustics on ", Acoustics.on, " holders ", Acoustics.here._holders.keys() if Acoustics.here else -1, " panes ", panes.size())
	for i in 6:
		panes[i * 7].burst(Vector3(0, 0, 1))
	var worst := 0.0
	var t := 0.0
	while t < 6.0:
		await get_tree().process_frame
		var d := get_process_delta_time()
		t += d
		if t > 1.0:
			worst = maxf(worst, d)
	print("after: holders ", Acoustics.here._holders.keys(), " worst frame while making it again ", snappedf(worst * 1000.0, 0.1), " ms")
	get_tree().quit()
