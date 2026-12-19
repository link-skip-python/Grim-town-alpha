extends "res://tools/gore_test.gd"
# Test: house walls up close, from the front and along them, and what they cost.


var _was_so := []


func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton or e is InputEventKey or e is InputEventJoypadButton:
		print("input: ", e.as_text(), " device ", e.device)


func _process(_d: float) -> void:
	if game and game.ready_to_play and game.me:
		var now := [game.daze > 0.01, game.me.health, pl.weapon.ammo if "ammo" in pl.weapon else 0]
		if now != _was_so:
			print("player: ", now, " at ", pl.global_position, " t ", Time.get_ticks_msec())
			_was_so = now


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(6)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	add_child(cam)
	cam.fov = 70
	cam.make_current()
	await wait(2.0)
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for view: Array in [["street", Vector3(22.5, 1.7, -42), Vector3(24, 3, -70)], ["close", Vector3(19.6, 1.7, -50), Vector3(18, 1.9, -51.5)], ["along", Vector3(18.6, 1.7, -50), Vector3(18.2, 1.9, -60)], ["up", Vector3(20.5, 1.7, -60), Vector3(18, 5.5, -62)], ["square", Vector3(0, 1.7, -22), Vector3(-8, 4, -30)], ["lot", Vector3(45, 1.7, -60), Vector3(45, 5, -48)], ["brick", Vector3(19.1, 1.7, -50.6), Vector3(18, 1.7, -51.1)], ["pier", Vector3(19.2, 2.2, -64), Vector3(18, 2.4, -66.0)], ["blocks", Vector3(58, 1.9, -50.2), Vector3(60, 2.6, -48)], ["far", Vector3(45, 1.7, -74), Vector3(52, 4, -78)], ["home", Vector3(-28.6, 1.7, 3), Vector3(-30, 1.9, 0)]]:
		cam.look_at_from_position(view[1], view[2])
		await wait(0.8)
		var gpu := 0.0
		for i in 40:
			await get_tree().process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp) / 40.0
		print(view[0], " fps ", Engine.get_frames_per_second(), " gpu ms %.2f" % gpu, " vram MB %.0f" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))
		await snap(view[0])
	get_tree().quit()
