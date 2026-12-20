extends "res://tools/gore_test.gd"
# Test: shots leave the barrel and still hit what the middle of the picture shows.
func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	Settings.police = false
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	await wait(1.0)
	var w: Node3D = pl.weapon
	var a := who("Male_Adult_01", Vector3(0, 0.12, 9.0), 0.0)
	freeze(a)
	await wait(0.3)
	for gun: int in [0, 1, 3, 4, 5, 7, 8, 9, 10]:
		w.select(gun)
		await wait(0.7)
		var line := "gun %d" % gun
		for part: String in ["chest", "head", "thigh_L"]:
			await aim_at(a, part)
			var eye: Vector3 = pl.camera.global_position
			var ahead: Vector3 = -pl.camera.global_basis.z
			var way: Array = w._barrel(eye, ahead)
			var by_eye: Array = w._people_along(eye, ahead, 100.0)
			var by_gun: Array = w._people_along(way[0], way[1], 100.0)
			line += "  %s: from eye %.2f m, " % [part, eye.distance_to(way[0])]
			if by_eye and by_gun:
				var p: Vector3 = eye + ahead * by_eye[0][1][0].distance
				var q: Vector3 = way[0] + way[1] * by_gun[0][1][0].distance
				line += "same part %s, off %.3f m" % [by_eye[0][1][0].group == by_gun[0][1][0].group, p.distance_to(q)]
			else:
				line += "eye hit %s gun hit %s" % [not by_eye.is_empty(), not by_gun.is_empty()]
		print(line)
	var far := 0.0
	var n := 0
	var missed := 0
	for i in 60:                                        # walls all around
		var eye: Vector3 = pl.camera.global_position
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 60.0)
		pl.look_toward(eye + ahead)
		await get_tree().process_frame
		await get_tree().process_frame
		eye = pl.camera.global_position
		ahead = -pl.camera.global_basis.z
		var way: Array = w._barrel(eye, ahead)
		var e: Dictionary = w._wall(eye, ahead, 300.0)
		var g: Dictionary = w._wall(way[0], way[1], 300.0)
		if e and g:
			n += 1
			missed += int(e.position.distance_to(g.position) > 0.05)
			far = maxf(far, e.position.distance_to(g.position))
	print("walls ", n, " caught on an edge ", missed, " biggest miss ", far)
	for gun: int in [0, 1, 3, 4, 5, 7, 8, 9, 10]:        # and real shots
		var b := who("Male_Adult_01", Vector3(0, 0.12, 9.0), 0.0)
		freeze(b)
		b.health = 100.0
		w.select(gun)
		await wait(0.7)
		for k in 4:
			await aim_at(b, "chest")
			w.shoot()
			await wait(0.2)
		print("shot with ", gun, ": health ", b.health, " ", state(b))
	for old: bool in [true, false]:                       # the machine gun from the hip: as many hits as from the eye?
		var hits := 0
		for i in 400:
			await aim_at(a, "chest") if i % 100 == 0 else null
			var eye: Vector3 = pl.camera.global_position
			var ahead: Vector3 = -pl.camera.global_basis.z
			var way: Array = [eye, ahead] if old else w._barrel(eye, ahead)
			hits += int(not w._people_along(way[0], w._off(way[1], 0.05), 100.0).is_empty())
		print("old " if old else "new ", "hits ", hits, " of 400")
	var d: Node = load("res://net/discord.gd").new()
	var told := Told.new()
	d.set("call", told)
	for i in 600:
		d._process(0.1)
	print("Discord told ", told.times, " times in a minute: ", told.last)
	get_tree().quit()


class Told extends DiscordCall:
	var times := 0
	var last := {}
	func tell(activity: Dictionary) -> void:
		times += 1
		last = activity
