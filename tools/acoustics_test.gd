extends Node
# Test (in a window): sound behind a building is muffled, sound in the open is not, and many sounds at once do not stutter.
func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	print("acoustics on ", Acoustics.on, " buses ", AudioServer.bus_count)
	var pl = game.player
	var eye: Vector3 = pl.camera.global_position
	var space: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var open := Vector3.INF
	var hidden := Vector3.INF
	for k in 256:                                     # one place in view, one behind something solid
		var p: Vector3 = eye + Vector3([6.0, 10.0, 15.0, 22.0][k % 4], 0, 0).rotated(Vector3.UP, (k / 4) * TAU / 64)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, p, Ragdoll.WORLD))
		if hit.is_empty() and open == Vector3.INF:
			open = p
		elif not hit.is_empty() and hidden == Vector3.INF and eye.distance_to(hit.position) < p.distance_to(eye) - 1.0:
			hidden = p
	var sounds := []
	for at: Vector3 in [open, hidden]:
		if at == Vector3.INF:
			print("no place found")
			continue
		var s: AudioStreamPlayer3D = Gore.here.sound("sounds/motor.wav", at, 0.0)
		s.finished.disconnect(s.queue_free)
		sounds.append(s)
	await get_tree().create_timer(1.5).timeout
	for i in sounds.size():
		var o: Dictionary = sounds[i].get_outputs() if sounds[i].has_method("get_outputs") else {}
		print(["open", "behind a wall"][i], " occlusion ", o.get("occlusion"), " through ", o.get("transmission"))
	var worst := 0.0
	var t := Time.get_ticks_usec()
	for i in 40:
		Gore.here.sound("sounds/kick.wav", eye + Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)), -10.0)
	var made := (Time.get_ticks_usec() - t) / 1000.0
	for i in 60:
		var a := Time.get_ticks_usec()
		await get_tree().process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - a) / 1000.0)
	print("40 sounds made in ms ", snappedf(made, 0.1), " worst frame after ms ", snappedf(worst, 0.1), " fps ", Engine.get_frames_per_second())
	get_tree().quit()
