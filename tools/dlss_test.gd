extends Node
# Test: with NVIDIA's add-on and files present, each DLSS choice in the settings upscales the view; FPS per choice.
func _ready() -> void:
	Settings.police = false
	if OS.get_environment("NO_SIM") == "1":
		Settings.sound_sim = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	print("singleton ", Engine.has_singleton("LatencyUpscaling"), " dlss here ", Look.has_dlss())
	if Engine.has_singleton("LatencyUpscaling"):
		print("reflex ", Engine.get_singleton("LatencyUpscaling").get_reflex_status())
	var off: String = OS.get_environment("OFF")
	for n: Node in game.find_children("*", "", true, false):
		var sc: Script = n.get_script()
		if sc and off != "" and sc.resource_path.get_file().get_basename() in off.split(","):
			n.set_process(false)
			n.set_physics_process(false)
			print("off: ", n.name, " ", sc.resource_path.get_file())
	for u in [2, 4, 5, 6, 7]:
		Settings.upscaling = u
		Settings.changed.emit()
		await get_tree().create_timer(2.0).timeout
		var worst := 0.0
		var n := 0
		var t := 0.0
		while t < 3.0:
			await get_tree().process_frame
			var d := get_process_delta_time()
			t += d
			worst = maxf(worst, d)
			n += 1
		var st: String = Engine.get_singleton("LatencyUpscaling").get_dlss_status() if Engine.has_singleton("LatencyUpscaling") else "-"
		print("  process ms ", snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1), " physics ms ", snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1), " nav ms ", snappedf(Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0, 0.1), " objects ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " audio latency ", snappedf(Performance.get_monitor(Performance.AUDIO_OUTPUT_LATENCY) * 1000.0, 0.1))
		print("upscaling ", u, " fps ", snappedf(n / t, 0.1), " worst ms ", snappedf(worst * 1000.0, 0.1), " | ", st)
	get_tree().quit()
