extends "res://tools/gore_test.gd"
# Test: guts and rags, close up.


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(9)
	Settings.use_preset(Settings.Level.FULL)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	pl.set_process_unhandled_input(false)
	pl.weapon.visible = false
	game.hud.visible = false
	add_child(cam)
	cam.fov = 45
	cam.make_current()
	for i in 3:
		var p := who(["Male_Adult_01", "Female_Adult_08", "Sports_Male_04"][i], Vector3(i * 3.0 - 3.0, 0.12, 10.0), 0.0)
		await wait(0.2)
		var now := p.body.pose()
		p._fall(p.middle_of(), Vector3.ZERO)
		p.body.halve(p.body.plan_waist(), Vector3(0.6, 1.5, 0.4), now)
		if i == 0:          # drags itself on
			p.state = Npc.State.STUNNED
			p.wounded = "crawl"
			p.health = 1
			p._twitch = 0.0
			p._timer = 1.8
			p.bleeding = 40.0
		else:
			p.die(p.middle_of(), Vector3.ZERO)
		for t in 6:
			await wait([0.15, 0.4, 0.8, 1.5, 2.0, 2.5][t])
			var sk: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]
			var at: Vector3 = p.body.pose()[sk.find_bone("spine")].origin
			cam.look_at_from_position(at + Vector3(0.8, 0.9, 1.2), at)
			await snap("%d_%d" % [i, t])
			if t == 4:
				for s in Gore.here.get_children():
					if s is Strand and not s._flat:
						print(i, " gut ", s._points.size(), " ", s._points[0].snapped(Vector3.ONE * 0.01), " ", s._points[s._points.size() / 2].snapped(Vector3.ONE * 0.01), " ", s._points[-1].snapped(Vector3.ONE * 0.01), " still ", s._still, " awake ", s.is_physics_processing())
	print("fps ", Engine.get_frames_per_second())
	get_tree().quit()
