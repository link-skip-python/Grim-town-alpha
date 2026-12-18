extends Node
# Test: people walking about and you walking make footsteps by floor and shoe; how many play at once.
var kinds := {}
var most := 0

func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	Gore.here.child_entered_tree.connect(func(n: Node) -> void:
		if n is AudioStreamPlayer3D:
			n.ready.connect(func() -> void:
				if n.stream and "steps/" in n.stream.resource_path:
					var k: String = n.stream.resource_path.get_file().get_slice("_", 0)
					kinds[k] = kinds.get(k, 0) + 1))
	var pl: Player = game.player
	var t := 0.0
	var start := pl.global_position
	while t < 15.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		most = maxi(most, Gore.here._stepping)
	print("footsteps by floor ", kinds, " most at once ", most)
	var before: int = kinds.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
	for i in 20:                                  # you walk 10 m
		pl.global_position = start + Vector3(0.5 * i, 0, 0)
		Gore.here.walk(pl, 0.0)
		await get_tree().physics_frame
	var after: int = kinds.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
	print("your steps over 10 m ", after - before, " shoe ", Gore.here._walkers[pl.get_instance_id()].get("shoe"))
	var stuff := {}
	for n: Node in game.find_children("*", "CollisionObject3D", true, false):
		var k := Weapon.stuff_of(n)
		stuff[k] = stuff.get(k, 0) + 1
	print("what bullets hit, by sound ", stuff)
	get_tree().quit()
