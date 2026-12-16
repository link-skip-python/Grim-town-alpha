extends "res://tools/gore_test.gd"
# Test: the blood has to come out of the wounds themselves, and bullets leave holes in a head.
#   godot --path . res://tools/wound_test.tscn -- <output folder>

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(9)
	Settings.use_preset(Settings.Level.FULL)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	pl.set_process_unhandled_input(false)
	game.hud.visible = false
	pl.weapon.visible = false
	add_child(cam)
	cam.fov = 40
	await wait(0.5)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var names := ["Male_Adult_01", "Female_Adult_01", "Male_Adult_06", "Female_Adult_05", "Business_Male_01", "Male_Adult_02"]
	var spots := ["head", "chest", "thigh_L", "neck", "forearm_R", "spine"]
	for i in 6:
		var p := who(names[i], Vector3(-4 + i * 1.6, 0.12, 9), PI)
		pl.global_position = Vector3(-4 + i * 1.6, 0.12, 12.5)
		pl.reset_physics_interpolation()
		p.rotation.y = PI            # facing me
		await wait(0.1)
		pl.weapon.ammo[0] = 12
		var bone := p.body.skeleton.find_bone(spots[i])
		for k in 2:
			pl.look_toward(p.body.pose()[bone] * Vector3(randf_range(-0.02, 0.02), 0.09 if i == 0 else 0.03 if i == 3 else -0.1 if i in [2, 4] else 0.02, 0))
			pl.weapon.shoot()
			await wait(0.18)
			if k == 0 or p.body.doll:
				var at := p.body.pose()[bone].origin
				cam.look_at_from_position(at + Vector3(0.7, 0.2, 1.1), at)
				cam.make_current()
				await snap("%d_%d" % [i, k])
				pl.camera.make_current()
		await wait(0.7)
		var pours: Array = p.body._pours.filter(func(x: Variant) -> bool: return is_instance_valid(x))
		print(spots[i], " ", state(p), " cut ", p.body.cut, " streams ", pours.size(), " farthest from the skin ", pours.map(func(x: Pour) -> String: return "%.3f" % _off(p, x)))
		var at := p.body.pose()[bone].origin
		cam.look_at_from_position(at + Vector3(0.6, 0.5, 0.9), at)
		cam.make_current()
		await snap("%d_later" % i)
		pl.camera.make_current()
	# limbs that come off
	var q := who("Male_Adult_13", Vector3(0, 0.12, 15), 0.0)
	await wait(0.1)
	q.blast(q.global_position + Vector3(0.9, 0.2, 0.6))
	for i in 4:
		var at := q.middle_of()
		cam.look_at_from_position(at + Vector3(1.6, 0.9, 1.6), at)
		cam.make_current()
		await snap("limb_%d" % i)
		await wait(0.25)
	print("torn ", q.body.cut, " streams ", q.body._pours.filter(func(x: Variant) -> bool: return is_instance_valid(x)).map(func(x: Pour) -> String: return "%.3f" % _off(q, x)))
	get_tree().quit()


## How far the start of a stream is from the nearest thing it could come out of.
func _off(p: Npc, pour: Pour) -> float:
	var now := p.body.pose()
	var best := INF
	for surface: Dictionary in p.body._shape().surfaces:
		var verts: PackedVector3Array = surface.arrays[Mesh.ARRAY_VERTEX]
		for v in range(0, verts.size(), 3):
			var at := Vector3.ZERO
			for k in 4:
				var b: int = surface.arrays[Mesh.ARRAY_BONES][v * 4 + k]
				var w: float = surface.arrays[Mesh.ARRAY_WEIGHTS][v * 4 + k]
				if w > 0.0:
					at += now[b] * (p.body.skeleton.get_bone_global_rest(b).affine_inverse() * verts[v]) * w
			best = minf(best, at.distance_to(pour.global_position))
	return best
