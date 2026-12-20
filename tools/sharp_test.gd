extends "res://tools/gore_test.gd"
# Test: how clean moving people, blood and far things look with each way of upscaling, while the camera moves too.


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(4)
	Settings.keep_file = true
	Settings.use_preset(Settings.Level.FULL)
	Settings.police = false
	Settings.use_look(3)
	Settings.hair = false
	get_window().size = Vector2i(1680, 1050)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	pl.weapon.visible = false
	pl.set_process_unhandled_input(false)
	pl.global_position = Vector3(9, 0.12, 14)
	add_child(cam)
	cam.fov = 70
	cam.make_current()
	game.hud.visible = false
	var all: Array[Npc] = []
	for i in 3:
		var p := who(["Male_Adult_01", "Female_Adult_01", "Male_Adult_06"][i], Vector3(i * 0.9 - 0.9, 0.12, 9.0), 0.4 * i)
		freeze(p)
		p._anim.play("moves/run" if p._anim.has_animation("moves/run") else p._gaits.run[0], 0.0)
		all.append(p)
	var nv: Object = Engine.get_singleton("LatencyUpscaling") if Engine.has_singleton("LatencyUpscaling") else null
	for mode: int in [0, 1, 2, 4, 5]:
		Settings.upscaling = mode
		Settings.changed.emit()
		for p in all:
			p._anim.seek(0.0)
		var t := 0.0
		var n := 0
		var shot := false
		var begun := Time.get_ticks_usec()
		while t < 3.0:
			var a := sin(t * 2.2) * 0.35
			cam.look_at_from_position(Vector3(sin(a) * 2.6, 1.6, 9.0 + cos(a) * 2.6), Vector3(0, 1.25, 9.0))
			if not shot and t > 2.1:
				shot = true
				var head: Vector3 = all[1].body.pose()[all[1].body.skeleton.find_bone("head")].origin
				Gore.here.spray(head, Vector3(0.3, 0.6, 1.0).normalized(), 1.0)
			if t > 2.25:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(out + "/mode%d.png" % mode)
				break
			await get_tree().process_frame
			t += get_process_delta_time()
			n += 1
		print("mode ", mode, " ms ", snappedf((Time.get_ticks_usec() - begun) / 1000.0 / n, 0.1), " scale ", get_viewport().scaling_3d_scale, " mode ", get_viewport().scaling_3d_mode, " | ",
			nv.get_dlss_status() if nv else "-", " ", nv.get_render_size() if nv else "", " of ", nv.get_target_size() if nv else "")
	get_tree().quit()


func _process(_delta: float) -> void:
	pass
