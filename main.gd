extends Node3D
## Sets up the sky, the town, the townspeople and the player.

signal paused                  # the player pressed Esc (start.gd shows the menu)
signal died                    # alone: this town is over

var town: Town
var player: Player
var look: Look
var _crowd_at := -10000
var birds: Birds
var people: Array[Npc] = []
var friends := {}              # in a game with others: number -> Friend, my own body too
var wheel: Wheel
var me: Friend                 # my own body
var chat: Chat
var weather: Weather
var police: Police
var ready_to_play := false
var capture_mouse := true      # off while the main menu is in front

var hud := CanvasLayer.new()

var _counter: Label
var _hint: Label
var _ammo: Label
var _fps: Label
var _dot: ColorRect
var _red := ShaderMaterial.new()
var _hurt: ColorRect
var _hit := 0.0
var daze := 0.0                 # seeing double: 0 not, 1 badly
var cam: BodyCam
var _weak := 0.0
var _heart: AudioStreamPlayer
var _beat := 0.0
var _help: Label
var _help_for := 45.0
var _news := ""                  # a line in the middle, for a while
var _news_for := 0.0
var _state: Label
var _helping := 0.0
var _corpse := false
const RESIDENTS := 11            # on the ground floors; the pool lives upstairs
const BODIES := 10               # so many stay where they lie

var _tick := 2.0
var _loud_at := -1000.0          # when it was last dangerous, in seconds
var _slow_until := 0
var _slow_again := 0
var _looked: Thing


