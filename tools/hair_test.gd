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
	var names := ["Male_Adult_01", "Male_Adult_06", "Female_Adult_01", "Female_Adult_05", "Business_Female_03", "Male_Adult_12"]
	var all: Array[Npc] = []
	for i in names.size():
		var p := who(names[i], Vector3(i * 0.7 - 1.75, 0.12, 9.0), 0.0)
		freeze(p)
		all.append(p)
	await wait(0.5)
	for side: Array in [["front", Vector3(0, 1.7, 12.2)], ["back", Vector3(0.0, 1.75, 6.6)]]:
		cam.look_at_from_position(side[1], Vector3(0, 1.6, 9.0))
		cam.make_current()
		game.hud.visible = false
		for on: bool in [true, false]:
			Settings.hair = on
			await wait(2.5)
			var t := Time.get_ticks_usec()
			var gpu := 0.0
			RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
			for k in 60:
				await get_tree().process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()) / 60.0
			print("graphics card ms ", snappedf(gpu, 0.01))
			print(side[0], " hair ", on, " on ", look.on.size(), " kept ", look._idle.size(), " ms ", snappedf((Time.get_ticks_usec() - t) / 60000.0, 0.01))
			await snap("%s_%s" % [side[0], "strands" if on else "painted"])
	Settings.hair = true
	for i in all.size():
		var eye: Vector3 = all[i].body.pose()[all[i].body.skeleton.find_bone("head")].origin + Vector3(0, 0.07, 0)
		cam.look_at_from_position(eye + Vector3(0.45, 0.06, 0.75), eye)
		await wait(1.0)
		await snap("close_" + names[i])
	# blood, fire, a fall and a head that comes off
	var eye := func(p: Npc) -> Vector3: return p.body.pose()[p.body.skeleton.find_bone("head")].origin + Vector3(0, 0.07, 0)
	all[2].body.splash(0.9)
	cam.look_at_from_position(eye.call(all[2]) + Vector3(0.45, 0.06, 0.75), eye.call(all[2]))
	await wait(1.0)
	await snap("bloody")
	print("bloody: has strands ", look.on.has(all[2]), " blood ", snappedf(all[2].body._blood, 0.01))
	all[3].body.char_skin(0.6)
	await wait(0.6)
	print("burned: strands gone ", not look.on.has(all[3]))
	all[4].set_physics_process(true)
	all[4].die(all[4].middle_of(), Vector3(0, 0, -2))
	for k in 3:
		await wait(0.5)
		var at: Vector3 = eye.call(all[4])
		cam.look_at_from_position(at + Vector3(0.5, 0.7, 0.9), at)
		await wait(0.3)
		var off := -1.0
		if look.on.has(all[4]):
			var s: HairLook.Strands = look.on[all[4]]
			var head: int = all[4].body.skeleton.find_bone("head")
			off = (s.hair.global_transform * s.rest.affine_inverse().origin).distance_to(all[4].body.pose()[head].origin)
		print("fallen: has strands ", look.on.has(all[4]), " m from the head ", snappedf(off, 0.001))
		print("  ", all[4].body.avatar, " open ", all[4].body._head_open, " cut ", all[4].body.cut, " burnt ", all[4].body._char, " mesh ", all[4].body.mesh.is_visible_in_tree(), " fit ", HairLook.fit(all[4].body), " pooled ", all[4].pooled, " far ", snappedf(HairLook._head_of(all[4].body).distance_to(cam.global_position), 0.01), " seen ", cam.is_position_in_frustum(HairLook._head_of(all[4].body)), " on ", look.on.keys().map(func(q: Npc) -> String: return q.body.avatar))
		await snap("fallen_%d" % k)
	cam.look_at_from_position(eye.call(all[0]) + Vector3(0.45, 0.06, 0.75), eye.call(all[0]))
	await wait(0.6)
	var had := look.on.has(all[0])
	all[0].body.sever("neck", Vector3(0, 2, 0))
	await wait(0.5)
	print("head off: had strands ", had, " gone ", not look.on.has(all[0]))
	cam.look_at_from_position(eye.call(all[5]) + Vector3(0.45, 0.06, 0.75), eye.call(all[5]))
	await wait(0.6)
	all[5].body.open_head(cam.global_position)
	await wait(0.5)
	print("head open: ", all[5].body._head_open, " strands gone ", not look.on.has(all[5]))
	get_tree().quit()


func _process(_delta: float) -> void:
	pass
