class_name Mind
extends RefCounted
## What somebody notices and makes of it: a gun, a body, blood, being bumped into, a friend to walk with, a place to hide.
## Only on the PC that decides (alone, or the host).

const PERIOD := 0.25

var me: Npc
var nerves := randf_range(0.5, 2.4)        # how long until a gun frightens them
var fear := 0.0                            # fades slowly
var angry := 0.0
var bumps := 0
var leader: Npc                            # whom they walk along with
var phoning := 0.0                         # calling the police
var _next := randf() * PERIOD
var _bumped_at := -100.0
var _noticed := 0.0
var _aimed := 0.0
var _spared := 0.0
var _talk_in := randf_range(4.0, 20.0)
var _knows := {}                           # bodies they have seen
var _blood_at := -100.0
var _ticks := 0
var _called := false
var _throw_in := 0.0
var reacted := ""                          # what they did last time it went wrong


func _init(p_me: Npc) -> void:
	me = p_me


func fresh() -> void:
	fear = 0.0
	angry = 0.0
	bumps = 0
	leader = null
	phoning = 0.0
	_noticed = 0.0
	_aimed = 0.0
	_knows.clear()
	_called = false
	nerves = randf_range(0.5, 2.4)


func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func think(delta: float) -> void:
	_next -= delta
	if phoning > 0.0:
		_phone(delta)
	if _next > 0.0:
		return
	var step := PERIOD - _next
	_next = PERIOD
	_ticks += 1
	fear = maxf(0.0, fear - step * 0.02)
	angry = maxf(0.0, angry - step * 0.05)
	_talk_in -= step
	me.nature.tick(step)
	if me.state >= Npc.State.STUNNED or me.alight:
		leader = null
		return
	if leader:
		_walk_along()
	for p: Dictionary in me.game.armed():
		_watch(p, step)
	if me.state == Npc.State.IDLE and me._act_then == "flee" and me._fighting <= 0.0:
		_on_edge()
	if me.state == Npc.State.COWER and not me._begging:
		_in_hiding()
	if me.state < Npc.State.FLEE and not me.cleaner and _ticks % 3 == 0:
		_look_for_bodies()
		if _ticks % 12 == 0:
			_look_at_blood()
	if _talk_in < 0.0:
		_talk_in = randf_range(9.0, 30.0)
		_small_talk()


## Is nothing solid between their eyes and that place, and are they looking that way?
func sees(place: Vector3, near := 2.0) -> bool:
	var eyes := me.global_position + Vector3(0, 1.55, 0)
	var to := place - eyes
	var flat := Vector3(to.x, 0, to.z)
	if flat.length() > near and flat.normalized().dot(-me.global_basis.z) < -0.05:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eyes, place, Ragdoll.WORLD)
	return me.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# -- guns --------------------------------------------------------------------------------------------------

## `p`: at, dir (where they look), gun (in their hands), aiming.
func _watch(p: Dictionary, step: float) -> void:
	var at: Vector3 = p.at
	var far := at.distance_to(me.global_position)
	if far > 16.0:
		return
	var to_me := (me.middle_of() - at - Vector3(0, 1.6, 0)).normalized()
	var at_me: bool = p.gun and far < 13.0 and (p.dir as Vector3).dot(to_me) > lerpf(0.90, 0.992, clampf(far / 8.0, 0.0, 1.0))
	if at_me and not sees(at + Vector3(0, 1.5, 0), 99.0):
		at_me = false
	_aimed = _aimed + step if at_me else maxf(0.0, _aimed - step * 2.0)
	if me._begging and me.state == Npc.State.COWER:
		if at_me:
			_spared = 0.0
			me._timer = maxf(me._timer, 2.5)
			if not me._words.is_processing() and randf() < step * 0.45:
				me.speak("beg")
		else:
			_spared += step
			if _spared > 2.6 and (far > 3.0 or not p.gun or not sees(at + Vector3(0, 1.5, 0), 99.0) or (p.dir as Vector3).dot(to_me) < 0.5):
				let_go()
		return
	if not p.gun:
		return
	if me.state in [Npc.State.FLEE]:
		if _aimed > 0.35 and far < 5.5 and not me.wounded and me._tending == null and randf() < step * 0.5:       # no way out
			beg()
		return
	if me.state >= Npc.State.FLEE or me._helping or me._tending or me.officer:
		return
	if far < 10.0 and sees(at + Vector3(0, 1.2, 0)):
		_noticed += step * (2.2 if p.aiming or at_me else 1.0) * (1.4 if far < 4.0 else 0.8)
	else:
		_noticed = maxf(0.0, _noticed - step * 0.3)
	if _noticed > nerves:
		_noticed = 0.0
		_frightened(far, at_me)


