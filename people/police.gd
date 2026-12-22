class_name Police
extends Node3D
## The police and the ambulance: they come when somebody phoned, by car where there are streets, and leave when it is
## over. The host decides; what there is to see happens on every PC (tell_all).

enum { QUIET, CALLED, COMING, HERE, LEAVING }

const SHOWN := ["_drive", "_gone", "_bag", "_tell", "_door"]
const LANE := 20.6
const COPS := ["Police_Male_05", "Police_Female_01", "Police_Male_05", "Police_Female_01"]
const MEDICS := ["Medical_Female_02", "Medical_Male_02"]

var game: Node3D
var now := QUIET
var wanted := {}                    # player number -> true
var cops: Array[Officer] = []
var medics: Array[Officer] = []
var rides := {}                     # which -> {car, curve, at, goal, speed, done, out, leaving}
var last_seen := Vector3.ZERO       # where they look for somebody
var unseen := 0.0
var _wait := 0.0
var _since := 0.0
var _wave := 0
var _rest := 0.0                    # not again right away
var _at_work := 0.0
var _ambulance := 0                 # 0 not needed, 1 on its way, 2 at work, 3 leaving
var _medic_wait := 0.0
var _left := 0
var _warned_at := -100.0
var bags: Array[Node3D] = []        # people walk around them


func take(who: Officer) -> void:
	who.police = self
	var group := medics if who.medic else cops
	who.rank = group.size()
	group.append(who)
	if not who.medic:
		who.arm()
	who.rest()


static func on() -> bool:
	return bool(Net.rules.get("police", true)) if Net.online else Settings.police and not Zombies.on


## Something everybody has to see.
func tell_all(what: StringName, args := []) -> void:
	callv(what, args)
	if Net.hosting:
		Net.tell_police(what, args)


func _tell(text: String) -> void:
	game.tell(text)


# -- what they know -------------------------------------------------------------------------------------------

func players() -> Array:
	return game.friends.values() if game.friends else [game.me]


func player_of(number: int) -> Friend:
	if number < 0:
		return null
	for f: Friend in players():
		if f.number == number and not f.down():
			return f
	return null


func has_gun(f: Friend) -> bool:
	return not f.away and f.gesture == Friend.NOTHING


func is_wanted(f: Friend) -> bool:
	return wanted.has(f.number)


func want(f: Friend) -> void:
	if not wanted.has(f.number):
		wanted[f.number] = true
		_since = 0.0
	last_seen = f.global_position
	unseen = 0.0


func spotted(f: Friend) -> void:
	if is_wanted(f):
		last_seen = f.global_position
		unseen = 0.0
	elif has_gun(f) and (game.quiet_for() < 6.0 or f.aiming):
		want(f)


func warn() -> void:
	var time := Time.get_ticks_msec() / 1000.0
	if time - _warned_at > 12.0:
		_warned_at = time
		tell_all("_tell", ["Put the weapon away (Q), or they shoot"])


func heard(from: Vector3) -> void:
	if unseen > 2.0 or wanted.is_empty():
		last_seen = from


func look_for(who: Officer, tries: int) -> Vector3:
	if tries <= 1:
		return game.town.free_near(last_seen + Vector3(who.rank % 2, 0, who.rank / 2) * 1.2)
	return _near(10.0 + tries * 4.0)


func walk_round() -> Vector3:
	return _near(18.0)


func _near(far: float) -> Vector3:
	for i in 12:
		var place: Vector3 = game.random_place()
		if place.distance_to(last_seen) < far:
			return place
	return game.random_place()


## Somewhere that far from them, where one can see them from.
func close_to(at: Vector3, far: float) -> Vector3:
	var map := get_world_3d().navigation_map
	var best := at
	for i in 8:
		var turn := randf() * TAU
		var place := NavigationServer3D.map_get_closest_point(map, at + Vector3(sin(turn), 0, cos(turn)) * far)
		if absf(place.y - at.y) > 1.5:
			continue
		best = place
		if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(place + Vector3(0, 1.3, 0), at + Vector3(0, 1.4, 0), Ragdoll.WORLD)).is_empty():
			return place
	return best


# -- coming and going -----------------------------------------------------------------------------------------

