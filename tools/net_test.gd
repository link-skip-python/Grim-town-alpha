extends Node
# Test: several copies of the game on one PC play together, through the real menus. Run by net_test.py:
#   godot --path . res://tools/net_test.tscn -- <output folder> <host|ann|bob> <number of players> <death rule>

var out: String
var role: String
var count: int
var start: Node
var game: Node3D
var pl: Player
var t0 := 0.0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	role = args[1]
	count = int(args[2])
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.fullscreen = false
	Settings.volume = 0.0
	Settings.apply()
	Settings.use_preset(Settings.Level.REDUCED if role == "bob" else Settings.Level.FULL)
	get_window().size = Vector2i(960, 540)
	get_window().position = Vector2i({"host": 0, "ann": 970, "bob": 0}[role], 40 if role != "bob" else 600)
	Settings.player_name = {"host": "Harriet", "ann": "Ann", "bob": "Bob\nevil name that is far too long"}[role]
	Settings.head = {"host": "Male_Adult_05", "ann": "Female_Adult_02", "bob": "Male_Adult_14"}[role]
	Settings.clothes = {"host": "Police_Male_05", "ann": "Medical_Female_02", "bob": "Gardener_Male_01"}[role]
	Net.said.connect(func(who: String, text: String) -> void: print("chat  ", who, ": ", text))
	Net.refused.connect(func(why: String) -> void: print("refused: ", why))
	Net.ended.connect(func(m: String) -> void: print("ended: ", m))
	start = load("res://start.tscn").instantiate()
	add_child(start)
	await start.main_menu()
	var lobby: Lobby = start._lobby
	lobby.open()
	await wait(0.7)
	await snap("01_looks")
	if role == "host":
		lobby._rules()
		Net.rules.people = 20
		Net.rules.map = OS.get_environment("TOWN_MAP") if OS.has_environment("TOWN_MAP") else "town"
		Net.rules.death = "respawn" if args[3] in ["guns", "police"] else args[3]
		await wait(0.2)
		await snap("02_rules")
		var web := OS.has_environment("NET_WEB")           # through Cloudflare, by join code
		print("hosting ", Net.host(lobby.looks(), "abc", web))
		lobby._lobby()
		if web:
			while Net.tunnel.code == "":
				await wait(0.1)
			FileAccess.open(out + "/code.txt", FileAccess.WRITE).store_string(Net.tunnel.code)
		while Net.players.size() < count:
			await wait(0.1)
		await wait(0.7)
		await snap("03_lobby")
		Net.start()
	else:
		lobby._games()
		while Net.games.is_empty():
			await wait(0.1)
		await wait(0.5)
		print("found ", Net.games.values())
		await snap("02_list")
		var address: String = Net.games.values()[0].address
		if OS.has_environment("NET_WEB"):
			while FileAccess.get_file_as_string(out + "/code.txt") == "":
				await wait(0.2)
			address = FileAccess.get_file_as_string(out + "/code.txt")
		print("joining ", address)
		if role == "ann":
			lobby._knock(address, "wrong")
			await Net.refused
			await wait(0.3)
			await snap("03_refused")
		lobby._knock(address, "abc")
	await Net.go
	t0 = Time.get_ticks_msec() / 1000.0
	game = start.game
	pl = game.player
	pl.set_process_unhandled_input(false)        # real clicks on these windows do nothing
	print("playing as ", Net.me, " with ", Net.players)
	await call("_play_" + args[3])
	get_tree().quit()


