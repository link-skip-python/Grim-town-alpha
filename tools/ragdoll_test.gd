extends Node
# Test: shoots a few people in different ways, then measures and photographs how they land.
#   godot --path . res://tools/ragdoll_test.tscn -- <output folder>

func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 60
	cam.make_current()
	await get_tree().create_timer(1.0).timeout
	var cast: Array = game.people.slice(0, 6)
	for i in cast.size():
		var p: Npc = cast[i]
		p.global_position = Vector3(-4.5 + i * 1.8, 0.12, 15.6)
		p.rotation.y = [PI, PI, 0.0, 0.0, PI / 2, PI][i]
		p.reset_physics_interpolation()
		p._agent.target_position = p.global_position - p.global_basis.z * 8.0
	cam.look_at_from_position(Vector3(0, 3.6, 20.5), Vector3(0, 0.3, 15.0))
	await get_tree().create_timer(0.5).timeout
	for i in cast.size():
		var p: Npc = cast[i]
		p.health = 50
		var height: float = [1.3, 1.65, 1.3, 0.9, 1.3, 0.5][i]
		p.hit(p.global_position + Vector3(0, height, 0.2), Vector3(0, 0, -1))
	for t in [0.25, 0.45, 0.8, 3.0]:
		await get_tree().create_timer(t).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(out + "/rag_%s.jpg" % t, 0.9)
	for p: Npc in cast:
		var sk: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]
		var doll: Node = sk.get_children().filter(func(c): return c is Ragdoll)[0]
		var line := ""
		var top := 0.0
		var fastest := 0.0
		for b: PhysicalBone3D in doll.get_children():
			top = maxf(top, b.global_position.y)
			fastest = maxf(fastest, b.linear_velocity.length())
		for pair in [["thigh_L", "shin_L"], ["thigh_R", "shin_R"], ["upper_arm_L", "forearm_L"], ["upper_arm_R", "forearm_R"]]:
			var a: PhysicalBone3D = doll.get_node(pair[0])
			var b: PhysicalBone3D = doll.get_node(pair[1])
			var qa := (a.global_transform * a.body_offset.affine_inverse()).basis.orthonormalized()
			var qb := (b.global_transform * b.body_offset.affine_inverse()).basis.orthonormalized()
			line += "%s %.0f  " % [pair[1], rad_to_deg((qa.inverse() * qb).get_euler(EULER_ORDER_YZX).x)]
		print("%s highest part %.2f m, fastest %.2f m/s, bends: %s" % [p.info.name, top, fastest, line])
	get_tree().quit()
