extends Node
# Test: shots throw casings that bounce on the ground and stay; a picture looking down at them.
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var pl: Player = game.player
	pl.weapon.select(Weapon.RIFLE)
	await get_tree().create_timer(1.0).timeout
	for i in 8:
		pl.weapon._throw_case()
		await get_tree().create_timer(0.15).timeout
	await get_tree().create_timer(2.0).timeout
	print("flying ", Casings.here._flying.size(), " lying ", Casings.here._lying.size(), " heights ", Casings.here._lying.map(func(n: Node3D) -> float: return snappedf(n.global_position.y - pl.global_position.y, 0.01)), " right of you, m ", Casings.here._lying.map(func(n: Node3D) -> float: return snappedf((n.global_position - pl.global_position).dot(pl.camera.global_basis.x), 0.1)), " ahead ", Casings.here._lying.map(func(n: Node3D) -> float: return snappedf((n.global_position - pl.global_position).dot(-pl.camera.global_basis.z), 0.1)))
	pl._pitch = -1.2
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + "/casings.jpg", 0.8)
	get_tree().quit()
