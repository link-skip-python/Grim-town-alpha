extends Node
# Test: which kind of script costs the most per frame: switch each off for a moment and see how much faster it gets.
func _ready() -> void:
	Settings.police = false
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	var kinds := {}
	for n: Node in game.find_children("*", "", true, false) + [Gore.here, Settings]:
		if n and n.is_processing():
			var sc: Script = n.get_script()
			var k: String = sc.resource_path.get_file() if sc else n.get_class()
			kinds.get_or_add(k, []).append(n)
	var base := await _cost()
	print("all on: process ms ", snappedf(base, 0.1), " kinds ", kinds.size())
	var saved := []
	for k: String in kinds:
		for n in kinds[k]:
			if is_instance_valid(n):
				n.set_process(false)
		var c := await _cost()
		for n in kinds[k]:
			if is_instance_valid(n):
				n.set_process(true)
		saved.append([base - c, k, kinds[k].size()])
	saved.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for s: Array in saved.slice(0, 12):
		print("  ", s[1], " x", s[2], ": ", snappedf(s[0], 0.1), " ms")
	get_tree().quit()


func _cost() -> float:
	await get_tree().create_timer(0.6).timeout
	var total := 0.0
	for i in 10:
		await get_tree().process_frame
		total += Performance.get_monitor(Performance.TIME_PROCESS)
	return total / 10.0 * 1000.0