func _play_respawn() -> void:
	var f: Dictionary = {}
	for id: int in Net.players:
		f[Net.players[id].seat] = game.friends[id]
	await at(2.0)
	await snap("04_together")
	dump("walking")
	if role == "ann":            # a light switch for everybody
		var light := Thing.all[0]
		put(light.global_position * Vector3(1, 0, 1) + Vector3(0, 0.12, 1), 0.0)
		await wait(0.4)
		Net.use_thing(0)
	await at(3.0)
	print("thing 0 is ", Thing.all[0].on, " (it starts as true)")
	if role == "ann":
		await stand_at(game.people[0], 2.5)
		pl.look_toward(game.people[0].middle_of())
		pl.weapon.shoot()
	await at(3.8)
	if role == "ann":
		for i in 2:
			pl.look_toward(game.people[0].middle_of())
			pl.weapon.shoot()
			await wait(0.3)
		await snap("05_shot")
	await at(9.0)
	dump("shot")
	if role == "ann":
		await stand_at(game.people[5], 6.0)
		pl.weapon.select(Weapon.RPG)
		await wait(0.6)
		pl.look_toward(game.people[5].global_position + Vector3(0, 0.4, 0))
		pl.weapon.shoot()
		await wait(0.9)
		await snap("06_rocket")
	await at(19.0)
	dump("rocket")
	await look_at_person(game.people[5], "07_after_rocket")
	if role == "host":
		await stand_at(game.people[3], 4.0)
		pl.weapon.select(Weapon.TASER)
		await wait(0.6)
		pl.look_toward(game.people[3].middle_of())
		pl.weapon.shoot()
	await at(21.5)
	dump("tased")
	if role == "ann":
		await look_at_person(f[0], "08_host_tasing")
	await at(30.0)
	dump("got_up")
	pl.weapon.select(Weapon.PISTOL)
	if role == "host":
		put(Vector3(-1.0, 0.12, 12), 0.0)
		key(KEY_H)
	if role == "ann":
		put(Vector3(1.0, 0.12, 12), 0.0)
		key(KEY_G)
		Net.say("hello [b]there[/b]")
	if role == "bob":
		put(Vector3(0, 0.12, 8.2), PI)
	await at(32.5)
	await snap("09_gestures")
	if role == "ann":
		key(KEY_G)
	await at(34.0)
	if role == "bob" or (count == 2 and role == "host"):
		key(KEY_H) if role == "host" else null
		pl.aiming = true
		for i in 2:
			pl.look_toward(f[1].global_position + Vector3(0, 1.25, 0))
			await wait(0.35)
			pl.weapon.shoot()
	await at(35.2)
	await snap("10_ann_shot")
	print("ann ", f[1].health, " state ", f[1].state)
	await at(37.5)
	dump("ann_dead")
	await at(43.0)
	await snap("11_ann_back")
	print("ann ", f[1].health, " state ", f[1].state, " down ", f[1].down())
	dump("ann_back")
	print("stats ", Net.stats, "  fps ", Engine.get_frames_per_second())
	if role == "host":
		await wait(0.5)
		Net.finish()
	await wait(7.0)
	await snap("12_scores")


