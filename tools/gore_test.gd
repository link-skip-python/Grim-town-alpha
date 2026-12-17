extends Node
# Test: plays with every weapon using real input, photographs what happens and checks the results.
#   godot --path . res://tools/gore_test.tscn -- <output folder>

var out: String
var game: Node3D
var cam := Camera3D.new()
var pl: Player
var slowest := 0
var _last := 0


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(4)
	Settings.use_preset(Settings.Level.FULL)
	Settings.police = false
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	add_child(cam)
	cam.fov = 45
	await wait(1.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	var asked := 0
	var got := 0
	for p: Npc in game.people:
		for bone: String in ["head", "chest", "thigh_L", "forearm_R"]:
			var at := p.body.pose()[p.body.skeleton.find_bone(bone)] * Vector3(0, 0.08 if bone == "head" else -0.08, 0)
			var eye := at + Vector3(0.5, 0.2, 1.0).normalized() * 6.0
			asked += 1
			for pair: Array in pl.weapon._people_along(eye, (at - eye).normalized(), 20.0):
				if pair[0] == p and pair[1].any(func(h: Dictionary) -> bool: return h.group == Body.GROUPS[bone]):
					got += 1
	print("aimed at ", asked, " body parts, hit the right one ", got, " times")
	# 1. pistol: through the chest
	var a := who("Male_Adult_01", Vector3(0, 0.12, 9.0), 0.0)
	await wait(0.3)
	await aim_at(a, "chest")
	slowest = 0
	click()
	await get_tree().process_frame
	await get_tree().process_frame
	print("voices right after the shot ", Npc._voices, " ", a._voice.playing)
	print("slowest frame at the first shot: ", slowest, " ms")
	await snap("01_fire")
	freeze(a)
	await wait(0.4)
	print("chest shot: health ", a.health, " state ", state(a), " wounds ", a.body._wound_a.size(), " voices ", Npc._voices)
	look(a, 1.0, 1.25, 0.35)
	await snap("02_hole_front")
	look(a, -1.0, 1.25, 0.35)
	await snap("03_hole_back")
	a.set_physics_process(true)

	# 2. pistol: the head
	var b := who("Female_Adult_01", Vector3(0.0, 0.12, 8.6), 0.4)
	pl.camera.make_current()
	await wait(0.2)
	await aim_at(b, "head")
	mouse(MOUSE_BUTTON_RIGHT, true)
	await wait(0.4)
	await aim_at(b, "head")
	await snap("04_aim")
	click()
	await wait(0.09)
	look(b, 1.6, 1.5, 1.6)
	await snap("05_head_at_once")
	mouse(MOUSE_BUTTON_RIGHT, false)
	await wait(2.5)
	print("head shot: state ", state(b), " wounds ", b.body._wound_a.size(), " pieces ", Gore.here._pieces.size())
	var head: Transform3D = b.body.pose()[b.body.skeleton.find_bone("head")]
	if not b.body._wound_b.is_empty():
		var w := b.body._wound_b[0]
		var wound := head * (Vector3(w.x, w.y, w.z) - b.body.rest_of("head"))
		cam.look_at_from_position(wound + ((wound - head * Vector3(0, 0.1, 0)).normalized() + Vector3(0, 0.6, 0)).normalized() * 0.55, wound)
		cam.make_current()
		await snap("06_head_close")
	cam.look_at_from_position(head.origin + Vector3(1.6, 1.7, 1.2), head.origin + Vector3(0, 0, -0.5))
	await snap("07_head_wide")

	# 3. taser
	var c := who("Business_Male_01", Vector3(1.5, 0.12, 8.0), 0.2)
	pl.camera.make_current()
	key(KEY_2)
	pl.weapon.visible = true
	await wait(0.6)
	await snap("08_taser_held")
	await aim_at(c, "chest")
	click()
	await wait(0.35)
	await snap("09_taser_wires")
	await wait(0.6)
	print("tased: state ", state(c), " health ", c.health)
	look(c, 2.2, 1.5, 1.0)
	await snap("10_tased")
	while c.state == Npc.State.STUNNED:
		await get_tree().process_frame
	for i in 5:
		look(c, 2.6, 1.3, 1.4)
		await snap("11_getup_%d" % i)
		await wait(0.75)
	print("after getting up: state ", state(c), " health ", c.health, " doll ", c.body.doll)

	# 4. the launcher, at a small crowd
	var crowd: Array[Npc] = []
	for i in 5:
		crowd.append(who(["Male_Adult_02", "Female_Adult_05", "Male_Adult_06", "Business_Female_02", "Male_Adult_13"][i], Vector3(-2.2 + i * 1.1, 0.12, 14.6 + (i % 2) * 0.9), 0.0))
	pl.camera.make_current()
	key(KEY_3)
	pl.weapon.visible = true
	await wait(0.6)
	pl.global_position = Vector3(0, 0.12, 22.5)
	pl.reset_physics_interpolation()
	await wait(0.1)
	for i in 5:         # they have been running from the noise
		who(crowd[i].info.name, Vector3(-2.2 + i * 1.1, 0.12, 14.6 + (i % 2) * 0.9), 0.0)
	pl.look_toward(Vector3(0, 0.1, 15))
	await snap("12_rpg_held")
	slowest = 0
	click()
	await wait(0.6)
	print("slowest frame around the explosion: ", slowest, " ms")
	await snap("13_rocket")
	print("rocket: weapon ", pl.weapon.current, " ammo ", pl.weapon.ammo, " flying ", game.find_children("*", "Rocket", false, false).size(), " mouse ", Input.mouse_mode, " ", game.get_children().filter(func(c): return c is Rocket).map(func(c): return c.global_position))
	await wait(0.22)
	await snap("14_boom")
	await wait(0.25)
	await snap("15_boom")
	pl.weapon.visible = false
	cam.look_at_from_position(Vector3(4.5, 2.6, 20.0), Vector3(0, 0.5, 15))
	cam.make_current()
	await snap("16_flying")
	await wait(4.0)
	await snap("17_after")
	for p in crowd:
		print(p.info.name, " ", state(p), " lost ", p.body.cut, " open ", p.body._torso_open)
	var n := 0
	for p in crowd:
		if p.body._torso_open and n < 3:
			n += 1
			var t: Array[Transform3D] = p.body.pose()
			var w := p.body._wound_a[p.body._wound_a.size() - 2]
			var bone := p.body.skeleton.find_bone("chest")
			var at := t[bone] * (Vector3(w.x, w.y, w.z) - p.body.rest_of("chest"))
			cam.look_at_from_position(at + (t[bone].basis.z * 0.45 + Vector3(0.1, 0.5, 0.15)).normalized() * 0.75, at)
			await snap("18_open_%d" % n)
	n = 0
	for piece in Gore.here._pieces:
		if is_instance_valid(piece) and piece.mass > 1.0 and n < 8 and piece.find_children("*", "MeshInstance3D", false, false):
			n += 1
			cam.look_at_from_position(piece.global_position + Vector3(0.55, 0.65, 0.55), piece.global_position)
			await snap("19_piece_%d" % n)
			var v: MeshInstance3D = piece.find_children("*", "MeshInstance3D", false, false)[0]
			print("piece ", n, " ", v.mesh.get_aabb().size, " keep ", v.get_surface_override_material(0).get_shader_parameter("keep"), " cuts ", v.get_surface_override_material(0).get_shader_parameter("cuts"))
	n = 0
	for p in crowd:
		for limb: int in p.body.cut:
			if n < 4:
				n += 1
				var bone := p.body.skeleton.find_bone(p.body.cut[limb])
				var t: Transform3D = p.body.pose()[bone]
				var down: Vector3 = t.basis.y * (1.0 if limb == 0 else -1.0)
				cam.look_at_from_position(t.origin + down * 0.8 + Vector3(0.15, 0.35, 0.15), t.origin + down * 0.15)
				await snap("20_stump_%d" % n)
	print("fps ", Engine.get_frames_per_second(), " process ", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, " physics ", Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	b.renew()
	await wait(0.5)
	print("newcomer: state ", state(b), " health ", b.health, " wounds ", b.body._wound_a.size())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().quit()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	slowest = maxi(slowest, now - _last)
	_last = now


func state(p: Npc) -> String:
	return Npc.State.keys()[p.state]


var _stand_in := {}

func who(avatar: String, at: Vector3, yaw: float) -> Npc:
	var found: Npc = _stand_in.get(avatar)
	for p: Npc in game.people:
		if found == null and p.info.name == avatar and not p.pooled:
			found = p
	if found == null:                    # not in town today: somebody like them
		for p: Npc in game.people:
			if found == null and not p.pooled and not p.officer and not p.cleaner and not p.home and p.state < Npc.State.STUNNED and p.info.sex == Person.info_of(avatar).sex and not p in _stand_in.values():
				found = p
	if found == null:
		return null
	_stand_in[avatar] = found
	if found.partner:
		found.end_chat()
	found.global_position = at
	found.rotation.y = yaw + PI
	found.state = Npc.State.IDLE
	found._timer = 60.0
	found.velocity = Vector3.ZERO
	found._face = Vector3.ZERO
	found._anim.play("idle", 0.0)
	found.reset_physics_interpolation()
	return found


func freeze(p: Npc) -> void:
	p.set_physics_process(false)
	p._anim.play("idle", 0.0)


func aim_at(p: Npc, bone: String) -> void:
	var up: float = {"head": 0.09, "neck": 0.05}.get(bone, 0.0)
	pl.weapon.visible = true
	pl.look_toward(p.body.pose()[p.body.skeleton.find_bone(bone)].origin + Vector3(0, up, 0))
	await get_tree().process_frame


func look(p: Npc, front: float, height: float, side: float) -> void:
	cam.make_current()
	game.hud.visible = false
	pl.weapon.visible = false
	var f := p.body.pose()[p.body.skeleton.find_bone("pelvis")].basis.z
	f.y = 0
	f = f.normalized()
	var m := p.middle_of()
	cam.look_at_from_position(m + f * front + f.cross(Vector3.UP) * side + Vector3(0, height - 1.1, 0), m + Vector3(0, 0.05 if p.body.doll == null else -0.1, 0))


func click() -> void:
	mouse(MOUSE_BUTTON_LEFT, true)
	mouse(MOUSE_BUTTON_LEFT, false)


func mouse(button: MouseButton, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = Vector2(800, 450)
	Input.parse_input_event(e)


func key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func snap(n: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + "/" + n + ".jpg", 0.9)
