class_name Friend
extends Npc
## The body of a player in a game with others. Everybody has one for every player, also for themselves:
## your own is only a shadow, until you are hit hard enough to fall.

const BYTES := 18
enum { NOTHING, HANDS_UP, DANCE }

var number := 1                  # whose it is
var seat := 0
var mine := false
var weapon := 0
var gesture := NOTHING
var aiming := false
var pitch := 0.0
var yaw := 0.0
var going := Vector3.ZERO
var moves := 0                   # times that the game, not the player, put them somewhere

var _hold := Hold.new()
var _guns: Array[Node3D] = []
var _tag := Label3D.new()
var _flash := OmniLight3D.new()
var _wires: MeshInstance3D
var _wire_time := 0.0
var _wire_to: Npc
var _wire_end := Vector3.ZERO
var silenced := false
var away := false                # the weapon is put away
var low := false                 # crouching
var torch := false
var own: OwnBody                 # what I see of it myself
var _lamp: SpotLight3D
var _stream: CPUParticles3D
var _roar: AudioStreamPlayer3D
var _shot_at := -10.0
var _hurt_at := -100.0
var _healing := 0.0
var _seen := true
var _changed := true


func join_in(p_game: Node3D, p_number: int, who: Dictionary) -> void:
	number = p_number
	mine = number == Net.me
	seat = who.seat
	net_id = 1000 + seat
	var looks := Person.info_of(who.head).duplicate()
	looks.clothes = who.clothes
	setup(p_game, looks, who.name)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	collision_layer = 0 if mine else 2
	_agent.avoidance_enabled = false
	if not mine:
		var obstacle := NavigationObstacle3D.new()
		obstacle.radius = 0.5
		add_child(obstacle)
	_hold.body = body
	body.skeleton.add_child(_hold)
	for i in Weapon.COUNT:
		var gun := Weapon.model_of(i)
		gun.visible = false
		add_child(gun)
		gun.top_level = true
		_guns.append(gun)
		for m: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
			if mine:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				m.layers = 8
	_tag.text = who.name
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.fixed_size = true
	_tag.pixel_size = 0.0006
	_tag.font_size = 40
	_tag.outline_size = 12
	_tag.modulate = [Color(1, 0.85, 0.4), Color(0.5, 0.85, 1), Color(0.6, 1, 0.55), Color(1, 0.6, 0.85)][seat]
	_tag.visible = not mine
	add_child(_tag)
	_flash.light_color = Color(1.0, 0.75, 0.4)
	_flash.light_energy = 1.6
	_flash.omni_range = 7.0
	_flash.visible = false
	add_child(_flash)
	_flash.top_level = true
	if mine:
		own = OwnBody.new(self)
		add_child(own)
	else:
		_lamp = SpotLight3D.new()
		_lamp.light_color = Color(1.0, 0.95, 0.84)
		_lamp.light_energy = 6.0
		_lamp.spot_range = 22.0
		_lamp.spot_angle = 27.0
		_lamp.visible = false
		add_child(_lamp)
		_lamp.top_level = true


## Lying on the ground or getting up: not in control.
func down() -> bool:
	return body.doll != null or state == State.GETUP


# -- where they are ----------------------------------------------------------------------------------------

func write() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	Net.put_place(b, global_position)
	b.put_16(roundi(wrapf(yaw, -PI, PI) * 10000.0))
	b.put_16(roundi(pitch * 10000.0))
	b.put_16(roundi(clampf(going.x, -60, 60) * 500.0))
	b.put_16(roundi(clampf(going.z, -60, 60) * 500.0))
	b.put_u8(weapon)
	b.put_u8(gesture | (4 if aiming else 0) | (8 if silenced else 0) | (16 if away else 0) | (32 if low else 0) | (64 if torch else 0))
	b.put_u8(moves % 256)
	b.put_u8(0)
	return b.data_array


func read(bytes: PackedByteArray, time: float) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	var place := Net.get_place(b)
	var turned := b.get_16() / 10000.0
	var data := {"pitch": clampf(b.get_16() / 10000.0, -1.5, 1.5)}
	data.going = Vector3(b.get_16() / 500.0, 0, b.get_16() / 500.0)
	data.weapon = mini(b.get_u8(), Weapon.COUNT - 1)
	var flags := b.get_u8()
	data.gesture = flags & 3
	data.aiming = flags & 4 != 0
	data.silenced = flags & 8 != 0
	data.away = flags & 16 != 0
	data.low = flags & 32 != 0
	data.torch = flags & 64 != 0
	if b.get_u8() == moves % 256:            # or it is from before they were moved
		_track.add(time, place, turned, data)


