extends "res://tools/gore_test.gd"
# Test: wounded people, bodies cut in half, guts, heads, footprints.


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(5)
	Settings.use_preset(Settings.Level.FULL)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	pl.weapon.visible = false
	pl.set_process_unhandled_input(false)
	add_child(cam)
	cam.fov = 45
	cam.make_current()
	await wait(0.5)
	Gore.here.pool(Vector3(0, 0.2, 9), 1.4)
	await wait(5.0)
	for i in 80:
		pl.global_position = Vector3(0, 0.12, 8.0 + i * 0.09)
		await get_tree().physics_frame
	cam.look_at_from_position(Vector3(1.6, 2.2, 14.5), Vector3(0, 0.1, 11.5))
	await snap("steps")
	pl.camera.make_current()
	Gore.here.splashed.emit(14)
	await wait(1.5)
	await snap("screen")
	cam.make_current()
	pl.global_position = Vector3(9, 0.12, 14)
	# shots that cripple
	for item: Array in [["Male_Adult_01", "shin_L", Vector3(0, -0.1, 0), "crawl"], ["Female_Adult_01", "thigh_R", Vector3(0, -0.15, 0), "limp"], ["Business_Male_01", "spine", Vector3(0.07, 0.05, 0), "belly"]]:
		var p := who(item[0], Vector3(0, 0.12, 9.0), 0.0)
		await wait(0.2)
		var at := p.body.pose()[p.body.skeleton.find_bone(item[1])] * (item[2] as Vector3)
		var hits := p.body.trace(at + Vector3(0, 0, -2), Vector3(0, 0, 1), 4.0)
		p.shot(hits[0], Vector3(0, 0, 1))
		for i in 4:
			await wait([0.6, 2.6, 2.0, 3.0][i])
			follow(p)
			await snap("%s_%d" % [item[3], i])
		print(item[3], ": ", p.wounded, " ", state(p), " bleeding ", snappedf(p.bleeding, 0.1), " anim ", p._anim.assigned_animation, " moves ", snappedf(p.velocity.length(), 0.01))
		var t := 0.0
		while p.state != Npc.State.DEAD and t < 40.0:
			await wait(0.5)
			t += 0.5
		print("   died after ", t, " s more")
		follow(p)
		await snap(item[3] + "_end")
	# heads
	for how in [1, 2, 3]:
		var p := who(["Male_Adult_06", "Female_Adult_08", "Male_Adult_12"][how - 1], Vector3(1.5 * how, 0.12, 5.0 + how), 0.0)
		await wait(0.2)
		var at := p.body.pose()[p.body.skeleton.find_bone("head")] * Vector3(0, 0.09, 0)
		var hit: Dictionary = p.body.trace(at + Vector3(0, 0, -2), Vector3(0, 0, 1), 4.0)[0]
		hit.burst = how
		p.shot(hit, Vector3(0, 0, 1))
		await wait(0.15)
		look(p, 1.0, 1.5, 1.6)
		await snap("head%d_at_once" % how)
		await wait(2.0)
		var h: Transform3D = p.body.pose()[p.body.skeleton.find_bone("head" if how < 3 else "neck")]
		cam.look_at_from_position(h.origin + Vector3(0.35, 0.6, 0.35), h.origin)
		await snap("head%d" % how)
	# a rocket among people
	var near: Array[Npc] = []
	for i in 4:
		near.append(who(["Male_Adult_02", "Female_Adult_05", "Sports_Male_04", "Business_Female_02"][i], Vector3(-4.0 + i * 0.9, 0.12, 9.0 + (i % 2) * 0.8), 0.0))
	await wait(0.2)
	game.explode(Vector3(-2.6, 0.3, 9.4), Vector3.UP)
	await wait(0.4)
	cam.look_at_from_position(Vector3(-2.6, 2.4, 13.5), Vector3(-2.6, 0.6, 9.4))
	await snap("rocket_0")
	await wait(3.5)
	var n := 0
	for p in near:
		print(p.info.name, " ", state(p), " waist ", p.body.waist != Vector4.ZERO, " wounded ", p.wounded, " bleeding ", snappedf(p.bleeding, 0.1), " cut ", p.body.cut)
		follow(p, 1.7)
		await snap("rocket_%s" % p.info.name)
	for half in Gore.here.get_children():
		if is_instance_valid(half) and half is Half:
			var at: Vector3 = half.body.doll.get_node("pelvis").global_position
			cam.look_at_from_position(at + Vector3(0.9, 1.1, 1.1), at)
			await snap("legs_%d" % n)
			n += 1
	await wait(4.0)
	for p in near:
		if p.wounded == "crawl" and p.body.waist != Vector4.ZERO:
			follow(p, 1.7)
			await snap("half_crawl_%s" % p.info.name)
			print("crawls ", state(p), " ", p._anim.assigned_animation, " low ", p._low.amount)
	print("strands awake ", Strand._awake, " fps ", Engine.get_frames_per_second())
	get_tree().quit()
	return
	# through a puddle
	Gore.here.pool(Vector3(6, 0.2, 9), 1.4)
	await wait(6.0)
	for i in 90:
		pl.global_position = Vector3(6, 0.12, 7.5 + i * 0.09)
		await get_tree().physics_frame
	cam.look_at_from_position(Vector3(7.5, 2.2, 12.5), Vector3(6, 0.1, 11.0))
	await snap("steps")
	pl.camera.make_current()
	Gore.here.splashed.emit(14)
	await wait(1.5)
	await snap("screen")
	print("strands awake ", Strand._awake, " fps ", Engine.get_frames_per_second())
	get_tree().quit()


func follow(p: Npc, far := 2.6) -> void:
	var at := p.middle_of()
	cam.look_at_from_position(at + Vector3(0.8, 0.45 * far, 0.75 * far), at)
