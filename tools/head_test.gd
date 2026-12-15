extends "res://tools/gore_test.gd"
# Test: the inside of heads, close up.
#   godot --path . res://tools/head_test.tscn -- <output folder>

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
	for p: Npc in game.people:
		p.set_physics_process(false)
	var k := 0
	for shot: Array in [["Male_Adult_01", Vector3(0, 0.13, 0), 0.0, "brain"], ["Female_Adult_01", Vector3(0, 0.13, 0), 0.5, "brain"],
			["Male_Adult_07", Vector3(0.0, 0.025, 0.04), 0.0, "jaw"], ["Female_Adult_05", Vector3(0, 0.03, 0.06), 1.3, "jaw"],
			["Male_Adult_06", Vector3.ZERO, 0.6, "blast"], ["Female_Adult_03", Vector3.ZERO, -0.7, "blast"]]:
		var p := who(shot[0], Vector3(-5.0 + k * 2.0, 0.12, 14.5), 0.0)
		freeze(p)
		await wait(0.3)
		var f := p.body.pose()[0].basis.z
		var h: Transform3D = p.body.pose()[p.body.skeleton.find_bone("head")]
		var at := h * (shot[1] as Vector3)
		var from := f.rotated(Vector3.UP, shot[2])
		if shot[3] == "blast":
			at = h * Vector3(0, 0.09, 0)
			p.body.open_head(at + from * 2.0)
		else:
			p.body.pierce(p.body.trace(at + from * 2.0, -from, 4.0)[0], 0.013, 0.046)
		await wait(0.5)
		cam.look_at_from_position(at + from.rotated(Vector3.UP, 0.25) * 0.6 + Vector3(0, 0.04, 0), at)
		await snap("%d_in" % k)
		cam.look_at_from_position(at - from.rotated(Vector3.UP, 0.3) * 0.6 + Vector3(0, 0.1, 0), at)
		await snap("%d_out" % k)
		k += 1
	get_tree().quit()
