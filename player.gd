class_name Player
extends CharacterBody3D
## First-person player: WASD to walk, Shift to run, mouse to look, left click to shoot,
## right click to aim, 1 to 6 or the wheel to change weapon, R to reload, X for the silencer,
## E to say hi or to use what you look at.

const EYE := 1.68
const SENSITIVITY := 0.0024
const FOV := 72.0
const AIM_FOV := 52.0

var game: Node3D
var info: Dictionary
var camera: Camera3D
var weapon: Weapon
var aiming := false
var friend: Friend             # my body in a game with others
var gesture := 0
var busy := false              # typing, or in a menu

var _watching: Friend

var _shadow: Node3D
var _anim: AnimationPlayer
var _yaw := 0.0
var _pitch := 0.0
var _recoil := 0.0
var _eye := CameraAttributesPractical.new()
var _focus := 12.0
var _shake := 0.0


func setup(p_game: Node3D, p_info: Dictionary) -> void:
	game = p_game
	info = p_info
	collision_layer = 4
	collision_mask = 1 | 2 | Ragdoll.LAYER | Pane.LAYER
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING

	if not Net.online:         # your own body is only there for its shadow
		_shadow = Person.build(info.name)
		add_child(_shadow)
		for m: MeshInstance3D in _shadow.find_children("*", "MeshInstance3D", true, false):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_anim = Person.prepare_animations(_shadow)
		_anim.play("idle")

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = info.height
	shape.shape = capsule
	shape.position.y = info.height / 2
	add_child(shape)

	# townspeople steer around the player
	var obstacle := NavigationObstacle3D.new()
	obstacle.radius = 0.5
	add_child(obstacle)

	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = 0.03
	camera.top_level = true
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.attributes = _eye
	add_child(camera)
	camera.make_current()
	weapon = Weapon.new()
	camera.add_child(weapon)
	weapon.setup(self)


