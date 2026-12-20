extends Node
# Test: pictures of the intro.

func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var layer := CanvasLayer.new()
	add_child(layer)
	var intro := Intro.new()
	layer.add_child(intro)
	for at: float in [1.5, 3.5, 4.1, 5.6, 7.0, 8.9]:
		while intro.time < at:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(out + "/t%02d.jpg" % int(at * 10), 0.92)
	await intro.done
	print("over after ", intro.time)
	get_tree().quit()