func _ready() -> void:
	add_to_group("game")
	town = Town.make(Net.rules.get("map", "town") if Net.online else Settings.map)
	look = Look.new()
	add_child(look)
	add_child(town)
	Room.game = null
	set_process(false)
	await town.build()
	add_child(Gore.new())
	add_child(Casings.new())
	var acoustics := Acoustics.new()
	add_child(acoustics)
	await acoustics.setup(self)
	Room.game = self
	_hud()

	var infos := Person.infos()
	player = Player.new()
	player.position = start_place(Net.players[Net.me].seat) if Net.online else town.start(0) + Vector3(2.4 if not town.inside else 0.0, 0, 0)
	add_child(player)
	player.setup(self, Person.info_of(Net.players[Net.me].head if Net.online else Settings.head))
	acoustics.hear_with(player.camera)
	if Net.online:
		_bring_friends()
	else:
		me = Friend.new()
		me.position = player.position
		add_child(me)
		me.join_in(self, Net.me, {"seat": 0, "name": "You", "head": Settings.head, "clothes": Settings.clothes})
		player.friend = me

	player.weapon.fired.connect(_on_shot)
	wheel = Wheel.new()
	hud.add_child(wheel)
	wheel.setup(player.weapon)

	# the navigation map needs a moment before it can be asked for places
	var map := get_world_3d().navigation_map
	while NavigationServer3D.map_get_iteration_id(map) == 0 or not town.ready_to_walk():
		await get_tree().physics_frame
	town.progress = 0.6
	var cast := Net.cast
	if not Net.online:
		var names := {"female": Npc.NAMES.female.duplicate(), "male": Npc.NAMES.male.duplicate()}
		cast = []
		infos.shuffle()
		for info: Dictionary in infos:
			if info.name != Settings.head and not info.name in Npc.CLEANERS + Police.COPS + Police.MEDICS and cast.size() < (town.crowd if town.inside else town.crowd - RESIDENTS - Npc.POOL):
				cast.append([info.name, names[info.sex].pop_back()])
		if not town.inside:
			cast.append_array(Npc.residents(RESIDENTS + Npc.POOL, names))
		cast.append_array(Npc.on_call(names))
	police = Police.new()
	police.game = self
	add_child(police)
	for who: Array in cast:
		var special: int = who[2] if who.size() > 2 else 0
		var npc: Npc = Officer.new() if special <= -3 else Npc.new()
		if npc is Officer:
			(npc as Officer).medic = special == -4
		npc.net_id = people.size()
		npc.position = town.random_place()
		npc.rotation.y = randf() * TAU
		add_child(npc)
		var info := Person.info_of(who[0])
		if who.size() > 2:
			info.clothes = who[3]
		npc.setup(self, info, who[1])
		if npc is Officer:
			police.take(npc)
		elif special == -2:
			npc.cleaner = true
			npc.rest()
		elif who.size() > 2 and not town.inside:
			if int(who[2]) < 0:
				npc.rest()
			else:
				var ground := town.flats.filter(func(f: Flat) -> bool: return (f.room as Apartments).storey == 0)
				npc.move_in(ground[int(who[2]) % ground.size()])
		people.append(npc)
		if people.size() % 3 == 0:
			town.progress = lerpf(0.6, 0.95, float(people.size()) / cast.size())
			await get_tree().process_frame
	await Gore.here.warm_up(player.camera, people[0])
	town.stains()
	_make_friends()
	if Town.kind == "town":
		weather = Weather.new()
		weather.look = look
		add_child(weather)
		birds = Birds.new()
		birds.game = self
		add_child(birds)
		var around := Ambience.new()
		around.game = self
		add_child(around)
		var inside := BuildingSounds.new()
		inside.game = self
		add_child(inside)
	if not OS.get_cmdline_user_args():
		player.weapon.away = true        # a quiet day, so far
		player.weapon._gone = 1.0
		_as_last_time()
	for p in people:              # the insides of everybody, made now: later each one costs a stutter
		p.body.get_ready()
	await Gore.here.drain(func(left: float) -> void: town.progress = lerpf(0.95, 1.0, 1.0 - left))
	ready_to_play = true
	town.progress = 1.0
	set_process(true)
	if Butcher.on and not Net.online and Town.kind in ["town", "night"]:
		var butcher := Butcher.new()
		butcher.game = self
		add_child(butcher)
	elif Zombies.on and not Net.online:
		var zombies := Zombies.new()
		zombies.game = self
		add_child(zombies)
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Everybody has somebody to call for.
func _make_friends() -> void:
	var left := people.filter(func(p: Npc) -> bool: return not p.cleaner and not p.officer)
	while left.size() > 1:
		var one: Npc = left.pop_back()
		var same := left.filter(func(p: Npc) -> bool: return p.home == one.home and p.pooled == one.pooled)
		if same.is_empty():
			same = left.filter(func(p: Npc) -> bool: return not p.pooled)
		if same.is_empty():
			continue
		var other: Npc = same.pick_random()
		left.erase(other)
		one.mate = other
		other.mate = one


## Everybody who could have a gun in their hands, for those who watch out: where, where they look, gun, aiming.
func armed() -> Array:
	if friends.is_empty():
		var gun := player.weapon
		if me.down():
			return []
		return [{"at": player.global_position, "dir": -player.camera.global_basis.z, "gun": not gun.away and not player.dragging, "aiming": player.aiming, "weapon": gun.current}]
	return friends.values().filter(func(f: Friend) -> bool: return not f.down()).map(func(f: Friend) -> Dictionary:
		return {"at": f.global_position, "dir": Vector3(-sin(f.yaw) * cos(f.pitch), sin(f.pitch), -cos(f.yaw) * cos(f.pitch)), "gun": not f.away and f.gesture == Friend.NOTHING, "aiming": f.aiming, "weapon": f.weapon})


## Somebody had enough of being bumped into.
func shoved(at: Vector3, dir: Vector3) -> void:
	if player.global_position.distance_to(at) < 0.6:
		player.knock(dir)


## Somebody hit you, or something thrown did. It hurts, it pushes, it never kills.
func punched(from: Vector3, power: int) -> void:
	if me == null or me.down():
		return
	var dir := player.global_position - from
	dir.y = 0.0
	if dir.length() > 0.01:
		player.knock(dir)
	player.flinch(1.5)
	daze = minf(1.0, daze + power / 14.0)
	me.health = maxi(me.health - power, 10)
	me._hurt_at = Time.get_ticks_msec() / 1000.0
	ouch()
	Gore.here.sound("sounds/kick.wav", player.global_position + Vector3(0, 1.4, 0), -4.0, randf_range(1.2, 1.5))