func _unhandled_input(event: InputEvent) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and captured:
		var scale_ := SENSITIVITY * Settings.mouse * camera.fov / FOV
		_yaw -= event.relative.x * scale_
		_pitch = clampf(_pitch - event.relative.y * scale_, -1.5, 1.5)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			weapon.trigger = false
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if captured and is_down():
				_watch_next()
			elif captured:
				gesture = Friend.NOTHING
				weapon.trigger = true
				weapon.shoot()
			else:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			aiming = event.pressed
		elif event.pressed and captured and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_next_weapon(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				get_viewport().set_input_as_handled()      # or the menu would close again at once
				game.pause()
			KEY_1, KEY_KP_1: weapon.select(Weapon.PISTOL)
			KEY_2, KEY_KP_2: weapon.select(Weapon.TASER)
			KEY_3, KEY_KP_3: weapon.select(Weapon.RPG)
			KEY_4, KEY_KP_4: weapon.select(Weapon.SHOTGUN)
			KEY_5, KEY_KP_5: weapon.select(Weapon.RIFLE)
			KEY_6, KEY_KP_6: weapon.select(Weapon.FLAMER)
			KEY_X: weapon.silencer()
			KEY_E: game.use()
			KEY_R: weapon.reload()
			KEY_H when friend: gesture = Friend.NOTHING if gesture == Friend.HANDS_UP else Friend.HANDS_UP
			KEY_G when friend: gesture = Friend.NOTHING if gesture == Friend.DANCE else Friend.DANCE
			KEY_T when friend:
				get_viewport().set_input_as_handled()      # or the T would be the first letter
				game.chat.open()


## The wheel skips what the host does not allow.
func _next_weapon(step: int) -> void:
	var which := weapon._next
	for i in Weapon.COUNT:
		which = posmod(which + step, Weapon.COUNT)
		if weapon.allowed(which):
			weapon.select(which)
			return


func is_down() -> bool:
	return friend != null and friend.down()


## Dead with friends still going: look along with the next one.
func _watch_next() -> void:
	if friend.state != Npc.State.DEAD or Net.rules.death == "respawn":
		return
	var others: Array = game.friends.values().filter(func(f: Friend) -> bool: return f != friend and not f.down())
	others.append(friend)
	_watching = others[(others.find(_watching) + 1) % others.size()]


## From behind, whoever lies there.
func _look_from_outside() -> void:
	var whom: Friend = _watching if is_instance_valid(_watching) and friend.state == Npc.State.DEAD else friend
	var middle := whom.middle_of() + Vector3.UP * (0.4 if whom.down() else 0.7)
	var back := Basis.from_euler(Vector3(minf(_pitch, 0.1) - 0.25, _yaw, 0)).z
	var ray := PhysicsRayQueryParameters3D.create(middle, middle + back * 3.0, Ragdoll.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var far: float = maxf(0.3, middle.distance_to(hit.position) - 0.15) if hit else 2.8
	camera.global_position = middle + back * far
	camera.look_at(middle, Vector3.UP)
	camera.fov = FOV


func look_toward(point: Vector3) -> void:
	var d := point - camera.global_position
	_yaw = atan2(-d.x, -d.z)
	_pitch = atan2(d.y, Vector2(d.x, d.z).length())
	_recoil = 0.0
	_process(0.0)


## An explosion nearby.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## The view jumps up and comes back, except for `stay`.
func recoil(amount: float, stay := 0.0) -> void:
	_recoil += amount
	_pitch = minf(_pitch + stay, 1.5)
	_yaw += randfn(0, amount * 0.25 + stay * 0.6)


func _process(delta: float) -> void:
	if friend:
		weapon.visible = not friend.down() and gesture == Friend.NOTHING
	if is_down():
		_look_from_outside()
		return
	_watching = null
	_recoil = lerpf(_recoil, 0.0, 1.0 - exp(-9.0 * delta))
	# the camera follows the smoothed (interpolated) body every frame
	camera.global_position = get_global_transform_interpolated().origin + Vector3(0, EYE, 0)
	_shake = lerpf(_shake, 0.0, 1.0 - exp(-4.0 * delta))
	var time := Time.get_ticks_msec() / 1000.0
	var shaken := Vector3(sin(time * 47.0), sin(time * 39.0 + 1.0), sin(time * 33.0 + 2.0)) * _shake
	camera.global_basis = Basis.from_euler(Vector3(_pitch + _recoil, _yaw, 0) + shaken)
	camera.fov = lerpf(FOV, AIM_FOV, weapon.aim_amount())
	_sharpen(delta)


## Aiming: what is behind the target blurs.
func _sharpen(delta: float) -> void:
	var aim := weapon.aim_amount() if Settings.depth_blur else 0.0
	_eye.dof_blur_far_enabled = aim > 0.05
	if not _eye.dof_blur_far_enabled:
		return
	var from := camera.global_position
	var ahead := -camera.global_basis.z
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + ahead * 60.0, Ragdoll.WORLD | Ragdoll.LAYER | 2 | 8))
	var far: float = from.distance_to(hit.position) if hit else 60.0
	_focus = lerpf(_focus, far, 1.0 - exp(-9.0 * delta))
	_eye.dof_blur_far_distance = _focus * 1.25 + 1.0
	_eye.dof_blur_far_transition = _focus * 1.5 + 3.0
	_eye.dof_blur_amount = 0.06 * aim


func _physics_process(delta: float) -> void:
	if is_down():
		velocity = Vector3.ZERO
		global_position = friend.middle_of() * Vector3(1, 0, 1)
		return
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length()
	if busy:
		input = Vector2.ZERO
	if input != Vector2.ZERO and gesture == Friend.DANCE:
		gesture = Friend.NOTHING
	var running := Input.is_physical_key_pressed(KEY_SHIFT) and not aiming
	var speed := 5.2 if running else 1.6 if aiming else 2.6
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, _yaw)
	velocity = velocity.lerp(dir * speed, 1.0 - exp(-12.0 * delta))
	velocity.y = 0
	move_and_slide()
	for i in get_slide_collision_count():        # whoever lies in the way gets shoved a little
		var bump := get_slide_collision(i)
		var part := bump.get_collider() as PhysicalBone3D
		if part:
			part.apply_impulse(-bump.get_normal() * Vector3(1, 0.2, 1) * speed * 1.4, bump.get_position() - part.global_position)
	Gore.here.walk(self, _yaw)
	global_position.y = lerpf(global_position.y, game.ground_height(global_position), 1.0 - exp(-14.0 * delta))

	if not _shadow:
		return
	_shadow.rotation.y = _yaw + PI
	var anim := "idle" if dir == Vector3.ZERO else "run" if running else "walk"
	if _anim.assigned_animation != anim:
		_anim.play(anim, 0.2)
