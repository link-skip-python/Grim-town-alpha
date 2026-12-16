extends "res://tools/gore_test.gd"
# Test: birds that get shot, a crawling person's trail, holding the belly, lying in a puddle.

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
	add_child(cam)
	cam.near = 0.01
	cam.fov = 40
	for p: Npc in game.people:
		p.set_physics_process(false)
		p.global_position = Vector3(30, 0.12, 30)
	await wait(1.0)
	var b: Birds.Bird = game.birds.birds[0]
	var eye := b.at + Vector3(1.6, 0.7, 1.6)
	cam.look_at_from_position(b.at + Vector3(0.9, 0.5, 0.9), b.at + Vector3(0, 0.1, 0))
	cam.make_current()
	pl.weapon._birds(eye, b.at + (b.at + Vector3(0, 0.1, 0) - eye) + Vector3(0, 0.1, 0))
	print("bird dead ", b.dead)
	await wait(0.12)
	await snap("bird_hit")
	await wait(1.5)
	cam.look_at_from_position(b.at + Vector3(0.5, 0.45, 0.5), b.at)
	await snap("bird_lies")
	game.birds.scare(Vector3.ZERO, 60.0)
	await wait(1.4)
	var up: Birds.Bird = null
	for other: Birds.Bird in game.birds.birds:
		if other.flying and not other.dead:
			up = other
	if up:
		pl.weapon._birds(up.at + Vector3(0, 0.1, -9), up.at + Vector3(0, 0.1, 9))
		print("flying bird dead ", up.dead)
		await wait(0.5)
		cam.look_at_from_position(up.at + Vector3(1.2, -0.3, 1.2), up.at)
		await snap("bird_falls")
		await wait(3.0)
		print("fell for, lies ", up.lies, " at ", up.at)

	var p := who("Male_Adult_01", Vector3(0, 0.12, 11.0), 0.0)
	p.set_physics_process(true)
	await shoot(p, "shin_L", 1)
	print("crawler: ", p.wounded, " ", state(p))
	p.bleeding = 99.0
	slowest = 0
	for i in 60:
		await wait(0.25)
		if p._low.want:
			break
	p.bleeding = 99.0
	await wait(4.0)
	print("crawls ", p._low.want, " slowest ", slowest)
	var m := p.body.pose()[0].origin
	cam.look_at_from_position(m + Vector3(1.6, 1.9, 1.6), m)
	await snap("crawl")
	for i in 6:
		var bones := p.body.pose()
		print("hips ", bones[0].origin, " head ", (bones[p.body.skeleton.find_bone("head")].origin - bones[0].origin).normalized(), " velocity ", p.velocity, " turned ", p.rotation.y, " wish ", p._safe, " ", state(p), " ", p._low.amount, " ", p.body.bent.size(), " raw ", p.global_basis.inverse() * (p.body.skeleton.global_basis * p.body.skeleton.get_bone_global_pose(0).basis.y))
		await wait(0.5)
	var knee := p.body.pose()[p.body.skeleton.find_bone("shin_L")].origin
	cam.look_at_from_position(knee + Vector3(0.25, 0.35, 0.25), knee)
	await snap("knee")
	var back := p.global_basis.z
	cam.look_at_from_position(m + back * 1.4 + Vector3(0.2, 1.5, 0), m + back * 1.0)
	await snap("trail")
	p.die(m, Vector3.ZERO)
	if OS.get_environment("ONLY"):
		get_tree().quit()
		return

	var q := who("Female_Adult_01", Vector3(3.0, 0.12, 11.0), 0.0)
	q.set_physics_process(true)
	await shoot(q, "belly", 1)
	await wait(4.0)
	print("belly: ", q.wounded, " holding ", q._low.holding, " hands ", q.body._hands)
	var f := q.global_basis.z
	m = q.body.pose()[0].origin + Vector3(0, 0.2, 0)
	cam.look_at_from_position(m - f * 1.3 + Vector3(0.3, 0.2, 0), m)
	await snap("hold")
	q.die(m, Vector3.ZERO)
	await wait(14.0)
	print("lies in ", q.body._lies)
	m = q.middle_of()
	cam.look_at_from_position(m + Vector3(0.9, 1.3, 0.9), m)
	await snap("lies")
	var h: Vector3 = q.body.doll.get_node("head").global_position
	var face: Vector3 = q.body.pose()[q.body.skeleton.find_bone("head")].basis.z
	cam.look_at_from_position(h + face * 0.5 + Vector3(0, 0.25, 0), h)
	await snap("mouth")
	get_tree().quit()


func shoot(p: Npc, bone: String, times: int) -> void:
	for i in times:
		var at := p.body.pose()[p.body.skeleton.find_bone("spine" if bone == "belly" else bone)] * (Vector3(0, -0.06, 0) if bone != "belly" else Vector3(0.09, 0.02, 0))
		var from := at - p.global_basis.z * 3.0 + Vector3(0.6, 0.3, 0)
		for hit: Dictionary in p.body.trace(from, (at - from).normalized(), 6.0):
			p.shot(hit, (at - from).normalized())
		await wait(0.2)
