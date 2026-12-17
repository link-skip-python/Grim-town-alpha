extends Node
# Shows models in a row with their sizes: what stands where in a file.
func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var names := OS.get_cmdline_user_args()[1].split(",")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.5, 0.5, 0.55)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation = Vector3(-0.9, 0.5, 0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.make_current()
	var shots := []
	var t := Town.new()
	for n: String in names:
		var m := Town.model(n)
		add_child(m)
		var all_ := AABB()
		var parts := []
		for x: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = t._bounds(x, m)
			all_ = b if all_.size == Vector3.ZERO else all_.merge(b)
			parts.append("%s c%s s%s" % [x.get_parent().name if x.name.begins_with("Mesh") else x.name, b.get_center().snapped(Vector3.ONE * 0.01), b.size.snapped(Vector3.ONE * 0.01)])
		print(n, " size ", all_.size.snapped(Vector3.ONE * 0.01), " from ", all_.position.snapped(Vector3.ONE * 0.01), "  ", parts if parts.size() > 1 and parts.size() < 14 else parts.size())
		cam.size = all_.size.length() * 0.95
		cam.look_at_from_position(all_.get_center() + Vector3(1.2, 0.9, 2.0).normalized() * 20.0, all_.get_center())
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.resize(320, 180)
		shots.append(img)
		m.free()
	var w := 6
	var sheet := Image.create_empty(320 * w, 180 * ceili(float(shots.size()) / w), false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, 320, 180), Vector2i(i % w * 320, i / w * 180))
	sheet.save_jpg(out + "/sheet.jpg")
	get_tree().quit()