func _frightened(far: float, at_me: bool) -> void:
	fear = 1.0
	if me.partner:
		me.end_chat()
	me._talking = false
	leader = null
	me.speak("gun", 2.0)
	for other: Npc in me.game.people:              # it goes round
		if other != me and other.state < Npc.State.FLEE and other.global_position.distance_to(me.global_position) < 6.0:
			other.mind._noticed += 0.8
	if at_me and far < 8.0:
		beg()
	elif randf() < 0.25 and far < 5.0:
		beg()
	else:
		me._react(0.4, func() -> void:
			if me.state < Npc.State.FLEE and me._fighting <= 0.0:
				react())


## Something bad is happening: what this one does about it depends on who they are, how close it is and
## who else is there. Not the same thing twice.
func react() -> void:
	var n := me.nature
	var from: Vector3 = me.game.nearest_player(me.global_position)
	var far := from.distance_to(me.global_position)
	var alone := not Net.online
	var w := {}
	if me.wounded or me.bleeding > 0.0 or me.alight:
		w = {"run": 1.0, "beg": 0.3 if far < 6.0 else 0.0}
	else:
		w.run = 1.0 + (1.0 - n.brave)
		w.cower = 0.3 * (1.0 - n.brave)
		w.freeze = 0.45 * (1.0 - n.calm) * (1.0 - n.brave)
		w.faint = 0.08 * (1.0 - n.brave)
		w.play_dead = 0.18 * (1.0 - n.brave) if far < 20.0 else 0.0
		w.warn = 0.5 * n.social
		w.sneak = 0.5 * n.calm if me._gaits.has("creep") else 0.0
		w.pray = 0.2 * (1.0 - n.brave)
		w.fight = 1.6 * n.brave * n.temper if far < 14.0 and _aimed < 0.2 and alone else 0.0
		w.throw = 0.9 * n.temper * (0.5 + n.brave) if far > 4.0 and far < 16.0 and alone else 0.0
		w.shout = 0.6 * n.temper if far > 5.0 and far < 22.0 else 0.0
		w.beg = 0.4 * (1.0 - n.brave) if far < 6.0 else 0.0
		if _hurt_near():
			w.help = 2.0 * n.kind * (0.4 + n.brave)
		if me.inside():
			w.run *= 1.4                  # out of the flat and into the street
			w.hide = 0.6 * (1.0 - n.brave)
			w.call = 0.4 * n.calm if not _called else 0.0
			w.fight *= 1.4                # it is their home
			w.play_dead *= 0.5
		else:
			w.hide = 0.8 * (1.0 - n.brave) + 0.2
			w.film = 1.1 * n.nosy if far > 9.0 else 0.0
			w.gawk = 0.6 * n.nosy if far > 12.0 else 0.0
			w.call = 0.5 * n.calm if far > 12.0 and not _called else 0.0
			w.home = 0.6 * n.homebody if me.home and not me.pooled and not me.home.open else 0.0
	var total := 0.0
	for k: String in w:
		total += w[k]
	var roll := randf() * total
	var pick := "run"
	for k: String in w:
		roll -= w[k]
		if roll <= 0.0 and w[k] > 0.0:
			pick = k
			break
	_do(pick, from)


