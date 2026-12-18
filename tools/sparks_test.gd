extends Node
# Picture: a bullet hitting a car throws sparks.
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var car: Car = game.find_children("*", "Car", true, false).filter(func(c: Car) -> bool: return c.visible)[0]
	var body: CollisionObject3D = car.find_children("*", "CollisionObject3D", true, false)[0]
	var pl: Player = game.player
	var side: Vector3 = car.global_basis.x
	pl.global_position = car.global_position + side * 3.0
	pl.reset_physics_interpolation()
	await get_tree().physics_frame
	pl.look_toward(car.global_position + Vector3(0, 0.8, 0))
	await get_tree().create_timer(0.5).timeout
	var at := car.global_position + side * 0.95 + Vector3(0, 0.8, 0)
	print("stuff ", Weapon.stuff_of(body))
	for i in 3:
		pl.weapon._impact(at + Vector3(0, i * 0.15, 0.1 * i), side, true, body)
	await get_tree().create_timer(0.06).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + "/sparks.jpg", 0.85)
	get_tree().quit()
