extends "res://tools/gore_test.gd"
# Test: people walking where somebody lies.
#   godot --path . res://tools/walk_test.tscn -- <output folder>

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
	# somebody who lies in the way of three walkers
	var corpse: Npc = game.people[0]
	corpse.global_position = Vector3(0, 0.12, 14.0)
	corpse.reset_physics_interpolation()
	corpse.die(corpse.middle_of(), Vector3.ZERO)
	await wait(2.0)
	var m := corpse.middle_of()
	for round: int in [1]:
		if round == 0:                # nobody there: the same walk, for comparison
			corpse.body.doll.process_mode = Node.PROCESS_MODE_DISABLED
			for part: Node3D in corpse.body.doll.get_children():
				part.position.y += 50.0
		for i in 5:
			var walker: Npc = game.people[1 + i + round * 5]
			if walker.partner:
				walker.end_chat()
			walker.global_position = Vector3(m.x + 3.5, 0.12, m.z - 0.6 + i * 0.3)
			walker.reset_physics_interpolation()
			walker._stroll()
			walker._agent.target_position = Vector3(m.x - 3.5, 0.12, m.z)
			var nearest := INF
			var ticks := 0
			while ticks < 1200 and walker.global_position.x > m.x - 2.5:
				await get_tree().physics_frame
				ticks += 1
				walker.chat_cooldown = 100.0
				walker._wave_cooldown = 100.0
				for part: Node3D in corpse.body.doll.get_children():
					nearest = minf(nearest, Vector2(part.global_position.x - walker.global_position.x, part.global_position.z - walker.global_position.z).length())
			print("%s walker %d: %s after %.1f s, nearest %.2f m" % [["free way", "body in the way"][round], i, "got past" if ticks < 1200 else "did not get past", ticks / 60.0, nearest], " wanted speed ", snappedf(walker._speed, 0.01), " ", walker._gait, " state ", walker.state, " at ", (walker.global_position - m).snapped(Vector3.ONE * 0.1))
	get_tree().quit()
