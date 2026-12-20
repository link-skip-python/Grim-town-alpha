extends "res://tools/gore_test.gd"
# Test: does the picture get dark when you look down, or when the sun stands in a puddle?
func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	Settings.police = false
	Settings.gray = true
	Settings.brightness = 1.95
	Settings.upscaling = 1
	Settings.detail = 1.0
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	pl.set_physics_process(false)
	game.hud.visible = false
	await wait(1.0)
	var away := Vector3(-Look.SUN.x, 0, -Look.SUN.z).normalized()
	var was := [true]
	RenderingServer.frame_pre_draw.connect(func() -> void:          # after the player has set the camera
		if was[0]:
			pl._eye.auto_exposure_max_sensitivity = 420.0 * 1.95
		game.look.sun.light_specular = 0.5 if was[0] else 0.0)
	for old: bool in [true, false]:
		was[0] = old
		for at: Vector3 in [Vector3(-12, 0.12, 20)]:
			for view: Array in [["ahead", Vector3(0, 0, 0)], ["down", Vector3(0, -0.9, 0)], ["sun_in_ground", Vector3(0, -Look.SUN.normalized().y / Vector2(Look.SUN.x, Look.SUN.z).normalized().length(), 0)]]:
				pl.global_position = at
				pl.reset_physics_interpolation()
				var dir: Vector3 = -away if view[0] == "sun_in_ground" else away
				var eye := at + Vector3(0, 1.65, 0)
				for i in 110:
					pl.look_toward(eye + dir + view[1])
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				var name_ := "%s_%d_%s" % ["old" if old else "new", int(at.x), view[0]]
				img.save_jpg(out + "/" + name_ + ".jpg", 0.9)
				img.resize(160, 90, Image.INTERPOLATE_BILINEAR)
				var sum := 0.0
				var white := 0
				for y in 90:
					for x in 160:
						var l := img.get_pixel(x, y).get_luminance()
						sum += l
						white += int(l > 0.95)
				print(name_, " mean ", snappedf(sum / 14400.0, 0.001), " white ", white)
	get_tree().quit()