func _process(delta: float) -> void:
	var lying := down()
	if not lying:
		if mine:
			var player: Player = game.player
			global_position = player.get_global_transform_interpolated().origin
			yaw = player._yaw
			pitch = player._pitch
			going = player.velocity
			weapon = player.weapon.current
			aiming = player.aiming
			silenced = player.weapon.silenced
			away = player.weapon.away and player.weapon._gone > 0.8
			low = player.low()
			torch = player.torch
			gesture = player.gesture
		elif _track.at(Net.now() - NetTrack.BEHIND):
			global_position = _track.place
			yaw = _track.yaw
			for key: String in _track.data:
				set(key, _track.data[key])
		_walk(delta)
		if not mine:
			Gore.here.walk(self, yaw)
	_dress_up(lying)
	if own:
		own.show_me(lying, delta)
	if _lamp:
		_lamp.visible = torch and not lying
		if _lamp.visible:
			_lamp.global_transform = Transform3D(Basis.looking_at(_hold.aim, Vector3.UP if absf(_hold.aim.y) < 0.95 else Vector3.RIGHT), global_position + Vector3(0, 1.35, 0))
	_hold.active = not lying
	_hold.aim = Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	_hold.weapon = weapon
	var time := Time.get_ticks_msec() / 1000.0
	var alert := aiming or time - _shot_at < 2.5
	_hold.ready_amount = move_toward(_hold.ready_amount, 1.0 if alert else 0.0, delta * 7.0)
	_hold.up_amount = move_toward(_hold.up_amount, 1.0 if gesture == HANDS_UP else 0.0, delta * 4.0)
	_hold.amount = move_toward(_hold.amount, 0.0 if gesture == DANCE or away and gesture != HANDS_UP else 1.0, delta * 4.0)
	_hold.kick = maxf(0.0, _hold.kick - delta * 6.0)
	_hold.gun = _guns[weapon]
	for i in Weapon.COUNT:
		_guns[i].visible = i == weapon and not lying and gesture == NOTHING and not away
	if weapon in Weapon.TUBES:
		_guns[weapon].get_node("Silencer").visible = silenced
	_flash.visible = time - _shot_at < 0.05 and (weapon in [Weapon.SHOTGUN, Weapon.RIFLE, Weapon.SMG, Weapon.REVOLVER, Weapon.SNIPER, Weapon.MG, Weapon.PISTOL]) and not (silenced and weapon in Weapon.TUBES)
	if _stream:
		_stream.emitting = weapon == Weapon.FLAMER and time - _shot_at < 0.3 and not lying
		if _stream.emitting:
			_stream.global_transform = Transform3D(Basis.looking_at(_hold.aim, Vector3.UP if absf(_hold.aim.y) < 0.95 else Vector3.RIGHT), muzzle())
		elif _roar.playing:
			_roar.stop()
	_tag.global_position = (middle_of() + Vector3.UP * 0.5) if lying else global_position + Vector3.UP * (float(info.height) + 0.22)
	_tag.text = person_name + ("   (down)" if state == State.DEAD else "")
	if _wire_time > 0.0:
		_wire_time -= delta
		_wires.visible = _wire_time > 0.0 and not lying
		if _wires.visible:
			if _wire_to and is_instance_valid(_wire_to) and _wire_to.body.doll:
				_wire_end = _wire_end.lerp(_wire_to.middle_of(), 0.25)
			_wires.mesh = Weapon.wires(muzzle(), _wire_end, get_viewport().get_camera_3d())


func _walk(delta: float) -> void:
	var speed := going.length()
	var facing := yaw
	var backwards := false
	if speed > 0.4:          # the legs go where they walk, the arms where they look
		var off := wrapf(atan2(-going.x, -going.z) - yaw, -PI, PI)
		backwards = absf(off) > 1.9
		var turn := wrapf(off + PI, -PI, PI) if backwards else off
		facing = yaw + (clampf(turn, -0.75, 0.75) if mine else turn)
	rotation.y = lerp_angle(rotation.y, facing, 1.0 - exp(-12.0 * delta))
	var anim := "idle"
	var pace := 1.0
	if low:
		anim = "moves/sneak"
		pace = clampf(speed / float(Person.moves().sneak), 0.0, 1.7) * (-1.0 if backwards else 1.0) if speed > 0.2 else 0.0
	elif speed > 0.4:
		anim = "run" if speed > 3.4 else "walk"
		pace = clampf(speed / float(info[anim + "_speed"]), 0.5, 1.8) * (-1.0 if backwards else 1.0)
	elif gesture == DANCE:
		anim = "moves/dance"
	_anim.speed_scale = pace
	if _anim.assigned_animation != anim:
		_anim.play(anim, 0.2)


