extends Node
# Test: loads a map, takes pictures from the places the map names, checks that people can reach everything, and the speed.
#   godot --path . res://tools/map_test.tscn -- <output folder> <map>

var out: String
var game


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	Settings.map = OS.get_cmdline_user_args()[1]
	var views: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/map_views.json"))
	game = load("res://main.tscn").instantiate()
	var t0 := Time.get_ticks_msec()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("ready ms ", Time.get_ticks_msec() - t0, "  people ", game.people.size())
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 75
	await get_tree().create_timer(6.0).timeout
	print("camera ", get_viewport().get_camera_3d().get_path(), get_viewport().get_camera_3d().global_transform)
	print("player at ", game.player.global_position, " started ", game.town.start(0))
	await snap("player")
	_reach()
	game.hud.visible = OS.get_cmdline_user_args().size() < 3
	cam.make_current()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var all: Dictionary = views[Settings.map]
	for name: String in all:
		var v: Array = all[name]
		var a := spot(v[0], v[1], v[2])
		var b := spot(v[3], v[4], v[5])
		cam.look_at_from_position(a, b)
		for i in 40:
			await get_tree().process_frame
		var t := Time.get_ticks_usec()
		var gpu := 0.0
		for i in 50:
			await get_tree().process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		print("%-12s frame %.1f ms  gpu %.1f ms  calls %d" % [name, (Time.get_ticks_usec() - t) / 50000.0, gpu / 50, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		await snap(name)
	var held := 0
	var moving := 0
	for k in 60:
		await get_tree().create_timer(0.25).timeout
		for p in game.people:
			if p.state == Npc.State.WALK:
				moving += 1
				if p.velocity.length() < 0.15:
					held += 1
	print("walking ", moving, " held up ", held)
	var low := 0
	for p in game.people:
		if absf(p.global_position.y - Town.height_at(p.global_position)) > 0.3:
			low += 1
	print("at a wrong height ", low)
	if Settings.map == "subway":
		while fmod(Time.get_unix_time_from_system(), 34.0) < 3.6 or fmod(Time.get_unix_time_from_system(), 34.0) > 3.9:
			await get_tree().process_frame
		cam.look_at_from_position(spot(36, 7, 1.7), spot(50, 2, 1.0))
		for i in 6:
			await get_tree().process_frame
		await snap("train")
	get_tree().quit()


func spot(x: float, d: float, y: float) -> Vector3:
	var t = game.town
	if t.inside:
		return t.room.to_global(Vector3(x, y, -d))
	return Vector3(x, y, d)


## Is there one piece of floor that everybody can walk on, or are rooms cut off?
func _reach() -> void:
	var map: RID = game.get_world_3d().navigation_map
	var from: Vector3 = game.town.start(0)
	var bad := []
	var count := 0
	for k in 300:
		var to := NavigationServer3D.region_get_random_point(game.town._region.get_rid(), 1, true)
		var path := NavigationServer3D.map_get_path(map, from, to, true)
		count += 1
		if path.is_empty() or path[-1].distance_to(to) > 0.7:
			var l: Vector3 = game.town.room.to_local(to) if game.town.inside else to
			bad.append("%.0f/%.0f" % [l.x, -l.z])
	var seen := {}
	for b in bad:
		seen[b] = seen.get(b, 0) + 1
	print("reachable ", count - bad.size(), " of ", count, "  not: ", seen)


func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + "/" + name + ".jpg", 0.9)
