extends "res://tools/gore_test.gd"
# Test: the hints come one after the other, once, and the weapon of last time is there. Nothing is saved.


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	Settings.keep_file = true
	Settings.police = false
	Settings.hints = true
	Settings.hints_seen = ""
	Settings.weapon = Weapon.SHOTGUN
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	pl.weapon.put_away(true)
	await wait(1.0)
	game._as_last_time()
	var hints: Hints = game.hud.find_children("*", "Hints", true, false)[0]
	await wait(3.0)
	await snap("walk")
	print("first: ", hints._text.text, " | weapon ", Weapon.NAMES[pl.weapon.current], " away ", pl.weapon.away)
	pl.weapon.put_away(false)
	pl.weapon.ammo[pl.weapon.current] = 1
	hints._walked = 200.0
	hints._time = 100.0
	var last := ""
	for i in 60:
		hints._left = minf(hints._left, 0.3)
		hints._rest = minf(hints._rest, 0.1)
		await wait(0.2)
		if hints._text.text != last:
			last = hints._text.text
			print("hint: ", last)
			if "aim" in last:
				await snap("aim")
	print("seen: ", Settings.hints_seen)
	get_tree().quit()
