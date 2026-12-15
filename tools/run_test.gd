extends "res://tools/gore_test.gd"
# Test: blood from somebody who runs.
#   godot --path . res://tools/run_test.tscn -- <output folder>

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
	await wait(1.0)
	var p := who("Male_Adult_01", Vector3(0, 0.12, 12.0), 0.0)
	await wait(0.2)
	var c := p.middle_of() + Vector3(0.05, 0.1, 0)
	var f := p.body.pose()[0].basis.z
	p.shot(p.body.trace(c + f * 2.0, -f, 4.0)[0], -f)
	await wait(0.4)
	p._run_away()
	p._timer = 20.0
	for i in 6:
		await wait(0.55)
		var m := p.middle_of()
		var side := p.velocity.normalized().cross(Vector3.UP)
		cam.look_at_from_position(m + side * 3.4 - p.velocity.normalized() * 1.5 + Vector3.UP * 0.6, m - Vector3.UP * 0.3 - p.velocity.normalized() * 0.5)
		await snap("r%d" % i)
	get_tree().quit()