## Somebody got through to the police. (With the dead walking, nobody gets through.)
func phoned(who: Npc) -> void:
	if Zombies.on and not Net.online:
		return
	police.phoned(who)


## A zombie got me: like a punch, but this can kill.
func bitten(from: Vector3, power: int) -> void:
	if me == null or me.down():
		return
	var dir := player.global_position - from
	dir.y = 0.0
	if dir.length() > 0.01:
		player.knock(dir * 0.5)
	player.flinch(1.2)
	daze = minf(1.0, daze + power / 30.0)
	me.health -= power
	me._hurt_at = Time.get_ticks_msec() / 1000.0
	ouch()
	Gore.here.sound("sounds/kick.wav", player.global_position + Vector3(0, 1.4, 0), -6.0, randf_range(0.8, 1.0))
	if me.health <= 0:
		me.health = 0
		me.die(me.middle_of(), dir.normalized() * 20.0 + Vector3(0, 3, 0))


## Is this a place for flowers and candles? Not on the road, not next to others.
func remembers(at: Vector3) -> bool:
	return not town.inside and Memorial.all.size() < 6 and Town.height_at(at) == Town.CURB and maxf(absf(at.x), absf(at.z)) < Town.WALL - 0.5 \
		and not Memorial.all.any(func(m: Memorial) -> bool: return m.global_position.distance_to(at) < 4.0)


## Seconds since the last shot or scream.
func quiet_for() -> float:
	return Time.get_ticks_msec() / 1000.0 - _loud_at


## When it has been quiet for a while, two people with mops come round.
func _call_cleaners() -> void:
	if quiet_for() < 40.0 or Gore.here == null:
		return
	for p in people:
		if not p.cleaner or p.visible and p.state != Npc.State.DEAD:
			continue
		if p.stashed or p.state == Npc.State.DEAD:
			continue
		for i in 12:
			var place := random_place()
			if seen(place) or Blood.here.dirtiest(place, place.y, 60.0) == Vector3.INF:
				continue
			p.process_mode = Node.PROCESS_MODE_INHERIT
			p.pooled = false
			p._show("_anew", [place])
			p._show("_take_mop", [true])
			p._stroll()
			return


## The worst moments go by slowly.
func special() -> void:
	var now := Time.get_ticks_msec()
	if not Settings.slow_motion or Net.online or not ready_to_play or now < _slow_again:
		return
	_slow_until = now + 950
	_slow_again = now + 3500


func _keep_time() -> void:
	var goal := 0.2 if Time.get_ticks_msec() < _slow_until else 1.0
	if Engine.time_scale == goal:
		return
	var step := get_process_delta_time() / maxf(Engine.time_scale, 0.05)
	Engine.time_scale = move_toward(Engine.time_scale, goal, step * (9.0 if goal < 1.0 else 1.7))
	AudioServer.playback_speed_scale = lerpf(0.45, 1.0, inverse_lerp(0.2, 1.0, Engine.time_scale))


## The weapon of last time, put away, and hints for whoever is new.
func _as_last_time() -> void:
	if Settings.weapon in range(Weapon.COUNT) and player.weapon.allowed(Settings.weapon):      # the one you had last time, put away
		player.weapon._rigs[player.weapon.current].visible = false
		player.weapon.current = Settings.weapon
		player.weapon._next = Settings.weapon
	if Settings.hints:
		_help_for = 0.0              # one at a time instead of all the keys; F1 still shows them
	var hints := Hints.new()
	hints.game = self
	hud.add_child(hints)


func _exit_tree() -> void:
	if ready_to_play and not OS.get_cmdline_user_args():
		Settings.weapon = player.weapon.current
		Settings.save()
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0


