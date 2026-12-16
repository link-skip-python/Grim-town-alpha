extends "res://tools/gore_test.gd"
# Test: the liquid itself. Puddles, drops, a wall, smears, steps and hands.

func view(from: Vector3, to: Vector3, name_: String) -> void:
	cam.look_at_from_position(from, to)
	await snap(name_)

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
	cam.fov = 45
	cam.make_current()
	for p: Npc in game.people:
		p.set_physics_process(false)
		p.global_position = Vector3(30, 0.12, 30)
	await wait(1.0)
	print("fps before ", Engine.get_frames_per_second())
	var b := Blood.here
	var g := Vector3(0, 0.12, 9)
	b.puddle(g, Vector3.UP, 1.1)
	b.puddle(g + Vector3(1.0, 0, 0.1), Vector3.UP, 0.8)
	for i in 30:
		var s := Vector3(randf_range(0.5, 5), -2.0, randfn(0, 0.5))
		b.drop(g + Vector3(-2.2 + s.x * 0.25, 0, s.z * 0.5), Vector3.UP, s, randf_range(0.004, 0.012))
	b.smear(g + Vector3(-1.5, 0, 1.0), g + Vector3(-0.7, 0, 1.15), Vector3.UP, 0.3, 0.9)
	b.smear(g + Vector3(-0.7, 0, 1.15), g + Vector3(0.1, 0, 1.1), Vector3.UP, 0.3, 0.6)
	b.hand(g + Vector3(0.4, 0, 1.3), Vector3.UP, Vector3(1, 0, 0.2), 1.0, 0.9)
	b.shoe(g + Vector3(0.8, 0, 1.3), Vector3(1, 0, 0), 1.0, 0.9)
	b.shoe(g + Vector3(1.4, 0, 1.1), Vector3(1, 0, 0), -1.0, 0.6)
	b.mist(g + Vector3(-1.6, 0, -0.6), Vector3.UP, Vector3(1, -0.6, 0), 0.25, 0.6)
	var hit := {}
	for x: float in [2.0, 5.0, -4.0, 8.0]:
		hit = Gore.here._look_along(Vector3(x, 1.6, 28), Vector3(0, 0, 1), 9.0)
		if hit:
			break
	print("wall ", hit.get("position"), hit.get("normal"))
	var w: Vector3 = hit.position
	b.mist(w, hit.normal, Vector3(0.2, 0.1, 1), 0.3, 0.8)
	for i in 14:
		b.drop(w + Vector3(randfn(0, 0.25), randfn(0, 0.2), 0), hit.normal, Vector3(randfn(0, 1), randfn(0.5, 1), 3), randf_range(0.006, 0.018), 0.6)
	for i in 4:
		b.pour(w + Vector3(i * 0.12 - 0.2, 0.1, 0), hit.normal, 3.0, 0.03)
	var t := 0.0
	for at: float in ([0.5, 4.0, 16.0] if OS.get_environment("SHORT").is_empty() else [12.0]):
		await wait(at - t); t = at
		await view(g + Vector3(0.2, 2.6, 2.2), g + Vector3(0.1, 0, 0.1), "g%02d" % at)
		await view(g + Vector3(-1.6, 0.75, 0.9), g + Vector3(-1.2, 0, 0), "d%02d" % at)
		await view(w + hit.normal * 1.5 + Vector3(0.6, 0, 0), w + Vector3(0, -0.25, 0), "w%02d" % at)
	await view(g + Vector3(0.9, 0.7, 2.0), g + Vector3(0.6, 0, 1.2), "prints")
	await view(g + Vector3(0.6, 0.35, 0.9), g + Vector3(0.4, 0, 0.1), "close")
	print("fps ", Engine.get_frames_per_second(), " patches ", b._patches.size(), " small ", b._small.size(), " deep ", b.depth_at(g))
	if OS.get_environment("SHORT"):
		get_tree().quit()
		return
	b.now += 75.0
	await view(g + Vector3(0.2, 2.6, 2.2), g + Vector3(0.1, 0, 0.1), "old1")
	b.now += 160.0
	await view(g + Vector3(0.2, 2.6, 2.2), g + Vector3(0.1, 0, 0.1), "old2")
	get_tree().quit()