func phoned(who: Npc) -> void:
	if not on() or now != QUIET or _rest > 0.0:
		return
	now = CALLED
	_wait = 11.0
	wanted.clear()
	last_seen = game.nearest_player(who.global_position) if game.quiet_for() < 30.0 else who.global_position
	tell_all("_tell", ["Somebody called the police"])


func _process(delta: float) -> void:
	for which: String in rides.keys():
		_roll(which, delta)
	if Net.joined or not game.ready_to_play:
		return
	_rest -= delta
	_wait -= delta
	match now:
		CALLED:
			if _wait < 0.0:
				_wave = 0
				_send_wave()
		COMING, HERE:
			_watch_over(delta)
		LEAVING:
			if _all_gone(cops):
				_clear_cars("cop")
				now = QUIET
	_care_for_bodies(delta)


func _send_wave() -> void:
	_since = 0.0
	unseen = 0.0
	_wave += 1
	now = COMING if _wave == 1 else HERE
	for i in 2:                                     # one of them may still lie there from last time
		var c := cops[(_wave - 1) * 2 + i]
		if c.duty:
			c.off_duty()
	if game.town.inside:
		for i in 2:
			cops[(_wave - 1) * 2 + i].send(_out_of_sight())
		now = HERE
		return
	_call_car("cop%d" % _wave, last_seen)


func _out_of_sight() -> Vector3:
	var best := Vector3.INF
	for i in 40:
		var place: Vector3 = game.random_place()
		if not game.seen(place) and place.distance_to(last_seen) > 12.0 and (best == Vector3.INF or place.distance_to(last_seen) < best.distance_to(last_seen)):
			best = place
	return best if best != Vector3.INF else game.far_place() if Net.online else game.random_place()


func _watch_over(delta: float) -> void:
	for k in _wave:
		var which := "cop%d" % (k + 1)
		var ride: Dictionary = rides.get(which, {})
		if ride and ride.done and not ride.out:
			ride.out = true
			now = HERE
			for i in 2:
				var door := "DoorFL" if i == 0 else "DoorFR"
				tell_all("_door", [which, door, true])
				if not ride.car.wreck:
					cops[k * 2 + i].send(game.town.free_near(ride.car.beside(door)))
	if now == COMING:
		return
	_since += delta
	unseen += delta
	var fit := cops.filter(func(c: Officer) -> bool: return c.duty and c.state != Npc.State.DEAD)
	for number: int in wanted.keys():               # dead, or gone
		if players().any(func(f: Friend) -> bool: return f.number == number and f.state != Npc.State.DEAD):
			continue
		wanted.erase(number)
		if wanted.is_empty() and fit:
			fit[0].speak("cop_calm", 2.0)
	if wanted and _wave < 2 and (_since > 28.0 or fit.is_empty()) and unseen < 25.0:
		_send_wave()
		return
	if rides.values().any(func(r: Dictionary) -> bool: return not r.out and not r.leaving and r.car.kind == "cop"):
		return                                       # more of them are on their way
	if fit.is_empty():
		tell_all("_tell", ["You beat the police. Nobody else is coming for now"])
		_go_home(60.0)
	elif wanted and unseen > 40.0:
		tell_all("_tell", ["They have lost you"])
		fit[0].speak("cop_lost", 4.0)
		_go_home(25.0)
	elif wanted.is_empty() and _since > 35.0 and game.quiet_for() > 15.0:
		fit[0].speak("cop_calm", 4.0)
		tell_all("_tell", ["The police are leaving"])
		_go_home(25.0)


func _go_home(rest: float) -> void:
	now = LEAVING
	_rest = rest
	wanted.clear()
	for c in cops:
		if c.duty:
			c._busy = 0.0
			c.going = true
			c._show("_aims", [-1])


## The living ones have left. The dead lie there until the ambulance takes them, or nobody looks any more.
func _all_gone(who: Array[Officer]) -> bool:
	return not who.any(func(c: Officer) -> bool: return c.duty and c.state != Npc.State.DEAD)


## Back to the car they came with, or anywhere if there is none.
func door_for(who: Officer) -> Vector3:
	var ride: Dictionary = rides.get("ambulance" if who.medic else "cop%d" % (who.rank / 2 + 1), {})
	if not ride or ride.car.wreck:
		return Vector3.INF
	return game.town.free_near(ride.car.beside("DoorFL" if who.rank % 2 == 0 else "DoorFR"))


