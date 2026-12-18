extends Node
# Test: with the sniper scope up and the option on, the view leans onto the nearest person.
func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var pl = game.player
	var p: Npc = game.people.filter(func(q: Npc) -> bool: return q.visible and not q.home and not q.cleaner and not q.officer)[0]
	pl.weapon.select(Weapon.SNIPER)
	await get_tree().create_timer(1.0).timeout
	for on: bool in [false, true]:
		Settings.sniper_assist = on
		p.act_out("stand", 30.0)
		var chest: Vector3 = p.middle_of()
		for k in 16:                                   # somewhere with a clear view of them
			var from := chest + Vector3(14, 0.45, 0).rotated(Vector3.UP, k * TAU / 16)
			var ray := PhysicsRayQueryParameters3D.create(from, chest + Vector3(0, 0.48, 0), Ragdoll.WORLD)
			if pl.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				pl.global_position = from - Vector3(0, 1.55, 0)
				break
		await get_tree().physics_frame
		await get_tree().physics_frame
		pl.look_toward(chest + (chest - pl.global_position).cross(Vector3.UP).normalized() * 0.6)          # a little beside them
		pl.aiming = true
		var eye: Vector3 = pl.camera.global_position
		var before := rad_to_deg((-pl.camera.global_basis.z).angle_to(p.middle_of() - eye))
		await get_tree().create_timer(1.5).timeout
		var after := rad_to_deg((-pl.camera.global_basis.z).angle_to(p.middle_of() - eye))
		var head := rad_to_deg((-pl.camera.global_basis.z).angle_to(p.middle_of() + Vector3(0, 0.48, 0) - eye))
		print("assist ", on, " aim ", snappedf(pl.weapon.aim_amount(), 0.1), " off chest before ", snappedf(before, 0.1), " after ", snappedf(after, 0.1), " off head ", snappedf(head, 0.1))
		pl.aiming = false
		await get_tree().create_timer(0.5).timeout
	get_tree().quit()
