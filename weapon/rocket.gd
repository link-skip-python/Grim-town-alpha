class_name Rocket
extends Node3D
## A grenade from the launcher: flies straight, leaves smoke, and goes off on the first thing it meets.

var game: Node3D
var velocity := Vector3.ZERO
var by: Friend                  # who fired it, in a game with others
var _age := 0.0
var _smoke: CPUParticles3D


func launch(p_game: Node3D, model: Node3D, from: Vector3, dir: Vector3, p_by: Friend = null) -> void:
	game = p_game
	by = p_by
	game.add_child(self)
	look_at_from_position(from, from + dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	velocity = dir * 26.0
	add_child(model)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	reset_physics_interpolation()
	_smoke = CPUParticles3D.new()
	_smoke.amount = 160
	_smoke.lifetime = 1.7
	_smoke.local_coords = false
	_smoke.direction = Vector3.BACK
	_smoke.spread = 12.0
	_smoke.initial_velocity_min = 0.5
	_smoke.initial_velocity_max = 2.5
	_smoke.gravity = Vector3(0.15, 0.25, 0)
	Gore.here._puffs(_smoke, "smoke_04", 0.75, Color(0.75, 0.74, 0.72, 0.4), false)
	add_child(_smoke)
	_smoke.position.z = 0.35
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.6, 0.3)
	glow.light_energy = 2.5
	glow.omni_range = 6.0
	add_child(glow)
	glow.position.z = 0.5
	var motor := AudioStreamPlayer3D.new()
	motor.stream = load("res://sounds/motor.wav")
	motor.unit_size = 14.0
	motor.finished.connect(motor.play)
	add_child(motor)
	motor.play()


func _physics_process(delta: float) -> void:
	_age += delta
	velocity += velocity.normalized() * 60.0 * delta if _age < 0.5 else Vector3(0, -3.0, 0) * delta
	var step := velocity * delta
	var dir := step.normalized()
	var ray := PhysicsRayQueryParameters3D.create(global_position, global_position + step, 1 | 2 | 8 | Ragdoll.LAYER | Ragdoll.FRESH)
	if is_instance_valid(by):
		ray.exclude = [by.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit or _age > 5.0:
		var at: Vector3 = hit.position if hit else global_position
		_smoke.reparent(game)
		_smoke.emitting = false
		get_tree().create_timer(2.5).timeout.connect(_smoke.queue_free)
		if not Net.joined:              # the host says when it goes off
			game.explode(at - dir * 0.1, hit.normal if hit and not hit.collider is PhysicalBone3D and not hit.collider is Npc else Vector3.UP, by.number if is_instance_valid(by) else 1)
		queue_free()
		return
	Room.shot_along(global_position, global_position + step)
	Car.shot_along(global_position, global_position + step)
	global_position += step
