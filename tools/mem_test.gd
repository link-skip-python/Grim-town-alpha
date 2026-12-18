extends Node
# Test: how much memory the game takes once loaded and after a minute, drawn in a window.
#   godot --path . res://tools/mem_test.tscn

var game: Node3D


func _ready() -> void:
	game = load("res://main.tscn").instantiate()
	add_child(game)
	var began := Time.get_ticks_msec()
	while not game.ready_to_play:
		await get_tree().process_frame
	print("loaded in %d ms" % (Time.get_ticks_msec() - began))
	for i in 4:
		print("t %d s: static %d MB, video %d MB, textures %d MB, buffers %d MB, fps %d" % [i * 10, OS.get_static_memory_usage() / 1000000,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1000000, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1000000,
			Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1000000, Engine.get_frames_per_second()])
		print("  pipelines: canvas %d, mesh %d, surface %d, draw %d, specialization %d" % [Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS),
			Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE),
			Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)])
		await get_tree().create_timer(10.0).timeout
	get_tree().quit()
