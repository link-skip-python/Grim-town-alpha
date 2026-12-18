extends Node
# Test: with the option on, a shot behind you to the right, a scream to the left and a blast ahead show as arrows.
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	Settings.police = false
	Settings.sound_arrows = true
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var cam: Camera3D = game.player.camera
	var at := cam.global_position
	var f := -cam.global_basis.z * Vector3(1, 0, 1)
	var r := cam.global_basis.x * Vector3(1, 0, 1)
	SoundArrows.heard(at - f * 12.0 + r * 8.0, Color(1.0, 0.25, 0.2))
	SoundArrows.heard(at - r * 15.0, Color(0.95, 0.95, 0.95))
	SoundArrows.heard(at + f * 25.0, Color(1.0, 0.6, 0.15))
	SoundArrows.heard(at + f * 1.0, Color(1.0, 0.25, 0.2))        # your own gun: no arrow
	print("arrows ", SoundArrows.here._seen.size())
	await get_tree().create_timer(0.3).timeout
	get_viewport().get_texture().get_image().save_jpg(out + "/arrows.jpg", 0.85)
	get_tree().quit()
