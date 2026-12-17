extends "res://tools/gore_test.gd"
# Test: somebody phones, the police come, shoot, look for you, and the ambulance takes the bodies.
#   godot --path . res://tools/police_test.tscn -- <output folder> [map]


func tell() -> void:
	var p: Police = game.police
	print("%5.1f now %d wave %d wanted %s unseen %.0f health %d amb %d | %s" % [Time.get_ticks_msec() / 1000.0, p.now, p._wave, p.wanted.keys(), p.unseen, game.me.health, p._ambulance,
		(p.cops + p.medics).filter(func(c: Officer) -> bool: return c.duty).map(func(c: Officer) -> String: return "%d:%s%s %s %.0fm" % [c.state, c._anim.assigned_animation, " aims" if c._aiming_at >= 0 else "", "going" if c.going else "", c.global_position.distance_to(pl.global_position)])])


func view(c: Node3D, far: float, high: float) -> void:
	var b := -c.global_basis.z
	cam.look_at_from_position(c.global_position + (b + c.global_basis.x * 0.7).normalized() * far + Vector3(0, high, 0), c.global_position + Vector3(0, 1.0, 0))
	cam.make_current()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	seed(6)
	Settings.police = true
	Settings.cant_die = false
	if args.size() > 1:
		Settings.map = args[1]
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	add_child(cam)
	cam.fov = 50
	var police: Police = game.police
	print("people ", game.people.size())
	var out_: Array = game.people.filter(func(p: Npc) -> bool: return not p.home and not p.pooled)
	pl.weapon.away = false
	pl.weapon._gone = 0.0
	for i in 2:
		out_[i].die(out_[i].middle_of(), Vector3(0, 0, 20))
	game._on_shot(pl.global_position, 40.0)
	police.phoned(out_[3])
	police._wait = 1.0
	await wait(0.5)
	await snap("a_message")
	var seen_car := false
	for i in 30:
		await wait(1.0)
		if police.rides.has("cop1") and i % 4 == 2 and police.now == Police.COMING:
			view(police.rides.cop1.car, 7.0, 2.2)
			await snap("b_drive%d" % i)
			print("car at ", police.rides.cop1.car.global_position, " speed ", police.rides.cop1.speed)
		if police.now == Police.HERE:
			break
	tell()
	for i in 30:
		game.me.health = maxi(game.me.health, 60)
		if i in [1, 5]:
			view(police.cops[0], 2.6, 1.6)
			await snap("c_cop%d" % i)
			pl.camera.make_current()
		if i in [3, 6, 12]:
			pl.look_toward(police.cops[0].global_position + Vector3(0, 1.3, 0))
			await snap("c_me%d" % i)
		await wait(1.0)
		if i % 3 == 0:
			tell()
	tell()
	for c in police.cops:
		if c.duty and c.state != Npc.State.DEAD:
			c.health = 1
			c.die(c.middle_of(), Vector3(0, 0, 20))
	for i in 12:
		await wait(1.0)
		if i % 4 == 0:
			tell()
	for c in police.cops:
		if c.duty and c.state != Npc.State.DEAD:
			c.die(c.middle_of(), Vector3(0, 0, 20))
	for i in 25:
		await wait(1.0)
		if police.now == Police.QUIET:
			break
		for c in police.cops:
			if c.duty and c.state != Npc.State.DEAD:
				c.die(c.middle_of(), Vector3(0, 0, 20))
	tell()
	print("text ", game._news)
	pl.weapon.away = true
	game._loud_at = Time.get_ticks_msec() / 1000.0 - 30.0
	police._medic_wait = 7.0
	for i in 110:
		await wait(1.0)
		if i % 6 == 0:
			tell()
		if police._ambulance == 2 and i % 5 == 0:
			for m in police.medics:
				if m._kneels:
					view(m, 3.0, 1.5)
					await snap("d_medic%d" % i)
					break
		if police._ambulance == 3 and not police.rides.has("ambulance"):
			break
	var bags := police.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D)
	print("bags ", bags.size(), " left ", police.dead().size())
	if bags:
		cam.look_at_from_position(bags[0].global_position + Vector3(1.4, 1.3, 1.4), bags[0].global_position)
		cam.make_current()
		await snap("e_bag")
	if police.rides.has("ambulance"):
		view(police.rides.ambulance.car, 8.0, 2.4)
		await snap("e_ambulance")
	# unarmed and clean: they come, look around and leave
	police._rest = 0.0
	for i in 30:
		if police._ambulance == 0:
			break
		await wait(1.0)
	game._loud_at = Time.get_ticks_msec() / 1000.0 - 100.0
	police.phoned(out_[4])
	police._wait = 0.5
	for i in 75:
		await wait(1.0)
		if i % 8 == 0:
			tell()
		if police.now == Police.QUIET:
			break
	tell()
	print("fps ", Engine.get_frames_per_second())
	get_tree().quit()
