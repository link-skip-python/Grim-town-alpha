extends "res://tools/gore_test.gd"
# Test: every weapon as you see it: in the hands, aimed or in the middle of a swing, and the wheel.


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(6)
	Settings.police = false
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await wait(1.0)
	for i in Weapon.COUNT:
		pl.weapon.away = true
		pl.weapon.select(i)
		await wait(0.9)
		await snap("%02d" % i)
		if i in Melee.TIME:
			for k in 3:
				pl.weapon.melee._which = i
				pl.weapon.melee._met = true
				pl.weapon.melee._throws = false
				pl.weapon.melee._time = float(Melee.TIME[i]) * float([0.24, 0.45, 0.62][k])
				await get_tree().process_frame
				await snap("%02d_swing%d" % [i, k])
				pl.weapon.melee._time = -1.0
		elif i in [Weapon.SMG, Weapon.REVOLVER, Weapon.SNIPER, Weapon.MG, Weapon.PISTOL]:
			pl.aiming = true
			await wait(0.7)
			await snap("%02d_aim" % i)
			pl.aiming = false
			await wait(0.3)
	for i: int in Extras.LASERS:
		pl.weapon.away = true
		pl.weapon.select(i)
		await wait(0.7)
		pl.weapon._extras.change(true)
		pl.weapon._extras.change(false)
		pl.weapon.silenced = i in Weapon.TUBES
		await wait(0.3)
		await snap("x_%02d" % i)
		pl.aiming = true
		await wait(0.6)
		await snap("x_%02d_aim" % i)
		pl.aiming = false
	pl.weapon.melee._revs = 1.0
	await snap("15_on")
	game.wheel.show_up()
	game.wheel.point(Vector2(80, 30))
	await wait(0.4)
	await snap("wheel")
	print("all seen")
	get_tree().quit()