func _do(pick: String, from: Vector3) -> void:
	reacted = pick
	match pick:
		"cower":
			me.state = Npc.State.COWER
			me._hiding = false
			me._timer = randf_range(6.0, 12.0)
		"freeze":
			me.act_out("freeze" if randf() < 0.5 else "scared", randf_range(1.5, 4.0), "flee", true)
		"faint":
			me.faint(false)
		"play_dead":
			me.faint(true)
		"warn":
			me.speak("warn", 4.0, true)
			for other: Npc in me.game.people:
				if other != me and other.visible and not other.officer and other.state < Npc.State.FLEE and other.global_position.distance_to(me.global_position) < 18.0:
					other._heard = from
					other._react(Npc.HEARS + randf_range(0.3, 1.0), other.panic)
			me._run_away()
			me._timer = randf_range(10.0, 18.0)
		"sneak":
			me._run_away()
			me._pick_gait("creep")
			me._timer = randf_range(12.0, 20.0)
		"pray":
			me.act_out("kneel", randf_range(5.0, 12.0), "flee", false)
			me.speak("pray", 0.0, true)
		"fight":
			me.fight()
		"throw":
			me.act_out("throw", randf_range(6.0, 14.0), "flee", true)
			_throw_in = 0.4
			me.speak("throw", 3.0, true)
		"shout":
			me.act_out(["point", "argue", "threaten", "quarrel"].pick_random(), randf_range(2.5, 5.0), "flee", true)
			me.speak("shout_at", 4.0, true)
		"beg":
			beg()
		"help":
			var who := _hurt_near()
			if who:
				me._come_to(who)
			else:
				me._run_away()
		"hide":
			if me.inside():
				me._hide()
			elif not hide():
				me._run_away()
				me._timer = randf_range(10.0, 18.0)
		"call":
			call_police()
		"film":
			me.act_out("film", randf_range(8.0, 20.0), "flee", true)
			me.speak("film", 2.0)
		"gawk":
			me.act_out(["look", "scared", "stand", "torch" if Town.kind == "night" else "look"].pick_random(), randf_range(6.0, 14.0), "flee", true)
			me.speak("gawk")
		"home":
			me._out = 0
			me._hide()
		_:
			me._run_away()
			me._timer = randf_range(10.0, 18.0)


## Somebody bleeding close by, who could use a hand.
func _hurt_near() -> Npc:
	for p: Npc in me.game.people:
		if p != me and p.visible and p.bleeding > 0.0 and p.state != Npc.State.DEAD and not p.officer and p.global_position.distance_to(me.global_position) < 15.0:
			return p
	return null


## Filming, staring, shouting, throwing: until it gets too close.
func _on_edge() -> void:
	var from: Vector3 = me.game.nearest_player(me.global_position)
	var far := from.distance_to(me.global_position)
	if me._act == "throw":
		_throw_in -= PERIOD
		if far < 3.0:
			if me.nature.brave > 0.6 and not Net.online:
				me.fight()
			else:
				me._timer = -1.0
		elif _throw_in <= 0.0 and far < 20.0 and sees(from + Vector3(0, 1.5, 0), 99.0):
			_throw_in = randf_range(1.3, 2.4)
			me.throw_at(from + Vector3(randfn(0, 0.3), 1.5 + randfn(0, 0.2), randfn(0, 0.3)))
		return
	if far < (6.0 if me._act in ["film", "look", "stand", "scared", "torch"] else 3.5) or _aimed > 0.3:
		me._timer = -1.0                 # too close now: off they go
		if _aimed > 0.3 and far < 8.0 and randf() < 0.5:
			beg()


## Away from it, or out of sight.
func flee() -> void:
	fear = 1.0
	if me.partner:
		me.end_chat()
	leader = null
	if not me.wounded and not me.inside() and randf() < 0.5 and hide():
		return
	me._run_away()
	me._timer = randf_range(8.0, 15.0)


func beg() -> void:
	if me.wounded == "crawl":
		return
	fear = 1.0
	me.state = Npc.State.COWER
	me._begging = true
	me._hiding = false
	me._timer = randf_range(5.0, 8.0)
	_spared = 0.0
	if not me._words.is_processing():
		me.speak("beg")


## You let them live: they run.
func let_go() -> void:
	me._begging = false
	me.speak("spared", 0.0, true)
	me._run_away()
	me._timer = randf_range(12.0, 20.0)


# -- hiding ------------------------------------------------------------------------------------------------

## Somebody already hides there, or is on the way to it.
func _taken(place: Vector3) -> bool:
	for other: Npc in me.game.people:
		if other == me or other.state == Npc.State.DEAD:
			continue
		var there := other._agent.target_position if other._hiding else other.global_position
		if (other._hiding or other.state == Npc.State.COWER) and there.distance_squared_to(place) < 1.0:
			return true
	return false