func _clear_cars(like: String) -> void:
	for which: String in rides.keys():
		if which.begins_with(like) and not rides[which].leaving:
			rides[which].leaving = true
			_leave(which, 4.5 if which == "cop2" else 1.2)


func _leave(which: String, time: float) -> void:
	for door: String in ["DoorFL", "DoorFR"]:
		tell_all("_door", [which, door, false])
	await get_tree().create_timer(time, false).timeout
	if not rides.has(which):
		return
	var car: Car = rides[which].car
	if car.wreck:
		while game.seen(car.global_position):
			await get_tree().create_timer(2.0, false).timeout
		tell_all("_gone", [which])
	else:
		tell_all("_drive", [which, -1, 0.0])


# -- driving --------------------------------------------------------------------------------------------------

## From the edge of town, around the square this way or the other, and out again.
static func way(clockwise: bool) -> Curve3D:
	var ring: Array[Vector3] = [Vector3(LANE, 0, LANE), Vector3(-LANE, 0, LANE), Vector3(-LANE, 0, -LANE)]
	if not clockwise:
		ring.reverse()
	var points: Array[Vector3] = [Vector3(3, 0, -94.5), Vector3(21.0, 0, -94.5), Vector3(LANE, 0, -LANE)]
	points.append_array(ring)
	points.append_array([Vector3(LANE, 0, -LANE), Vector3(23.5, 0, -36.0), Vector3(23.5, 0, -92.0), Vector3(3, 0, -92.0)] as Array[Vector3])
	var curve := Curve3D.new()
	curve.bake_interval = 0.5
	curve.add_point(points[0])
	for i in range(1, points.size() - 1):
		var a := (points[i] - points[i - 1]).normalized()
		var b := (points[i + 1] - points[i]).normalized()
		var r := 4.2
		curve.add_point(points[i] - a * r, Vector3.ZERO, a * r * 0.55)
		curve.add_point(points[i] + b * r, -b * r * 0.55, Vector3.ZERO)
	curve.add_point(points[-1])
	return curve


## Would it stand on a crossing? People walk there, and there is no way around it.
func _in_the_way(curve: Curve3D, s: float) -> bool:
	var map := get_world_3d().navigation_map
	for back: float in [-5.0, -3.5, -2.0, -0.5, 1.0, 2.5, 4.0]:
		var at := curve.sample_baked(s + back) + Vector3(0, 0.28, 0)
		var on := NavigationServer3D.map_get_closest_point(map, at)
		if Vector2(on.x - at.x, on.z - at.z).length() < 0.5:
			return true
	return false


## The car stops on the road close to that place, but not next to it.
func _call_car(which: String, to: Vector3) -> void:
	var best := INF
	var stop := 100.0
	var around := 0
	for w in 2:
		var curve := way(w == 0)
		var s := 80.0
		while s < curve.get_baked_length() - 85.0:
			var at := curve.sample_baked(s)
			var cost := absf(at.distance_to(to) - 13.0) + s * 0.03 + (1000.0 if _blocked(curve, s, which) else 0.0) + (60.0 if _in_the_way(curve, s) else 0.0)
			if cost < best:
				best = cost
				stop = s
				around = w
			s += 1.0
	tell_all("_drive", [which, around, stop])


## Is another car on the way there?
func _blocked(curve: Curve3D, until: float, which: String) -> bool:
	for other: String in rides:
		if other == which:
			continue
		var there: Vector3 = rides[other].car.global_position
		var s := curve.get_closest_offset(there)
		if s < until + 7.0 and curve.sample_baked(s).distance_to(there) < 2.2:
			return true
	return false


func _drive(which: String, around: int, stop: float) -> void:
	if around < 0:
		if rides.has(which):
			rides[which].goal = rides[which].curve.get_baked_length()
			rides[which].done = false
			rides[which].leaving = true
			rides[which].car.siren = false
			rides[which].car.drive(true, false)
		return
	_gone(which)
	var car := Car.make("ambulance" if which == "ambulance" else "cop", 3)
	add_child(car)
	car.drive(true)
	rides[which] = {"car": car, "curve": way(around == 0), "at": 3.0, "goal": stop, "speed": 12.0, "done": false, "out": false, "leaving": false}
	_roll(which, 0.0)


