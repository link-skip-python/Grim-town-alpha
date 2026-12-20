class_name Player
extends CharacterBody3D
## First-person player: WASD to walk, Shift to run, mouse to look, left click to shoot,
## right click to aim, 1 to 6 or the wheel to change weapon, R to reload, X for the silencer,
## E to say hi or to use what you look at, F to drag a body, Q to put the weapon away,
## Space to jump or climb over something, C or Ctrl to crouch, L for the torch.

const EYE := 1.68
const SENSITIVITY := 0.0024
const FOV := 72.0
const AIM_FOV := 52.0
const LOW := 1.02               # eyes when crouching

var game: Node3D
var info: Dictionary
var camera: Camera3D
var weapon: Weapon
var aiming := false
var friend: Friend             # my body
var gesture := 0
var busy := false              # typing, or in a menu
var slow := 1.0                # in the water, or carrying something heavy
var dragging: Npc              # a body
var _by := ""                  # what I hold it by
var _down := 0.0
var _drag_sound: AudioStreamPlayer

var _watching: Friend

var crouching := false
var torch := false
var _duck := 0.0
var _shape: CollisionShape3D
var _fall := 0.0               # speed upwards
var _air := false              # jumping or falling
var _on_top := false           # standing on something that is not the ground
var _climb := {}               # over something: from, top, to, time, long
var _dip := 0.0                # knees that give way when landing
var _dip_speed := 0.0
var _steps := 0.0
var winded := 0.0                  # out of breath after running: 0 not at all, 1 gasping
var _lungs := AudioStreamPlayer.new()
var _next_breath := 0.0
var _breathing_in := true
var _moved := 0.0
var _tilt := 0.0
var _lamp: SpotLight3D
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

	var shape := CollisionShape3D.new()
	_shape = shape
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
	camera.doppler_tracking = Camera3D.DOPPLER_TRACKING_PHYSICS_STEP
	camera.fov = FOV
	camera.near = 0.03
	camera.top_level = true
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.attributes = _eye
	_eye.auto_exposure_scale = 0.22
	_eye.auto_exposure_speed = 1.1
	_eye.auto_exposure_min_sensitivity = 150.0
	_eye.auto_exposure_max_sensitivity = 420.0
	add_child(camera)
	camera.make_current()
	_lamp = SpotLight3D.new()
	_lamp.light_color = Color(1.0, 0.95, 0.84)
	_lamp.light_energy = 7.0
	_lamp.spot_range = 26.0
	_lamp.spot_angle = 27.0
	_lamp.spot_angle_attenuation = 0.7
	_lamp.shadow_enabled = true
	_lamp.light_cull_mask = 0xFFFFF & ~4         # not on what I hold: that is far too close
	_lamp.shadow_caster_mask = 0xFFFFF & ~8
	_lamp.light_volumetric_fog_energy = 0.6
	_lamp.position = Vector3(0.17, -0.16, -0.05)
	_lamp.visible = false
	camera.add_child(_lamp)
	weapon = Weapon.new()
	camera.add_child(weapon)
	weapon.setup(self)
	_drag_sound = AudioStreamPlayer.new()
	_drag_sound.stream = load("res://sounds/drag.wav")
	add_child(_drag_sound)
	Gore.here.bloody_hands.connect(weapon.bloody)


