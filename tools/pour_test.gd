extends "res://tools/gore_test.gd"
# Test: how blood runs out of a wound over time.
#   godot --path . res://tools/pour_test.tscn -- <output folder>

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
	var names := ["Male_Adult_01", "Female_Adult_01", "Male_Adult_06", "Female_Adult_05", "Business_Male_01"]
	var p := who("Male_Adult_01", Vector3(0, 0.12, 14.5), 0.0)
	freeze(p)
	await wait(0.2)
	await wait(1.5)
	print("fps before ", Engine.get_frames_per_second())
	var c := p.middle_of() + Vector3(0.05, 0.0, 0)
	var f := p.body.pose()[0].basis.z
	p.body.pierce(p.body.trace(c + f * 2.0, -f, 4.0)[0], 0.0125, 0.0215)
	var t := 0.0
	for at: float in [0.2, 0.9, 2.5, 6.0]:
		await wait(at - t)
		t = at
		cam.look_at_from_position(c + f * 2.1 + Vector3(0.9, 0.1, 0), c + Vector3(0, -0.35, 0))
		await snap("t%.1f" % at)
	cam.look_at_from_position(c + f * 0.8, c + Vector3(0, -0.12, 0))
	await snap("close")
	p.set_physics_process(true)
	p.die(c, -f * 40.0)
	await wait(5.0)
	var m := p.middle_of()
	cam.look_at_from_position(m + Vector3(1.0, 1.7, 1.2), m)
	await snap("dead")
	print("fps ", Engine.get_frames_per_second())
	get_tree().quit()