## My own body only shows when I can see it from outside.
func _dress_up(lying: bool) -> void:
	if not mine or (_seen == lying and not _changed):
		return
	_seen = lying
	_changed = false
	body.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lying else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	body.mesh.layers = 2 if lying else 8          # (my torch goes through it)
	for node in body._extra:
		if is_instance_valid(node):
			node.visible = lying


func muzzle() -> Vector3:
	var gun := _guns[weapon]
	return gun.global_transform * Weapon.muzzle_of(weapon)


# -- shooting ------------------------------------------------------------------------------------------------

## They fired, on another PC.
func fire(shot: Dictionary) -> void:
	weapon = shot.weapon
	_shot_at = Time.get_ticks_msec() / 1000.0
	_hold.ready_amount = 1.0
	_hold.kick = 1.0
	var from := muzzle()
	match shot.weapon:
		Weapon.KNIFE when shot.stain > 0.5:
			_fly(shot)
		Weapon.GRENADE when shot.stain > 0.5:
			_fly(shot)
		Weapon.KNIFE, Weapon.BAT, Weapon.SPIKED, Weapon.AXE, Weapon.GRENADE:
			Gore.here.sound("weapon/whoosh.wav", from, -6.0, randf_range(0.9, 1.1))
		Weapon.SAW:
			Gore.here.sound("weapon/saw.wav", from, 0.0, randf_range(0.95, 1.05))
		Weapon.PISTOL, Weapon.RIFLE, Weapon.SMG, Weapon.REVOLVER, Weapon.SNIPER, Weapon.MG:
			silenced = shot.silenced
			_flash.global_position = from
			var quiet: bool = silenced and shot.weapon in Weapon.TUBES
			Gore.here.sound("weapon/%s.wav" % ("silenced" if quiet else String(Weapon.BULLET[shot.weapon].sound)), from, -8.0 if quiet else 10.0, randf_range(0.95, 1.05))
			game.player.weapon._birds(from, shot.end)
			if shot.normal != Vector3.ZERO:
				game.player.weapon._impact(shot.end, shot.normal)
				if shot.stain > 0.0:
					Blood.here.mist(shot.end, shot.normal, (shot.end - from).normalized(), clampf(shot.stain, 0.1, 0.6) * 0.5, 0.6)
		Weapon.SHOTGUN:
			_flash.global_position = from
			Gore.here.sound("weapon/shotgun.wav", from, 12.0, randf_range(0.95, 1.05))
			var loud := true
			for hole: Array in shot.holes:
				game.player.weapon._birds(from, hole[0])
				game.player.weapon._impact(hole[0], hole[1], loud)
				loud = false
		Weapon.FLAMER:
			if not _stream:
				_stream = Flames.stream()
				add_child(_stream)
				_roar = AudioStreamPlayer3D.new()
				_roar.stream = load("res://sounds/flames.wav")
				_roar.unit_size = 8.0
				add_child(_roar)
			if not _roar.playing:
				_roar.play()
			_stream.lifetime = clampf(shot.from.distance_to(shot.end) / 12.5, 0.12, 0.5)
			for hole: Array in shot.holes:
				Flames.patch(hole[0], hole[1], number)
		Weapon.TASER:
			Gore.here.sound("sounds/taser.wav", from, 4.0)
			_wire_to = game.by_id(shot.target)
			_wire_end = shot.end
			_wire_time = 3.6 if _wire_to else 0.5
			if not _wires:
				_wires = Weapon.wire_node()
				add_child(_wires)
		Weapon.RPG:
			Gore.here.sound("sounds/rocket.wav", from, 10.0)
			Rocket.new().launch(game, game.player.weapon.warhead(), shot.from, (shot.end - shot.from).normalized(), self)


func _fly(shot: Dictionary) -> void:
	Gore.here.sound("weapon/whoosh.wav", shot.from, -8.0, 1.3)
	Thrown.new().launch(game, shot.weapon, shot.from, (shot.end as Vector3).limit_length(30.0), self, false)


# -- getting hurt ---------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if body.doll and Net.joined:
		body.doll.follow(body.skeleton)
		return
	if alight and not Net.joined:
		_hurt_at = Time.get_ticks_msec() / 1000.0
		_burn(delta)
	if state == State.STUNNED:
		_timer -= delta
		if _twitch > 0.0:
			_twitch -= delta
			body.doll.twitch(0.55 * minf(_twitch, 1.0))
		elif _timer < 0.0:
			_get_up()
	elif state == State.GETUP:
		_timer -= delta
		if _timer < 0.0:
			_shape.disabled = false
			_anim.speed_scale = 1.0
			state = State.IDLE
	elif state != State.DEAD and health < 100 and not Net.joined and Time.get_ticks_msec() / 1000.0 - _hurt_at > 4.0:
		_healing += delta * 10.0
		if _healing > 1.0:
			_healing -= 1.0
			health += 1
			if health == 100 and not body._wound_a.is_empty() and body.cut.is_empty():
				_show("_patched")


