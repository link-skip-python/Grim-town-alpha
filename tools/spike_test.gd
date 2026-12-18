extends Node
# Test: how long the slowest frames take after shots in a busy town (CPU side; headless has no drawing).
#   godot --headless --path . res://tools/spike_test.tscn -- <output folder>

var game: Node3D
var _last := 0
var _worst := 0
var _frames: Array[int] = []


func _ready() -> void:
	seed(3)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var pl: Player = game.player
	print("FRAMECHECK_START")
	await get_tree().create_timer(3.0).timeout
	_last = Time.get_ticks_usec()
	_frames.clear()
	await get_tree().create_timer(2.0).timeout
	print("calm: worst %.1f ms, mean %.1f" % [_frames.max() / 1000.0, _mean()])
	pl.weapon.away = false
	pl.weapon.select(Weapon.PISTOL)
	await get_tree().create_timer(1.0).timeout
	for shot in 6:
		_frames.clear()
		pl.weapon.trigger = true
		pl.weapon.shoot()
		pl.weapon.trigger = false
		await get_tree().create_timer(1.5).timeout
		print("shot %d: worst %.1f ms, mean %.1f, over 33 ms: %d" % [shot, _frames.max() / 1000.0, _mean(), _frames.filter(func(f: int) -> bool: return f > 33000).size()])
	get_tree().quit()


func _mean() -> float:
	var sum := 0
	for f in _frames:
		sum += f
	return sum / 1000.0 / maxf(1.0, _frames.size())


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _last:
		_frames.append(now - _last)
	_last = now
