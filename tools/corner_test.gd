extends Node
# Test: pictures of Café Luna's corner from the side street, and inside by the bar.
func _ready() -> void:
	Settings.police = false
	var out: String = OS.get_cmdline_user_args()[0]
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var cam: Camera3D = game.player.camera
	for shot: Array in [["street", Vector3(23.0, 1.7, -30.0), Vector3(17.0, 2.5, -40.0)], ["far", Vector3(24.0, 1.7, -24.0), Vector3(18.0, 3.0, -45.0)], ["bar", Vector3(5.5, 1.6, -36.0), Vector3(17.5, 1.0, -39.5)]]:
		game.player.set_physics_process(false)
		game.player.set_process(false)
		cam.global_position = shot[1]
		cam.look_at(shot[2])
		await get_tree().create_timer(3.0).timeout
		get_viewport().get_texture().get_image().save_jpg(out + "/%s.jpg" % shot[0], 0.85)
	get_tree().quit()
