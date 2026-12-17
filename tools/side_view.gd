extends Node3D
# Every weapon from the side with a grid of 5 cm, to read off where the grip, the muzzle and the sights are.
#   godot --path . res://tools/side_view.tscn -- <output folder> name name ...


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(cam)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.5, 0.55)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.8
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.4, 0)
	add_child(sun)
	var icons := args[0].ends_with("icons")
	if icons:
		get_viewport().transparent_bg = true
		env.environment.background_mode = Environment.BG_CLEAR_COLOR
		env.environment.ambient_light_energy = 1.6
	for name_: String in args.slice(1):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		doc.append_from_file(ProjectSettings.globalize_path("res://weapon/%s.glb" % name_), state)
		var gun := doc.generate_scene(state)
		add_child(gun)
		var box := AABB()
		for m: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
			box = m.transform * m.get_aabb() if box.size == Vector3.ZERO else box.merge(m.transform * m.get_aabb())
		var grid := MeshInstance3D.new()
		var lines := ImmediateMesh.new()
		grid.mesh = lines
		lines.surface_begin(Mesh.PRIMITIVE_LINES)
		for i in range(-40, 41):
			var c := Color.RED if i == 0 else Color.YELLOW if i % 2 == 0 else Color(0.3, 0.3, 0.3)
			lines.surface_set_color(c)
			lines.surface_add_vertex(Vector3(i * 0.05, -1, -0.3))
			lines.surface_add_vertex(Vector3(i * 0.05, 1, -0.3))
			lines.surface_add_vertex(Vector3(-2, i * 0.05, -0.3))
			lines.surface_add_vertex(Vector3(2, i * 0.05, -0.3))
		lines.surface_end()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		grid.material_override = mat
		add_child(grid)
		grid.visible = not icons
		cam.position = Vector3(box.get_center().x, box.get_center().y, 2)
		cam.size = maxf(box.size.x / 16 * 9, box.size.y) * 1.1
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var picture := get_viewport().get_texture().get_image()
		if icons:
			picture.resize(320, 180, Image.INTERPOLATE_LANCZOS)
			picture.save_png(args[0] + "/" + name_ + ".png")
		else:
			picture.save_jpg(args[0] + "/" + name_ + ".jpg", 0.9)
		gun.free()
		grid.free()
	get_tree().quit()
