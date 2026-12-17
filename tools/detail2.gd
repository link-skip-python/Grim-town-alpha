extends "res://tools/gore_test.gd"


func dirt() -> float:
	var sum := 0.0
	for x: Blood.Patch in Blood.here._patches.values():
		for d in x.dirt:
			sum += d
	return sum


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
	var all: Array = game.people.filter(func(p: Npc) -> bool: return not p.home and not p.cleaner and not p.pooled)
	var shots := [["neck", Vector3(0.03, 0.02, 0)], ["head", Vector3(0.0, 0.02, 0)], ["forearm_L", Vector3(0, -0.1, 0)], ["upper_arm_R", Vector3(0, -0.1, 0)], ["thigh_L", Vector3(0, -0.12, 0)], ["spine", Vector3(0.06, 0, 0)]]
	for i in shots.size():
		var p: Npc = all[i]
		p.mate = null
		who(p.info.name, Vector3(-3.0 + i * 1.6, 0.12, 24.0), 0.0)
		p.body.skeleton.force_update_all_bone_transforms()
		await wait(0.2)
		var b := p.body.skeleton.find_bone(shots[i][0])
		p._hold_at(p.body.skeleton.get_bone_global_rest(b).origin + (shots[i][1] as Vector3) + Vector3(0, 0, 0.05), shots[i][0])
		p.wounded = "hold_belly"
		p._low.holding = true
		await wait(0.7)
		look(p, 1.0 if i < 2 else 1.5, 1.45 if i < 2 else 1.3, 0.7 if i != 4 else -0.7)
		await snap("a_%d" % i)
		p.wounded = ""
	for p: Npc in game.people:
		if not p.cleaner:
			p.global_position += Vector3(0, 0, 0)
	var spot := Vector3(-14, 0.12, 27)
	for k in 12:
		Blood.here.pour(spot + Vector3(randfn(0, 0.5), 0, randfn(0, 0.5)), Vector3.UP, 40.0)
	await wait(2.0)
	game._loud_at = -1000.0
	print("dirt ", dirt())
	pl.global_position = Vector3(-20, 0.12, 22)
	game._call_cleaners()
	var mops: Array = game.people.filter(func(p: Npc) -> bool: return p.cleaner)
	var seen := 0
	for m: Npc in mops:
		m.global_position = Vector3(-18, 0.12, 20)
		m.reset_physics_interpolation()
	for k in 60:
		await wait(1.0)
		for m: Npc in mops:
			if m._mopping > 0.0 and seen < 3:
				look(m, 2.4, 1.2, 1.4)
				await snap("i_mop%d" % seen)
				seen += 1
		if k % 10 == 0:
			print(k, " dirt ", dirt(), " ", mops.map(func(m: Npc) -> String: return state(m) + " " + str(m._mopping) + str(m.global_position.round())))
	game.weather.turn(true)
	await wait(16.0)
	cam.look_at_from_position(Vector3(0, 2, 22), Vector3(0, 1.6, 0))
	cam.make_current()
	await wait(1.0)
	await snap("k_rain")
	get_tree().quit()
