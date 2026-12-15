extends Node3D
# Test: the insides of a head on their own, from a few sides.
#   godot --path . res://tools/head_view.tscn -- <output folder>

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
	sun.directional_shadow_max_distance = 5.0
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 17
	cam.near = 0.01
	add_child(cam)
	var sets := [["skull", "jaw", "teeth", "eyes"], ["skull", "jaw", "teeth", "eyes", "flesh"], ["brain", "jaw", "teeth", "tongue", "eyes"], ["jaw", "teeth", "tongue"]]
	var row := 0
	for file: String in ["head_m", "head_f"]:
		for k in sets.size():
			for part: String in sets[k]:
				var m := MeshInstance3D.new()
				m.mesh = Body.parts(file)[part]
				var wet := Gore.wet(0.0)
				wet.set_shader_parameter("blood", 0.1)
				m.material_override = wet
				m.position = Vector3(k * 0.30, -row * 0.29, 0)
				m.rotation.y = 0.0
				m.add_to_group("parts")
				add_child(m)
		row += 1
	for view: Array in [["front", 0.0], ["three", -0.75], ["side", -PI / 2], ["under", -0.4]]:
		for m: Node3D in get_tree().get_nodes_in_group("parts"):
			m.rotation = Vector3(-0.9 if view[0] == "under" else 0.0, view[1], 0)
		cam.look_at_from_position(Vector3(0.45, -0.05, 2.4), Vector3(0.45, -0.05, 0))
		for i in 8:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg(out + "/" + view[0] + ".jpg", 0.9)
	get_tree().quit()