## The joined player uses every new weapon: the same has to happen on both PCs.
func _play_guns() -> void:
	var f: Dictionary = {}
	for id: int in Net.players:
		f[Net.players[id].seat] = game.friends[id]
	await at(1.5)
	put(Vector3(0, 0.12, 12) if role == "host" else Vector3(0, 0.12, 8), 0.0)
	for which: int in [Weapon.PISTOL, Weapon.SHOTGUN, Weapon.RIFLE, Weapon.FLAMER]:
		await at(2.0 + which * 1.5)
		if role == "ann":
			pl.weapon.select(which)
			if which == Weapon.PISTOL:
				await wait(0.6)
				pl.weapon.silencer()
		pl.look_toward(Vector3(3.0, 1.6, 4.0))
		pl.aiming = true
		await at(3.3 + which * 1.5 + (0.8 if which == 0 else 0.0))
		if role == "host":
			var eye := Camera3D.new()
			add_child(eye)
			eye.fov = 40
			eye.look_at_from_position(f[1].global_position + Vector3(1.7, 1.5, -2.0), f[1].global_position + Vector3(0, 1.1, 0))
			eye.make_current()
			await snap("hold%d" % which)
			pl.camera.make_current()
	pl.aiming = false
	await at(11.0)
	var chest := func(i: int) -> Vector3: return game.people[i].body.pose()[game.people[i].body.skeleton.find_bone("chest")].origin
	for i in 3:
		if role == "ann":
			var which: int = [Weapon.SHOTGUN, Weapon.RIFLE, Weapon.FLAMER][i]
			pl.weapon.select(which)
			await wait(0.6)
			await stand_at(game.people[i], 2.2)
			pl.look_toward(chest.call(i))
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			if which == Weapon.SHOTGUN:
				for k in 2:
					await stand_at(game.people[i], 2.2)
					pl.look_toward(chest.call(i))
					print("aim ", pl.camera.global_position, " at ", chest.call(i), " wall ", pl.weapon._wall(pl.camera.global_position, -pl.camera.global_basis.z, 5.0).get("position"), " along ", pl.weapon._exactly_along(pl.camera.global_position, -pl.camera.global_basis.z, 5.0, 0.0).size())
					pl.weapon.shoot()
					await wait(0.9)
			else:
				for k in 8:
					pl.look_toward(chest.call(i))
					pl.weapon.shoot()
					await wait(0.12)
		await at(13.5 + i * 2.5)
		print(i, " ", game.people[i].health, " ", game.people[i].state, " alight ", game.people[i].alight, " cut ", game.people[i].body.cut, " waist ", game.people[i].body.waist != Vector4.ZERO)
		await look_at_person(game.people[i], "g%d" % i)
	await at(34.0)
	print("fire ", game.people.filter(func(p: Npc) -> bool: return p.alight).size(), " charred ", game.people.filter(func(p: Npc) -> bool: return p.body._char > 0.1).map(func(p: Npc) -> int: return p.net_id), " patches ", Flames._patches.size())
	dump("guns")
	await look_at_person(game.people[2], "g9")


func _play_revive() -> void:
	var f: Dictionary = {}
	for id: int in Net.players:
		f[Net.players[id].seat] = game.friends[id]
	await at(1.5)
	if role == "host":
		put(Vector3(0, 0.12, 12), 0.0)
	else:
		put(Vector3(0, 0.12, 9), PI)
	for which in 3:
		if role == "host":
			pl.weapon.select(which)
			pl.look_toward(Vector3(3.0, 1.7 + which * 0.4, 7.0))
			pl.aiming = which != 1
		await wait(1.6)
		if role == "ann":
			var cam := Camera3D.new()
			add_child(cam)
			cam.fov = 40
			cam.look_at_from_position(f[0].global_position + Vector3(1.5 if which != 1 else -1.2, 1.5, -2.2), f[0].global_position + Vector3(0, 1.1, 0))
			cam.make_current()
			await snap("hold%d" % which)
			pl.camera.make_current()
	await at(7.5)
	t0 += 5.0
	pl.aiming = false
	if role == "ann":
		pl.look_toward(f[0].body.pose()[f[0].body.skeleton.find_bone("head")] * Vector3(0, 0.1, 0))
		pl.weapon.shoot()
	await at(5.0)
	print("host ", f[0].health, " state ", f[0].state)
	await snap("04_down")
	if role == "ann":
		var by: Vector3 = f[0].middle_of()
		put(Vector3(by.x, 0.12, by.z - 1.2), PI)
		await wait(0.5)
		key(KEY_E)
		await wait(1.5)
		await snap("05_helping")
		await wait(2.0)
		key(KEY_E, false)
	await at(13.5)
	print("host ", f[0].health, " state ", f[0].state, " at ", f[0].global_position)
	await snap("06_up_again")
	if role == "ann":        # everybody dies: a fresh town
		pl.weapon.select(Weapon.RPG)
		await wait(0.6)
		pl.look_toward(f[0].global_position + Vector3(0, 0.1, 0))
		pl.weapon.shoot()
	await at(17.5)
	print("both: ", f[0].state, " ", f[1].state, " limbs lost ", f[0].body.cut, f[1].body.cut)
	await snap("07_both_dead")
	await at(26.0)
	print("dead again? ", Net.stats)
	print("fresh: ", f[0].state, " ", f[1].state, " ", f[0].health, " ", f[1].health, " dead people ", game.people.filter(func(p: Npc) -> bool: return p.state == Npc.State.DEAD).size(), " pieces ", Gore.here._pieces.size())
	await snap("08_fresh")
	if role == "host":       # pulls the plug
		get_tree().quit()
		return
	await wait(10.0)
	await snap("09_host_gone")
	print("online ", Net.online, " lobby page ", start._lobby._page)


