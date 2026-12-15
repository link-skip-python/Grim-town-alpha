extends "res://tools/gore_test.gd"
# Test: wounds close up, on people who stand still.
#   godot --path . res://tools/studio.tscn -- <output folder>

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
	for i in names.size():
		var p := who(names[i], Vector3(-4.0 + i * 2.0, 0.12, 14.5), 0.0)
		freeze(p)
		p.scream()
		print("scream ", p._voice.playing, " ", p._voice.stream.resource_path, " ", Npc._voices)
		await wait(0.3)
		var c := p.middle_of() + Vector3(0.03, 0.05, 0)
		var f := p.body.pose()[0].basis.z
		match i:
			0:
				var from := c + f * 2.0
				p.body.pierce(p.body.trace(from, -f, 4.0)[0], 0.0125, 0.0215)
				cam.look_at_from_position(c - f * 0.75, c)
				await snap("1_through_back")
				cam.look_at_from_position(c + f * 0.75, c)
				await snap("1_through_front")
			1, 2:
				var h: Transform3D = p.body.pose()[p.body.skeleton.find_bone("head")]
				var at := h * Vector3(0.0, 0.125, 0.0)
				p.body.pierce(p.body.trace(at + f * 2.0, -f, 4.0)[0], 0.013, 0.046)
				cam.look_at_from_position(at - f * 0.6 + Vector3(0.2, 0.15, 0), at)
				await snap("%d_head_back" % (i + 1))
				cam.look_at_from_position(at + f * 0.7, at)
				await snap("%d_head_front" % (i + 1))
			3, 4:
				p.body.open_torso(c + f * 2.0)
				cam.look_at_from_position(c + f * 1.1 + Vector3(0.15, 0.1, 0), c + Vector3(0, -0.12, 0))
				await snap("%d_torso" % (i + 1))
				var piece := p.body.sever(["", "", "", "neck", "shin_R"][i], Vector3.ZERO)
				piece.freeze = true
				piece.global_position += f * 0.5 + Vector3(0, 0.3, 0)
				cam.look_at_from_position(piece.global_position + f * 1.0 + Vector3(0.3, 0.3, 0), piece.global_position)
				await snap("%d_limb" % (i + 1))
	Gore.here.stain(Vector3(0.3, 0.12, 17.5), Vector3.UP, 1.4, "pool")
	for i in 5:
		Gore.here.stain(Vector3(-1.2 + i * 0.5, 0.12, 18.4 + (i % 2) * 0.3), Vector3.UP, 0.5)
	cam.look_at_from_position(Vector3(0.2, 1.5, 20.6), Vector3(0.2, 0.2, 17.2))
	await wait(0.3)
	await snap("7_puddle")
	cam.look_at_from_position(Vector3(0.6, 0.75, 19.0), Vector3(0.3, 0.12, 17.4))
	await snap("8_puddle_close")
	# everything off one limp body
	var p := who("Male_Adult_02", Vector3(0, 0.12, 14.5), 0.0)
	p._fall(p.middle_of(), Vector3.ZERO)
	var k := 0
	for bone: String in ["neck", "upper_arm_L", "forearm_R", "thigh_L", "shin_R"]:
		var piece := p.body.sever(bone, Vector3.ZERO)
		var view: MeshInstance3D = piece.find_children("*", "MeshInstance3D", false, false)[0]
		piece.freeze = true
		piece.global_position = Vector3(-1.6 + k * 0.8, 1.2, 17.0)
		piece.reset_physics_interpolation()
		print(bone, " ", view.mesh.get_aabb(), " surfaces ", view.mesh.get_surface_count())
		k += 1
	cam.look_at_from_position(Vector3(0, 1.8, 21.5), Vector3(0, 1.1, 17))
	await snap("6_all")
	get_tree().quit()
