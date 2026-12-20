extends "res://tools/gore_test.gd"
# Test: the strands sit on the heads of the nearest people only, and go when the head does. Pictures with and without, and the fps.


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(4)
	Settings.keep_file = true
	Settings.use_preset(Settings.Level.FULL)
	Settings.police = false
	Settings.hair = true
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	pl.weapon.visible = false
	pl.set_process_unhandled_input(false)
	pl.global_position = Vector3(9, 0.12, 14)
	add_child(cam)
	cam.fov = 35
	var look: HairLook = game.find_children("*", "HairLook", true, false)[0]
	print("add-on here: ", HairLook.here())
	var names := ["Male_Adult_01", "Male_Adult_06", "Female_Adult_01", "Female_Adult_05", "Female_Adult_08", "Male_Adult_04"]
	var all: Array[Npc] = []
	for i in names.size():
		var p := who(names[i], Vector3(i * 0.7 - 1.75, 0.12, 9.0), 0.0)
		freeze(p)
		all.append(p)
	await wait(0.5)
	for side: Array in [["front", Vector3(0, 1.7, 12.2)], ["back", Vector3(0.5, 1.8, 6.2)]]:
		cam.look_at_from_position(side[1], Vector3(0, 1.6, 9.0))
		cam.make_current()
		game.hud.visible = false
		for on: bool in [true, false]:
			Settings.hair = on
			await wait(2.5)
			var t := Time.get_ticks_usec()
			for k in 60:
				await get_tree().process_frame
			print(side[0], " hair ", on, " on ", look.on.size(), " kept ", look._idle.size(), " ms ", snappedf((Time.get_ticks_usec() - t) / 60000.0, 0.01))
			await snap("%s_%s" % [side[0], "strands" if on else "painted"])
	Settings.hair = true
	for i in all.size():
		var eye: Vector3 = all[i].body.pose()[all[i].body.skeleton.find_bone("head")].origin + Vector3(0, 0.07, 0)
		cam.look_at_from_position(eye + Vector3(0.45, 0.06, 0.75), eye)
		await wait(1.0)
		await snap("close_" + names[i])
	all[5].body.open_head(cam.global_position)
	await wait(0.5)
	print("head open: ", all[5].body._head_open, " strands gone ", not look.on.has(all[5]))
	get_tree().quit()


func _process(_delta: float) -> void:
	pass
