class_name Officer
extends Npc
## A policeman or a medic. people/police.gd says when they come and what they know; this is how they look around,
## run, aim and kneel. Only the host decides, the others see it through _show.

var medic := false
var police: Police
var duty := false                  # here, and at work
var going := false                 # back to the car
var rank := 0                      # which of them
var patient: Npc                   # whom the medic is busy with

var _hold := Hold.new()
var _gun: Node3D
var _drawn := false
var _aiming_at := -1               # number of a player
var _aim := Vector3.FORWARD
var _flash := OmniLight3D.new()
var _fired_at := -10.0
var _next := 0.0
var _shots := 0
var _shoot_in := 1.0
var _warned := 0.0
var _busy := 0.0
var _search := 0
var _kneels := false
var _radio := randf_range(6.0, 20.0)   # crackle from the radio on their shoulder


func _init() -> void:
	officer = true


func arm() -> void:
	_gun = Weapon.model_of(Weapon.PISTOL)
	_gun.visible = false
	add_child(_gun)
	_gun.top_level = true
	_hold.body = body
	_hold.gun = _gun
	_hold.amount = 0.0
	body.skeleton.add_child(_hold)
	_flash.light_color = Color(1.0, 0.75, 0.4)
	_flash.light_energy = 1.6
	_flash.omni_range = 7.0
	_flash.visible = false
	add_child(_flash)
	_flash.top_level = true


func fit() -> bool:
	return state < State.STUNNED and not alight and not wounded


## To work, from here.
func send(place: Vector3) -> void:
	health = 100
	wounded = ""
	bleeding = 0.0
	duty = true
	going = false
	patient = null
	pooled = false
	_kneels = false
	_warned = 0.0
	_shots = 0
	_search = 0
	_busy = 0.0
	_shoot_in = randf_range(0.8, 1.6)
	process_mode = Node.PROCESS_MODE_INHERIT
	_show("_anew", [place])
	if not medic:
		_show("_draw", [true])


func off_duty() -> void:
	duty = false
	going = false
	if body.doll or state == State.DEAD:
		if not stashed:
			_show("_hide_away")
	_show("_draw", [false])
	rest()


func _process(delta: float) -> void:
	super(delta)
	if medic:
		return
	var up := body.doll == null and state != State.GETUP
	_hold.amount = move_toward(_hold.amount, 1.0 if _drawn and up else 0.0, delta * 4.0)
	_hold.active = up and _hold.amount > 0.0
	_hold.kick = maxf(0.0, _hold.kick - delta * 6.0)
	var them: Friend = police.player_of(_aiming_at) if police else null
	_hold.ready_amount = move_toward(_hold.ready_amount, 1.0 if them else 0.25, delta * 5.0)
	var want := -global_basis.z
	if them:
		want = (them.middle_of() + Vector3(0, 0.25, 0) - global_position - Vector3(0, 1.4, 0)).normalized()
	_aim = _aim.slerp(want, 1.0 - exp(-9.0 * delta)).normalized() if _aim.dot(want) > -0.95 else want
	_hold.aim = _aim
	_gun.visible = _drawn and up and _hold.amount > 0.5
	_flash.visible = Time.get_ticks_msec() / 1000.0 - _fired_at < 0.05


func muzzle() -> Vector3:
	return _gun.global_transform * Weapon.muzzle_of(Weapon.PISTOL) if _gun.visible else global_position + Vector3(0, 1.4, 0)


# -- what everybody sees -------------------------------------------------------------------------------------

func _draw(yes: bool) -> void:
	_drawn = yes and not medic
	_aiming_at = -1


func _aims(at: int) -> void:
	_aiming_at = at


func _fires(end: Vector3, normal: Vector3) -> void:
	_fired_at = Time.get_ticks_msec() / 1000.0
	_hold.kick = 1.0
	var from := muzzle()
	_flash.global_position = from
	Gore.here.sound("weapon/shot.wav", from, 8.0, randf_range(0.9, 1.0))
	game.player.weapon._birds(from, end)
	if normal != Vector3.ZERO:
		game.player.weapon._impact(end, normal)
	var ear: Vector3 = game.player.camera.global_position         # a bullet that only just missed
	var near := Geometry3D.get_closest_point_to_segment(ear, from, end)
	var miss := near.distance_to(ear)
	if miss < 5.0 and near.distance_to(from) > 3.0 and near.distance_to(end) > 0.5 and not game.player.is_down():
		# faster than sound: the crack where it passed you, then the whizz of the air it tore, when close enough
		Gore.here.sound("weapon/crack_%d.wav" % randi_range(0, 2), near, 4.0 - miss * 2.0, randf_range(0.92, 1.08), &"Guns", 3.0)
		if miss < 2.0:
			var by := Gore.here.sound("weapon/whizz_%d.wav" % randi_range(0, 2), near, 2.0 - miss * 3.0, randf_range(0.9, 1.1), &"Guns", 2.0)
			by.global_position = near + (end - from).normalized() * 0.6
		if miss < 1.4:
			game.player.shake(0.012)


