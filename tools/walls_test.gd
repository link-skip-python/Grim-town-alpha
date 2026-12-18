extends Node
# Test: every café, grocery and pharmacy is built once, and the walls round the café stop you (rays from inside).
func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	for kind: String in ["Cafe", "Grocery", "Pharmacy"]:
		for r: Node3D in game.find_children("*", kind, true, false):
			print(kind, " at ", r.global_position.snapped(Vector3.ONE * 0.01), " yaw ", snappedf(rad_to_deg(r.global_rotation.y), 1), " wide ", r.wide, " deep ", r.deep, " parent ", r.get_parent().name)
	var cafe: Node3D = game.find_children("*", "Cafe", true, false)[0]
	var space: PhysicsDirectSpaceState3D = cafe.get_world_3d().direct_space_state
	for from: Vector2 in [Vector2(9.1, 6.6), Vector2(11.0, 6.6), Vector2(9.1, 3.5)]:
		for i in 16:
			var a := i * TAU / 16
			var o: Vector3 = cafe.global_transform * cafe.p(from.x, from.y, 1.0)
			var to: Vector3 = o + cafe.global_basis * Vector3(cos(a), 0, sin(a)) * 30.0
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, to, 1))
			var local: Vector3 = cafe.global_transform.affine_inverse() * (hit.position if hit else to)
			print("from %s dir %3d -> hits at (%.2f, %.2f) %s" % [from, roundi(rad_to_deg(a)), local.x, -local.z, (hit.collider.get_parent().name + "/" + hit.collider.name) if hit else "NOTHING"])
	get_tree().quit()
