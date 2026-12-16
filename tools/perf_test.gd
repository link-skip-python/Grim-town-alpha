extends "res://tools/gore_test.gd"
# Test: how long a frame takes from a few places, and what each effect costs.
#   godot --path . res://tools/perf_test.tscn -- <output folder>

const VIEWS := {
	"start": [Vector3(0, 1.8, 12), Vector3(0, 1.6, 0)],
	"corner": [Vector3(-30, 2.5, 30), Vector3(0, 1, 0)],
	"trees": [Vector3(6, 1.7, 6), Vector3(12, 2.0, 12)],
	"sun": [Vector3(-2, 1.7, -12), Vector3(-9.5, 12, 0)],
	"lawn": [Vector3(5.6, 1.5, 4.2), Vector3(8.0, 0.2, 7.5)],
	"joints": [Vector3(2, 0.9, 14), Vector3(2.8, 0.1, 15)],
	"road": [Vector3(3, 1.6, 17), Vector3(9, 0.0, 23)],
	"ground": [Vector3(2, 1.6, 14), Vector3(4, 0.1, 16)],
}


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(9)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game = load("res://main.tscn").instantiate()
	game.capture_mouse = false
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	pl.set_process_unhandled_input(false)
	add_child(cam)
	cam.fov = 72
	cam.make_current()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	await wait(2.0)
	for view: String in VIEWS:
		cam.look_at_from_position(VIEWS[view][0], VIEWS[view][1])
		await measure(view)
		await snap(view)
	cam.look_at_from_position(VIEWS.start[0], VIEWS.start[1])
	if not OS.get_environment("PERF") == "views":
		await more()
	get_tree().quit()


func more() -> void:
	if OS.get_environment("PERF") == "time":
		for i in 14:
			await wait(2.0)
			await measure("later %d" % i)
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		await wait(1.0)
		for i in 3:
			await measure("  without msaa")
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		get_viewport().scaling_3d_scale = 0.67
		await wait(1.0)
		for i in 3:
			await measure("  fsr2 0.67")
		return
	var env: Environment = game.find_children("*", "WorldEnvironment", true, false)[0].environment
	for what: String in ["ssao_enabled", "ssil_enabled", "ssr_enabled", "glow_enabled"]:
		env.set(what, false)
		await measure("  without " + what)
		env.set(what, true)
	env.sdfgi_enabled = true
	await wait(1.0)
	await measure("  with sdfgi")
	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = true
	await measure("  with volumetric fog")
	env.volumetric_fog_enabled = false
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	await measure("  without msaa")
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	get_viewport().scaling_3d_scale = 0.67
	await measure("  fsr2 0.67")
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = 1.0
	get_viewport().msaa_3d = Viewport.MSAA_4X
	for sun: DirectionalLight3D in game.find_children("*", "DirectionalLight3D", true, false):
		sun.shadow_enabled = false
		await measure("  without sun shadow")
		sun.shadow_enabled = true
	for p: Npc in game.people:
		p.visible = false
	await measure("  without people")
	for p: Npc in game.people:
		p.visible = true
		p.process_mode = Node.PROCESS_MODE_DISABLED
	await measure("  people standing still")


func measure(name_: String) -> void:
	await wait(0.4)
	var view := get_viewport().get_viewport_rid()
	var gpu := 0.0
	var cpu := 0.0
	var script := 0.0
	var physics := 0.0
	var start := Time.get_ticks_usec()
	for i in 60:
		await get_tree().process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu()
		script += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var whole := (Time.get_ticks_usec() - start) / 60000.0
	print("%-26s frame %5.1f ms  gpu %5.1f  draw cpu %5.1f  process %5.1f  physics %5.1f  calls %5d  triangles %.1f M" % [name_, whole, gpu / 60, cpu / 60, script / 60, physics / 60,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6], "  memory %d MB" % (RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1e6))