## Behind something that the gun cannot see through.
func hide() -> bool:
	var from: Vector3 = me.game.nearest_player(me.global_position)
	var space := me.get_world_3d().direct_space_state
	var best := Vector3.INF
	var least := 26.0
	for i in 30:
		var place: Vector3 = me.game.random_place()
		place.y = me.game.ground_height(place)
		var way := place.distance_to(me.global_position)
		if way > least or place.distance_to(from) < 7.0 or absf(place.y - me.global_position.y) > 1.0:
			continue
		if (place - me.global_position).normalized().dot((from - me.global_position).normalized()) > 0.5:
			continue                  # not past the gun
		var low := PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.6, 0), place + Vector3(0, 0.7, 0), Ragdoll.WORLD)
		var hit := space.intersect_ray(low)
		if hit.is_empty():
			continue
		var close := NavigationServer3D.map_get_closest_point(me.get_world_3d().navigation_map, (hit.position as Vector3) + ((hit.position as Vector3) - from).normalized() * 1.5)
		if close.distance_to(hit.position) < 2.5:
			var other := PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.6, 0), Vector3(close.x, place.y + 0.7, close.z), Ragdoll.WORLD)
			if not space.intersect_ray(other).is_empty() and close.distance_to(me.global_position) < least:
				place = close            # right behind it
		if _taken(place):
			continue
		least = place.distance_to(me.global_position)
		best = place
	if best == Vector3.INF:
		return false
	me.state = Npc.State.FLEE
	me._pick_gait("run")
	me._hiding = true
	me._begging = false
	me._timer = 14.0
	me._agent.target_position = best
	me._stuck_time = 0.0
	me._stuck_pos = me.global_position
	return true


var _whisper_in := 0.0
var _peek := 0.0

## Quiet now. But they cannot help crying, and they look whether it is over.
func _in_hiding() -> void:
	var from: Vector3 = me.game.nearest_player(me.global_position)
	var far := from.distance_to(me.global_position)
	_whisper_in -= PERIOD
	if _peek > 0.0:
		_peek -= PERIOD
		me._peeking = _peek > 0.0
	elif randf() < 0.02 and far > 5.0:
		_peek = randf_range(1.2, 2.5)
		me._peeking = true
	if _whisper_in < 0.0 and me.cowers_quietly():
		_whisper_in = randf_range(5.0, 11.0)
		me.speak("hiding", -5.0)
	if far < 2.4 and not me._mourning and me.game.quiet_for() < 45.0 and sees(from + Vector3(0, 1.5, 0), 99.0):
		me._peeking = false
		_peek = 0.0
		me.speak("found", 2.0, true)
		if randf() < 0.5:
			beg()
		else:
			me._run_away()
			me._timer = randf_range(9.0, 14.0)


# -- bodies and blood -------------------------------------------------------------------------------------

func _look_for_bodies() -> void:
	for p: Npc in me.game.people:
		if p == me or p.state != Npc.State.DEAD or p.stashed or _knows.get(p, -1) == p._life or p.body.doll == null:
			continue
		var at := p.middle_of()
		if at.distance_to(me.global_position) > 10.0 or not sees(at + Vector3(0, 0.15, 0)):
			continue
		_knows[p] = p._life
		_found(p, at)
		return


func _found(who: Npc, at: Vector3) -> void:
	fear = 1.0
	if me.partner:
		me.end_chat()
	leader = null
	me._react(Npc.SEES + 0.35, func() -> void:
		if me.state >= Npc.State.FLEE or who.state != Npc.State.DEAD:
			return
		me.scream(0.3)
		me.speak("body", 1.0)
		if who == me.mate:
			me._tending = who            # runs there, and then knows
			me._help_time = 0.0
			return
		me._face = at
		me.state = Npc.State.IDLE
		me._timer = randf_range(1.2, 2.2)
		await me.get_tree().create_timer(me._timer * 0.9).timeout
		if me.state == Npc.State.IDLE and is_instance_valid(me):
			if randf() < 0.45 and not _called:
				call_police()
			else:
				flee())


func _look_at_blood() -> void:
	if now() - _blood_at < 70.0 or me.home or Town.kind in ["hospital", "factory"]:
		return
	var at := Blood.here.dirtiest(me.global_position, me.global_position.y, 2.6)
	if at == Vector3.INF or not sees(at + Vector3(0, 0.1, 0)):
		return
	_blood_at = now()
	fear = maxf(fear, 0.5)
	if me.partner:
		me.end_chat()
	me.speak("blood")
	me.state = Npc.State.IDLE
	me._face = at
	me._timer = randf_range(2.0, 4.0)