## Orders to you go through the megaphone now and then.
func _speak(kind: String, which: int, loud: float, name_: int) -> void:
	_words.megaphone = not medic and kind in ["cop_stop", "cop_lost"] and randf() < 0.5
	super(kind, which, loud, name_)


# -- thinking -----------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	super(delta)
	if not duty or Net.joined or police == null:
		return
	if state == State.DEAD or not fit():
		if _aiming_at >= 0:
			_show("_aims", [-1])
		return
	_shoot_in -= delta
	_busy -= delta
	_radio -= delta
	if _radio < 0.0:
		_radio = randf_range(9.0, 26.0)
		if visible and global_position.distance_to(game.player.global_position) < 30.0:
			var r := Gore.here.sound("sounds/radio_chatter_%d.wav" % randi_range(0, 3), global_position + Vector3(0, 1.45, 0), -9.0, randf_range(0.95, 1.05), &"Voices", 2.5)
			r.reparent(self)
	_next -= delta
	if _next > 0.0:
		return
	_next = 0.2
	if going:
		_back()
	elif medic:
		_care()
	else:
		_guard()


## Run or walk somewhere. Not again and again: finding a way is slow.
func go(to: Vector3, fast: bool) -> void:
	_pick_gait("run" if fast else "walk")
	if state != State.WALK or _agent.target_position.distance_to(to) > 1.5:
		_agent.target_position = to
		_stuck_time = 0.0
		_stuck_pos = global_position
	state = State.WALK
	_face = Vector3.ZERO


func stand(at: Vector3) -> void:
	state = State.IDLE
	_timer = 5.0
	_face = at


func arrived() -> bool:
	return state != State.WALK or _agent.is_navigation_finished()


func eyes() -> Vector3:
	return global_position + Vector3(0, 1.6, 0)


func clear_to(place: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eyes(), place, Ragdoll.WORLD)).is_empty()


## Can this player be seen from here?
func sees(them: Friend) -> bool:
	if them.down():
		return false
	var head := them.global_position + Vector3(0, 0.95 if them.low else 1.6, 0)
	var to := head - eyes()
	var far := to.length()
	if far > 48.0 or far > 5.0 and (to * Vector3(1, 0, 1)).normalized().dot(-global_basis.z) < (-0.2 if police.wanted else 0.15):
		return false
	return clear_to(head)


func _guard() -> void:
	var them: Friend = null
	for f: Friend in police.players():
		if sees(f) and (them == null or f.global_position.distance_to(global_position) < them.global_position.distance_to(global_position)):
			them = f
	if them:
		police.spotted(them)
	if them and police.is_wanted(them):
		_fight(them)
		return
	if them and police.has_gun(them):
		if _warned <= 0.0:
			speak("cop_stop", 6.0, true)
			police.warn()
		_warned += 0.2
		if _aiming_at != them.number:
			_show("_aims", [them.number])
		stand(them.global_position)
		if _warned > 3.6:
			police.want(them)
		return
	if _aiming_at >= 0:
		_show("_aims", [-1])
	_warned = maxf(0.0, _warned - 0.05)
	if police.wanted:                                     # where were they last?
		if arrived():
			_search += 1
			go(police.look_for(self, _search), _search <= 2)
			if _search == 3:
				speak("cop_lost", 2.0)
	elif arrived() and _timer < 3.0:
		go(police.walk_round(), false)


func _fight(them: Friend) -> void:
	_search = 0
	var far := global_position.distance_to(them.global_position)
	if _aiming_at != them.number:
		_show("_aims", [them.number])
		_shoot_in = maxf(_shoot_in, randf_range(0.5, 1.0))
		if randf() < 0.4:
			speak("cop_fight", 4.0)
	if state == State.WALK and not arrived() and (_shots <= 0 and far > 5.5 or far > 26.0):           # on the way to a better place
		return
	if far > 26.0:
		go(police.close_to(them.global_position, 12.0), true)
		return
	if _shots <= 0:
		_shots = randi_range(3, 6)
		if randf() < 0.6:
			go(police.close_to(them.global_position, clampf(far * 0.8, 6.0, 14.0)), true)
			_shots = -_shots                  # shoot when there
			return
	if _shots < 0:
		_shots = -_shots
	stand(them.global_position)
	if _shoot_in < 0.0 and _hold.ready_amount > 0.9:
		_shoot_in = randf_range(0.55, 1.15)
		_shots -= 1
		_shoot(them, far)