func _unhandled_input(event: InputEvent) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and captured and game.wheel and game.wheel.open:
		game.wheel.point(event.relative)
	elif event is InputEventMouseMotion and captured:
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
			aiming = event.pressed and weapon.current != Weapon.KNIFE
			if event.pressed and captured and weapon.current == Weapon.KNIFE:
				weapon.melee.throw_knife()
		elif event.pressed and captured and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_next_weapon(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif event is InputEventKey and event.physical_keycode == KEY_Q and not event.pressed:
		if game.wheel and game.wheel.open:
			game.wheel.choose()
		elif _q_at >= 0.0:
			weapon.put_away(not weapon.away)        # only a short press
		_q_at = -1.0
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
			KEY_7, KEY_KP_7: weapon.select(Weapon.KNIFE)
			KEY_8, KEY_KP_8: weapon.select(Weapon.SMG)
			KEY_9, KEY_KP_9: weapon.select(Weapon.REVOLVER)
			KEY_0, KEY_KP_0: weapon.select(Weapon.SNIPER)
			KEY_X: weapon.silencer()
			KEY_V: weapon._extras.change(false)
			KEY_B: weapon._extras.change(true)
			KEY_F: drag()
			KEY_Q: _q_at = 0.0
			KEY_E: game.use()
			KEY_R: weapon.reload()
			KEY_SPACE: jump()
			KEY_C: crouching = not crouching
			KEY_L: light()
			KEY_F1: game.show_help()
			KEY_H when Net.online: gesture = Friend.NOTHING if gesture == Friend.HANDS_UP else Friend.HANDS_UP
			KEY_G when Net.online: gesture = Friend.NOTHING if gesture == Friend.DANCE else Friend.DANCE
			KEY_T when Net.online:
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


## Take hold of the nearest body by a wrist or an ankle, or let go of it.
func drag() -> void:
	if dragging:
		dragging = null
		return
	if is_down():
		return
	var found := corpse()
	if found.is_empty():
		return
	dragging = found[0]
	_by = found[1]
	if not dragging.body._wound_a.is_empty() or dragging.body.cut:
		weapon.bloody(0.22)


## [who, part] of a body within reach, or nothing.
func corpse() -> Array:
	var best := []
	var least := 1.7
	for p: Npc in game.people:
		if p.state != Npc.State.DEAD or p.body.doll == null or p.alight or p.middle_of().distance_to(global_position) > 3.0:
			continue
		for part: String in ["forearm_L", "forearm_R", "shin_L", "shin_R", "chest"]:
			var node := p.body.doll.get_node_or_null(part) as PhysicalBone3D
			if node == null or node.collision_layer == 0:
				continue
			var to := node.global_position - global_position
			var far := (to * Vector3(1, 0.5, 1)).length() + (0.5 if part == "chest" else 0.0)
			var ahead := (to * Vector3(1, 0, 1)).normalized().dot(Vector3(-sin(_yaw), 0, -cos(_yaw)))
			if far < least and ahead > 0.3:
				least = far
				best = [p, part]
	return best


func _pull(delta: float) -> void:
	if not is_instance_valid(dragging) or dragging.body.doll == null or dragging.state != Npc.State.DEAD or is_down() or dragging.middle_of().distance_to(global_position) > 3.2:
		dragging = null
		return
	var hand := global_position + Vector3(-sin(_yaw), 0, -cos(_yaw)) * 0.75 + Vector3(0, 0.62, 0)
	Net.drag(dragging, _by, hand)
	if Vector2(velocity.x, velocity.z).length() > 0.4:
		_drag_sound.volume_db = -14.0
		if not _drag_sound.playing:
			_drag_sound.play(randf() * 2.0)
	elif _drag_sound.playing:
		_drag_sound.volume_db -= delta * 60.0
		if _drag_sound.volume_db < -50.0:
			_drag_sound.stop()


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


## Somebody gives me a push.
func knock(dir: Vector3) -> void:
	velocity += dir.normalized() * 5.5
	shake(0.035)


## Somebody hurts me: the head jerks.
func flinch(hard := 1.0) -> void:
	recoil(0.02 * hard)
	_yaw += randfn(0, 0.025 * hard)
	_tilt += (0.06 if randf() < 0.5 else -0.06) * hard
	shake(0.02 * hard)


func light() -> void:
	torch = not torch
	_lamp.visible = torch
	Gore.here.sound("sounds/switch.wav", camera.global_position, -14.0, 1.4)


## Space: over what is in the way, or else a small jump.
func jump() -> void:
	if is_down() or _climb or _air or dragging or busy:
		return
	_climb = _way_over()
	if _climb:
		gesture = Friend.NOTHING
		Gore.here.sound("sounds/fall_road.wav", global_position, -14.0, 1.5)
	elif crouching:
		crouching = false
	else:
		_fall = 3.8
		_air = true


## Something up to the chest, with room above it: how to get over or on top of it.
func _way_over() -> Dictionary:
	var ahead := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var space := get_world_3d().direct_space_state
	var near := INF
	for high: float in [0.42, 0.75, 1.05]:
		var from := global_position + Vector3(0, high, 0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + ahead * 1.1, 1))
		if hit:
			near = minf(near, from.distance_to(hit.position))
	if near == INF:
		return {}
	var over := global_position + ahead * (near + 0.22)
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(over + Vector3(0, 1.6, 0), over + Vector3(0, 0.3, 0), 1))
	if not down or down.normal.y < 0.6:
		return {}
	var top: Vector3 = down.position
	var high := top.y - global_position.y
	if high < 0.3 or high > 1.4 or not _fits(top + Vector3(0, 0.05, 0), 1.05):
		return {}
	var to := top
	for far: float in [0.55, 0.8, 1.1, 1.4, 1.8]:
		var place := top + ahead * far
		place.y = top.y - high
		place.y = game.ground_height(place)
		if place.y < top.y - 0.25 and _fits(place + Vector3(0, 0.06, 0), 1.3):
			var line := PhysicsRayQueryParameters3D.create(top + Vector3(0, 0.5, 0), place + Vector3(0, high * 0.5 + 0.5, 0), 1 | Pane.LAYER)
			if space.intersect_ray(line).is_empty():
				to = place
				break
	return {"from": global_position, "top": top + Vector3(0, 0.04, 0), "to": to, "time": 0.0, "long": 0.45 + high * 0.28 + top.distance_to(to) * 0.1}


