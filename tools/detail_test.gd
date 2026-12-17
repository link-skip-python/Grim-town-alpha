extends "res://tools/gore_test.gd"
# Test: the details: leg wounds, friends who help, dragging and hiding bodies, cleaners, rain, glass, flocks.


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(6)
	Settings.use_preset(Settings.Level.FULL)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	add_child(cam)
	cam.fov = 45
	await wait(1.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	print("friends ", game.people.filter(func(p: Npc) -> bool: return p.mate != null).size(), " cleaners ", game.people.filter(func(p: Npc) -> bool: return p.cleaner).map(func(p: Npc) -> bool: return p.visible))
	var all: Array = game.people.filter(func(p: Npc) -> bool: return not p.home and not p.cleaner and not p.pooled)
	# the throat, the arm, the leg
	var shots := [["neck", 0.0, Vector3(0.03, 0.02, 0)], ["head", 0.0, Vector3(0.0, 0.02, 0)], ["forearm_L", 0.0, Vector3(0, -0.1, 0)], ["upper_arm_R", 0.0, Vector3(0, -0.1, 0)], ["thigh_L", 0.0, Vector3(0, -0.12, 0)], ["spine", 0.0, Vector3(0.06, 0, 0)]]
	var hurt: Array[Npc] = []
	for i in shots.size():
		var p: Npc = all[i]
		who(p.info.name, Vector3(-3.0 + i * 1.2, 0.12, 9.0), 0.0)
		hurt.append(p)
		p.mate = all[10 + i]
		p.mate.global_position = Vector3(-3.0 + i * 1.2, 0.12, 4.5)
	await wait(0.3)
	for i in shots.size():
		var p := hurt[i]
		var at: Vector3 = p.body.pose()[p.body.skeleton.find_bone(shots[i][0])] * (shots[i][2] as Vector3)
		var from := at + Vector3(0, 0.1, 3)
		var hits := p.body.trace(from, (at - from).normalized(), 8.0)
		if hits:
			p.shot(hits[0], (at - from).normalized())
		print(shots[i][0], ": ", state(p), " health ", p.health, " wounded '", p.wounded, "' bleeding ", snappedf(p.bleeding, 0.1), " clot ", p._clot, " clutch ", p._clutch)
	await wait(1.3)
	for i in shots.size():
		hurt[i].global_position = Vector3(-14.0, 0.12, 26.5)
		hurt[i]._tended = 1.0
		hurt[i].reset_physics_interpolation()
		await wait(0.12)
		look(hurt[i], 1.5, 1.4, 0.5)
		await snap("a_%s" % shots[i][0])
	for k in 5:
		await wait(2.0)
		print("after ", 2 * k + 3, " s: ", hurt.map(func(p: Npc) -> String: return state(p) + "/" + p.wounded + "/" + str(snappedf(p.bleeding, 1)) + "/" + (state(p.mate) if p.mate else "") + ("+" if p.mate._tending else "")))
		if k == 1 or k == 3:
			for i in shots.size():
				if hurt[i]._tended > 0.0 or hurt[i].mate._mourning:
					look(hurt[i], 1.6, 1.8, 1.8)
					await snap("b_%d_%d" % [k, i])
	# drag a body along
	var dead := hurt[0]
	dead.mate = null
	if dead.state != Npc.State.DEAD:
		dead.die(dead.middle_of(), Vector3.ZERO)
	await wait(1.5)
	pl.global_position = dead.middle_of() * Vector3(1, 0, 1) + Vector3(0, 0.12, 1.2)
	pl.look_toward(dead.middle_of())
	await wait(0.2)
	print("corpse ", pl.corpse())
	key(KEY_F)
	await wait(0.2)
	print("dragging ", pl.dragging)
	var before := dead.middle_of()
	pl.weapon.visible = true
	pl.camera.make_current()
	await hold(KEY_S, 3.0)
	await snap("c_drag")
	print("dragged ", before.distance_to(dead.middle_of()), " m, dirt ", Blood.here.dirtiest(dead.middle_of(), 0.12))
	cam.look_at_from_position(dead.middle_of() + Vector3(1.8, 2.2, 1.5), dead.middle_of() + Vector3(0, 0, -0.6))
	cam.make_current()
	await snap("c_trail")
	# and into a bin
	var bin := Stash.all[0]
	for s in Stash.all:
		if s.says == "bin":
			bin = s
	pl.global_position = bin.at * Vector3(1, 0, 1) + Vector3(0, 0.12, 1.6 if bin.at.z < 0 else -1.6)
	var was := dead.middle_of()
	for part: PhysicalBone3D in dead.body.doll.get_children():
		part.global_position += pl.global_position - was + Vector3(0, 0.3, 0.9 if bin.at.z < 0 else 0.9)
	pl.look_toward(bin.at)
	pl.dragging = dead
	pl._by = "chest"
	await wait(0.8)
	cam.look_at_from_position(bin.at + Vector3(-2.2, 1.2, 3.0 if bin.at.z < 0 else -3.0), bin.at)
	await snap("d_bin")
	print("hint ", game._hint.text)
	key(KEY_E)
	await wait(0.3)
	print("hidden ", dead.stashed, " ", dead.visible, " full ", bin.full)
	# cold
	var cold := hurt[5]
	if cold.state != Npc.State.DEAD:
		cold.die(cold.middle_of(), Vector3.ZERO)
	await wait(1.0)
	var head: Transform3D = cold.body.pose()[cold.body.skeleton.find_bone("head")]
	cam.look_at_from_position(head.origin + Vector3(0.5, 0.8, 0.4), head.origin)
	await snap("e_warm")
	cold.body.pale(1.0)
	Flies.on(cold)
	await wait(0.3)
	await snap("e_cold")
	# a wall behind them, and a window
	var w: Npc = all[8]
	var cafe: Room = Room.all.filter(func(r: Room) -> bool: return r.panes.size() > 2 and not r is Apartments)[0]
	var pane: Pane = cafe.panes[1]
	var front := pane.global_basis.z * signf((Vector3.ZERO - pane.global_position).dot(pane.global_basis.z))
	cam.look_at_from_position(pane.global_position + front * 2.6 + Vector3(0, 0.2, 0.0), pane.global_position)
	Gore.here.spray(pane.global_position + front * 0.8, -front, 1.4)
	pane.hit(pane.global_position + front + Vector3(0.2, 0.1, 0), pane.global_position - front + Vector3(0.2, 0.1, 0))
	await wait(2.5)
	await snap("f_glass")
	var n := 1
	while pane.whole and n < 9:
		pane.hit(pane.global_position + front, pane.global_position - front)
		n += 1
	print("glass: ", n, " shots")
	await wait(1.5)
	await snap("f_shards")
	var wall := Vector3(-33.0 + 1.5, 1.4, -33.0)
	for r: Array in [[Vector3(0, 1.4, 30), Vector3(0, 0, 1)], [Vector3(30, 1.4, 4), Vector3(1, 0, 0)]]:
		for k in 8:
			var from: Vector3 = r[0] + (r[1] as Vector3).cross(Vector3.UP) * k * 1.1
			var hit := Gore.here._look_along(from, r[1], 6.0)
			if hit and absf(hit.normal.y) < 0.1:
				wall = hit.position
				Gore.here.spray(wall + hit.normal * 0.7, -hit.normal, 1.5)
				cam.look_at_from_position(wall + hit.normal * 2.4 + Vector3(0.6, 0, 0), wall)
				await wait(0.4)
				await snap("g_wall_at_once")
				await wait(6.0)
				await snap("g_wall")
				break
	pl.weapon.bloody(0.6)
	pl.weapon.visible = true
	pl.camera.make_current()
	await wait(0.3)
	await snap("h_hands")
	# mops
	game._loud_at = -1000.0
	print("dirt left ", Blood.here._patches.values().map(func(x: Blood.Patch) -> float: return Array(x.dirt).reduce(func(a: float, b: float) -> float: return a + b, 0.0)).reduce(func(a: float, b: float) -> float: return a + b, 0.0))
	pl.global_position = Vector3(-20, 0.12, 28)
	game._call_cleaners()
	game._call_cleaners()
	var mops: Array = game.people.filter(func(p: Npc) -> bool: return p.cleaner)
	for k in 14:
		await wait(2.0)
		for m: Npc in mops:
			if m._mopping > 0.0 and k < 12:
				look(m, 2.2, 1.6, 1.2)
				await snap("i_mop")
				k = 12
	print("mops ", mops.map(func(m: Npc) -> String: return state(m) + " " + str(m.visible) + " " + str(m._mopping) + " " + str(m.global_position)))
	print("dirt left ", Blood.here._patches.values().map(func(x: Blood.Patch) -> float: return Array(x.dirt).reduce(func(a: float, b: float) -> float: return a + b, 0.0)).reduce(func(a: float, b: float) -> float: return a + b, 0.0))
	cam.look_at_from_position(Vector3(0, 8, 22), Vector3(0, 20, 0))
	cam.make_current()
	await snap("j_flock")
	game.weather.turn(true)
	await wait(16.0)
	cam.look_at_from_position(Vector3(0, 2, 22), Vector3(0, 1.2, 0))
	await snap("k_rain")
	print("fps ", Engine.get_frames_per_second())
	get_tree().quit()


func hold(code: Key, seconds: float) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await wait(seconds)
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