## Most shots miss, and more of them the farther away and the faster you are.
func _shoot(them: Friend, far: float) -> void:
	var chest: Vector3 = them.body.pose()[them.body.skeleton.find_bone("chest")].origin
	var from := muzzle()
	var chance := clampf(0.72 - far * 0.022, 0.14, 0.62)
	if them.going.length() > 3.4:
		chance *= 0.45
	elif them.going.length() > 1.0:
		chance *= 0.75
	if them.low:
		chance *= 0.75
	var aim := chest + Vector3(randfn(0, 0.05), randfn(-0.05, 0.06), randfn(0, 0.05))
	if randf() > chance:
		var side := (chest - from).cross(Vector3.UP).normalized()
		aim = chest + side * randf_range(0.35, 0.8) * (1.0 if randf() < 0.5 else -1.0) + Vector3(0, randf_range(-0.5, 0.6), 0)
	var dir := (aim - from).normalized()
	var wall: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 80.0, Ragdoll.WORLD))
	var reach: float = from.distance_to(wall.position) if wall else 80.0
	for p: Npc in game.people:                # not while somebody stands in between
		if p != self and p.state != State.DEAD and p.visible:
			var mid := p.middle_of()
			if Geometry3D.get_closest_point_to_segment(mid, from, from + dir * minf(reach, far)).distance_to(mid) < 0.45:
				_shoot_in = 0.3
				return
	_show("_fires", [from + dir * reach, wall.normal if wall else Vector3.ZERO])
	game.shot_heard(from, 45.0)
	for hit: Dictionary in them.body.trace(from, dir, reach):
		if hit.group != 0:
			hit.power = 0.4                  # (Net wants it between 0.4 and 1.6)
			them.shot(hit, dir, 0)
			break


# -- a medic ---------------------------------------------------------------------------------------------------

func _care() -> void:
	if patient and (patient.state != State.DEAD or patient.stashed or patient.body.doll == null):
		patient = null
		_kneels = false
	if patient == null:
		patient = police.next_body(self)
		if patient == null:
			police.medics_run()
			return
		_kneels = false
		_busy = 60.0                        # seconds to get there
	var at := patient.middle_of()
	if not _kneels and ((at - global_position) * Vector3(1, 0, 1)).length() > 1.4:
		if _busy < 0.0:
			patient = null                      # no way to them
			return
		go(at, true)
		if arrived():
			stand(at)
		return
	if not _kneels:
		_kneels = true
		_busy = randf_range(6.0, 8.0)
		speak("medic", 1.0)
	stand(at)
	if _busy <= 0.0:
		_kneels = false
		police.tell_all("_bag", [patient.net_id, at, randf() * TAU])
		patient = null


func _play(anim: String, speed := 1.0) -> void:
	super("moves/kneel" if _kneels and anim == "idle" else anim, speed)


func _back() -> void:
	_kneels = false
	var to := police.door_for(self)
	if to == Vector3.INF:                   # no car: on foot, until nobody looks
		if not game.seen(global_position):
			off_duty()
		elif arrived():
			go(game.random_place(), false)
	elif global_position.distance_to(to) < 1.6 or _busy < -45.0 or arrived() and global_position.distance_to(to) < 4.5:
		off_duty()
	else:
		go(to, medic)


# -- they do not do what other people do ---------------------------------------------------------------------

func _stroll() -> void:
	state = State.IDLE
	_timer = 1.0
	_face = Vector3.ZERO
	_gait = "walk"


func _arrived() -> void:
	state = State.IDLE
	_timer = 1.0 if medic else randf_range(3.5, 7.0)


func _run_away() -> void:
	_stroll()


func panic() -> void:
	if medic and police:
		police.medics_run()


func witness() -> void:
	pass


func hear(from: Vector3, _later := 0.0) -> void:
	if police and duty:
		police.heard(from)
		if medic and game.quiet_for() < 1.0:
			police.medics_run()


func can_chat() -> bool:
	return false


func player_near() -> void:
	pass


func greet() -> void:
	if fit():
		speak("medic" if medic else "cop_calm")


func _cripple(_hit: Dictionary, _dir: Vector3) -> void:
	pass


func _limp(speed: Vector3, at: Vector3, impulse: Vector3) -> void:
	if body.doll == null and _gun and _gun.visible:          # the pistol falls
		var lies := _gun.global_transform
		var down := Vector3(lies.origin.x, game.ground_height(global_position) + 0.025, lies.origin.z)
		var left := Weapon.model_of(Weapon.PISTOL)
		Gore.here.add_child(left)
		left.global_transform = lies
		var fall := left.create_tween().set_parallel()
		fall.tween_property(left, "global_position", down + Vector3(randfn(0, 0.2), 0, randfn(0, 0.2)), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_property(left, "rotation", Vector3(PI / 2, randf() * TAU, 0), 0.45)
		get_tree().create_timer(120.0).timeout.connect(func() -> void:
			if is_instance_valid(left):
				left.queue_free())
	super(speed, at, impulse)


func _come_back(_l: int) -> void:
	pass


func renew() -> void:
	off_duty()
