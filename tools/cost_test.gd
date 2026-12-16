extends "res://tools/gore_test.gd"
# Test: how long each part of tearing somebody up takes.
func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	Settings.use_preset(Settings.Level.FULL)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	add_child(cam)
	cam.make_current()
	await wait(1.0)
	await wait(20.0)
	for round_ in 2:
		for name_: String in ["Male_Adult_02", "Female_Adult_05", "Business_Female_02"]:
			var p := who(name_, Vector3(0, 0.12, 12.0), 0.0)
			p.body.heal()
			cam.look_at_from_position(p.middle_of() + Vector3(2, 1, 2), p.middle_of())
			await wait(0.3)
			print(name_)
			var m := p.middle_of()
			var c := m + Vector3(0.5, -0.8, 0)
			p._fall(c, Vector3.ZERO)
			var now := p._whole()
			var head := p.body.plan_head(c)
			var torso := p.body.plan_torso(c)
			for what: Array in [["spray", Gore.here.spray.bind(m, Vector3.UP, 2.4, 6.0)], ["head", p.body.break_head.bindv(head)], ["sever", p.body.sever.bind("forearm_L", Vector3.UP, now)], ["sever2", p.body.sever.bind("thigh_R", Vector3.UP, now)],
					["torso", p.body.break_torso.bindv(torso)], ["halve", p.body.halve.bind(p.body.plan_waist(), Vector3.UP, now)], ["chunks", Gore.here.chunks.bind("meat", 14, m, Vector3.UP, 5.0)], ["explosion", Gore.here.explosion.bind(c, Vector3.UP)]]:
				var t := Time.get_ticks_usec()
				what[1].call()
				print("   ", what[0], " ", (Time.get_ticks_usec() - t) / 1000.0)
			await wait(1.0)
			p.global_position = Vector3(30, 0.12, 30)
	get_tree().quit()
