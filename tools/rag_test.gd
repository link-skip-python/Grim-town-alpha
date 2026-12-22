extends "res://tools/gore_test.gd"
# Test: torn strips of clothing where an arm came off, close up and from a little further away.
#   godot --path . res://tools/rag_test.tscn -- <output folder>


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(7)
	Settings.use_preset(Settings.Level.FULL)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	pl.weapon.visible = false
	pl.set_process_unhandled_input(false)
	game.hud.visible = false
	add_child(cam)
	cam.fov = 45
	cam.make_current()
	pl.global_position = Vector3(6, 0.12, 14)
	Settings.body_cam = 0
	Settings.cam_text = false
	var lamp := OmniLight3D.new()           # it is night in town: a lamp
	lamp.omni_range = 6.0
	lamp.light_energy = 3.0
	lamp.shadow_enabled = true
	add_child(lamp)
	lamp.global_position = Vector3(-0.8, 2.2, 10.6)
	await wait(1.0)
	var n := 0
	for avatar: String in ["Male_Adult_06", "Female_Adult_08"]:
		var p := who(avatar, Vector3(0, 0.12, 9.0), 0.0)
		freeze(p)
		await wait(0.3)
		p.body.sever("forearm_R", Vector3(0.5, 0, 1.0))
		await wait(3.2)
		look(p, 1.1, 1.0, 0.5)
		await snap("far_%d" % n)
		look(p, 0.75, 1.0, 0.25)
		await snap("close_%d" % n)
		var count := 0
		for s in Gore.here.get_children():
			if s is Strand and s._flat:
				count += 1
		print(avatar, ": strips ", count)
		p.global_position = Vector3(40, 0.12, 40)
		n += 1
	print("done")
	get_tree().quit()
