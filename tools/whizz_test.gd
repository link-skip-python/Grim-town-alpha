extends Node
# Test: a police bullet that just misses you cracks and whizzes by your ear; one far off does not.
func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	var cops: Array = game.police.cops
	print("cops ", cops.size())
	var cop: Officer = cops[0]
	var ear: Vector3 = game.player.camera.global_position
	var fwd: Vector3 = -game.player.camera.global_basis.z
	var side: Vector3 = game.player.camera.global_basis.x
	cop.global_position = ear + fwd * 25.0 - Vector3(0, 1.5, 0)
	await get_tree().physics_frame
	for miss: float in [0.5, 1.5, 3.5, 8.0]:
		var from := cop.muzzle()
		var end: Vector3 = ear + side * miss + (ear - from).normalized() * 30.0
		var before := _count()
		cop._fires(end, Vector3.ZERO)
		var made := _count()
		print("miss ", miss, " m: crack ", made.x - before.x, " whizz ", made.y - before.y, " ", Gore.here.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer3D).map(func(n: Node) -> String: return n.stream.resource_path.get_file() + "@" + str(snappedf(n.global_position.distance_to(ear), 0.1))))
		await get_tree().create_timer(0.5).timeout
	get_tree().quit()


func _count() -> Vector2i:
	var c := Vector2i.ZERO
	for n: Node in Gore.here.get_children():
		if n is AudioStreamPlayer3D and n.stream:
			c.x += int("crack" in n.stream.resource_path)
			c.y += int("whizz" in n.stream.resource_path)
	return c