## Water over my hands: what comes off them colours it.
func wash(at: Vector3, water: StandardMaterial3D) -> void:
	if player == null or player.global_position.distance_to(at) > 2.6 or player.weapon.blood < 0.02:
		return
	var red := minf(player.weapon.blood * 1.6, 1.0)
	var clear := water.albedo_color
	water.albedo_color = clear.lerp(Color(0.45, 0.02, 0.02, 0.85), red)
	var flow := create_tween()
	flow.tween_property(water, "albedo_color", clear, 4.5)
	var gun := player.weapon
	flow.parallel().tween_method(func(left: float) -> void: gun.bloody(left - gun.blood), gun.blood, 0.0, 3.6)


## The bodies of the players.
func _bring_friends() -> void:
	for id: int in Net.players:
		var friend := Friend.new()
		friend.position = start_place(Net.players[id].seat)
		add_child(friend)
		friend.join_in(self, id, Net.players[id])
		friends[id] = friend
	me = friends[Net.me]
	player.friend = me
	for which in Weapon.COUNT:
		if not player.weapon.allowed(player.weapon.current):
			player.weapon.select(which)
	chat = Chat.new()
	chat.player = player
	hud.add_child(chat)


func start_place(seat: int) -> Vector3:
	return town.start(seat)


## Of a few random places, the one farthest from the other players.
func far_place() -> Vector3:
	var best := Vector3.ZERO
	var best_distance := -1.0
	for i in 8:
		var place := random_place()
		var distance := INF
		for friend: Friend in friends.values():
			distance = minf(distance, friend.middle_of().distance_to(place))
		if distance > best_distance:
			best = place
			best_distance = distance
	return best


func by_id(id: int) -> Npc:
	if id >= 0 and id < people.size():
		return people[id]
	for friend: Friend in friends.values():
		if friend.net_id == id:
			return friend
	return null


## Townspeople and players.
func everyone() -> Array[Npc]:
	var out := people.duplicate()
	if friends.is_empty():
		out.append(me)
	for friend: Friend in friends.values():
		out.append(friend)
	return out


## Whoever my shots can hit.
func targets() -> Array[Npc]:
	if friends.is_empty() or not Net.rules.friendly_fire:
		return people
	return everyone().filter(func(p: Npc) -> bool: return not p is Friend or not (p as Friend).mine)


func nearest_player(to: Vector3) -> Vector3:
	var best := player.global_position
	for friend: Friend in friends.values():
		if friend.global_position.distance_to(to) < best.distance_to(to):
			best = friend.global_position
	return best


## Is a place close to a player or in front of their eyes?
func seen(at: Vector3) -> bool:
	if friends.is_empty():
		var camera := get_viewport().get_camera_3d()
		return at.distance_to(camera.global_position) < 14.0 or camera.is_position_in_frustum(at)
	return friends.values().any(func(f: Friend) -> bool:
		var to := at - f.global_position
		return to.length() < 14.0 or to.normalized().dot(Vector3(-sin(f.yaw), 0, -cos(f.yaw))) > 0.4)


## I got hit.
func ouch() -> void:
	_hit = minf(_hit + 0.5, 0.9)
	cam.glitch()
	player.flinch()


## Red edges and a heart that beats, the worse it gets.
func _feel(delta: float) -> void:
	_hit = move_toward(_hit, 0.0, delta * 1.1)
	daze = move_toward(daze, 0.0, delta * 0.12)
	var goal := 1.0 if me.state == Npc.State.DEAD else clampf(1.0 - me.health / 100.0, 0.0, 1.0)
	_weak = lerpf(_weak, goal, 1.0 - exp(-3.0 * delta))
	_beat += delta * (1.1 + 0.9 * _weak)
	var lub := fmod(_beat, 1.0)
	_hurt.visible = _hit > 0.01 or _weak > 0.02
	if _hurt.visible:
		_red.set_shader_parameter("hit", _hit)
		_red.set_shader_parameter("weak", _weak)
		_red.set_shader_parameter("beat", exp(-lub * 7.0) + 0.6 * exp(-absf(lub - 0.28) * 14.0))
	if _weak > 0.35 and me.state != Npc.State.DEAD and lub < delta * 2.2 and not _heart.playing:
		_heart.volume_db = lerpf(-16.0, 2.0, clampf((_weak - 0.35) / 0.5, 0.0, 1.0))
		_heart.play()