func _fits(at: Vector3, high: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.24
	c.height = high
	q.shape = c
	q.transform.origin = at + Vector3(0, high / 2, 0)
	q.collision_mask = 1 | Pane.LAYER
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Climbing, jumping and falling. Returns whether the legs are in the air.
func _up_and_down(delta: float) -> bool:
	if _climb:
		_climb.time += delta
		var t := clampf(float(_climb.time) / float(_climb.long), 0.0, 1.0)
		var up := smoothstep(0.0, 0.5, t)
		var over := smoothstep(0.25, 1.0, t)
		var at: Vector3 = (_climb.from as Vector3).lerp(_climb.top, smoothstep(0.15, 0.6, t)) if t < 0.6 else (_climb.top as Vector3).lerp(_climb.to, smoothstep(0.6, 1.0, t))
		at.y = lerpf(_climb.from.y, _climb.top.y, up) if t < 0.6 else lerpf(_climb.top.y, _climb.to.y, pow((t - 0.6) / 0.4, 2.0))
		velocity = (_climb.to - _climb.from) * Vector3(1, 0, 1) / float(_climb.long)
		global_position = at
		_tilt = sin(over * PI) * 0.09
		if t >= 1.0:
			_on_top = _climb.to.y > game.ground_height(at) + 0.08
			_dip_speed = -1.1
			velocity *= 0.6
			_climb = {}
		return true
	var ground: float = game.ground_height(global_position)
	if not _air and not _on_top:
		global_position.y = lerpf(global_position.y, ground, 1.0 - exp(-14.0 * delta))
		return false
	var feet := global_position
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3(0, 0.45, 0), feet + Vector3(0, -3.5, 0), 1))
	var floor_ := maxf(ground, hit.position.y if hit else ground)
	_fall -= 13.0 * delta
	global_position.y += _fall * delta
	if global_position.y <= floor_:
		if _air:
			_dip_speed = minf(_fall * 0.45, 0.0)
			Gore.here.sound("sounds/fall_road.wav", feet, -16.0, 1.4)
		global_position.y = floor_
		_fall = 0.0
		_air = false
		_on_top = floor_ > ground + 0.08
	elif global_position.y > floor_ + 0.08:
		_air = true
	return _air


## Lower, unless there is something above.
func _bend(delta: float) -> void:
	var low := crouching or (Input.is_physical_key_pressed(KEY_CTRL) and not busy) or not _climb.is_empty()
	if not low and _duck > 0.5 and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.6, 0), global_position + Vector3(0, 1.85, 0), 1)):
		low = true
	_duck = move_toward(_duck, 1.0 if low else 0.0, delta * 5.0)
	var tall: float = lerpf(info.height, 1.15, _duck)
	var capsule := _shape.shape as CapsuleShape3D
	if absf(capsule.height - tall) > 0.01:
		capsule.height = tall
		_shape.position.y = tall / 2


