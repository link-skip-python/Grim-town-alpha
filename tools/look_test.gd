extends "res://tools/gore_test.gd"
# Test: close looks at what the graphics stage added.


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(9)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	pl.set_process_unhandled_input(false)
	pl.weapon.visible = false
	game.hud.visible = false
	add_child(cam)
	cam.fov = 50
	cam.make_current()
	await wait(1.0)
	# a wall and the ground, shot
	var wall := Vector3(-12.0, 1.5, -33.0)
	for i in 3:
		var hit: Dictionary = pl.weapon._wall(Vector3(-12.0 + i * 0.25, 1.4 + i * 0.1, -28), Vector3.FORWARD, 20.0)
		print("wall ", hit.position, " ", hit.normal)
		wall = hit.position
		pl.weapon._impact(hit.position, hit.normal)
	for i in 3:
		pl.weapon._impact(Vector3(2.0 + i * 0.2, 0.12, 14.0 + i * 0.1), Vector3.UP)
	await wait(1.5)
	cam.look_at_from_position(wall + Vector3(0.5, 0.15, 0.7), wall + Vector3(-0.2, 0, 0))
	await snap("hole_wall")
	cam.look_at_from_position(Vector3(2.3, 0.6, 14.7), Vector3(2.2, 0.12, 14.1))
	await snap("hole_ground")
	var a := who("Male_Adult_02", Vector3(0.0, 0.12, 15.0), 0.6)
	var b := who("Female_Adult_05", Vector3(1.0, 0.12, 15.0), 0.0)
	await wait(0.6)
	for p: Npc in [a, b]:
		var h: Vector3 = p.body.pose()[p.body.skeleton.find_bone("head")].origin + Vector3(0, 0.07, 0)
		var f := -p.global_basis.z
		cam.look_at_from_position(h + f * 0.75 + f.cross(Vector3.UP) * 0.25, h)
		await snap("face_%d" % p.get_index())
		cam.look_at_from_position(h - Look.SUN.normalized() * 0.8 + Vector3(0, 0.35, 0), h)
		await snap("ear_%d" % p.get_index())
	var bird: Birds.Bird = game.birds.birds[0]
	cam.look_at_from_position(bird.at + Vector3(0.9, 0.5, 0.9), bird.at + Vector3(0, 0.1, 0))
	await snap("pigeon")
	cam.look_at_from_position(bird.at + Vector3(2.5, 1.2, 2.5), bird.at + Vector3(0, 0.4, 0))
	game.birds.scare(bird.at, 30.0)
	await wait(0.7)
	await snap("take_off")
	cam.look_at_from_position(Vector3(5.6, 0.55, 5.4), Vector3(7.0, 0.2, 7.0))
	await snap("grass")
	cam.look_at_from_position(Vector3(6.5, 1.5, 13.5), Vector3(13, 0.2, 2.0))
	await snap("puddle_a")
	cam.look_at_from_position(Vector3(-24, 1.6, 29.5), Vector3(-16, 0.2, 29.0))
	await snap("puddle_b")
	game.hud.visible = true
	pl.weapon.visible = true
	pl.camera.make_current()
	pl.look_toward(b.middle_of())
	pl.aiming = true
	await wait(1.0)
	await snap("aim")
	pl.aiming = false
	cam.make_current()
	cam.look_at_from_position(Vector3(6, 1.7, 6), Vector3(12, 2.0, 12))
	Settings.bounce = 1
	Settings.apply()
	await wait(3.0)
	await snap("sdfgi")
	print("fps ", Engine.get_frames_per_second())
	get_tree().quit()