## A telephone, somewhere out of danger.
func call_police() -> void:
	_called = true
	me._hiding = false
	me._begging = false
	me.state = Npc.State.IDLE
	phoning = randf_range(6.0, 8.5)
	me._timer = phoning + 1.0
	me.speak("police_call", 1.0)


func _phone(delta: float) -> void:
	if me.state != Npc.State.IDLE:
		phoning = 0.0
		return
	phoning -= delta
	if phoning <= 0.0:
		me.game.phoned(me)
		flee()


# -- being bumped into ------------------------------------------------------------------------------------

func bumped(from: Vector3) -> void:
	if now() - _bumped_at < 1.1 or me.state >= Npc.State.FLEE or me.officer:
		return
	bumps = bumps + 1 if now() - _bumped_at < 45.0 else 1
	_bumped_at = now()
	if me.partner:
		me.end_chat()
	leader = null
	me._talking = false
	me.state = Npc.State.GREET
	me._face = from
	me._timer = 1.8
	angry = clampf(0.25 * bumps, 0.0, 1.0)
	if bumps <= 1:
		me.speak("bump", 0.0, true)
	elif bumps <= 3:
		me.speak("bump_angry", 2.0, true)
		me._timer = 2.4
	else:
		me.speak("bump_furious", 4.0, true)
		me._timer = 2.8
		me.game.shoved(from, (from - me.global_position) * Vector3(1, 0, 1))
		if bumps > 5 and not _called and randf() < 0.5:
			call_police()


# -- everyday life ------------------------------------------------------------------------------------------

## Side by side with a friend.
func _walk_along() -> void:
	var off := leader.global_position - me.global_position
	if not me.state in [Npc.State.WALK, Npc.State.IDLE] or leader.state >= Npc.State.FLEE or off.length() > 45.0 or leader.mind.leader or leader.home:
		leader = null
		if me.state == Npc.State.WALK:
			me._stroll()
		return
	if leader.state == Npc.State.HOME:            # sat down: so do I
		leader = null
		me._stroll()
		return
	if leader.state != Npc.State.WALK:
		me.state = Npc.State.IDLE
		me._face = leader.global_position
		me._timer = 1.0
		return
	me.state = Npc.State.WALK
	me._face = Vector3.ZERO
	var side := leader.global_basis.x * (0.72 if leader.global_basis.x.dot(-off) > 0.0 else -0.72)
	var goal := leader.global_position + side - leader.global_basis.z * 0.9
	me._agent.target_position = goal
	me._speed = clampf(leader._speed * (1.0 + clampf(((goal - me.global_position).dot(-leader.global_basis.z) - 0.7) * 0.35, -0.3, 0.6)), 0.6, 2.2)


## They start off: does a friend come along?
func set_off() -> void:
	var mate := me.mate
	if leader or mate == null or me.home or mate.home or me.cleaner or mate.state >= Npc.State.FLEE or not mate.state in [Npc.State.WALK, Npc.State.IDLE] or mate.partner or mate.mind.leader or mate.wounded or not mate.visible:
		return
	if mate.global_position.distance_to(me.global_position) < 40.0 and randf() < 0.6:
		mate.mind.leader = me


func _small_talk() -> void:
	if me.state >= Npc.State.FLEE or Voice.busy() or me.game.nearest_player(me.global_position).distance_to(me.global_position) > 18.0:
		return
	if me.cleaner:
		if me._mopping > 0.0 and randf() < 0.5:
			me.speak("cleaner")
	elif me.state == Npc.State.HOME:
		var say: String = me._spot.get("say", "")
		if say == "" and me._spot.move in ["moves/phone", "moves/phone_b"]:
			say = "phone"
		if say and randf() < 0.75:
			me.speak(say)
	elif me.game.weather and me.game.weather.amount > 0.4 and randf() < 0.4:
		me.speak("rain")
	elif leader and randf() < 0.8 and leader.global_position.distance_to(me.global_position) < 4.0:
		me.speak("chat_ask")
		var other := leader
		me._react(2.4, func() -> void:
			if is_instance_valid(other) and other.state < Npc.State.FLEE:
				other.speak("chat_answer"))
	elif Memorial.all.any(func(m: Memorial) -> bool: return m.global_position.distance_to(me.global_position) < 3.5) and randf() < 0.7:
		me.speak("after")
