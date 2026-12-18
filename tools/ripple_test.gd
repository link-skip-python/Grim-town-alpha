extends Node
# Picture: puddles in a downpour, with rain rings in them.
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	game.weather.amount = 1.0
	game.weather._goal = 1.0
	game.weather._wet = 1.0
	var sl: ScreenLook = game.find_children("*", "ScreenLook", true, false)[0]
	sl.process_mode = Node.PROCESS_MODE_DISABLED
	game.player._pitch = -0.55
	await get_tree().create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + "/ripples.jpg", 0.85)
	get_tree().quit()