## Alone, and dead.
func lost() -> void:
	player.weapon.trigger = false
	await get_tree().create_timer(3.4, true, false, true).timeout
	died.emit()


## Something to tell in the middle of the screen.
func tell(text: String, time := 5.0) -> void:
	_news = text
	_news_for = time


func show_help() -> void:
	_help_for = 1.0 if _help_for > 1.0 else 45.0


## A friend who lies dead within reach, if I can help them up.
func _fallen() -> Friend:
	if not Net.online or Net.rules.death != "revive" or player.is_down():
		return null
	for friend: Friend in friends.values():
		if not friend.mine and friend.state == Npc.State.DEAD and friend.middle_of().distance_to(player.global_position) < 2.2:
			return friend
	return null


func _hud_together(delta: float) -> void:
	if me.state == Npc.State.DEAD:
		_state.text = {"respawn": "You died. You come back in a moment.", "revive": "You are down. A friend can help you up.\nClick to watch the others",
			"watch": "You died.\nClick to watch the others"}[Net.rules.death]
	elif me.health < 100:
		_hint.text = _hint.text if _hint.text else "Health %d" % me.health
	var fallen := _fallen()
	if fallen:
		var holding := Input.is_physical_key_pressed(KEY_E) and not player.busy
		_helping = _helping + delta if holding else 0.0
		_hint.text = "Hold E   Help %s up" % fallen.person_name + ("   %d%%" % int(_helping / 3.0 * 100.0) if holding else "")
		if _helping > 3.0:
			_helping = 0.0
			Net.revive(fallen)
	else:
		_helping = 0.0


func _process(delta: float) -> void:
	_keep_time()
	_feel(delta)
	_help_for = maxf(0.0, _help_for - delta)
	_help.modulate.a = 0.75 * minf(_help_for, 1.0)
	_news_for -= delta
	_state.text = _news if _news_for > 0.0 else ""
	if Blood.here.raining > 0.2 and player.weapon.blood > 0.0 and Engine.get_process_frames() % 30 == 0 and not town.inside and Town.height_at(player.global_position) < 0.2 and maxf(absf(player.global_position.x), absf(player.global_position.z)) < Town.WALL:
		player.weapon.bloody(-0.012)
	var near := _nearest()
	var thing := _thing()
	_hint.text = "E   " + thing.text() if thing else "E   Say hi to %s" % (near.person_name if near.met else "this person") if near else ""
	if player.dragging:
		var place := Stash.near(player.dragging.middle_of()) if is_instance_valid(player.dragging) and player.dragging.body.doll else null
		_hint.text = ("E   Hide the body in the %s     " % place.says if place else "") + "F   Let go"
	elif not thing and not near and Engine.get_process_frames() % 3 == 0:
		_corpse = not player.corpse().is_empty()
	if _corpse and not player.dragging and not thing and not near:
		_hint.text = "F   Drag the body"
	if Stream.viewers > 0:		# a friend on a phone has buttons, not keys
		_hint.text = _hint.text.replace("Hold E", "Hold USE").replace("E   ", "USE   ").replace("F   ", "DRAG   ")
	_counter.text = "People met: %d / %d" % [people.filter(func(p: Npc) -> bool: return p.met).size(), people.filter(func(p: Npc) -> bool: return not p.officer).size()]
	var gun := player.weapon
	_ammo.visible = not gun.away
	_ammo.text = Weapon.NAMES[gun.current] if gun.current in Weapon.BLADES or gun.current == Weapon.GRENADE else Weapon.NAMES[gun.current] + (" (silenced)" if gun.silenced else "") + "   " + ("Reloading" if gun.reloading > 0 and gun.current != Weapon.SHOTGUN
		else "Fuel %d%%" % gun.ammo[gun.current] if gun.current == Weapon.FLAMER else "%d / %s" % [gun.ammo[gun.current], str(gun.magazine(gun.current)) if Settings.endless else str(gun.spare[gun.current])])
	_fps.visible = Settings.show_fps
	if _fps.visible:
		_fps.text = "%d fps" % Engine.get_frames_per_second()
	_dot.visible = Settings.dot and (Settings.crosshair or gun.away or player.weapon.aim_amount() < 0.5 or player.weapon.current in [Weapon.RPG, Weapon.FLAMER, Weapon.GRENADE] or player.weapon.current in Weapon.BLADES)
	if not Net.online and me.state == Npc.State.DEAD:
		_state.text = "You died"
	if friends.has(Net.me) and Net.online:
		_hud_together(delta)
	if not Net.joined and ready_to_play and Engine.get_process_frames() % 12 == 0:
		_fill_houses()
	_tick -= delta
	if _tick < 0 and not Net.joined:
		_tick = 1.5
		_start_a_chat()
		_call_cleaners()
		for p in people:
			if p.home and p.home.open and raiding(p.home):
				p.raided()
			elif p.global_position.distance_to(nearest_player(p.global_position)) < 4.0 and not p.home:
				p.player_near()


