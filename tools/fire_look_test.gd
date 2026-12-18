extends Node
# Picture: a patch of burning fuel in front of you, with embers and hot air above it.
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var cam: Camera3D = game.player.camera
	var ahead: Vector3 = game.player.global_position + (-cam.global_basis.z * Vector3(1, 0, 1)).normalized() * 3.5
	for i in 3:
		Flames.patch(ahead + Vector3(i * 0.5 - 0.5, 0.02, 0), Vector3.UP, 0)
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + "/fire.jpg", 0.85)
	get_tree().quit()