func _door(which: String, door: String, yes: bool) -> void:
	if rides.has(which):
		rides[which].car.open(door, yes)


func _gone(which: String) -> void:
	if rides.has(which):
		rides[which].car.queue_free()
		rides.erase(which)


func _roll(which: String, delta: float) -> void:
	var ride: Dictionary = rides[which]
	var car: Car = ride.car
	if ride.done or car.wreck:
		ride.done = true
		car.speed = 0.0
		return
	var curve: Curve3D = ride.curve
	var long := curve.get_baked_length()
	var left: float = ride.goal - ride.at
	var ahead := (curve.sample_baked(ride.at + 7.0) - curve.sample_baked(ride.at + 4.0)).normalized()
	var here := (curve.sample_baked(ride.at + 1.0) - curve.sample_baked(maxf(ride.at - 2.0, 0.0))).normalized()
	var top := 15.0 if ahead.dot(here) > 0.985 or ahead == Vector3.ZERO else 7.0
	if ride.leaving:
		top = minf(top, 9.0)
	if ride.goal < long - 1.0:
		top = minf(top, sqrt(2.0 * 5.5 * maxf(left, 0.0)) + 0.3)
		if ride.speed > 9.0 and left < 12.0 and not ride.has("braked"):
			ride.braked = true
			Gore.here.sound("sounds/skid.wav", car.global_position, -2.0, 1.0)
	ride.speed = move_toward(ride.speed, top, delta * (9.0 if top < ride.speed else 4.0))
	ride.at = minf(ride.at + ride.speed * delta, ride.goal)
	var front := curve.sample_baked(minf(ride.at + 1.4, long))
	var back := curve.sample_baked(maxf(ride.at - 1.4, 0.0))
	if front.distance_to(back) > 0.5:
		car.look_at_from_position((front + back) / 2.0, front + (front - back), Vector3.UP)
	car.speed = ride.speed
	_out_of_the_way(car, ride.speed)
	if ride.at >= ride.goal - 0.02:
		ride.done = true
		if ride.goal >= long - 1.0:
			_gone(which)
		else:
			car.drive(false)
			car.siren = true                       # the lights stay on


## People jump aside, and the player gets pushed.
func _out_of_the_way(car: Car, speed: float) -> void:
	if speed < 1.0:
		return
	var back := car.global_transform.affine_inverse()
	var half := car.long_() / 2
	if not Net.joined:
		for p: Npc in game.people:
			if not p.visible or p.body.doll or p.global_position.distance_squared_to(car.global_position) > 90.0:
				continue
			var l := back * p.global_position
			if absf(l.x) < 1.6 and l.z < half and l.z > -half - 5.5:
				p.global_position += car.global_basis.x * (1.0 if l.x >= 0.0 else -1.0) * get_process_delta_time() * 5.0
				if p.state < Npc.State.FLEE and not p.officer and randf() < 0.1:
					p.panic()
	var mine: Player = game.player
	if not mine.is_down():
		var l := back * mine.global_position
		if absf(l.x) < 1.35 and absf(l.y) < 0.6 and l.z < half and l.z > -half - 0.5 and Vector2(mine.velocity.x, mine.velocity.z).length() < 5.4:
			mine.knock(car.global_basis.x * (1.0 if l.x >= 0.0 else -1.0))


# -- the ambulance ----------------------------------------------------------------------------------------------

## The bodies that they can get to.
func dead() -> Array:
	return game.people.filter(func(p: Npc) -> bool:
		if p.state != Npc.State.DEAD or p.body.doll == null or p.stashed or p.alight or p == game.player.dragging:
			return false
		var at := p.middle_of()
		return at.y < 2.0 and (game.town.inside or maxf(absf(at.x), absf(at.z)) < 45.0))


func next_body(who: Officer) -> Npc:
	var best: Npc = null
	for p: Npc in dead() if _left > 0 else []:
		if not medics.any(func(m: Officer) -> bool: return m.patient == p) and (best == null or p.middle_of().distance_to(who.global_position) < best.middle_of().distance_to(who.global_position)):
			best = p
	if best:
		_left -= 1
	return best


