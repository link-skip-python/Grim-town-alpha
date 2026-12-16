extends "res://tools/gore_test.gd"
# Test: who wants to walk but runs into something? Counts the time, and names what is in the way.
#   godot --path . res://tools/stuck_test.tscn -- <output folder>

var slow := {}
var found := {}
var walked := 0.0
var lost := 0.0
var watching := false


func _physics_process(delta: float) -> void:
	if not watching:
		return
	for p: Npc in game.people:
		if not p.visible or p.body.doll or p._leave != Vector3.ZERO or not p.state in [Npc.State.WALK, Npc.State.FLEE, Npc.State.MEET] or p._agent.is_navigation_finished():
			slow.erase(p)
			continue
		walked += delta
		var now := p.global_position
		if not slow.has(p):
			slow[p] = [now, 0.0]
		slow[p][1] += delta
		if slow[p][1] >= 0.5:
			if Vector2(now.x - slow[p][0].x, now.z - slow[p][0].z).length() < 0.35 * 0.5 * p._speed:
				lost += 0.5
				note(p)
			slow[p] = [now, 0.0]


func note(p: Npc) -> void:
	var with := "nothing (safe %.1f, next %.1f)" % [p._safe.length(), p._agent.get_next_path_position().distance_to(p.global_position)]
	var hit := p.move_and_collide(p._safe.normalized() * 0.15, true)
	if hit:
		var c := hit.get_collider() as Node3D
		var size := ""
		for s in c.get_children():
			if s is CollisionShape3D and s.shape is BoxShape3D:
				size = str(s.shape.size.snapped(Vector3.ONE * 0.1))
		with = "%s layer %d %s" % [c.get_class(), c.collision_layer, size]
	else:
		with = with.left(22)
	var room := ""
	var at := p.global_position
	for r in Room.all:
		var l := r.global_transform.affine_inverse() * p.global_position
		if l.x > -0.3 and l.x < r.wide + 0.3 and l.z < 0.5 and l.z > -r.deep and absf(l.y) < 1.6:
			room = r.get_script().get_global_name()
			at = Vector3(l.x, l.y, -l.z)
	var key_ := "%s %s %s" % [state(p), room, with]
	if not found.has(key_):
		found[key_] = [0, []]
	found[key_][0] += 1
	if found[key_][1].size() < 5:
		found[key_][1].append("%s %s next %s" % [p.person_name, at.snapped(Vector3.ONE * 0.01), (p._agent.get_next_path_position() - p.global_position).snapped(Vector3.ONE * 0.01)])


func report(what: String) -> void:
	var keys_ := found.keys()
	keys_.sort_custom(func(a: String, b: String) -> bool: return found[a][0] > found[b][0])
	print("fps ", Engine.get_frames_per_second(), " physics ms ", snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1), " process ms ", snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1), " navigation ms ", snappedf(Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0, 0.1))
	print("== ", what, ": walked ", int(walked), " s, held up ", lost, " s = ", snappedf(100.0 * lost / maxf(walked, 1.0), 0.1), " %")
	for k: String in keys_.slice(0, 16):
		print(found[k][0], "  ", k, "  ", found[k][1])
	found = {}
	walked = 0.0
	lost = 0.0


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(11)
	Settings.use_preset(Settings.Level.FULL)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	await wait(1.0)
	var h := Apartments.houses[1]
	pl.global_position = h.global_transform * h.p(h.mid, 2.0, 3.2)
	await wait(1.0)
	watching = true
	for i in 6:
		for p: Npc in game.people:
			if p.home and p.state == Npc.State.HOME:
				p._timer = randf_range(0.0, 4.0)
		await wait(6.0)
	report("calm")
	for flat: Flat in game.town.flats:
		flat.room.doors.filter(func(d: Dictionary) -> bool: return d.flat == flat)[0].thing.shatter()
	for i in 4:
		game._on_shot(h.global_transform * h.p(h.mid, 2.0, 3.2), 80.0)
		await wait(6.0)
	report("scared")
	get_tree().quit()
