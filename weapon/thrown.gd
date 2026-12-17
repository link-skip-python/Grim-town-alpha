class_name Thrown
extends Node3D
## A knife or a grenade in the air. Every PC works it out for itself; the knife only hurts on the PC of who threw it,
## and the host says when the grenade goes off.

const FUSE := 3.6
const ALONG := Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0))        # the point of the knife goes first

static var _knives: Array[Node3D] = []

var game: Node3D
var which := Weapon.KNIFE
var velocity := Vector3.ZERO
var by: Friend
var mine := false
var _age := 0.0
var _spin := Vector3.ZERO
var _model: Node3D
var _lies := false


func launch(p_game: Node3D, p_which: int, from: Vector3, speed: Vector3, p_by: Friend, p_mine: bool) -> void:
	game = p_game
	which = p_which
	velocity = speed
	by = p_by
	mine = p_mine
	game.add_child(self)
	global_position = from
	_model = Weapon.model_of(which)
	add_child(_model)
	if which == Weapon.KNIFE:
		global_basis = _towards(speed.normalized())
		_model.basis = ALONG
	else:
		_model.position = Vector3(-0.1, 0, 0)
		_spin = Vector3(randfn(0, 2), randfn(0, 2), -9.0)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	reset_physics_interpolation()


static func _towards(dir: Vector3) -> Basis:
	return Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)


func _physics_process(delta: float) -> void:
	_age += delta
	if which == Weapon.GRENADE:
		_grenade(delta)
		return
	if _age > 4.0:
		queue_free()
		return
	velocity.y -= 5.0 * delta
	var step := velocity * delta
	var dir := step.normalized()
	if _age > 0.03:
		_model.rotate_object_local(Vector3.BACK, -delta * 26.0)               # end over end
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, global_position + step, Ragdoll.WORLD))
	var reach: float = global_position.distance_to(wall.position) if wall else step.length()
	if mine:
		for off: float in [0.0, 0.05]:
			var met: Array = game.player.weapon._exactly_along(global_position, dir, reach, off)
			if met:
				var person: Npc = met[0][0]
				var hit: Dictionary = met[0][1][0]
				hit.melee = Weapon.KNIFE
				hit.line = global_basis.y
				_stick_in(person, hit, dir)
				person.shot(hit, dir)
				queue_free()
				return
	else:
		for p: Npc in game.targets():
			if p != by and p.middle_of().distance_to(global_position) < 2.0 and p.body.trace(global_position, dir, reach):
				queue_free()
				return
	Room.shot_along(global_position, global_position + dir * reach)
	if wall:
		var left := Weapon.model_of(Weapon.KNIFE)
		game.add_child(left)
		left.global_transform = Transform3D(_towards(dir) * ALONG, (wall.position as Vector3) - dir * 0.135)
		_keep(left)
		Gore.here.sound("weapon/flick.wav", wall.position, 2.0, 0.6)
		queue_free()
		return
	global_position += step


func _stick_in(person: Npc, hit: Dictionary, dir: Vector3) -> void:
	var b: int = hit.bone_in
	var rest := person.body.skeleton.get_bone_global_rest(b) * person.body.pose()[b].affine_inverse()
	var d := (rest.basis * dir).normalized()
	var left := Weapon.model_of(Weapon.KNIFE)
	person.body._attach(person.body.skeleton.get_bone_name(b)).add_child(left)
	left.transform = Transform3D(_towards(d) * ALONG, (hit.a as Vector3) - d * 0.095)
	_keep(left)


static func _keep(knife: Node3D) -> void:
	_knives.append(knife)
	if _knives.size() > 24:
		var old: Variant = _knives.pop_front()
		if is_instance_valid(old):
			old.queue_free()


func _grenade(delta: float) -> void:
	if _age > FUSE:
		if not Net.joined:
			game.explode(global_position + Vector3(0, 0.12, 0), Vector3.UP, by.number if is_instance_valid(by) else 1)
		queue_free()
		return
	if _lies:
		return
	velocity.y -= 9.8 * delta
	var step := velocity * delta
	var ray := PhysicsRayQueryParameters3D.create(global_position, global_position + step + step.normalized() * 0.035, Ragdoll.WORLD | Pane.LAYER | Ragdoll.LAYER | 2)
	if is_instance_valid(by):
		ray.exclude = [by.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit:
		var speed := velocity.length()
		if speed > 5.0:
			Room.shot_along(global_position, global_position + step * 2.0)          # through the window
		var n: Vector3 = hit.normal
		velocity = velocity.slide(n) * 0.62 - velocity.project(n) * 0.32
		_spin = Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * minf(speed * 1.5, 12.0)
		if speed > 0.8:
			Gore.here.sound("weapon/clink.wav", global_position, linear_to_db(clampf(speed / 9.0, 0.05, 1.0)), randf_range(0.9, 1.15))
		if speed < 0.9 and n.y > 0.7:
			_lies = true
			global_position = hit.position + n * 0.035
			rotation = Vector3(0, rotation.y, 0)
		return
	global_position += step
	if _spin:
		rotate_object_local(_spin.normalized(), _spin.length() * delta)