## Somebody kicked their door in. Only the host decides what they do.
func raided(flat: Flat) -> void:
	if Net.joined:
		return
	for who in flat.people:
		who.raided()


## People for the flats of a house that a player walks into, taken from houses where nobody is.
func _fill_houses() -> void:
	var players_: Array = friends.values() if friends else [player]
	for house in Apartments.houses:
		if house.upstairs.is_empty() or not players_.any(func(q: Node3D) -> bool: return house.has_inside(q.global_position)):
			continue
		if house.lived_in:
			continue
		house.lived_in = true
		var idle := people.filter(func(q: Npc) -> bool:
			return q.pooled and not q.cleaner and not q.officer and (q.home == null or not players_.any(func(r: Node3D) -> bool: return ((q.home.room as Apartments).house_of()).has_inside(r.global_position))))
		var places := []
		for up in house.upstairs:
			places.append_array(up.flats)
		places.shuffle()
		for i in mini(idle.size(), places.size()):
			if idle[i].home:
				(idle[i].home.room as Apartments).house_of().lived_in = false
			idle[i].wake(places[i])


## Is a player in there, who does not live there?
func raiding(flat: Flat) -> bool:
	if friends.is_empty():
		return flat.has(player.global_position)
	return friends.values().any(func(f: Friend) -> bool: return not f.down() and flat.has(f.global_position))


func ground_height(p: Vector3) -> float:
	return Town.height_at(p)


func random_place() -> Vector3:
	return town.random_place()


## E: the switch, tap or television I look at, or else the person.
func use() -> void:
	if player.dragging:
		var who := player.dragging
		if is_instance_valid(who) and who.body.doll and Stash.near(who.middle_of()):
			player.dragging = null
			Net.stash(who)
		return
	var thing := _thing()
	if thing:
		Net.use_thing(thing.number)
	else:
		greet_nearest()


func _thing() -> Thing:
	if player.is_down() or _fallen():
		return null
	if Engine.get_process_frames() % 4 == 0:
		_looked = Thing.looked_at(player.camera.global_position, -player.camera.global_basis.z)
	return _looked if is_instance_valid(_looked) else null


func greet_nearest() -> void:
	var near := _nearest()
	if near and not _fallen() and not player.is_down():
		Net.greet(near)


func _on_shot(from: Vector3, loudness: float) -> void:
	if birds:
		birds.scare(from, loudness)
	_loud_at = Time.get_ticks_msec() / 1000.0
	shot_heard(from, loudness)


## People near something loud that is not a shot (a scream, breaking glass, an alarm) turn to it, or run.
func noticed(at: Vector3, reach: float, scary: float, by: Node = null) -> void:
	if Net.joined:
		return
	for p: Npc in people:
		if p != by and p.global_position.distance_to(at) < reach:
			p.noticed(at, scary)


