extends "res://tools/gore_test.gd"
# Test: a bloodbath. What does each part of it cost?
#   godot --path . res://tools/heavy_test.tscn -- <output folder>
var ids: RID

func cost(what: String, seconds := 1.5) -> void:
	var n := 0
	var cpu := 0.0
	var gpu := 0.0
	var pr := 0.0
	var ph := 0.0
	var t := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t < seconds * 1e6:
		await get_tree().process_frame
		n += 1
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(ids) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(ids)
	var ms := (Time.get_ticks_usec() - t) / 1000.0 / n
	print("%-26s frame %5.1f ms  render cpu %5.1f gpu %5.1f  calls %d prims %dk nodes %d tex %d" % [what, ms, cpu / n, gpu / n, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576])

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(11)
	Settings.use_preset(Settings.Level.FULL)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	ids = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(ids, true)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	add_child(cam)
	await wait(2.0)
	await cost("start")
	pl.look_toward(Vector3(0, 1.4, 0))
	var victims: Array = game.people.filter(func(p: Npc) -> bool: return p.visible and not p.home)
	var fwd := -pl.camera.global_basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP)
	for i in 16:
		var p: Npc = victims[i]
		p.global_position = pl.global_position + fwd * (3.0 + (i / 4) * 1.6) + side * ((i % 4) - 1.5) * 1.4
		p.reset_physics_interpolation()
		await wait(0.05)
		var at := p.middle_of()
		for k in 4:
			var hits: Array = p.body.trace(at + Vector3(randf_range(-0.1, 0.1), randf_range(-0.3, 0.4), 0) - fwd * 2.0, fwd, 4.0)
			if hits and p.state != Npc.State.DEAD: p.shot(hits[0], fwd)
		if i % 4 == 3:
			await cost("%d shot" % (i + 1), 1.0)
	for i in 3:
		game.player.weapon._impact(pl.global_position + fwd * (5.0 + i * 2.0), Vector3.UP)
		await cost("rocket %d" % i, 1.0)
	await cost("after 1 s")
	await cost("after 3 s", 2.0)
	await snap("bath")
	await cost("before leaving out", 4.0)
	Blood.here.process_mode = Node.PROCESS_MODE_DISABLED
	await cost("no Blood process")
	Blood.here.visible = false
	await cost("no films")
	for p: Npc in game.people: p.process_mode = Node.PROCESS_MODE_DISABLED
	await cost("no people process")
	for p: Npc in game.people:
		if p.body.doll: p.visible = false
	await cost("no bodies")
	Gore.here.visible = false
	await cost("no Gore visible")
	Gore.here.process_mode = Node.PROCESS_MODE_DISABLED
	await cost("no Gore process")
	PhysicsServer3D.set_active(false)
	await cost("no physics")
	get_tree().quit()
