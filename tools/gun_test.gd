extends "res://tools/gore_test.gd"
# Test: the pistol in the hands, and the silencer going on and off, moment by moment.
#   godot --path . res://tools/gun_test.tscn -- <output folder>

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(11)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	pl.camera.make_current()
	var gun: Weapon = pl.weapon
	await wait(1.5)
	await snap("rest")
	gun.select(Weapon.TASER)
	await wait(0.7)
	await snap("taser")
	gun.select(Weapon.PISTOL)
	await wait(0.7)
	for way in ["on", "off"]:
		gun.silencer()
		gun._screwing = 1.25
		for i in 10:
			gun._screwing = 1.25 * (1.0 - (i + 0.5) / 10.0)
			gun.set_process(false)
			gun._process(0.0)
			await snap("%s_%d" % [way, i])
		gun.set_process(true)
		gun._screwing = 0.01
		await wait(0.4)
		await snap(way + "_end")
		pl.aiming = true
		await wait(0.5)
		await snap(way + "_aim")
		pl.aiming = false
		await wait(0.4)
	get_tree().quit()