## Chosen in the settings: everything still hurts, but nothing kills or tears apart.
func spared() -> bool:
	return mine and Settings.cant_die and not Net.online and state != State.DEAD


func _is_spared() -> bool:
	return spared()


func die(at: Vector3, impulse: Vector3) -> void:
	if not spared():
		super(at, impulse)
		return
	health = 10
	_knocked_down(at, impulse)


func blast(center: Vector3, by := Net.me) -> void:
	var distance := middle_of().distance_to(center)
	if not spared():
		super(center, by)
	elif distance < 9.0:
		health = maxi(health - roundi(90.0 - distance * 10.0), 10)
		_knocked_down(center, Vector3.ZERO)
		body.doll.blast(center, 15.0 if distance < 6.0 else 7.0)


func _burn(delta: float) -> void:
	if spared():
		health = maxi(health, 12)
	super(delta)


func _knocked_down(at: Vector3, impulse: Vector3) -> void:
	_hurt_at = Time.get_ticks_msec() / 1000.0
	if body.doll == null:
		_fall(at, impulse)
	state = State.STUNNED
	_twitch = 0.0
	_timer = randf_range(1.5, 2.5)


func _wound(hit: Dictionary, dir: Vector3) -> void:
	if spared():
		Gore.here.spray(hit.from, -dir, 0.35)
		Gore.here.sound("sounds/gore_1.mp3", hit.from, 0.0, randf_range(0.9, 1.15))
		game.ouch()
		return
	super(hit, dir)
	_changed = true                # what was added to the body has to be shown or hidden as well
	if mine:
		game.ouch()


func hurt(hit: Dictionary, dir: Vector3, by: int) -> void:
	_hurt_at = Time.get_ticks_msec() / 1000.0
	if spared():
		health = maxi(health - (60 if hit.group == 0 else 25), 10)
		return
	super(hit, dir, by)


func _limp(speed: Vector3, at: Vector3, impulse: Vector3) -> void:
	if own:
		own.show_me(true, 0.0)
	if body.doll == null:
		moves += 1
		velocity = going
	super(going if speed == Vector3.ZERO else speed, at, impulse)
	if mine:
		game.ouch()


func _torn(damage: Dictionary) -> void:
	super(damage)
	_changed = true


func _rise(clip: String, place: Vector3, p_yaw: float) -> void:
	super(clip, place, p_yaw)
	moves += 1
	yaw = p_yaw
	_stand_up_at(place, p_yaw)


func _anew(place: Vector3) -> void:
	super(place)
	moves += 1
	_agent.avoidance_enabled = false
	health = 100
	_stand_up_at(place, yaw)


func _stand_up_at(place: Vector3, p_yaw: float) -> void:
	if mine:
		var player: Player = game.player
		player.global_position = place
		player.velocity = Vector3.ZERO
		player._yaw = p_yaw
		player._pitch = 0.0
		player.gesture = NOTHING
		player.reset_physics_interpolation()


func come_back(place: Vector3) -> void:
	health = 100
	_show("_anew", [place])


## A friend helped them to their feet.
func help_up() -> void:
	if state != State.DEAD or not body.doll:
		return
	health = 60
	_hurt_at = Time.get_ticks_msec() / 1000.0
	_show("_patched")
	_get_up()


func _patched() -> void:
	_life += 1
	body.heal()


func _catch_fire() -> void:
	super()
	_changed = true
	if mine:
		game.ouch()


func _cripple(_hit: Dictionary, _dir: Vector3) -> void:
	pass


func _come_back(life: int) -> void:
	if not Net.online:
		game.lost()
		return
	if Net.rules.death != "respawn":
		return
	await get_tree().create_timer(5.0).timeout
	if life == _life and state == State.DEAD:
		come_back(game.far_place())


# a player decides for themselves what to do

func _stroll() -> void:
	state = State.IDLE
	_gait = "idle"


func speak(_kind: String, _loud := 0.0, _at_once := false, _to: Npc = null) -> void:
	pass


func panic() -> void:
	pass


func witness() -> void:
	pass


func hear(_from: Vector3, _later := 0.0) -> void:
	pass
