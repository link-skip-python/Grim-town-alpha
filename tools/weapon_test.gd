extends "res://tools/gore_test.gd"
# Test: every weapon at the hip, aimed and reloading; what shotgun, rifle and fire do to people.
#   godot --path . res://tools/weapon_test.tscn -- <output folder> [guns|hurt|fire]


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	var part := OS.get_environment("PART") if OS.has_environment("PART") else "guns hurt fire"
	seed(7)
	Settings.use_preset(Settings.Level.FULL)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	pl.set_process_unhandled_input(false)
	add_child(cam)
	cam.fov = 45
	await wait(0.5)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if "guns" in part:
		await _guns_()
	if "hurt" in part:
		await _hurt()
	if "fire" in part:
		await _fire()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().quit()


func _take(which: int) -> void:
	pl.weapon.select(which)
	await wait(0.6)


func _guns_() -> void:
	var gun := pl.weapon
	pl.look_toward(Vector3(0, 1.4, 0))
	for which in Weapon.COUNT:
		await _take(which)
		await snap("a%d_hip" % which)
		pl.aiming = true
		await wait(0.5)
		await snap("a%d_aim" % which)
		pl.aiming = false
		await wait(0.4)
		gun.shoot()
		await get_tree().process_frame
		await snap("a%d_shot" % which)
		await wait(0.3)
		await snap("a%d_after" % which)
		await wait(0.6)
	await _take(Weapon.SHOTGUN)
	gun.ammo[Weapon.SHOTGUN] = 4
	gun.reload()
	await wait(0.28)
	await snap("b_shells")
	await wait(1.2)
	print("shells ", gun.ammo[Weapon.SHOTGUN])
	await _take(Weapon.RIFLE)
	gun.ammo[Weapon.RIFLE] = 0
	gun.reload()
	for i in 4:
		await wait(0.45)
		await snap("b_rifle_%d" % i)
	await wait(0.8)
	print("rifle ", gun.ammo[Weapon.RIFLE])
	await _take(Weapon.PISTOL)
	gun.silencer()
	for i in 3:
		await wait(0.35)
		await snap("b_screw_%d" % i)
	await wait(0.5)
	await snap("b_silenced")
	print("silenced ", gun.silenced, " heard at ", gun.loudness())
	gun.shoot()
	await snap("b_silenced_shot")
	gun.silencer()
	await wait(1.4)
	print("silenced ", gun.silenced)
	# a long burst
	await _take(Weapon.RIFLE)
	var before := pl._pitch
	gun.trigger = true
	await wait(1.5)
	gun.trigger = false
	print("burst: ", 30 - gun.ammo[Weapon.RIFLE], " shots, climbed ", rad_to_deg(pl._pitch - before), " degrees")
	await snap("c_burst")


func _hurt() -> void:
	var names := ["Male_Adult_01", "Female_Adult_01", "Male_Adult_02", "Female_Adult_05", "Male_Adult_06", "Business_Male_01"]
	pl.global_position = Vector3(0, 0.12, 12)
	for i in 6:
		var p := who(names[i], Vector3(0, 0.12, 12 - [1.9, 1.9, 2.2, 2.2, 9.0, 2.4][i]), PI)
		pl.camera.make_current()
		pl.weapon.visible = true
		await _take(Weapon.SHOTGUN if i < 5 else Weapon.RIFLE)
		pl.global_position = Vector3(0, 0.12, 12)
		pl.reset_physics_interpolation()
		p = who(names[i], Vector3(0, 0.12, 12 - [1.9, 1.9, 2.2, 2.2, 9.0, 2.4][i]), PI)
		await wait(0.05)
		await aim_at(p, ["spine", "spine", "head", "thigh_L", "chest", "head"][i])
		pl.weapon.ammo[pl.weapon.current] = 6
		slowest = 0
		pl.weapon.shoot()
		await get_tree().process_frame
		await get_tree().process_frame
		print(i, " ", ["belly", "belly", "head", "leg", "chest 9 m", "rifle head"][i], ": slowest frame ", slowest, " ms, health ", p.health, " ", state(p), " wounded ", p.wounded, " cut ", p.body.cut, " waist ", p.body.waist != Vector4.ZERO, " open ", p.body._torso_open)
		await snap("d%d_now" % i)
		await wait(0.3)
		pl.weapon.visible = false
		look(p, 1.6, 1.3, 1.6)
		await snap("d%d_a" % i)
		await wait(1.6)
		look(p, 1.2, 1.5, 1.2)
		await snap("d%d_b" % i)
		print("   later: ", p.health, " ", state(p))
		who(names[i], Vector3(30 + i, 0.12, 30), 0) if p.state != Npc.State.DEAD and p.state != Npc.State.STUNNED else null


func _fire() -> void:
	pl.global_position = Vector3(0, 0.12, 14)
	pl.reset_physics_interpolation()
	pl.camera.make_current()
	pl.weapon.visible = true
	await _take(Weapon.FLAMER)
	pl.look_toward(Vector3(0, 1.1, 4))
	pl.weapon.trigger = true
	await wait(0.7)
	await snap("e_stream")
	pl.weapon.trigger = false
	await wait(0.5)
	await snap("e_ground")
	var names := ["Male_Adult_07", "Female_Adult_07", "Male_Adult_12", "Female_Adult_08", "Male_Adult_13", "Business_Female_02"]
	var all: Array[Npc] = []
	for i in names.size():
		all.append(who(names[i], Vector3(-2.2 + i * 0.9, 0.12, 9.5), PI))
	pl.weapon.trigger = true
	for i in 20:
		pl.look_toward(Vector3(-2.6 + i * 0.28, 1.2, 9.5))
		await wait(0.05)
	pl.weapon.trigger = false
	print("burning: ", all.filter(func(p: Npc) -> bool: return p.alight).size(), " of ", all.size(), " fuel ", pl.weapon.ammo[Weapon.FLAMER])
	slowest = 0
	pl.weapon.visible = false
	for t in 9:
		var p := all[t % 3]
		look(p, 2.0, 1.4, 1.9)
		await snap("f%d" % t)
		look(all[3 + t % 3], 1.6, 1.4, 1.4)
		await snap("f%d_b" % t)
		print(t, " ", all.map(func(q: Npc) -> String: return "%s %d%s%s" % [state(q), q.health, " fire" if q.alight else "", " rolling" if q._rolling > 0.0 else ""]), " helpers ", game.people.filter(func(q: Npc) -> bool: return q._helping != null).size(), " fps ", Engine.get_frames_per_second())
		await wait(1.6)
	await wait(6.0)
	for i in 6:
		look(all[i], 1.2, 1.2, 1.2)
		await snap("g%d" % i)
	print("in the end ", all.map(func(q: Npc) -> String: return "%s %d%s char %.2f" % [state(q), q.health, " fire" if q.alight else "", q.body._char]), " patches ", Flames._patches.size(), " lights ", Flames._lit, " voices ", Flames._heard, " slowest ", slowest)
