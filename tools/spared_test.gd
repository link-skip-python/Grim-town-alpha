extends "res://tools/gore_test.gd"
# Test: with "You cannot die" nothing kills me; without it things still do.


func _ready() -> void:
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	var before := Settings.cant_die
	Settings.cant_die = true
	var me: Friend = game.me
	await wait(1.0)
	for i in 12:
		var at := me.global_position + Vector3(0, 1.65 if i % 2 else 1.2, 0)
		var hits: Array = me.body.trace(at + Vector3(0, 0, 3), Vector3(0, 0, -1), 10.0)
		print("hits ", hits.size())
		if hits:
			me.shot(hits[0], Vector3(0, 0, -1), 0)
		await wait(0.1)
	print("shots: dead ", me.state == Npc.State.DEAD, " health ", me.health)
	for away: float in [0.5, 2.0]:
		me.blast(me.middle_of() + Vector3(away, -0.5, 0), 0)
		await wait(0.5)
		print("blast: dead ", me.state == Npc.State.DEAD, " health ", me.health, " down ", me.down(), " cut ", me.body.cut.size())
		await wait(6.0)
		print("   up again ", not me.down())
	game.run_over()
	await wait(6.0)
	print("train: dead ", me.state == Npc.State.DEAD, " up again ", not me.down())
	me.ignite(0)
	await wait(9.0)
	print("fire: dead ", me.state == Npc.State.DEAD, " health ", me.health, " alight ", me.alight)
	Settings.cant_die = false
	game.run_over()
	await wait(0.5)
	print("switched off: dead ", me.state == Npc.State.DEAD)
	Settings.cant_die = before
	get_tree().quit()
