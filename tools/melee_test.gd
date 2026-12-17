extends "res://tools/gore_test.gd"
# Test: hits people with everything that has no bullets, throws the knife and a grenade, and tries the guns that tear.


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(9)
	Settings.use_preset(Settings.Level.FULL)
	Settings.police = false
	Settings.cant_die = true
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	add_child(cam)
	cam.fov = 45
	await wait(1.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var names := ["Male_Adult_01", "Female_Adult_01", "Business_Male_01", "Male_Adult_02", "Female_Adult_05", "Male_Adult_06", "Business_Female_02", "Male_Adult_13"]
	var n := 0
	for job: Array in [[Weapon.KNIFE, "chest", 3, 0.0], [Weapon.KNIFE, "chest", 1, PI], [Weapon.BAT, "head", 3, 0.0], [Weapon.SPIKED, "chest", 4, 0.0],
			[Weapon.AXE, "forearm_R", 4, 0.0], [Weapon.AXE, "neck", 3, 0.0], [Weapon.SAW, "chest", 2, 0.0], [Weapon.SAW, "thigh_L", 2, 0.0]]:
		var which: int = job[0]
		var p := who(names[n], Vector3(0, 0.12, 9.0), job[3])
		pl.global_position = Vector3(0, 0.12, 10.15)
		pl.reset_physics_interpolation()
		pl.camera.make_current()
		pl.weapon.select(which)
		pl.weapon.away = false
		await wait(2.2 if which == Weapon.SAW else 0.7)
		p = who(names[n], Vector3(0, 0.12, 9.0), job[3])
		freeze(p)
		await wait(0.15)
		if job[3] != 0.0:
			p.state = Npc.State.WALK
			p.mind.fear = 0.0
		var started := Time.get_ticks_msec()
		for k in int(job[2]):
			await aim_at(p, job[1])
			var before := p.health
			if which == Weapon.SAW:
				mouse(MOUSE_BUTTON_LEFT, true)
				await wait(1.3)
				await snap("%d_saw_%d" % [n, k])
				mouse(MOUSE_BUTTON_LEFT, false)
			else:
				click()
				await wait(0.28)
				if k == 0:
					await snap("%d_hit" % n)
				await wait(0.75)
			print(Weapon.NAMES[which], " at ", job[1], " #", k, ": ", before, " -> ", p.health, " ", state(p), " wounds ", p.body._wound_a.size(), " cut ", p.body.cut, " waist ", p.body.waist != Vector4.ZERO)
		p.set_physics_process(true)
		await wait(1.5)
		var at := p.middle_of()
		cam.look_at_from_position(at + Vector3(0.9, 1.2, 0.9), at)
		cam.make_current()
		pl.weapon.visible = false
		await snap("%d_after" % n)
		pl.weapon.visible = true
		p.renew()
		await wait(0.3)
		n += 1
	# thrown
	var t := who("Male_Adult_01", Vector3(0, 0.12, 5.0), 0.0)
	pl.camera.make_current()
	pl.weapon.select(Weapon.KNIFE)
	await wait(0.8)
	t = who("Male_Adult_01", Vector3(0, 0.12, 5.0), 0.0)
	freeze(t)
	await wait(0.15)
	await aim_at(t, "chest")
	mouse(MOUSE_BUTTON_RIGHT, true)
	await wait(0.15)
	mouse(MOUSE_BUTTON_RIGHT, false)
	await wait(0.6)
	print("thrown knife: ", t.health, " ", state(t), " wounds ", t.body._wound_a.size())
	look(t, 1.0, 1.4, 0.4)
	await snap("thrown")
	t.set_physics_process(true)
	pl.camera.make_current()
	pl.weapon.select(Weapon.GRENADE)
	await wait(0.8)
	var crowd: Array[Npc] = []
	for i in 3:
		crowd.append(who(names[i + 1], Vector3(-1 + i, 0.12, 1.0), 0.0))
		freeze(crowd[i])
	pl.look_toward(Vector3(0, 1.4, 1.0))
	click()
	await wait(1.2)
	await snap("grenade_lies")
	await wait(3.2)
	await snap("grenade_after")
	for p in crowd:
		p.set_physics_process(true)
		print("grenade: ", p.health, " ", state(p), " cut ", p.body.cut)
	Settings.cant_die = true
	pl.global_position = Vector3(0, 0.12, 10.15)
	for which: int in [Weapon.REVOLVER, Weapon.SNIPER, Weapon.MG, Weapon.SMG]:
		var g := who(names[4], Vector3(0, 0.12, 5.0), 0.0)
		g.renew()
		while pl.is_down():
			await wait(0.2)
		pl.global_position = Vector3(0, 0.12, 10.15)
		pl.weapon.select(which)
		await wait(1.0)
		g = who(names[4], Vector3(0, 0.12, 5.0), 0.0)
		freeze(g)
		await wait(0.15)
		await aim_at(g, "shin_L")
		mouse(MOUSE_BUTTON_LEFT, true)
		await wait(0.9 if which in Weapon.FULL_AUTO else 0.1)
		mouse(MOUSE_BUTTON_LEFT, false)
		await snap("gun_%d" % which)
		await wait(1.5)
		print(Weapon.NAMES[which], ": ", g.health, " ", state(g), " wounds ", g.body._wound_a.size(), " cut ", g.body.cut, " ammo ", pl.weapon.ammo[which])
		g.set_physics_process(true)
	game.player.weapon.away = true
	await wait(0.6)
	var f := who(names[5], Vector3(0, 0.12, 9.0), 0.0)
	f.renew()
	pl.global_position = Vector3(0, 0.12, 9.95)
	for k in 5:
		f = who(names[5], Vector3(0, 0.12, 9.0), 0.0)
		freeze(f)
		await wait(0.1)
		await aim_at(f, "head")
		click()
		await wait(0.12)
		await snap("punch_%d" % k)
		await wait(0.5)
		print("punch: ", f.health, " ", state(f))
	f.set_physics_process(true)
	print("fps ", Engine.get_frames_per_second(), " memory ", OS.get_static_memory_usage() / 1048576)
	print("done")
	get_tree().quit()
