extends Node
# Test: pictures of zombies, walking at the camera and close up.
#   godot --path . res://tools/zombie_look_test.tscn -- <output folder>

var game: Node3D


func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	Zombies.on = true
	Settings.map = "town"
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	game.hud.visible = false
	game.me.health = 100000
	var z: Zombies = null
	for c in game.get_children():
		if c is Zombies:
			z = c
	z._next = 0.0
	while z._alive.size() < 4:
		await get_tree().create_timer(0.5).timeout
	var pl: Vector3 = game.player.global_position
	var ahead: Vector3 = -game.player.global_basis.z
	ahead.y = 0
	ahead = ahead.normalized()
	var side: Vector3 = ahead.cross(Vector3.UP)
	# keep the player still, far off: the zombies walk to where the player is
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 50
	for i in 4:
		var one: Npc = z._alive[i]
		one.global_position = pl + ahead * (6.0 + i * 1.5) + side * (i - 1.5) * 1.4
		one.reset_physics_interpolation()
	cam.look_at_from_position(pl + Vector3(0, 1.6, 0) + ahead * 1.2, pl + ahead * 8.0 + Vector3(0, 1.1, 0))
	cam.make_current()
	for shot in 3:
		await get_tree().create_timer(1.2).timeout
		get_viewport().get_texture().get_image().save_jpg(out + "/walk_%d.jpg" % shot)
	var one: Npc = z._alive[0]
	var face: Vector3 = one.body.skeleton.global_transform * one.body.pose()[one.body.skeleton.find_bone("head")].origin
	var front: Vector3 = -one.global_basis.z.normalized()
	cam.look_at_from_position(face + front * 0.9 + Vector3(0, 0.05, 0), face)
	await get_tree().create_timer(0.2).timeout
	get_viewport().get_texture().get_image().save_jpg(out + "/face.jpg")
	cam.look_at_from_position(one.global_position + front * 2.6 + Vector3(0, 1.2, 0), one.global_position + Vector3(0, 0.95, 0))
	await get_tree().create_timer(0.2).timeout
	get_viewport().get_texture().get_image().save_jpg(out + "/body.jpg")
	get_tree().quit()
