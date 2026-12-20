extends Node
# Test: what is drawn and worked out with houses in the way, and what the hiding saves.
const VIEWS := [
	["plaza", Vector3(0, 1.75, 10), Vector3(0, 1.75, -30)],
	["facing a house", Vector3(0, 1.75, 28), Vector3(0, 1.75, 60)],
	["side street", Vector3(27, 1.75, 27), Vector3(60, 1.75, 60)],
	["behind the houses", Vector3(50, 1.75, 50), Vector3(0, 1.75, 0)],
]

func _ready() -> void:
	Settings.police = false
	var out: String = OS.get_cmdline_user_args()[0]
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	print("occluders ", game.find_children("*", "OccluderInstance3D", true, false).size())
	for v: Array in VIEWS:
		cam.look_at_from_position(v[1], v[2])
		for hide: bool in [false, true]:
			get_viewport().use_occlusion_culling = hide
			await get_tree().create_timer(1.2).timeout
			var cpu := 0.0
			var phys := 0.0
			var calls := 0.0
			var things := 0.0
			var n := 90
			for i in n:
				await get_tree().process_frame
				cpu += Performance.get_monitor(Performance.TIME_PROCESS)
				phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
				calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
				things += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
			var seen := 0
			var resting := 0
			var all := 0
			for p: Npc in game.people:
				if p.process_mode == Node.PROCESS_MODE_DISABLED or not p._in_view:
					continue
				all += 1
				seen += int(p._in_view.is_on_screen())
				resting += int(p._hidden_far)
			print("%s, hiding %s: draw calls %d, things %d, scripts %.2f ms, physics %.2f ms, people %d seen %d resting %d" % [v[0], hide, calls / n, things / n, cpu / n * 1000.0, phys / n * 1000.0, all, seen, resting])
		get_viewport().get_texture().get_image().save_png(out + "/" + (v[0] as String).replace(" ", "_") + ".png")
	get_tree().quit()
