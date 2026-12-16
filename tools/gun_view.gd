extends Node3D
# Test: every gun from the side with a ruler (red every 10 cm from the origin).

func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DisplayServer.window_set_size(Vector2i(1800, 900))
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.5, 0.55, 0.6)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.8
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.5, 0)
	add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.75
	add_child(cam)
	for i in range(-9, 10):
		for v: bool in [false, true]:
			var line := MeshInstance3D.new()
			line.mesh = BoxMesh.new()
			line.mesh.size = Vector3(0.001, 3, 0.0005) if v else Vector3(3, 0.001, 0.0005)
			line.position = Vector3(i * 0.1, 0, -0.2) if v else Vector3(0, i * 0.1, -0.2)
			var m := StandardMaterial3D.new()
			m.albedo_color = Color.RED if i == 0 else Color(0.2, 0.2, 0.2)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			line.material_override = m
			add_child(line)
	for name_: String in ["ak", "shotgun", "silencer", "flamer"]:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		doc.append_from_file("res://weapon/%s.glb" % name_, state)
		var gun := doc.generate_scene(state)
		add_child(gun)
		cam.position = Vector3(0, 0, 3)
		cam.rotation = Vector3.ZERO
		for i in 4:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg(out + "/%s.jpg" % name_)
		gun.queue_free()
	get_tree().quit()
