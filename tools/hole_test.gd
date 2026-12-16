extends "res://tools/gore_test.gd"
# Test: bullet holes from very close by, torn limbs and an open chest. Are the ribs inside?

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(9)
	Settings.use_preset(Settings.Level.FULL)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	game.hud.visible = false
	pl.weapon.visible = false
	add_child(cam)
	cam.near = 0.01
	cam.fov = 40
	cam.make_current()
	for p: Npc in game.people:
		p.set_physics_process(false)
		p.global_position = Vector3(30, 0.12, 30)
	await wait(1.0)
	var only := OS.get_environment("ONLY")
	var list := [["Male_Adult_01", "chest", "shirt"], ["Female_Adult_01", "forearm_R", "arm"], ["Male_Adult_01", "shin_L", "leg"], ["Female_Adult_01", "head", "head"], ["Female_Adult_05", "spine", "belly"]]
	for item: Array in list:
		if only and item[2] != only:
			continue
		var p := who(item[0], Vector3(0, 0.12, 14.5), 0.0)
		p.body.heal()
		freeze(p)
		await wait(0.2)
		var f := p.body.pose()[0].basis.z
		var at := p.body.pose()[p.body.skeleton.find_bone(item[1])] * Vector3(0.0, 0.09 if item[1] == "head" else -0.1 if item[1] in ["forearm_R", "shin_L"] else 0.06, 0)
		var hits := p.body.trace(at + f * 2.0 + Vector3(0.3, 0.1, 0), (-f * 2.0 - Vector3(0.3, 0.1, 0)).normalized(), 4.0)
		var t0 := Time.get_ticks_usec()
		if OS.get_environment("TIME"):
			for what: Callable in [p.body._tunnel.bind(hits[0], 0.007, 0.013), p.body._update, Gore.here.spray.bind(hits[0].to, -f, 0.8), p.body._pour.bind(hits[0].bone_in, hits[0].a, f, 1.0, 5.0), p.body._show_head if item[2] == "head" else p.body._update]:
				var t1 := Time.get_ticks_usec()
				what.call()
				print("   ", what.get_method(), " ", (Time.get_ticks_usec() - t1) / 1000.0)
		p._wound(hits[0], -f)
		print(item[2], " ", (Time.get_ticks_usec() - t0) / 1000.0, " ms")
		await wait(0.15)
		var from: Vector3 = hits[0].from
		cam.look_at_from_position(from + f * 0.22 + Vector3(0.07, 0.05, 0), from)
		cam.near = 0.01
		await snap(item[2] + "_now")
		await wait(5.0)
		await snap(item[2] + "_later")
		cam.look_at_from_position(hits[0].to - f * 0.25 + Vector3(0.08, 0.06, 0), hits[0].to)
		await snap(item[2] + "_out")
		p.global_position = Vector3(30, 0.12, 30)
	if only:
		get_tree().quit()
		return
	for name_: String in ["Female_Adult_01", "Male_Adult_06"]:
		var q := who(name_, Vector3(0, 0.12, 14.5), 0.0)
		q.body.heal()
		freeze(q)
		await wait(0.2)
		var f := q.body.pose()[0].basis.z
		q.body.open_torso(q.middle_of() + f * 2.0)
		var piece := q.body.sever("forearm_L", Vector3.ZERO)
		if piece:
			piece.queue_free()
		await wait(1.0)
		var m := q.middle_of()
		cam.look_at_from_position(m + f * 0.9 + Vector3(0.2, 0.3, 0), m + Vector3(0, 0.1, 0))
		await snap("open_" + name_)
		cam.look_at_from_position(m + f * 0.2 + Vector3(1.0, 0.2, 0), m + Vector3(0, 0.1, 0))
		await snap("side_" + name_)
		var cut := q.body.cut_at("forearm_L", q.body.pose())
		cam.look_at_from_position(cut + Vector3(0.12, -0.2, 0.05) + f * 0.1, cut)
		await snap("stump_" + name_)
		q.set_physics_process(true)
		q.die(m, -f * 40.0)
		await wait(3.0)
		m = q.middle_of()
		cam.look_at_from_position(m + Vector3(0.6, 1.0, 0.6), m)
		await snap("lies_" + name_)
		q.global_position = Vector3(30, 0.12, 30)
	get_tree().quit()
