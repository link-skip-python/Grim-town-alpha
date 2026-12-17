extends Node
# Test: faces: the same five people with every expression.

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.25, 0.28, 0.32)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.45
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	cam.near = 0.02
	cam.fov = 30
	add_child(cam)
	var faces := []
	var names := ["Male_Adult_05", "Female_Adult_05", "Business_Male_03", "Police_Female_01", "Male_Adult_17", "Female_Adult_08"]
	for i in names.size():
		var model := Person.build(names[i])
		add_child(model)
		var anim := Person.prepare_animations(model)
		anim.play("idle")
		anim.advance(0.5)
		anim.pause()
		var body := Body.new()
		add_child(body)
		body.setup(model, names[i])
		var tall: float = body.face_of().eye[1]
		model.position = Vector3(i * 0.32, 1.6 - tall, 0)
		faces.append(Face.new(body))
		if i == 4:
			body.splash(0.1)
	cam.look_at_from_position(Vector3(0.8, 1.6, 2.0), Vector3(0.8, 1.58, 0))
	cam.fov = 44
	for set_: Array in [["calm", 0, 0, 0, 0.0], ["talk", 0, 0, 0, 0.5], ["fear", 1, 0, 0, 0.3], ["pain", 0.3, 1, 0, 0.8], ["smile", 0, 0, 1, 0.0], ["shut", 0, 0, 0, 0.0], ["side", 0, 0, 0, 0], ["dead", 0, 0, 0, 0]]:
		for f: Face in faces:
			f.fear = set_[1]
			f.pain = set_[2]
			f.smile = set_[3]
			f.mouth = set_[4]
			f.eyes_shut = set_[0] == "shut"
			f.dead = set_[0] == "dead"
			f._limp = 0.6
			f._lids = 0.4
			f.watching = Vector3(5, 1.0, 2) if set_[0] == "side" else cam.global_position
			f._blink_in = 99.0
		for i in 50:
			for f: Face in faces:
				f.tick(0.016)
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg(out + "/" + set_[0] + ".jpg", 0.92)
	get_tree().quit()
