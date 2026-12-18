extends "res://tools/gore_test.gd"
# Test: a bang near somebody: do they duck and look, then run? Later: do they walk about shaken?
#   godot --path . res://tools/startle_test.tscn -- <output folder>


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(5)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	game.hud.visible = false
	pl.weapon.visible = false
	add_child(cam)
	cam.fov = 50
	cam.make_current()
	await wait(1.0)
	var who: Npc = null
	for p: Npc in game.people:
		if p.home == null and p.state == Npc.State.WALK and p.global_position.length() < 16.0:
			who = p
			break
	if who == null:
		who = game.people.filter(func(p: Npc) -> bool: return p.home == null)[0]
	print("who ", who.person_name, " at ", who.global_position)
	var bang := who.global_position + Vector3(9, 1.5, 3)
	for i in 14:
		var side := who.global_basis.x
		cam.look_at_from_position(who.global_position + side * 3.4 + Vector3(0, 1.4, 0) + who.global_basis.z * 1.2, who.global_position + Vector3(0, 1.0, 0))
		if i == 1:
			who.hear(bang)
		await wait(0.18)
		await snap("s%02d" % i)
		print(i, " ", who._anim.assigned_animation, " state ", who.state, " startle ", snappedf(who._startle, 0.01))
	await wait(14.0)
	who.mind.fear = 0.6
	who._stroll()
	await wait(1.0)
	for i in 4:
		cam.look_at_from_position(who.global_position + who.global_basis.x * 3.4 + Vector3(0, 1.4, 0), who.global_position + Vector3(0, 1.0, 0))
		await wait(0.3)
		await snap("w%d" % i)
		print("later ", who._anim.assigned_animation, " ", who.state)
	print("done")
	get_tree().quit()