func low() -> bool:
	return _duck > 0.5


## An explosion nearby.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## The view jumps up and comes back, except for `stay`.
func recoil(amount: float, stay := 0.0) -> void:
	_recoil += amount
	_pitch = minf(_pitch + stay, 1.5)
	_yaw += randfn(0, amount * 0.25 + stay * 0.6)


func _process(delta: float) -> void:
	_breathe(delta)
	if friend and (Net.online or is_down() or _hidden):
		_hidden = is_down() or gesture != Friend.NOTHING
		weapon.visible = not _hidden
	if _q_at >= 0.0 and game.wheel and not game.wheel.open:
		_q_at += delta
		if _q_at > 0.16 and not is_down() and not busy and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			game.wheel.show_up()
	elif game.wheel and game.wheel.open and (Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or is_down()):
		game.wheel.open = false
		_q_at = -1.0
	_down = move_toward(_down, 1.0 if dragging else 0.0, delta * 4.0)
	if is_down():
		_look_from_outside()
		return
	_watching = null
	_recoil = lerpf(_recoil, 0.0, 1.0 - exp(-9.0 * delta))
	# the camera follows the smoothed (interpolated) body every frame
	camera.global_position = get_global_transform_interpolated().origin + Vector3(0, lerpf(EYE, LOW, smoothstep(0.0, 1.0, _duck)), 0)
	_shake = lerpf(_shake, 0.0, 1.0 - exp(-4.0 * delta))
	var time := Time.get_ticks_msec() / 1000.0
	var shaken := Vector3(sin(time * 47.0), sin(time * 39.0 + 1.0), sin(time * 33.0 + 2.0)) * _shake
	var step := _walk_along(delta)
	_assist(delta)
	camera.global_basis = Basis.from_euler(Vector3(_pitch + _recoil, _yaw, 0) + shaken + step)
	camera.fov = lerpf(FOV + (16.0 if Settings.body_cam == 2 else 0.0), 32.0 if weapon.current == Weapon.SNIPER else AIM_FOV, weapon.aim_amount())
	_eye.auto_exposure_enabled = Settings.body_cam == 2 or Settings.gray       # dark inside, the windows burn white; the camera needs a moment
	_eye.exposure_multiplier = Settings.brightness
	_eye.auto_exposure_scale = 0.22 * Settings.brightness             # the camera that sets itself aims brighter too
	_eye.auto_exposure_max_sensitivity = 240.0         # how bright a view may count as, so how far the picture may go down: a sun in a puddle must not turn it all dark
	_sharpen(delta)


var _hidden := false
var _q_at := -1.0                  # how long Q has been down


## The head goes along with every step, leans into a turn and dips after a jump. Returns how it is turned.
## Through the sniper scope the view leans towards the nearest head or chest near the middle (in the settings).
func _assist(delta: float) -> void:
	if not Settings.sniper_assist or weapon.current != Weapon.SNIPER or weapon.aim_amount() < 0.9:
		return
	var eye := camera.global_position
	var ahead := -camera.global_basis.z
	var best := Vector3.ZERO
	var closest := deg_to_rad(3.5)
	for p: Npc in game.targets():
		if not p.visible or p.state == Npc.State.DEAD or p.stashed or (p is Friend and (p as Friend).mine):
			continue
		var chest := p.middle_of()
		if chest.distance_to(eye) > 300.0:
			continue
		var spots := [chest] if p.body.doll else [chest + Vector3(0, 0.48, 0), chest]
		for i in spots.size():
			var angle := ahead.angle_to((spots[i] as Vector3) - eye) * (0.8 if i == 0 and spots.size() == 2 else 1.0)
			if angle < closest:
				closest = angle
				best = spots[i]
	if best == Vector3.ZERO:
		return
	var ray := PhysicsRayQueryParameters3D.create(eye, best, Ragdoll.WORLD)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return                                         # behind a wall: no help
	var d := best - eye
	var pull := 1.0 - exp(-4.0 * delta)
	_yaw += angle_difference(_yaw, atan2(-d.x, -d.z)) * pull
	_pitch = lerpf(_pitch, atan2(d.y, Vector2(d.x, d.z).length()) - _recoil, pull)


