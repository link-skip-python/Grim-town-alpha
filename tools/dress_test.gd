extends "res://tools/gore_test.gd"
# Test: people in each other's clothes, and dancing.


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.5, 0.55, 0.6)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.5
	add_child(env)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation = Vector3(-0.7, 0.5, 0)
	add_child(cam)
	cam.make_current()
	var pairs := {"f": [["Female_Adult_01", "Female_Adult_11"], ["Female_Adult_08", "Medical_Female_02"], ["Female_Adult_06", "Pilot_Female_01"], ["Business_Female_02", "Female_Adult_01"], ["Female_Adult_11", "Female_Adult_13"], ["Female_Adult_17", "Business_Female_02"], ["Fire_Female_01", "Police_Female_01"]],
		"m": [["Male_Adult_05", "Police_Male_05"], ["Male_Adult_01", "Business_Male_01"], ["Male_Adult_14", "Male_Adult_05"], ["Business_Male_06", "Sports_Male_04"], ["Sports_Male_03", "Male_Adult_01"], ["Male_Adult_04", "Construction_Male_04"], ["Construction_Male_01", "Male_Adult_17"]]}
	for set_: String in pairs:
		var all: Array[Node3D] = []
		for i in 7:
			var t := Time.get_ticks_msec()
			var m := Person.build(pairs[set_][i][0], pairs[set_][i][1])
			print(pairs[set_][i], " ", Time.get_ticks_msec() - t, " ms")
			add_child(m)
			m.position.x = (i - 3) * 0.62
			var anim := Person.prepare_animations(m)
			anim.play("idle")
			all.append(m)
		cam.fov = 40
		cam.look_at_from_position(Vector3(0, 1.1, 3.6), Vector3(0, 0.95, 0))
		await wait(0.5)
		await snap(set_ + "_all")
		for half in 2:
			cam.fov = 20
			cam.look_at_from_position(Vector3(-0.95 + half * 1.9, 1.6, 3.2), Vector3(-0.95 + half * 1.9, 1.5, 0))
			await snap(set_ + "_necks%d" % half)
		if set_ == "m":
			for m in all:
				var anim: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
				Person.teach_to_dance(anim)
				anim.play("moves/dance")
			cam.fov = 40
			cam.look_at_from_position(Vector3(0, 1.1, 3.6), Vector3(0, 0.95, 0))
			for i in 4:
				await wait(0.55)
				await snap("dance%d" % i)
		for m in all:
			m.queue_free()
	get_tree().quit()
