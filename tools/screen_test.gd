extends Node
# Pictures: each look preset, rain on the lens, and seeing double.
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	for m in 4:
		Settings.film = m
		await get_tree().create_timer(0.4).timeout
		await _snap(out + "/look_%d.jpg" % m)
	Settings.film = 0
	game.weather.amount = 1.0
	game.weather._goal = 1.0
	var sl: ScreenLook = game.find_children("*", "ScreenLook", true, false)[0]
	sl._rain = 1.0
	await get_tree().create_timer(0.5).timeout
	await _snap(out + "/rain.jpg")
	sl._rain = 0.0
	game.weather.amount = 0.0
	game.weather._goal = 0.0
	game.daze = 1.0
	await get_tree().create_timer(0.3).timeout
	await _snap(out + "/daze.jpg")
	get_tree().quit()


func _snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(path, 0.8)