func at(time: float) -> void:
	while Time.get_ticks_msec() / 1000.0 - t0 < time:
		await get_tree().process_frame


func wait(time: float) -> void:
	await get_tree().create_timer(time, true).timeout


func put(place: Vector3, yaw: float) -> void:
	pl.global_position = place
	pl._yaw = yaw
	pl._pitch = 0.0
	pl.reset_physics_interpolation()


func stand_at(who: Npc, distance: float) -> void:
	put(who.middle_of() * Vector3(1, 0, 1) + Vector3(0, 0.12, distance), 0.0)
	await get_tree().physics_frame
	await get_tree().process_frame


func look_at_person(who: Npc, name_: String) -> void:
	var cam := Camera3D.new()
	add_child(cam)
	var middle := who.middle_of()
	cam.look_at_from_position(middle + Vector3(1.7, 1.3, 2.0), middle)
	cam.make_current()
	await snap(name_)
	pl.camera.make_current()
	cam.queue_free()


func key(code: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	if code == KEY_E:
		Input.parse_input_event(e)
	else:
		pl._unhandled_input(e)


func snap(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [out, role, name_], 0.9)


func dump(what: String) -> void:
	var all := {}
	for p: Npc in game.everyone():
		var pose := p.body.pose()
		var v := func(x: Vector3) -> Array: return [snappedf(x.x, 0.001), snappedf(x.y, 0.001), snappedf(x.z, 0.001)]
		all[p.net_id] = {"state": p.state, "limp": p.body.doll != null, "at": v.call(p.global_position), "wounds": p.body._wound_a.size(), "health": p.health,
			"cut": p.body.cut, "head": v.call(pose[p.body.skeleton.find_bone("head")].origin), "foot": v.call(pose[p.body.skeleton.find_bone("foot_L")].origin), "hips": v.call(pose[0].origin)}
	var pieces := {}
	for n: int in Net._pieces:
		if is_instance_valid(Net._pieces[n]):
			var x: Vector3 = Net._pieces[n].global_position
			pieces[n] = [x.x, x.y, x.z]
	var file := FileAccess.open("%s/%s_%s.json" % [out, role, what], FileAccess.WRITE)
	file.store_string(JSON.stringify({"people": all, "pieces": pieces}))


## The police come; does everybody see the same car and the same people?
func _play_police() -> void:
	var police: Police = game.police
	if role == "host":
		put(Vector3(2, 0.12, 14), 0.0)
	else:
		put(Vector3(-3, 0.12, 14), 0.0)
	await at(2.0)
	if role == "host":
		police.last_seen = Vector3(0, 0, 14)
		police.phoned(game.people[0])
		police._wait = 0.5
	for i in 9:
		await at(4.0 + i * 3.0)
		print("t", i, " cars ", police.rides.values().map(func(r: Dictionary) -> Vector3: return r.car.global_position.snapped(Vector3(0.1, 0.1, 0.1))),
			" cops ", police.cops.filter(func(c: Officer) -> bool: return c.visible).map(func(c: Officer) -> String: return "%s drawn %s aims %d st %d" % [c.global_position.snapped(Vector3(0.1, 0.1, 0.1)), c._drawn, c._aiming_at, c.state]),
			" health ", game.friends.values().map(func(f: Friend) -> int: return f.health), " news ", game._news)
		if i == 5:
			pl.look_toward(police.cops[0].global_position + Vector3(0, 1.3, 0))
			await snap("p5")
		if i == 7 and role == "host":
			police.tell_all("_bag", [game.people[2].net_id, game.people[2].global_position, 1.0])
	dump("police")