func medics_run() -> void:
	if _ambulance != 2:
		return
	if medics.any(func(m: Officer) -> bool: return m.patient != null and m.fit()) and game.quiet_for() > 3.0:
		for m in medics:                               # one of them is still busy
			if m.duty and m.patient == null:
				m._busy = 0.0
				m.going = true
		return
	_ambulance = 3
	for m in medics:
		if m.duty:
			m._busy = 0.0
			m.going = true
			m.patient = null


func _care_for_bodies(delta: float) -> void:
	for c: Officer in cops + medics:                   # nobody took them along
		if c.duty and c.state == Npc.State.DEAD and now == QUIET and (_ambulance == 0 or c.medic) and Time.get_ticks_msec() - c._died_at > 90000 and not game.seen(c.middle_of()):
			c.off_duty()
		elif c.duty and c.stashed:
			c.off_duty()
	if not on():
		return
	match _ambulance:
		0:
			var need: bool = now == QUIET and game.quiet_for() > 24.0 and game._loud_at > 0.0
			_medic_wait = _medic_wait + delta if need else 0.0
			if _medic_wait > 8.0:
				_medic_wait = 0.0
				var all := dead()
				if all.is_empty():
					return
				_left = 8
				_at_work = 0.0
				_ambulance = 1
				last_seen = all.pick_random().middle_of()
				for m in medics:
					if m.duty:
						m.off_duty()
				if game.town.inside:
					for m in medics:
						m.send(_out_of_sight())
					_ambulance = 2
				else:
					_call_car("ambulance", last_seen)
		1:
			var ride: Dictionary = rides.get("ambulance", {})
			if not ride or ride.done:
				_ambulance = 2
				for i in 2:
					var door := "DoorFL" if i == 0 else "DoorFR"
					tell_all("_door", ["ambulance", door, true])
					if ride and not ride.car.wreck:
						medics[i].send(game.town.free_near(ride.car.beside(door)))
		2:
			_at_work += delta
			if _all_gone(medics):
				_ambulance = 3
			elif _at_work > 75.0:                     # whatever they cannot get to stays where it is
				_ambulance = 3
				for m in medics:
					if m.duty:
						m._busy = 0.0
						m.going = true
						m.patient = null
		3:
			if _all_gone(medics):
				_clear_cars("ambulance")
				if not rides.has("ambulance"):
					_ambulance = 0


## A black bag in the place of a body. It goes when nobody looks.
func _bag(id: int, at: Vector3, yaw: float) -> void:
	var who: Npc = game.by_id(id)
	if who == null:
		return
	who._hide_away()
	var bag := MeshInstance3D.new()
	var shape := CapsuleMesh.new()
	shape.radius = 0.27
	shape.height = 1.95
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.012, 0.012, 0.014)
	m.roughness = 0.38
	var rough := FastNoiseLite.new()
	rough.frequency = 0.02
	var folds := NoiseTexture2D.new()
	folds.noise = rough
	folds.as_normal_map = true
	folds.bump_strength = 14.0
	folds.seamless = true
	m.normal_enabled = true
	m.normal_texture = folds
	m.uv1_scale = Vector3(2, 2, 2)
	shape.material = m
	bag.mesh = shape
	add_child(bag)
	bag.global_position = Vector3(at.x, game.ground_height(at) + 0.13, at.z)
	bag.rotation = Vector3(PI / 2, yaw, 0)
	bag.scale = Vector3(1, 1, 0.5)
	var zip := MeshInstance3D.new()
	var line := BoxMesh.new()
	line.size = Vector3(0.010, 1.5, 0.02)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.22, 0.22, 0.22)
	metal.metallic = 0.8
	metal.roughness = 0.4
	line.material = metal
	zip.mesh = line
	zip.position.z = -0.268
	bag.add_child(zip)
	bags.append(bag)
	Gore.here.sound("sounds/drag.wav", at, -8.0, 1.4)
	await get_tree().create_timer(25.0, false).timeout
	var camera := get_viewport().get_camera_3d()
	while camera and camera.is_position_in_frustum(bag.global_position) and bag.global_position.distance_to(camera.global_position) < 60.0:
		await get_tree().create_timer(1.5, false).timeout
		camera = get_viewport().get_camera_3d()
	bags.erase(bag)
	bag.queue_free()
