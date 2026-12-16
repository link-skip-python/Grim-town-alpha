extends "res://tools/gore_test.gd"
# Test: how blood runs out of wounds over time, and what a shot throws on a wall.

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(9)
	Settings.use_preset(Settings.Level.FULL)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	game.hud.visible = false
	pl.weapon.visible = false
	add_child(cam)
	cam.fov = 40
	cam.make_current()
	for p: Npc in game.people:
		p.set_physics_process(false)
		p.global_position = Vector3(30, 0.12, 30)
	await wait(1.5)
	var p := who("Male_Adult_01", Vector3(0, 0.12, 14.5), 0.0)
	freeze(p)
	var q := who("Female_Adult_01", Vector3(2.0, 0.12, 14.5), 0.0)
	freeze(q)
	var r := who("Male_Adult_06", Vector3(5.0, 0.12, 31.9), PI)
	freeze(r)
	await wait(0.4)
	var f := p.body.pose()[0].basis.z
	var neck := p.body.pose()[p.body.skeleton.find_bone("neck")].origin + Vector3(0.0, 0.03, 0)
	var c := q.middle_of()
	slowest = 0
	p._wound(p.body.trace(neck + f * 2.0, -f, 4.0)[0], -f)
	q._wound(q.body.trace(c + f * 2.0, -f, 4.0)[0], -f)
	var rf := r.body.pose()[0].basis.z
	var rc := r.middle_of() + Vector3(0, 0.25, 0)
	print("toward the wall ", -rf)
	r._wound(r.body.trace(rc + rf * 2.0, -rf, 4.0)[0], -rf)
	var t := 0.0
	for at: float in [0.06, 0.25, 0.9, 3.0, 8.0]:
		await wait(at - t)
		t = at
		cam.look_at_from_position(Vector3(1.0, 1.3, 14.5) + f * 3.2 + Vector3(0.6, 0, 0), Vector3(1.0, 0.95, 14.5))
		await snap("t%.2f" % at)
		if at in [0.25, 3.0]:
			cam.look_at_from_position(neck + f * 0.7 + Vector3(0.45, 0.05, 0), neck + Vector3(0, -0.1, 0))
			await snap("neck%.2f" % at)
	cam.look_at_from_position(Vector3(1.0, 1.5, 14.5) + f * 1.9, Vector3(1.0, 0.1, 14.5) + f * 0.2)
	await snap("ground")
	cam.look_at_from_position(r.global_position + rf * 2.0 + Vector3(1.2, 1.5, 0), r.global_position + Vector3(0.2, 1.3, 0) - rf)
	await snap("wall")
	print("slowest frame ", slowest, " fps ", Engine.get_frames_per_second())
	p.set_physics_process(true)
	p.die(neck, -f * 40.0)
	await wait(12.0)
	var m := p.middle_of()
	cam.look_at_from_position(m + Vector3(1.2, 1.9, 1.4), m)
	await snap("dead")
	print("fps ", Engine.get_frames_per_second())
	get_tree().quit()