## People within reach of a shot hear it.
func shot_heard(from: Vector3, loudness: float) -> void:
	SoundArrows.heard(from, Color(1.0, 0.25, 0.2))
	if Net.joined:
		return
	var near := people.filter(func(p: Npc) -> bool: return p.global_position.distance_to(from) < loudness)
	near.sort_custom(func(a: Npc, b: Npc) -> bool: return a.global_position.distance_squared_to(from) < b.global_position.distance_squared_to(from))
	for i in near.size():         # nearest first, a couple each frame: all at once is a stall
		(near[i] as Npc).hear(from, i * 0.012)
		if loudness <= 30.0 and i < 3 and randf() < 0.5:      # a silencer: was that even a shot?
			(near[i] as Npc)._react(0.8, (near[i] as Npc).speak.bind("silent_gun", 1.0))


func pause() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	paused.emit()


## A rocket went off.
func explode(at: Vector3, normal: Vector3, by := 1) -> void:
	if Net.hosting:
		Net.tell_boom(at, normal)
	boom(at, normal)
	_on_shot(at, 80.0)
	var near := everyone()
	near.sort_custom(func(a: Npc, b: Npc) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	for p: Npc in near:                  # one every frame: tearing somebody up is a lot of work
		if not is_instance_valid(p) or p is Friend and Net.online and not Net.rules.friendly_fire:
			continue
		var close := p.global_position.distance_to(at) < 6.0
		p.blast(at, by)
		if close:
			await get_tree().process_frame


## A train or a machine hits the player: thrown out of the way.
func run_over(push := Vector3(0, 60, 0)) -> void:
	player.shake(0.12)
	if not Net.joined:
		if not me.down():
			me.health = 0
			me.die(me.middle_of(), push)
		return
	Gore.here.splashed.emit(4)
	player.global_position = town.free_near(town.start(0)) * Vector3(1, 0, 1) + Vector3(0, Town.CURB, 0)


## What it looks and sounds like.
func boom(at: Vector3, normal: Vector3) -> void:
	Gore.here.explosion(at, normal)
	Room.blast_all(at)
	Car.blast_all(at)
	town.blast(at)
	if birds:
		birds.blast(at)
	for piece: Node in Gore.here.get_children():       # what is already lying around
		if piece is RigidBody3D and piece.global_position.distance_to(at) < 6.0:
			piece.apply_central_impulse(((piece.global_position - at).normalized() + Vector3.UP * 0.6) * piece.mass * 7.0)
	if player.global_position.distance_to(at) < 5.0:
		Gore.here.splashed.emit(5)
	player.shake(0.09 / (1.0 + player.global_position.distance_to(at) * 0.12))
	player.weapon._ears.blast(player.global_position.distance_to(at))
	SoundArrows.heard(at, Color(1.0, 0.6, 0.15))
	daze = maxf(daze, clampf(1.2 - player.global_position.distance_to(at) / 14.0, 0.0, 1.0))
	await get_tree().create_timer(Npc.SEES, false, true).timeout
	var now := Time.get_ticks_msec()
	if now - _crowd_at > 6000:          # one crowd screaming, not one for every blast
		_crowd_at = now
		Gore.here.sound("sounds/crowd.mp3", at, -4.0, 1.0, &"Screams")


func _nearest() -> Npc:
	var best: Npc = null
	var best_distance := 3.2
	for p in people:
		var to := p.global_position + Vector3(0, 1.4, 0) - player.camera.global_position
		var ahead := to.normalized().dot(-player.camera.global_basis.z)
		var d := to.length() + (1.0 - ahead) * 4.0      # prefer whoever you are looking at
		if ahead > 0.7 and d < best_distance and p.state < Npc.State.GREET and (not p.home or p.home.open):
			best = p
			best_distance = d
	return best


## Two people who pass close to each other may stop for a chat.
func _start_a_chat() -> void:
	if people.filter(func(p: Npc) -> bool: return p.partner != null).size() > people.size() / 3:
		return
	var map := get_world_3d().navigation_map
	var free := people.filter(func(p: Npc) -> bool: return p.can_chat())       # once, not for every pair
	for i in free.size():
		var a: Npc = free[i]
		for j in range(i + 1, free.size()):
			var b: Npc = free[j]
			if a.home != b.home:
				continue
			var gap := b.global_position - a.global_position
			gap.y = 0
			if gap.length_squared() > 36.0:
				continue
			var mid := (a.global_position + b.global_position) / 2
			if gap.length() > 6.0 or gap.length() < 0.5 or Town.height_at(mid) == 0.0:
				continue
			var side := gap.normalized() * 0.6
			var pa := NavigationServer3D.map_get_closest_point(map, mid - side)
			var pb := NavigationServer3D.map_get_closest_point(map, mid + side)
			var crowded := people.any(func(p: Npc) -> bool:
				return p != a and p != b and p.global_position.distance_to(mid) < 2.0)
			if crowded or pa.distance_to(pb) < 1.0 or pa.distance_to(pb) > 1.6:
				continue
			a.meet(b, pa)
			b.meet(a, pb)
			return


func _hud() -> void:
	var layer := hud
	add_child(layer)
	add_child(Song.new())
	cam = BodyCam.new()
	cam.game = self
	add_child(cam)
	_counter = _text(layer, Control.PRESET_TOP_LEFT, 26)
	_fps = _text(layer, Control.PRESET_TOP_RIGHT, 24)
	_hint = _text(layer, Control.PRESET_CENTER_BOTTOM, 28)
	_hint.position.y -= 60
	var help := _text(layer, Control.PRESET_BOTTOM_LEFT, 18)
	_help = help
	var together := "T chat   H hands up   G dance   " if Net.online else ""
	help.text = "WASD walk   Shift run   C crouch   Space jump or climb over   E say hi or use   F drag a body   L torch   " + together + "Esc menu   F1 help   F2 report a bug\nHold Q for all weapons, press it for empty hands   1 to 0 or mouse wheel also switch   R reload   X silencer   V red dot   B laser   Right mouse: aim, or throw the knife"
	help.modulate.a = 0.75
	_ammo = _text(layer, Control.PRESET_BOTTOM_RIGHT, 34)
	_ammo.position.y -= 34
	_red.shader = preload("res://look/hurt.gdshader")
	_hurt = ColorRect.new()
	_hurt.material = _red
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt.visible = false
	layer.add_child(_hurt)
	_hurt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_heart = AudioStreamPlayer.new()
	_heart.stream = load("res://sounds/heart.wav")
	add_child(_heart)
	var drops := ScreenBlood.new()
	layer.add_child(drops)
	layer.add_child(SoundArrows.new())
	var screen := ScreenLook.new()
	screen.game = self
	add_child(screen)
	var hair := HairLook.new()
	hair.game = self
	add_child(hair)
	Gore.here.splashed.connect(drops.splash)
	_state = _text(layer, Control.PRESET_CENTER_BOTTOM, 30)
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state.position.y -= 110
	_dot = ColorRect.new()
	_dot.color = Color(1, 1, 1, 0.85)
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.custom_minimum_size = Vector2(5, 5)
	layer.add_child(_dot)
	_dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)


func _text(layer: CanvasLayer, preset: Control.LayoutPreset, size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	layer.add_child(label)
	label.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 24)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset == Control.PRESET_CENTER_BOTTOM else Control.GROW_DIRECTION_BEGIN if preset in [Control.PRESET_BOTTOM_RIGHT, Control.PRESET_TOP_RIGHT] else Control.GROW_DIRECTION_END
	label.grow_vertical = Control.GROW_DIRECTION_END if preset in [Control.PRESET_TOP_LEFT, Control.PRESET_TOP_RIGHT] else Control.GROW_DIRECTION_BEGIN
	return label
