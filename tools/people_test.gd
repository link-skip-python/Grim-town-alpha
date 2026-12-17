extends "res://tools/gore_test.gd"
# Test: do people live their lives, and notice what happens?
#   godot --path . res://tools/people_test.tscn -- <output folder>


func tell(p: Npc) -> String:
	return "%s state %d anim %s beg %s fear %.1f angry %.1f says '%s'" % [p.person_name, p.state, p._anim.assigned_animation, p._begging, p.mind.fear, p.mind.angry, p._label.text.replace("\n", " ") if p._label.visible else ""]


func calm(p: Npc, at: Vector3, yaw: float) -> void:
	p.mind.fresh()
	p.global_position = at
	p.rotation.y = yaw
	p.state = Npc.State.IDLE
	p._face = Vector3.ZERO
	p._begging = false
	p._timer = 100.0
	p.mate = null
	p.reset_physics_interpolation()


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(6)
	Settings.use_preset(Settings.Level.FULL)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	pl.weapon.away = true
	add_child(cam)
	cam.fov = 45
	pl.global_position = Vector3(0, 0.12, 31.0)
	var all: Array = game.people.filter(func(p: Npc) -> bool: return not p.home and not p.cleaner and not p.pooled)
	print("out ", all.size(), " spots ", game.town.spots.size())
	var kinds := {}
	var quick := OS.get_cmdline_user_args().size() > 1
	for i in (2 if quick else 45):
		await wait(1.0)
		for p: Npc in all:
			if p._words.is_processing():
				kinds[p._last_said] = true
	var doing := {}
	for p: Npc in all:
		doing[p._anim.assigned_animation] = doing.get(p._anim.assigned_animation, 0) + 1
	print("after 45 s: ", doing, " walking along ", all.filter(func(p: Npc) -> bool: return p.mind.leader != null).size())
	print("said ", kinds.keys())
	var shown := {}
	for p: Npc in all:
		if p.state == Npc.State.HOME and not shown.has(p._spot.move) and shown.size() < 6:
			shown[p._spot.move] = true
			look(p, 2.2, 1.4, 1.2)
			cam.look_at_from_position(p.global_position + Vector3(sin(p.rotation.y + PI + 0.6), 0.65, cos(p.rotation.y + PI + 0.6)) * 2.3, p.global_position + Vector3(0, 0.85, 0))
			cam.make_current()
			await wait(0.3)
			await snap("a_" + p._spot.move.get_file())
	var couple: Array = all.filter(func(p: Npc) -> bool: return p.mind.leader != null and p.state == Npc.State.WALK)
	if couple:
		look(couple[0], 3.0, 1.5, 1.5)
		await snap("a_couple")
	pl.camera.make_current()
	# noticing
	if quick:
		await props(all)
		return
	var a: Npc = all[0]
	calm(a, Vector3(0, 0.12, 9.0), PI)
	pl.global_position = Vector3(0, 0.12, 12.0)
	pl.rotation.y = 0.0
	pl.camera.rotation.x = 0.0
	await wait(1.5)
	await snap("b_calm")
	print("no gun: ", tell(a))
	for i in 5:
		a.mind._bumped_at -= 2.0
		Net.bump(a)
		await wait(0.5)
		print("bumped: ", tell(a), " pushed ", pl.velocity.length())
		if i in [0, 4]:
			await snap("b_bump%d" % i)
		await wait(1.5)
		a.global_position = Vector3(0, 0.12, 9.0)
	calm(a, Vector3(0, 0.12, 9.0), PI)
	pl.global_position = Vector3(0, 0.12, 12.0)
	key(KEY_Q)
	for i in 4:
		await wait(1.0)
		print("gun ", tell(a))
	await snap("c_gun")
	look(a, 1.1, 1.5, 0.4)
	await wait(0.2)
	await snap("c_face")
	pl.camera.make_current()
	key(KEY_Q)
	for i in 5:
		await wait(1.0)
		print("spared ", tell(a))
	# a body
	pl.global_position = Vector3(8, 0.12, 14.0)
	var dead: Npc = all[1]
	var b: Npc = all[2]
	calm(dead, Vector3(0, 0.12, 4.0), 0.0)
	calm(b, Vector3(0, 0.12, 9.5), 0.0)
	game._loud_at = -1000.0
	dead._show("_limp", [Vector3.ZERO, dead.middle_of(), Vector3(0, 0, -15)])
	for i in 4:
		await wait(0.16)
		cam.look_at_from_position(Vector3(2.6, 1.3, 4.6), Vector3(0, 0.7, 4.0))
		cam.make_current()
		await snap("d_fall%d" % i)
	dead.health = 0
	dead.die(dead.middle_of(), Vector3.ZERO)
	for i in 7:
		await wait(1.5)
		print("body ", tell(b), " phoning ", b.mind.phoning)
		if i in [1, 4]:
			look(b, 2.4, 1.4, 0.8)
			await snap("e_body%d" % i)
	# hiding
	pl.global_position = Vector3(0, 0.12, 12.0)
	var hid := 0
	for p: Npc in all.slice(3, 11):
		calm(p, Vector3(randf_range(-6, 6), 0.12, randf_range(0, 6)), 0.0)
		hid += int(p.mind.hide())
	await wait(9.0)
	print("hid ", hid, ": ", all.slice(3, 11).map(func(p: Npc) -> String: return "%d %s" % [p.state, "seen" if p.mind.sees(pl.global_position + Vector3(0, 1.6, 0), 99.0) else "hidden"]))
	for p: Npc in all.slice(3, 11):
		if p.state == Npc.State.COWER:
			look(p, 2.6, 1.2, 1.0)
			await snap("f_hide")
			break
	await props(all)
	pl.camera.make_current()
	await wait(3.0)
	print("fps ", Engine.get_frames_per_second())
	get_tree().quit()


func props(_all: Array) -> void:
	var i := 0
	for p: Npc in game.people:
		if p._things and p._things._worn.size() > 0 and i < 6 and p.state != Npc.State.DEAD and not p.home:
			print(p.info.name, " ", p._things._worn.keys())
			calm(p, Vector3(9, 0.12, 1), 0.0)
			await wait(0.5)
			look(p, 1.9, 1.4, 0.7 if i % 2 else 2.4)
			await snap("g_%d" % i)
			p.global_position.x += 3.0 + i
			i += 1
	Memorial.at(Vector3(-8, 0.12, 22), "Margaret", game)
	await wait(0.3)
	cam.look_at_from_position(Vector3(-8, 0.12, 22) + Vector3(sin(Memorial.all[0].rotation.y), 0.7, cos(Memorial.all[0].rotation.y)) * 1.3, Vector3(-8, 0.25, 22))
	cam.make_current()
	await snap("h_memorial")
	if OS.get_cmdline_user_args().size() > 1:
		get_tree().quit()