func _walk_along(delta: float) -> Vector3:
	var much: float = Settings.movement * [1.0, 1.25, 1.8][Settings.body_cam]
	var flat := Vector3(velocity.x, 0, velocity.z)
	var speed := 0.0 if _air or _climb else flat.length()
	_moved = lerpf(_moved, speed, 1.0 - exp(-8.0 * delta))
	var stride := 0.72 + 0.11 * _moved             # metres for one step
	_steps += _moved * delta / stride * PI
	var size := minf(_moved / 2.6, 1.7) * (1.0 - 0.7 * weapon.aim_amount()) * much
	var right := Vector3(cos(_yaw), 0, -sin(_yaw))
	_dip_speed += (-_dip * 130.0 - _dip_speed * 16.0) * delta
	_dip = clampf(_dip + _dip_speed * delta, -0.35, 0.1)
	var breath := sin(Time.get_ticks_msec() / 1000.0 * 1.5) * 0.004 * much
	camera.global_position += Vector3(0, -absf(sin(_steps)) * 0.034 * size + 0.017 * size + _dip * much + breath, 0) + right * sin(_steps) * 0.016 * size
	var side := flat.dot(right) / 5.2
	_tilt = lerpf(_tilt, -side * 0.035 * much, 1.0 - exp(-5.0 * delta))
	var chest := 2.2 if Settings.body_cam == 2 else 1.0               # a camera on the chest rolls with the shoulders
	return Vector3(sin(_steps * 2.0) * 0.0035 * size, cos(_steps) * 0.0022 * size * chest, _tilt + sin(_steps) * 0.0045 * size * chest)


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
		crouching = false
		_climb = {}
		_air = false
		_on_top = false
		_fall = 0.0
		return
	_bend(delta)
	if _climb:
		_up_and_down(delta)
		return
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length()
	if busy:
		input = Vector2.ZERO
	if input != Vector2.ZERO and gesture == Friend.DANCE:
		gesture = Friend.NOTHING
	var running := Input.is_physical_key_pressed(KEY_SHIFT) and not aiming and not dragging and not low() and slow >= 1.0
	var speed := (5.2 if running else 1.25 if dragging else 1.3 if low() else 1.6 if aiming else 2.6) * slow
	winded = clampf(winded + delta * (0.075 if running and input != Vector2.ZERO else -0.045), 0.0, 1.0)
	if dragging:
		_pull(delta)
		if not dragging:
			_drag_sound.stop()
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, _yaw)
	velocity = velocity.lerp(dir * speed, 1.0 - exp((-2.5 if _air else -12.0) * delta))
	velocity.y = 0
	move_and_slide()
	for i in get_slide_collision_count():        # whoever lies in the way gets shoved a little
		var bump := get_slide_collision(i)
		if bump.get_collider() is Npc and velocity.length() + dir.length() > 0.4:
			Net.bump(bump.get_collider())
		var part := bump.get_collider() as PhysicalBone3D
		if part:
			part.apply_impulse(-bump.get_normal() * Vector3(1, 0.2, 1) * speed * 1.4, bump.get_position() - part.global_position)
	if not _up_and_down(delta):
		Gore.here.walk(self, _yaw)


## After running you hear yourself breathe: faster and louder the longer you ran, slowing as you get your breath back.
func _breathe(delta: float) -> void:
	_next_breath -= delta
	if winded < 0.2 or _next_breath > 0.0 or is_down():
		return
	if _lungs.get_parent() == null:
		_lungs.bus = &"World"
		add_child(_lungs)
	var hard := smoothstep(0.2, 1.0, winded)
	_lungs.stream = load("res://sounds/body/breath_%s_%d.wav" % ["in" if _breathing_in else "out", randi_range(0, 2)])
	_lungs.volume_db = lerpf(-26.0, -9.0, hard)
	_lungs.pitch_scale = randf_range(0.95, 1.05) * lerpf(1.0, 1.12, hard)
	_lungs.play()
	_next_breath = lerpf(1.3, 0.62, hard) * (0.85 if _breathing_in else 1.15) * randf_range(0.92, 1.08)
	_breathing_in = not _breathing_in
