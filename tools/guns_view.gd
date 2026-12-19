extends Node3D
# Pictures: every gun close up, on its own.


func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = load("res://textures/sky.hdr")
	env.environment.sky.sky_material = pano
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	sun.light_energy = 1.5
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30
	cam.near = 0.01
	add_child(cam)
	for which in Weapon.COUNT:
		if which in [Weapon.KNIFE, Weapon.FLAMER, Weapon.TASER]:
			continue
		var gun := Weapon.model_of(which)
		add_child(gun)
		var box := AABB()
		var names := []
		for m: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
			if m.is_visible_in_tree():
				box = m.global_transform * m.get_aabb() if box.size == Vector3.ZERO else box.merge(m.global_transform * m.get_aabb())
				var mat := m.get_active_material(0) as BaseMaterial3D
				if mat and mat.albedo_texture and not mat.resource_name in names:
					names.append("%s %d" % [mat.resource_name, mat.albedo_texture.get_width()])
		var c := box.get_center()
		cam.look_at_from_position(c + Vector3(0.25, 0.18, 1.0).normalized() * box.size.x * 1.05, c)
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(out + "/g%02d.jpg" % which, 0.95)
		print(which, " ", names)
		gun.queue_free()
		await get_tree().process_frame
	print("vram MB %.0f" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))
	get_tree().quit()
