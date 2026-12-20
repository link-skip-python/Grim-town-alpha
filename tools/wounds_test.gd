extends "res://tools/gore_test.gd"
# Test: what every weapon leaves behind on the same place, from close by.


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(4)
	Settings.use_preset(Settings.Level.FULL)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	pl.weapon.visible = false
	pl.set_process_unhandled_input(false)
	pl.global_position = Vector3(9, 0.12, 14)
	add_child(cam)
	cam.fov = 30
	var lamp := OmniLight3D.new()
	lamp.light_energy = 1.2
	lamp.omni_range = 3.0
	cam.add_child(lamp)
	lamp.position = Vector3(0.4, 0.4, 0)
	await wait(0.5)
	var jobs := [["pistol", "Male_Adult_01", "chest", {"power": 1.0, "distance": 5.0}], ["close", "Male_Adult_02", "chest", {"power": 1.0, "distance": 0.1}],
		["sniper", "Business_Male_01", "chest", {"power": 2.4, "distance": 30.0}], ["shotgun", "Male_Adult_06", "chest", {"pellets": 6}],
		["knife", "Female_Adult_01", "chest", {"melee": Weapon.KNIFE}], ["axe", "Business_Female_02", "chest", {"melee": Weapon.AXE}],
		["saw", "Male_Adult_13", "chest", {"melee": Weapon.SAW}], ["bat", "Male_Adult_01", "head", {"melee": Weapon.BAT}], ["fist", "Male_Adult_06", "head", {"melee": Weapon.FIST}]]
	if FileAccess.file_exists(out + "/few"):
		jobs = jobs.slice(5)
	for job: Array in jobs:
		for back: bool in ([false, true] if job[0] in ["pistol", "sniper"] else [false]):
			var p := who(job[1], Vector3(0, 0.12, 9.0), PI if back else 0.0)
			freeze(p)
			await wait(0.15)
			var t: Transform3D = p.body.pose()[p.body.skeleton.find_bone(job[2])]
			var at := t.origin + Vector3(0.05, 0.035 if job[2] == "head" else 0.0, 0)
			var dir := Vector3(0, 0, -1)
			var hits := p.body.trace(at - dir * 1.5, dir, 4.0)
			hits = hits.filter(func(h: Dictionary) -> bool: return h.group == (0 if job[2] == "head" else -1))
			if hits.is_empty():
				print(job[0], " MISSED")
				continue
			var hit: Dictionary = hits[0]
			hit.merge(job[3], true)
			if hit.has("melee"):
				hit.line = Vector3(1, 0.5, 0).normalized()
			if hit.has("pellets"):
				var more := PackedVector3Array()
				var bones := PackedInt32Array()
				for k in 5:
					var other := p.body.trace(at - dir * 1.5 + Vector3(randfn(0, 0.045), randfn(0, 0.045), 0), dir, 4.0)
					if other:
						more.append(other[0].a)
						bones.append(other[0].bone_in)
				hit.more = more
				hit.bones = bones
			for k in (12 if job[0] == "saw" else 1):
				p._wound(hit, dir)
			if back:                   # look at where it came out
				pass
			var eye: Vector3 = (hit.to if back else hit.from)
			var side := -1.0 if back else 1.0
			for moment: Array in [[0.5, "a"], [9.0, "b"]] + ([[45.0, "c"]] if job[0] == "bat" else []):
				await wait(moment[0])
				cam.look_at_from_position(eye + Vector3(0.18, 0.08, 0.62 * side), eye)
				cam.make_current()
				game.hud.visible = false
				await snap("%s%s_%s" % [job[0], "_out" if back else "", moment[1]])
			print(job[0], " wounds ", p.body._wound_a.size(), " torn ", p.body._torn, " bruises ", p.body._bruises.size())
			p.body.heal()
			p.global_position = Vector3(30, 0.12, 30)
	get_tree().quit()


func _process(_delta: float) -> void:
	pass
