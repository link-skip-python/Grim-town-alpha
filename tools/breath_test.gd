extends Node
# Test: winded after a run, you hear yourself breathe, faster at first, until you get your breath back.
func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var pl: Player = game.player
	pl.winded = 1.0
	var breaths := 0
	var was := false
	for s in 10:
		var n := 0
		for f in 30:
			pass
			await get_tree().create_timer(0.1).timeout
			if pl._lungs.playing and not was:
				n += 1
			was = pl._lungs.playing
		breaths += n
		if true:
			print("second ", s * 3, ": winded ", snappedf(pl.winded, 0.01), " breaths in 3 s ", n)
	get_tree().quit()
