extends "res://tools/gore_test.gd"
# Test: bodies falling on top of each other and themselves.
#   godot --path . res://tools/pile_test.tscn -- <output folder>

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(9)
	Settings.use_preset(Settings.Level.FULL)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	game.hud.visible = false
	pl.weapon.visible = false
	add_child(cam)
	cam.fov = 40
	cam.make_current()
	await wait(1.0)
	cam.fov = 50
	var pile: Array = game.people.slice(0, 8)
	for i in pile.size():
		var p: Npc = pile[i]
		if p.partner:
			p.end_chat()
		p.global_position = Vector3(cos(i * TAU / 8) * 0.75, 0.12 + (i % 3) * 0.9, 13.0 + sin(i * TAU / 8) * 0.75)
		p.rotation.y = i * 1.3
		p.reset_physics_interpolation()
	await get_tree().physics_frame
	cam.look_at_from_position(Vector3(0.5, 2.2, 17.0), Vector3(0, 0.4, 13.0))
	var fastest := 0.0
	for p: Npc in pile:
		var inwards := Vector3(0, 0.12, 13.0) - p.global_position
		inwards.y = 0
		p.die(p.middle_of(), inwards * 60.0)
	for t in 240:
		await get_tree().physics_frame
		for p: Npc in pile:
			for part: PhysicalBone3D in p.body.doll.get_children():
				fastest = maxf(fastest, part.linear_velocity.length())
		if t in [20, 50, 100, 239]:
			await snap("p%d" % t)
	var own := 0.0
	var others := 0.0
	var moving := 0.0
	var waiting := 0
	for p: Npc in pile:
		waiting += p.body.doll._apart.size()
		for part: PhysicalBone3D in p.body.doll.get_children():
			moving = maxf(moving, part.linear_velocity.length())
			var shape: CollisionShape3D = part.get_child(0)
			for pair: Array in [["own", p]] + pile.filter(func(q: Npc) -> bool: return q != p).map(func(q: Npc) -> Array: return ["others", q]):
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = shape.shape
				q.transform = shape.global_transform
				q.collision_mask = Ragdoll.LAYER
				var skip: Array[RID] = [part.get_rid()]
				for other: Npc in pile:
					for b: PhysicalBone3D in other.body.doll.get_children():
						if other != pair[1] or b in part.get_collision_exceptions():
							skip.append(b.get_rid())
				q.exclude = skip
				var points := part.get_world_3d().direct_space_state.collide_shape(q, 16)
				for k in range(0, points.size(), 2):
					if pair[0] == "own":
						own = maxf(own, points[k].distance_to(points[k + 1]))
					else:
						others = maxf(others, points[k].distance_to(points[k + 1]))
	print("pile: deepest overlap with others %.1f cm, with themselves %.1f cm, fastest ever %.1f m/s, at the end %.2f m/s, pairs never apart %d" % [others * 100, own * 100, fastest, moving, waiting])
	print("fps ", Engine.get_frames_per_second())
	get_tree().quit()
