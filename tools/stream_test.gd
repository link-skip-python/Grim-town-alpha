extends "res://tools/gore_test.gd"
# Test: the game streams to a page; a script (tools/stream_client.py) plays as the phone.


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Stream.start()
	var f := FileAccess.open(out + "/code.txt", FileAccess.WRITE)
	f.store_string(Stream.code)
	f.close()
	print("streaming, code ", Stream.code, " link ", Stream.local_link)
	var start := pl.global_position
	var yaw: float = pl._yaw
	for i in 40:
		await wait(1.0)
		if Stream.viewers > 0 or i % 5 == 0:
			print("t ", i, " viewers ", Stream.viewers, " moved ", snappedf(pl.global_position.distance_to(start), 0.01), " turned ", snappedf(absf(pl._yaw - yaw), 0.01), " ammo ", pl.weapon.ammo[pl.weapon.current], " link ", Stream.link)
		if FileAccess.file_exists(out + "/client_done.txt"):
			break
	Stream.stop()
	print("done")
	get_tree().quit()
