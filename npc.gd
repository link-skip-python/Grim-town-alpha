class_name Npc
extends CharacterBody3D
## A townsperson: strolls between random places on the pavement, pauses, chats with others,
## waves when you come close and talks back when you greet them. Gunshots make them run or
## cower. A taser drops them until they get up again; bullets and rockets do worse.

enum State { WALK, IDLE, HOME, MEET, CHAT, WAVE, GREET, FLEE, COWER, STUNNED, GETUP, DEAD }

## Average human reaction times, in seconds: to a touch or pain, to a sound, to something seen.
const FEELS := 0.15
const HEARS := 0.16
const SEES := 0.25
const SOUND_SPEED := 343.0

const WALKS := {
	"female": ["walk_graceful", "walk_shy", "walk_casual", "walk_plain", "walk_quick", "walk_lavish", "walk_careful", "walk_plain"],
	"male": ["walk_casual", "walk_cool", "walk_macho", "walk_plain", "walk_stern", "walk_strong", "walk_teen", "walk_quick", "walk_sad", "walk_old"],
}
const RUNS := ["run_a", "run_b", "run_c", "run_d", "run_scared"]

const CLEANERS := ["Gardener_Male_01", "Construction_Male_04"]
const POOL := 10                # of them live upstairs, where somebody goes
const NAMES := {
	"female": ["Anna", "Maya", "Lucia", "Sofia", "Grace", "Nora", "Ivy", "Clara", "Ruth", "Zoe", "Emma", "Hana", "Lily", "Rosa", "Alice", "Petra", "Yuki", "Elena", "Dana", "Mina", "Kate", "Lena", "Olga", "Priya", "Tess", "Vera", "Wendy", "Nina", "Megan", "Holly", "Fiona", "Carol"],
	"male": ["Marcus", "Leo", "Daniel", "Omar", "Victor", "Sam", "Felix", "Tom", "Ravi", "Hugo", "Ben", "Carl", "Nico", "Adam", "Max", "Jon", "Theo", "Pablo", "Igor", "Yusuf", "Karl", "Dev", "Otto", "Paul", "Eric", "Noah", "Alan", "Gary", "Keith", "Liam", "Neil", "Oscar", "Pete", "Ross", "Simon", "Toby", "Wayne", "Zack", "Colin"],
}

var game: Node3D
var info: Dictionary
var person_name := ""
var met := false
var state := State.IDLE
var partner: Npc
var chat_cooldown := 0.0
var health := 100
var body := Body.new()

var home: Flat                 # for those who live in one of the flats
var _spot := {}                # what they are doing there, see rooms/flat.gd
var _seat := Vector3.ZERO      # where they sit, lie or stand for it
var _seat_yaw := 0.0
var _hiding := false
var _begging := false
var _leave := Vector3.ZERO     # off the sofa first, on the right side of the wall
var pooled := false            # lives upstairs in whatever house somebody walks into

var _shape: CollisionShape3D
var _agent: NavigationAgent3D
var _anim: AnimationPlayer
var _label: Label3D
var _blend := PoseBlend.new()
var _voice: AudioStreamPlayer3D
var _pitch := 1.0
var _twitch := 0.0             # seconds of cramps left
var _quick := randfn(1.0, 0.08)        # some people are always a bit faster than others
var _upright: Array[Transform3D] = []      # the last pose before going limp
var _upright_at := 0
var net_id := 0                # how the PCs call them when they talk about them
var told_at := 0.0
var wounded := ""              # how they still move: "", "limp", "drag_leg", "hold_belly" or "crawl"
var bleeding := 0.0            # seconds until they have lost too much blood
var _shot_by := 1
var _next_ooze := 0.0
var _worst: Array = []         # [bone, place, out] of the wound that bleeds most
var _low := LowCrawl.new()
var _mess := Mess.new(self)
var _gaits := {}               # "walk" ... -> [animation, its speed over the ground]
var _track := NetTrack.new()   # where the host says they are
var _life := 0                 # counts newcomers, so that old timers leave them alone
var mate: Npc                  # a friend: whom they call for, and who comes running
var _called := false
var _tending: Npc              # whose wound they press their hands on
var zombie := false            # dead and walking (zombies.gd): after the living, and nothing else
var _prey: Npc                 # the zombie's next one; null: the player
var _prey_at := Vector3.INF
var _hunt_in := 0.0
var _bite_in := 0.0
var _groan_in := 0.0
var _tended := 0.0             # somebody is doing that for them
var _mourning := false
var _clutch := false           # a hand on the wound, whatever else they do
var _ebb := 1.0                # how strongly it still bleeds
var _clot := INF               # seconds until it stops by itself
var _gives_way := INF          # seconds until the wounded leg does
var _hurt_for := 0.0
var _drag_bone := ""           # somebody drags the body by this
var _drag_to := Vector3.ZERO
var _drag_until := 0.0
var stashed := false           # hidden in a bin or a cupboard
var asleep := false            # out cold from a sedative (butcher/butcher.gd): limp like the dead, but alive
var cleaner := false           # comes with a mop when it is quiet again
var _mopping := 0.0
var _mop: Node3D
var officer := false           # a policeman on duty

var mind: Mind                 # what they notice and decide (people/mind.gd)
var face: Face
var _words := Voice.new()
var _things: Belongings
var _peeking := false
var _curious := 0.0            # seconds that they look at you for, below zero: that they do not
var _heading := 0.0
var _turning := 0.0            # how fast they turn, in radians a second
var _was_at := Vector3.ZERO

var alight := false            # on fire
var _fire: Flames
var _fire_by := 1
var _burnt := 0.0              # for how long already
var _burn_left := 0.0          # once dead
var _pain := 0.0
var _roll_at := INF
var _rolling := 0.0
var _helping: Npc              # somebody on fire that they run to
var _patting := 0.0
var _help_time := 0.0

static var _voices := 0
static var _screaming: Array[AudioStreamPlayer3D] = []      # who is screaming right now: three at most
var _timer := 0.0
var _speed := 1.3
var _startle := 0.0                 # a bang: they duck and look, before they run
var _heard := Vector3.ZERO
var _crowd_at := Vector3.ZERO   # going to look at what happened there (people/mind.gd)
var _crowd_cry := false
var _gait := "walk"
var _face := Vector3.ZERO       # point to look at while standing (ZERO: nowhere in particular)
var _safe := Vector3.ZERO
var _wave_cooldown := 0.0
var _stuck_time := 0.0
var _held_up := 0.0
var _died_at := 0
var _stride := 1                # out of sight and far away: one step in four, four times as long
var _hidden_far := false
var _pushing := 0.0
var _map_check := 0.0
var _pull := Vector3.ZERO       # back to where people walk
var _stuck_pos := Vector3.ZERO
var _talking := false
var _in_view: VisibleOnScreenNotifier3D
var _saved := 0.0
var _turn_timer := 0.0
var _job := ""
var nature := Nature.new()     # who they are (people/nature.gd)
var _act := ""                 # what they are doing, standing there (people/acts.gd): a move
var _last_act: Array = []
var _act_then := ""            # when it is over: "" walk on, "flee" run
var _act_watch := false        # keeping an eye on whoever has the gun meanwhile
var _out := 0                  # somebody from upstairs out in town: stops left before going home
var _fighting := 0.0
var _hit_in := 0.0
var _playing_dead := 0.0       # how long they have been lying there on purpose


func setup(p_game: Node3D, p_info: Dictionary, p_name: String) -> void:
	game = p_game
	info = p_info
	person_name = p_name
	collision_layer = 2
	collision_mask = 1 | Pane.LAYER        # walls, furniture, windows and locked doors
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var job := String(info.name).get_slice("_", 0)
	_job = job

	var clothes: String = info.get("clothes", info.name)
	var model := Person.build(info.name, clothes)
	model.rotation.y = PI        # the models face +Z, Godot's forward is -Z
	add_child(model)
	_anim = Person.prepare_animations(model)
	add_child(body)
	body.setup(model, info.name if clothes == info.name else info.name + "+" + clothes)
	body.skeleton.add_child(_blend)
	_blend.active = false
	_low.body = body
	body.skeleton.add_child(_low)
	var speeds := Person.moves()
	var walk: String = WALKS[info.sex].pick_random()
	var run: String = RUNS.pick_random()
	_gaits = {"walk": ["moves/" + walk, speeds[walk]], "run": ["moves/" + run, speeds[run]], "idle": ["idle", 1.0]}
	if speeds.has("walk_scared"):
		_gaits["scared"] = ["moves/walk_scared", speeds.walk_scared]
	for hurt_: String in ["limp", "drag_leg", "hold_belly", "crawl"]:
		_gaits[hurt_] = ["moves/" + hurt_, speeds[hurt_]]
	if speeds.has("creep"):
		_gaits["creep"] = ["moves/creep", speeds.creep]
	_pitch = randf_range(0.9, 1.12)
	_voice = Acoustics.player(9.0, &"Screams")
	_voice.unit_size = 9.0
	_voice.max_db = 3.0
	_voice.bus = &"Screams"
	_voice.position.y = 1.6
	_voice.finished.connect(_quiet)
	add_child(_voice)
	_words.choose(info.sex, net_id)
	_words.pitch_scale = randf_range(0.96, 1.05)
	_words.position.y = 1.6
	add_child(_words)
	face = Face.new(body)
	mind = Mind.new(self)
	if not self is Friend:
		_things = Belongings.new(self)
		_things.pack()

	_shape = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = info.height
	_shape.shape = capsule
	_shape.position.y = info.height / 2
	add_child(_shape)

	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.3       # no cutting corners: there is a wall
	_agent.path_height_offset = 0.28         # the map lies this much above the feet
	_agent.path_max_distance = 0.8           # pushed off the way: look for a new one
	_agent.target_desired_distance = 0.5
	_agent.radius = 0.42
	_agent.neighbor_distance = 5.0
	_agent.max_neighbors = 8
	_agent.time_horizon_agents = 1.6
	_agent.max_speed = 4.0
	_agent.avoidance_enabled = true
	_agent.velocity_computed.connect(func(v: Vector3) -> void: _safe = v)
	add_child(_agent)

	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = info.height + 0.28
	_label.pixel_size = 0.0022
	_label.font_size = 64
	_label.outline_size = 18
	_label.width = 1100
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.visible = false
	add_child(_label)

	_stroll()
	_play(_gaits[_gait][0])
	_anim.seek(randf() * _anim.current_animation_length)
	if not self is Friend:
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_in_view = VisibleOnScreenNotifier3D.new()
		_in_view.aabb = AABB(Vector3(-1, -0.2, -1), Vector3(2, 2.4, 2))
		add_child(_in_view)


## Whoever is far away or out of view lives on, but moves their limbs less often.
func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var far := camera.global_position.distance_to(middle_of()) if camera else 0.0
	if far < Face.NEAR * Settings.detail and not stashed and visible and (body.doll or _in_view.is_on_screen()):
		_feel(delta, camera.global_position)
	else:
		face.rest()
		_low.heed = Vector3.ZERO
	if body.doll:
		return
	if _things and far < 30.0:
		_things.hang()
	_saved += delta
	var every := 0.0
	_hidden_far = far > 22.0 and not _in_view.is_on_screen()
	if not _in_view.is_on_screen():
		every = 0.06 if far < 12.0 else 0.25          # close by you may still see their shadow
	elif far > 50.0 * Settings.detail:
		every = 0.045
	if _saved >= every:
		_anim.advance(_saved)
		_saved = 0.0


## What their face shows, and what they look at.
func _feel(delta: float, eyes: Vector3) -> void:
	face.dead = state == State.DEAD
	face.fear = 1.0 if state in [State.FLEE, State.COWER, State.GETUP] or alight else 0.5 if state == State.STUNNED else maxf(mind.fear * 0.8, 0.45 if mind.shaken > 0.0 else 0.0)
	face.pain = 1.0 if alight or _twitch > 0.0 else 0.75 if wounded or bleeding > 0.0 else mind.angry * 0.5
	face.smile = 0.7 if state in [State.WAVE, State.GREET] and mind.angry < 0.1 else 0.25 if state == State.CHAT else 0.0
	face.eyes_shut = state == State.HOME and _spot.get("move", "") == "moves/lie"
	face.mouth = _words.mouth()
	if _voice.playing:
		face.mouth = 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.021)
	var look := Vector3.ZERO
	if body.doll == null and not face.eyes_shut:
		_curious -= delta
		if _curious < -6.0:
			_curious = randf_range(1.5, 5.0) if randf() < 0.75 else randf_range(-4.0, -1.0)
		if partner and state == State.CHAT:
			look = partner.global_position + Vector3(0, 1.6, 0)
		elif _mourning or _tending or _helping or mind.phoning > 0.0:
			look = _face
		elif _begging or state in [State.WAVE, State.GREET] or (state < State.FLEE and _curious > 0.0 and eyes.distance_to(global_position) < 7.0):
			look = eyes
		elif state == State.FLEE and _curious > 2.0:               # are they still behind me?
			look = game.nearest_player(global_position) + Vector3(0, 1.6, 0)
		elif mind.leader and _curious > -3.0:
			look = mind.leader.global_position + Vector3(0, 1.6, 0)
		elif _face != Vector3.ZERO and state == State.IDLE:
			look = _face if _face.y > 0.5 else _face + Vector3(0, 0.3, 0)
	face.watching = look
	_low.heed = look
	if _words.is_processing() and body.doll:
		_words.global_position = middle_of()
	face.tick(delta)


func _physics_process(delta: float) -> void:
	_stride = 1
	if not self is Friend and not Net.online and not alight and _hidden_far and state in [State.WALK, State.IDLE, State.CHAT, State.HOME, State.COWER, State.MEET]:
		_stride = 4
		if (Engine.get_physics_frames() + get_index()) % 4 != 0:
			return
		delta *= 4.0
	if body.doll == null:
		_sway(delta)
	_low.want = body.doll == null and _anim.assigned_animation == "moves/crawl"
	_low.holding = body.doll == null and (_anim.assigned_animation == "moves/hold_belly" or _clutch and not _anim.assigned_animation in ["moves/crawl", "moves/hands_up", "cower", "moves/kneel"])
	_mess.tick(delta)
	if _drag_bone and body.doll:
		_dragged()
	if Net.joined:
		_follow(delta)
		return
	if alight:
		_burn(delta)
	if state == State.DEAD:
		return
	_timer -= delta
	if not self is Friend and not officer and not zombie:
		mind.think(delta)
	if (wounded or bleeding > 0.0) and not zombie:
		_suffer(delta)
		if state == State.DEAD:
			return
	if state == State.STUNNED:
		if _twitch > 0.0:
			_twitch -= delta
			body.doll.twitch(0.55 * minf(_twitch, 1.0))
		elif _timer < 0.0:
			if _playing_dead > 0.0 and _playing_dead < 60.0 and game.nearest_player(global_position).distance_to(global_position) < 14.0:
				_playing_dead += 2.0         # not yet: they are still here
				_timer = 2.0
			else:
				_playing_dead = 0.0
				_get_up()
		return
	if state == State.GETUP:
		if _timer < 0.0:
			_shape.disabled = wounded == "crawl"
			_agent.avoidance_enabled = true
			_anim.speed_scale = 1.0
			if zombie:
				state = State.IDLE
				return
			_run_away()
			_timer = randf_range(10.0, 18.0)
			scream(0.5)
		return
	if zombie:
		var hunt := _around(_hunt(delta))
		_agent.velocity = hunt
		_move(hunt, delta)
		return
	chat_cooldown -= delta
	_wave_cooldown -= delta
	if _helping:
		_help(delta)
	elif _tending:
		_tend(delta)
	if _mopping > 0.0:
		_scrub_on(delta)
	var wish := Vector3.ZERO
	match state:
		State.WALK, State.MEET, State.FLEE:
			if state == State.MEET and _timer < 0:
				end_chat()
			elif _agent.is_navigation_finished():
				_arrived()
			else:
				wish = _agent.get_next_path_position() - global_position
				wish.y = 0
				wish = wish.normalized() * _speed
				_check_stuck(delta)
		State.HOME:
			_live(delta)
			return
		State.IDLE, State.COWER:
			if _begging or _act_watch:
				_face = game.nearest_player(global_position)
			if _timer < 0:
				if state == State.COWER and home and game.raiding(home):
					_timer = randf_range(3.0, 7.0)          # they are still here
					if _begging and randf() < 0.6:
						speak("beg")
				elif state == State.COWER and _begging:
					mind.let_go()
				elif _act_then == "flee":
					_act = ""
					_act_then = ""
					_act_watch = false
					_run_away()
					_timer = randf_range(8.0, 15.0)
				else:
					_stroll()
		State.CHAT:
			_chat(delta)
		State.WAVE, State.GREET:
			_face = game.nearest_player(global_position)
			if _timer < 0:
				_stroll()
	if _fighting > 0.0 and state == State.IDLE:
		wish = _brawl(delta)
	if _tended > 0.0:
		_tended -= delta
		wish = Vector3.ZERO
	if _startle > 0.0:
		_startle -= delta
		wish = Vector3.ZERO
		if _startle <= 0.0:
			_face = Vector3.ZERO
	wish = _around(wish)
	_agent.velocity = wish
	_move(wish, delta)


static var _lying := []              # [who, height, places of head, pelvis, shins and forearms] of everybody on the ground
static var _lying_at := -100

## Worked out once for everybody, eight times a second.
func _on_the_ground() -> Array:
	var now := Engine.get_physics_frames()
	if now - _lying_at >= 8 or now < _lying_at:
		_lying_at = now
		_lying = []
		for other: Npc in game.everyone():
			if other.body.doll == null:
				continue
			var line := PackedVector2Array()
			for part: String in ["head", "pelvis", "shin_L", "shin_R", "forearm_L", "forearm_R"]:
				var at: Vector3 = (other.body.doll.get_node(part) as Node3D).global_position
				line.append(Vector2(at.x, at.z))
			_lying.append([other, (other.body.doll.get_node("pelvis") as Node3D).global_position.y, line])
		for bag: Node3D in game.police.bags if game.police else []:
			var at := Vector2(bag.global_position.x, bag.global_position.z)
			var end := Vector2(bag.global_basis.y.x, bag.global_basis.y.z) * 0.8
			_lying.append([bag, bag.global_position.y, PackedVector2Array([at + end, at, at - end, at - end, at + end, at + end])])
	return _lying


## The ways are known from before the police parked there: go past a corner of the car.
func _past_cars(wish: Vector3) -> Vector3:
	if game.police == null:
		return wish
	for ride: Dictionary in game.police.rides.values():
		var car: Car = ride.car
		if not ride.done or car.global_position.distance_squared_to(global_position) > 81.0:
			continue
		var back := car.global_transform.affine_inverse()
		var l := back * global_position
		var g := back * _agent.target_position
		var here := Vector2(l.x, l.z)
		var goal := Vector2(g.x, g.z)
		var half := Vector2(1.45, car.long_() / 2 + 0.45)
		var area := Rect2(-half, half * 2)
		var ahead := car.global_basis.inverse() * wish
		var next := here + Vector2(ahead.x, ahead.z).normalized() * 1.6
		if area.has_point(here):                       # too close: away from its side first
			var out := Vector2(signf(here.x), 0) if half.x - absf(here.x) < half.y - absf(here.y) else Vector2(0, signf(here.y))
			var to := car.global_basis * Vector3(out.x, 0, out.y) + wish.normalized() * 0.5
			return (to * Vector3(1, 0, 1)).normalized() * wish.length()
		if not _crosses(here, next, area) and not (here.distance_to(goal) < 6.0 and _crosses(here, goal, area)):
			continue
		var best := INF
		var corner := next
		for c: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			var at := c * (half + Vector2(0.2, 0.2))
			if _crosses(here, at, area):
				continue
			var far := here.distance_to(at) + at.distance_to(goal) + (6.0 if _crosses(at, goal, area) else 0.0)
			if here.distance_to(at) < 0.35 or far >= best:
				continue
			var spot := car.global_transform * Vector3(at.x, 0, at.y)
			spot.y = global_position.y + 0.28
			var on := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, spot)
			if Vector2(on.x - spot.x, on.z - spot.z).length() < 0.35:      # something else stands there if not
				best = far
				corner = at
		var way := (corner - here).normalized()
		return ((car.global_basis * Vector3(way.x, 0, way.y)) * Vector3(1, 0, 1)).normalized() * wish.length()
	return wish


static func _crosses(a: Vector2, b: Vector2, area: Rect2) -> bool:
	if area.has_point(a) or area.has_point(b):
		return true
	var p := area.position
	var e := area.end
	return Geometry2D.segment_intersects_segment(a, b, p, e) != null or Geometry2D.segment_intersects_segment(a, b, Vector2(p.x, e.y), Vector2(e.x, p.y)) != null


## Walk around people who lie on the ground, not through them.
func _around(wish: Vector3) -> Vector3:
	if wish == Vector3.ZERO:
		return wish
	wish = _past_cars(wish)
	const ROOM := 0.95
	var speed := wish.length()
	var here := Vector2(global_position.x, global_position.z)
	for lies: Array in _on_the_ground():
		var line: PackedVector2Array = lies[2]
		if here.distance_squared_to(line[1]) > 6.25 or lies[0] == self or lies[1] > global_position.y + 1.2:
			continue
		var near := line[1]
		for i: int in [0, 2, 3, 4, 5]:
			var p := Geometry2D.get_closest_point_to_segment(here, line[1], line[i])
			if p.distance_squared_to(here) < near.distance_squared_to(here):
				near = p
		var gap := here.distance_to(near)
		var heading := Vector2(wish.x, wish.z) / speed
		if gap > ROOM or gap < 0.01 or heading.dot(near - here) < -0.3 * gap:
			continue
		var away := (here - near) / gap
		var along := away.orthogonal()
		if along.dot(heading) + 0.6 * along.dot((here - line[1]).normalized()) < 0.0:      # towards the nearer end
			along = -along
		var much := clampf((ROOM - gap) / 0.35, 0.0, 1.0)
		var turned := heading.lerp(along + away * 0.5 * much, much).normalized() * speed
		wish = Vector3(turned.x, wish.y, turned.y)
	return wish


const CROUCH_ROOM := 0.8
const STAND_ROOM := 0.55
var _apart := Vector3.ZERO       # the way out of somebody who sits or stands in the same place
var _apart_check := 0.0

## Avoidance only works while walking: people who stay put have to make room themselves.
func _make_room() -> Vector3:
	if self is Friend or _mourning or _helping or _tending or _tended > 0.0 or _fighting > 0.0 or not state in [State.COWER, State.IDLE]:
		return Vector3.ZERO
	var out := Vector3.ZERO
	for other: Npc in game.people:
		if other == self or other.body.doll or other.state == State.DEAD or other._helping == self or other._tending == self:
			continue
		var off := global_position - other.global_position
		if absf(off.y) > 1.0:
			continue
		off.y = 0.0
		var room := CROUCH_ROOM if State.COWER in [state, other.state] else STAND_ROOM
		var gap := off.length()
		if gap >= room:
			continue
		if gap < 0.02:                       # exactly the same place: each their own way
			off = Vector3.RIGHT.rotated(Vector3.UP, get_index() * 2.4)
			gap = 1.0
		out += off / gap * (room - off.length() if gap < 1.0 else room)
	return out.limit_length(0.5)


func _move(wish: Vector3, delta: float) -> void:
	# avoidance steers walkers around each other; people standing still hold their ground
	_pushing -= delta
	var target := Vector3.ZERO if wish == Vector3.ZERO else wish if _pushing > 0.0 else _safe
	var hurry := 1.6 if state == State.FLEE else 1.0
	velocity = velocity.lerp(Vector3(target.x, 0, target.z), 1.0 - exp(-8.0 * hurry * delta))
	if _leave == Vector3.ZERO and velocity.length_squared() > 0.0004:
		velocity.y = 0.0
		velocity *= _stride
		move_and_slide()
		velocity /= _stride
	var pos := global_position
	_map_check -= delta
	if _map_check < 0.0:                     # asking the map is slow, and the walls are solid anyway
		_map_check = randf_range(0.12, 0.2)
		var on_mesh := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, Vector3(pos.x, game.ground_height(pos) + 0.28, pos.z))
		_pull = Vector3(on_mesh.x - pos.x, 0, on_mesh.z - pos.z)
		if _leave == Vector3.ZERO and _pull.length() > 0.5:       # never through a wall
			_leave = game.town.free_near(global_position)
		if _pull.length() < (0.3 if fposmod(on_mesh.y, Town.STOREY) > 0.45 else 0.06):
			_pull = Vector3.ZERO             # on the stairs the nearest place is always a little lower down
	if _leave != Vector3.ZERO:
		var step := global_position.move_toward(Vector3(_leave.x, global_position.y, _leave.z), 1.9 * delta)
		if Vector2(step.x - _leave.x, step.z - _leave.z).length() < 0.03:
			_leave = Vector3.ZERO
			_pull = Vector3.ZERO
		pos.x = step.x
		pos.z = step.z
	elif _pull != Vector3.ZERO:
		var step := _pull * (1.0 - exp(-10.0 * delta))
		_pull -= step
		if not test_move(global_transform, step):
			pos += step
	_apart_check -= delta
	if _apart_check < 0.0:
		_apart_check = randf_range(0.12, 0.2)
		_apart = _make_room() if wish == Vector3.ZERO else Vector3.ZERO
	if _apart != Vector3.ZERO and _leave == Vector3.ZERO:
		var aside := _apart * (1.0 - exp(-3.0 * delta))
		_apart -= aside
		if not test_move(global_transform, pos - global_position + aside):
			pos += aside
	pos.y = lerpf(global_position.y, game.ground_height(pos), 1.0 - exp(-14.0 * delta))
	global_position = pos
	Gore.here.walk(self, rotation.y)

	var speed := velocity.length()
	var dir := Vector3.ZERO
	if wish != Vector3.ZERO:
		if speed > 0.25:
			dir = velocity
	elif _face != Vector3.ZERO:
		dir = _face - global_position
	dir.y = 0
	if dir.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-6.0 * hurry * delta))

	if _startle > 0.0 and _anim.has_animation("moves/flinch"):
		_play("moves/flinch", 1.25)
	elif state == State.WAVE:
		_play("wave")
	elif _helping and _patting > 0.0:
		_play("moves/kneel" if _helping.body.doll else "moves/window", 1.5)
	elif _tending and _patting > 0.0:
		_play("moves/kneel")
	elif _mopping > 0.0 and state == State.IDLE:
		_play("moves/mop")
	elif mind.phoning > 0.0:
		_play("moves/phone")
	elif state == State.COWER:
		_play("moves/kneel" if _mourning else "moves/hands_up" if _begging else "moves/look" if _peeking else "cower")
	elif state == State.IDLE and _act != "" and speed < 0.4:
		_play("moves/" + _act)
	elif _tended > 0.0 and wounded == "crawl":
		_play("moves/crawl")
		_anim.speed_scale = 0.0
	elif speed > (0.2 if _anim.assigned_animation == _gaits[_gait][0] else 0.4) or wounded == "crawl":
		_play(_gaits[_gait][0], speed / float(_gaits[_gait][1]))
	elif absf(_turning) > 1.0 and not wounded:          # small steps to turn on the spot
		_play(_gaits[_gait][0], 0.55)
	elif state == State.GREET and mind.angry > 0.0:
		_play("moves/upset")
	elif _talking:
		_play("talk")
	else:
		_play("idle")


func _play(anim: String, speed := 1.0) -> void:
	_anim.speed_scale = clampf(speed, 0.5, 1.5)
	if _anim.assigned_animation != anim:
		_anim.play(anim, 0.15 if state in [State.FLEE, State.COWER] else 0.35)
		if _things:
			_things.doing(anim)


func _stroll() -> void:
	state = State.WALK
	_talking = false
	_face = Vector3.ZERO
	_pick_gait("walk")
	_hiding = false
	_begging = false
	_mourning = false
	_peeking = false
	_mopping = 0.0
	_act = ""
	_act_then = ""
	_act_watch = false
	_fighting = 0.0
	if cleaner:
		_next_stain()
	elif home and _out <= 0 and not pooled and game.ready_to_play and inside() and not home.open and randf() < 0.05 + 0.2 * (1.0 - nature.homebody):
		_out = randi_range(2, 6)               # out into town for a while
		_spot = {}
		_agent.target_position = game.random_place()
	elif home and _out <= 0:
		_spot = home.free_spot(self, _spot)
		_agent.target_position = _stand() if _spot else home.hides[0]
	else:
		_out -= 1
		_spot = game.town.free_spot(self, _spot) if mind and randf() < (0.8 if game.weather and game.weather.amount > 0.4 else 0.5) else {}
		_agent.target_position = _stand() if _spot else game.random_place()
		if mind:
			mind.set_off()
	_stuck_time = 0.0
	_stuck_pos = global_position


func _arrived() -> void:
	if _tending or mind.leader:
		return
	if _crowd_at != Vector3.ZERO and state == State.WALK:
		var what: String = ["cry", "cry_b", "sad"].pick_random() if _crowd_cry else ["look", "look", "stand", "film"].pick_random()
		act_out(what, randf_range(15.0, 40.0) if not _crowd_cry else randf_range(10.0, 25.0))
		_face = _crowd_at
		if _crowd_cry or randf() < 0.3:
			speak("visit" if _crowd_cry else "crowd", -2.0)
		_crowd_at = Vector3.ZERO
		_crowd_cry = false
		return
	if state == State.MEET:
		_face = partner.global_position
		if partner.state == State.MEET and partner._agent.is_navigation_finished():
			start_chat(true)
			partner.start_chat(false)
	elif state == State.FLEE and _hiding and not wounded:
		_hiding = false
		state = State.COWER
		_timer = randf_range(14.0, 30.0)
	elif state == State.FLEE:
		if _timer > 0 or wounded or bleeding > 0.0:
			_run_away()
		elif randf() < 0.3 and not mind._called and game.nearest_player(global_position).distance_to(global_position) > 12.0:
			mind.call_police()
		else:
			_stroll()
	elif wounded or bleeding > 0.0:
		_run_away()
	elif cleaner:
		_start_mopping()
	elif home and _out <= 0 and inside() and randf() < 0.35 and _do_something(true):
		pass
	elif _spot:
		_settle()
	elif randf() < 0.7 and _do_something(false):
		pass
	elif randf() < 0.4:
		state = State.IDLE
		_timer = randf_range(2.5, 8.0)
	else:
		_stroll()


## Something to do here that suits them (people/acts.gd).
func _do_something(indoors: bool) -> bool:
	var act := Acts.pick(self, indoors, Town.kind == "night", game.weather != null and game.weather.amount > 0.4)
	if act.is_empty():
		return false
	_last_act = act
	nature.did(act[4])
	act_out(act[1], randf_range(act[2], act[3]))
	if act[6] != "" and randf() < 0.45:
		speak(act[6])
	return true


## Stand and do this for a while; then walk on, or run if `then` is "flee".
func act_out(move: String, time: float, then := "", watch := false) -> void:
	if partner:
		end_chat()
	state = State.IDLE
	_act = move if _anim.has_animation("moves/" + move) else ""
	_timer = time
	_act_then = then
	_act_watch = watch
	_face = Vector3.ZERO
	_hiding = false
	_begging = false


## Down as if dead: fainted, or pretending to be.
func faint(pretend: bool) -> void:
	if state >= State.STUNNED or body.doll or alight:
		return
	_playing_dead = 0.01 if pretend else 0.0
	_fall(middle_of() + Vector3(0, 0.3, 0), Vector3(randf_range(-1.5, 1.5), -2.0, randf_range(-1.5, 1.5)))
	state = State.STUNNED
	_twitch = 0.0
	_timer = randf_range(12.0, 20.0) if pretend else randf_range(5.0, 10.0)


## Fists against a gun.
func fight() -> void:
	act_out(["punch", "kick", "punch"].pick_random(), randf_range(12.0, 22.0), "flee", true)
	_fighting = _timer
	_hit_in = 0.6
	_pick_gait("run")
	speak("fight", 4.0, true)


func _brawl(delta: float) -> Vector3:
	_fighting -= delta
	var target: Vector3 = game.player.global_position
	var to := target - global_position
	to.y = 0.0
	_face = target
	if _fighting <= 0.0 or wounded or bleeding > 0.0 or game.player.is_down():
		_fighting = 0.0
		_timer = -1.0                    # and away
		return Vector3.ZERO
	if to.length() > 1.25:                # round whatever is in the way
		if _agent.target_position.distance_to(target) > 0.8:
			_agent.target_position = target
		var next := _agent.get_next_path_position() - global_position
		next.y = 0.0
		return (next if next.length() > 0.05 else to).normalized() * _speed
	_hit_in -= delta
	if _hit_in <= 0.0:
		_hit_in = randf_range(0.75, 1.25)
		game.punched(global_position, 6 if _act == "punch" else 9)
		if randf() < 0.3:
			speak("fight", 3.0)
	return Vector3.ZERO


# -- the dead walking (zombies.gd) ------------------------------------------------------------------------

const ZOMBIE_WALKS := ["zombie_a", "zombie_b", "zombie_d", "zombie_a", "zombie_b", "drag_leg", "limp", "crawl"]

## Back on their feet somewhere else, as good as new: to turn (zombies.gd).
func rise_at(place: Vector3) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	pooled = false
	mind.fresh()
	health = 100
	_called = false
	_ebb = 1.0
	_clot = INF
	_gives_way = INF
	_hurt_for = 0.0
	_tended = 0.0
	_tending = null
	_mourning = false
	wounded = ""
	bleeding = 0.0
	_helping = null
	_patting = 0.0
	_show("_anew", [place])


## They turn: grey and filthy, a shamble of their own, or (the fresh ones) a run.
func turn(fast: bool) -> void:
	if partner:
		end_chat()
	zombie = true
	mind.fear = 0.0
	mind.leader = null
	_fighting = 0.0
	_act = ""
	_act_then = ""
	_act_watch = false
	_hiding = false
	_begging = false
	_mourning = false
	_peeking = false
	_mopping = 0.0
	_tending = null
	_helping = null
	_talking = false
	_words.hush()
	state = State.IDLE
	health = 130
	var speeds := Person.moves()
	var walk: String = ZOMBIE_WALKS.pick_random()
	if walk == "crawl" and randf() < 0.6:
		walk = "zombie_a"                 # only a few of them on their bellies
	_gaits["walk"] = ["moves/" + walk, speeds[walk]]
	_gait = wounded if wounded else "run" if fast else "walk"
	_speed = _gaits[_gait][1] * (randf_range(0.8, 0.95) if fast else 1.0 if walk == "crawl" else randf_range(1.3, 1.5))
	_hunt_in = 0.0
	_bite_in = 0.5
	_groan_in = randf_range(0.5, 4.0)
	body.rot(randf_range(0.85, 1.0))
	_low.lurch = Vector3(randf_range(0.15, 0.45), randf_range(-1.0, 1.0), randf_range(0.2, 0.5) * (1.0 if randf() < 0.5 else -1.0))
	body.zombie_rags()


## A zombie: after the nearest of the living (the player most of all) and at them.
func _hunt(delta: float) -> Vector3:
	if wounded and _gait != wounded:
		_gait = wounded
		_speed = _gaits[_gait][1]
	_hunt_in -= delta
	if _hunt_in <= 0.0:
		_hunt_in = randf_range(0.4, 0.8)
		_pick_prey()
	_groan_in -= delta
	if _groan_in <= 0.0:
		_groan_in = randf_range(3.0, 9.0)
		groan()
	if _prey_at == Vector3.INF:
		_act = ""
		return Vector3.ZERO
	var to := _prey_at - global_position
	to.y = 0.0
	_face = _prey_at
	_act = ("swat" if get_instance_id() % 3 else "punch") if to.length() < 2.0 and _gaits[_gait][0] != "moves/crawl" else ""      # only shows when they stand
	if to.length() > (1.15 if not wounded else 0.9):
		if _agent.target_position.distance_to(_prey_at) > 0.8:
			_agent.target_position = _prey_at
		var next := _agent.get_next_path_position() - global_position
		next.y = 0.0
		return (next if next.length() > 0.05 else to).normalized() * _speed
	_bite_in -= delta
	if _bite_in <= 0.0:
		_bite_in = randf_range(0.8, 1.3)
		if _prey == null:
			game.bitten(global_position, randi_range(9, 15) if _gait != "run" else randi_range(12, 18))
		elif is_instance_valid(_prey) and _prey.state != State.DEAD:
			_prey.bitten_by(self)
		if randf() < 0.5:
			groan()
	return Vector3.ZERO


func _pick_prey() -> void:
	_prey = null
	_prey_at = Vector3.INF
	var best := INF
	if not game.me.down():
		_prey_at = game.player.global_position
		best = _prey_at.distance_to(global_position)
	for p: Npc in game.people:
		if p.zombie or p == self or p.state == State.DEAD or not p.visible or p.stashed or p is Friend:
			continue
		var far := p.global_position.distance_to(global_position)
		if far < (2.5 if best < 35.0 else 6.0) and far < best * 0.5:      # you first: others only when right there
			best = far
			_prey = p
			_prey_at = p.global_position


## Torn at by a zombie.
func bitten_by(z: Npc) -> void:
	if state == State.DEAD:
		return
	health -= randi_range(25, 40)
	body.splash(0.2)
	var dir := global_position - z.global_position
	dir.y = 0.0
	if health <= 0:
		_shot_by = -1
		die(middle_of(), dir.normalized() * 30.0 + Vector3(0, 4, 0))
		return
	scream()
	panic()


## Low and wet, from somewhere inside.
func groan() -> void:
	if _voice.playing or body.cut.has(0) or state == State.DEAD:
		return
	_show("_shout", ["scream_%s%d" % [info.sex.left(1), randi() % 4] if randf() < 0.5 else "shock_" + info.sex.left(1), _pitch * randf_range(0.42, 0.58)])


## A bottle, at your head.
func throw_at(target: Vector3) -> void:
	var from := global_position + Vector3(0, 1.7, 0)
	var bottle := RigidBody3D.new()
	var look := MeshInstance3D.new()
	var glass := CylinderMesh.new()
	glass.top_radius = 0.016
	glass.bottom_radius = 0.034
	glass.height = 0.25
	glass.radial_segments = 10
	var mat := StandardMaterial3D.new()
	mat.albedo_color = [Color(0.08, 0.26, 0.1), Color(0.32, 0.17, 0.06), Color(0.5, 0.52, 0.5)].pick_random()
	mat.roughness = 0.15
	mat.metallic_specular = 0.8
	glass.material = mat
	look.mesh = glass
	bottle.add_child(look)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.03
	cylinder.height = 0.25
	shape.shape = cylinder
	bottle.add_child(shape)
	bottle.collision_layer = 0
	bottle.collision_mask = 1
	game.add_child(bottle)
	bottle.global_position = from
	var time := clampf(from.distance_to(target) / 13.0, 0.3, 1.4)
	bottle.linear_velocity = (target - from) / time + Vector3(0, 4.9 * time, 0)
	bottle.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-4, 4), randf_range(-12, 12))
	get_tree().create_timer(time, false).timeout.connect(func() -> void:
		if not is_instance_valid(bottle):
			return
		if (game.player.global_position + Vector3(0, 1.5, 0)).distance_to(target) < 1.1 and not game.player.is_down():
			game.punched(from, 7)
			Gore.here.sound("sounds/glass_crack_%d.wav" % (randi() % 3), target, -2.0, randf_range(1.1, 1.3))
			bottle.queue_free())
	get_tree().create_timer(8.0, false).timeout.connect(bottle.queue_free)


func _check_stuck(delta: float) -> void:
	_stuck_time += delta
	_held_up = _held_up + delta if get_real_velocity().length() < 0.25 * _speed * _stride else 0.0
	if _held_up > 0.5:                       # something is in the way: look again from here
		_held_up = 0.0
		_agent.target_position = _agent.target_position
		_pushing = 1.2                       # and past whoever does not let them through
	if _stuck_time > 2.5:
		if global_position.distance_to(_stuck_pos) < 0.5:
			if state == State.MEET:
				end_chat()
			elif state == State.FLEE:
				_run_away()
			else:
				_stroll()
		_stuck_time = 0.0
		_stuck_pos = global_position


# -- at home -----------------------------------------------------------------------------------------

## [model, name, number that picks the flat, clothes] of `count` people for the flats.
## Those who only come when they are needed: cleaners, police, medics.
static func on_call(names: Dictionary) -> Array:
	var out := []
	for group: Array in [[CLEANERS, -2], [Police.COPS, -3], [Police.MEDICS, -4]]:
		for model: String in group[0]:
			out.append([model, names[Person.info_of(model).sex].pop_back(), group[1], model])
	return out


static func residents(count: int, names: Dictionary) -> Array:
	var out := []
	var models := Person.infos().map(func(i: Dictionary) -> String: return i.name).filter(func(n: String) -> bool: return n.contains("_Adult_"))
	models.shuffle()
	var places := range(20)
	places.shuffle()
	for i in count:
		var pool: Array = names[Person.info_of(models[i % models.size()]).sex]
		var clothes := Person.wardrobe(models[i % models.size()]).filter(func(n: String) -> bool: return n.contains("_Adult_") and n != models[i % models.size()])
		out.append([models[i % models.size()], pool.pop_back() if pool else "Alex", places[i % 15] if i < count - POOL else -1, clothes.pick_random() if clothes else models[i % models.size()]])
	return out


func move_in(flat: Flat) -> void:
	home = flat
	flat.people.append(self)
	_spot = flat.free_spot(self, {})
	state = State.HOME
	_settle()
	_timer = randf_range(4.0, 40.0)
	global_position = _seat
	rotation.y = _seat_yaw
	reset_physics_interpolation()


func inside() -> bool:
	return home != null and home.has(global_position)


## Sit down, lie down, or stand at it.
func _settle() -> void:
	if state == State.WALK and game.ready_to_play and global_position.distance_to(_stand()) > 1.0:
		_stroll()
		return
	_leave = _stand()
	state = State.HOME
	_timer = randf_range(70.0, 160.0) if _spot.get("long", false) else randf_range(18.0, 55.0) if _spot.seat > 0.0 else randf_range(9.0, 24.0)
	var anim := _anim.get_animation(_spot.move)
	var path := String(_anim.get_node(_anim.root_node).get_path_to(body.skeleton)) + ":pelvis"
	var hips: Vector3 = anim.position_track_interpolate(anim.find_track(path, Animation.TYPE_POSITION_3D), 0.0)
	_seat_yaw = _spot.yaw
	_seat = _spot.at
	if _spot.seat > 0.0:             # the hips go on the seat, wherever the feet are then
		if _spot.move == "moves/lie":
			var up: Vector3 = anim.rotation_track_interpolate(anim.find_track(path, Animation.TYPE_ROTATION_3D), 0.0) * Vector3.UP
			_seat_yaw = _spot.yaw + PI - atan2(up.x, up.z)
		_seat -= Basis(Vector3.UP, _seat_yaw + PI) * (hips * Vector3(1, 0, 1))
		_seat.y = _spot.at.y + _spot.seat + 0.09 - hips.y


## Where to walk to for it, and where they stand when they get up again.
func _stand() -> Vector3:
	if _spot.stand == null:
		_spot.stand = game.town.free_near(_spot.at)
	return _spot.stand


## Nobody needs them now.
func rest() -> void:
	pooled = true
	if home:
		home.people.erase(self)
	home = null
	_spot = {}
	state = State.IDLE
	visible = false
	_agent.avoidance_enabled = false
	global_position = Vector3(0, -30, 0)
	process_mode = Node.PROCESS_MODE_DISABLED


## On the PC of somebody who joined: do they live upstairs somewhere now?
func shown(yes: bool) -> void:
	if visible == yes:
		return
	visible = yes
	process_mode = Node.PROCESS_MODE_INHERIT if yes else Node.PROCESS_MODE_DISABLED
	_track.clear()


## Into one of the flats upstairs.
func wake(flat: Flat) -> void:
	if home:
		home.people.erase(self)
	process_mode = Node.PROCESS_MODE_INHERIT
	visible = true
	if state == State.DEAD or body.doll or health < 100:
		health = 100
		wounded = ""
		bleeding = 0.0
		_show("_anew", [flat.hides[0]])
	_agent.avoidance_enabled = true
	move_in(flat)


func _live(delta: float) -> void:
	if _timer < 0.0:
		_stroll()
		return
	velocity = Vector3.ZERO
	_agent.velocity = Vector3.ZERO
	global_position = global_position.lerp(_seat, 1.0 - exp(-4.5 * delta))
	rotation.y = lerp_angle(rotation.y, _seat_yaw, 1.0 - exp(-6.0 * delta))
	_play(_spot.move)


## Somebody broke in.
func raided() -> void:
	if zombie:
		return
	if state >= State.FLEE or not inside():
		return
	var asleep: bool = state == State.HOME and _spot.move == "moves/lie"
	_react(1.5 if asleep else 0.45, func() -> void:
		if state >= State.FLEE:
			return
		if partner:
			end_chat()
		_talking = false
		speak("raided", 2.0)
		if randf() < 0.6:
			scream(0.6)
		mind.fear = 1.0
		mind.react())


func _hide() -> void:
	state = State.FLEE
	_pick_gait("run")
	_hiding = true
	_begging = false
	_timer = 12.0
	_agent.target_position = home.farthest(game.nearest_player(global_position))
	_stuck_time = 0.0
	_stuck_pos = global_position


# -- chatting with each other ------------------------------------------------------------------

func can_chat() -> bool:
	return chat_cooldown < 0 and visible and not wounded and not cleaner and bleeding <= 0.0 and state in [State.WALK, State.IDLE] and _act_then == "" and _fighting <= 0.0


func meet(other: Npc, place: Vector3) -> void:
	partner = other
	state = State.MEET
	_pick_gait("walk")
	_timer = 9.0
	_stuck_time = 0.0
	_stuck_pos = global_position
	_agent.target_position = place


func start_chat(leads: bool) -> void:
	state = State.CHAT
	_timer = randf_range(10.0, 24.0)
	_talking = leads
	_asked = leads
	if leads:
		speak("chat_ask")
	_turn_timer = randf_range(2.5, 5.0) if leads else INF


func _chat(delta: float) -> void:
	_face = partner.global_position
	_turn_timer -= delta
	if _timer < 0:
		if _talking:
			speak("chat_bye")
		end_chat()
	elif _talking and _turn_timer < 0:   # hand the word to the other one
		_talking = false
		partner._talking = true
		partner.speak("chat_answer" if _asked else "chat_ask", 0.0, false, null, (said_about if said_about else "@none") if _asked else "")
		partner._asked = not _asked
		partner._turn_timer = randf_range(2.5, 5.0)


func end_chat() -> void:
	var other := partner
	partner = null
	chat_cooldown = randf_range(15.0, 40.0)
	_stroll()
	if other and other.partner == self:
		other.end_chat()


# -- the player --------------------------------------------------------------------------------

func player_near() -> void:
	if zombie:
		return
	if _wave_cooldown < 0 and not wounded and state in [State.WALK, State.IDLE]:
		_wave_cooldown = randf_range(25.0, 60.0)
		if randf() < 0.6:
			_react(SEES, func() -> void:
				if state in [State.WALK, State.IDLE]:
					state = State.WAVE
					_timer = _anim.get_animation("wave").length - 0.3)


func greet() -> void:
	if partner:
		end_chat()
	met = true
	state = State.GREET
	_talking = true
	_timer = 4.0
	mind.angry = 0.0
	if game.weather and game.weather.amount > 0.4 and randf() < 0.5:
		speak("rain")
	elif mind.fear > 0.4 or game.player.weapon.blood > 0.35:
		speak("bloody_you")
	else:
		speak("hello_again" if _greeted else "job_" + _job if Voice.lines.has("job_" + _job) and randf() < 0.7 else "hello")
	_greeted = true


# -- gunfire -----------------------------------------------------------------------------------

## Do something once it has got through to them: `after` seconds on average, never quite the same.
func _react(after: float, what: Callable, travel := 0.0) -> void:
	var life := _life
	var time := after * clampf(_quick * randfn(1.0, 0.12), 0.7, 1.5) + travel
	time -= 1.2 / Engine.physics_ticks_per_second        # what the game itself adds
	await get_tree().create_timer(time, false, true).timeout
	if life == _life:
		what.call()


## A bang at `from`: the sound has to get here first.
func hear(from: Vector3, later := 0.0) -> void:
	if not visible or zombie:
		return                         # nobody at the moment
	if inside() and not home.open and from.distance_to(global_position) > 12.0:
		return                         # behind their own walls
	_heard = from
	if mind and not self is Friend and mind.first_bang(from):
		_react(HEARS, _unsure.bind(from), global_position.distance_to(from) / SOUND_SPEED + later)
		return
	_react(HEARS, panic, global_position.distance_to(from) / SOUND_SPEED + later)


## Was that a gunshot? Fireworks? A car? They stop, look that way and wait for more.
func _unsure(from: Vector3) -> void:
	if state >= State.FLEE or _fighting > 0.0 or _act_then != "":
		return
	if partner:
		end_chat()
	act_out("look", randf_range(3.0, 6.0))
	_face = from
	if randf() < 0.5:
		speak("gawk")


## Something they heard that is not a gunshot: a scream, glass breaking, an alarm. They stop and look that way;
## the jumpy ones (and more of them the scarier it is) run.
func noticed(from: Vector3, scary: float) -> void:
	if not visible or zombie or state >= State.FLEE or _act_then != "" or _fighting:
		return
	var far := from.distance_to(global_position)
	if inside() and not home.open and far > 8.0:
		return
	_react(HEARS + randf() * 0.4, func() -> void:
		if state >= State.FLEE:
			return
		var brave: float = nature.brave if nature else 0.5
		if randf() < scary * (1.2 - brave):
			hear(from)
			return
		act_out("look", randf_range(2.5, 6.0))
		_face = from
		if randf() < 0.3:
			speak("gawk"), far / SOUND_SPEED)


## A needle in the neck from behind: a few unsteady moments, then they go limp and stay out for minutes.
func sedate(from: Vector3) -> void:
	if state >= State.STUNNED:
		return
	if partner:
		end_chat()
	_talking = false
	asleep = true
	state = State.STUNNED
	_twitch = 0.0
	_timer = INF
	velocity = Vector3.ZERO
	_show("_quiet_now")
	var push := (global_position - from) * Vector3(1, 0, 1)
	_react(0.6, func() -> void:
		if not asleep:
			return
		_fall(middle_of() + Vector3(0, 0.4, 0), push.normalized() * 6.0 + Vector3(0, -2.0, 0))
		state = State.DEAD
		_died_at = Time.get_ticks_msec()
		_clutch = false)


## The sedative wore off: up, scared, away.
func come_round() -> void:
	if not asleep or state != State.DEAD or stashed:
		return
	asleep = false
	mind.fear = 1.0
	state = State.STUNNED
	_twitch = 0.0
	_timer = -1.0


## Something terrible happened in front of them.
func witness() -> void:
	_react(SEES, func() -> void:
		if state < State.STUNNED:
			scream(0.25))


## Somebody fired a gun near here.
func panic() -> void:
	if zombie:
		return
	if state >= State.STUNNED or _tending and randf() < 0.7:
		return
	if state != State.FLEE and state != State.COWER:
		scream(0.35)
	if partner:
		end_chat()
	var startled := not wounded and body.doll == null and state != State.FLEE and state != State.COWER and _heard != Vector3.ZERO
	mind.fear = 1.0
	mind.leader = null
	if _words.is_processing() and not Voice.busy() or randf() < 0.3:
		speak("panic", 4.0)
	_talking = false
	_face = _heard if startled else Vector3.ZERO
	_begging = false
	if startled:
		_startle = randf_range(0.5, 1.15)
	if _fighting > 0.0:
		return                         # no time for that now
	if state == State.FLEE or state == State.COWER:
		_timer = maxf(_timer, randf_range(8.0, 14.0))
		return
	mind.react()


func _run_away() -> void:
	if zombie:
		return
	state = State.FLEE
	_hiding = false
	_begging = false
	_mourning = false
	_mopping = 0.0
	_pick_gait("run")
	_crowd_at = Vector3.ZERO
	var away: Vector3 = game.nearest_player(global_position)
	var best := global_position
	for i in 6:     # of a few random places, the one farthest from the gun
		var place: Vector3 = game.random_place()
		if place.distance_to(away) > best.distance_to(away) or best == global_position:
			best = place
	# with their friend: the same way, and the friend comes along
	if mate and is_instance_valid(mate) and mate.visible and mate.state < State.STUNNED and not mate.wounded and mate.global_position.distance_to(global_position) < 25.0:
		if mate.state == State.FLEE and not mate._hiding:
			best = mate._agent.target_position + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2))
			if randf() < 0.5:
				speak("mate_run", 3.0, true, mate if randf() < 0.5 else null)
		elif mate.state < State.FLEE and mate._fighting <= 0.0 and mate.global_position.distance_to(global_position) < 10.0:
			mate._heard = away
			mate._react(0.4, mate.panic)
			speak("mate_run", 3.0, true, mate)
	_agent.target_position = best
	_stuck_time = 0.0
	_stuck_pos = global_position


## Something everybody has to see: here, and on the other PCs when this one is the host.
func _show(what: StringName, args := []) -> void:
	callv(what, args)
	if Net.hosting:
		Net.show_everybody(self, what, args)


## Let out a scream, with this chance. A few people at a time: more is only noise.
func scream(chance := 1.0, shocked := false) -> void:
	if randf() > chance or _voice.playing or body.cut.has(0):
		return
	if zombie:
		groan()
		return
	_screaming = _screaming.filter(func(v: AudioStreamPlayer3D) -> bool: return is_instance_valid(v) and v.playing)
	if _screaming.size() >= (3 if chance >= 1.0 else 2):
		return
	_show("_shout", ["shock_" + info.sex.left(1) if shocked else "scream_%s%d" % [info.sex.left(1), randi() % 4], _pitch * randf_range(0.95, 1.05)])


func _shout(file: String, pitch: float) -> void:
	_quiet_now()
	_words.hush()
	_voice.stream = load("res://sounds/%s.wav" % file)
	_voice.pitch_scale = pitch
	SoundArrows.heard(global_position + Vector3(0, 1.5, 0), Color(0.95, 0.95, 0.95))
	if file.begins_with("scream") or file.begins_with("shock"):
		game.noticed(global_position, 22.0, 0.45, self)
	_voices += 1
	_voice.play()
	if file.begins_with("scream") or file.begins_with("shock"):
		_screaming.append(_voice)


func _quiet() -> void:
	if _voice.playing:
		_voice.stop()
	_voices = maxi(0, _voices - 1)


func _quiet_now() -> void:
	if body.cut.has(0) or state == State.DEAD:
		_words.hush()
	if _voice.playing:
		_quiet()


## Say one of the lines of voices/lines.json. `to`: call them by their name first.
## Say something of this kind: of the lines their voice has, one that fits who they are and what is going on.
## `about`: the topic of the question they answer.
func speak(kind: String, loud := 0.0, at_once := false, to: Npc = null, about := "") -> void:
	said_about = ""
	if zombie or body.cut.has(0) or state == State.DEAD or _voice.playing or (_words.is_processing() and not at_once) or not Voice.lines.has(kind):
		return
	if Voice.busy() and not at_once and loud <= 0.0 and kind != "beg":
		return
	var which := _words.pick(kind, _now(about))
	if which < 0:
		return
	for t: String in Voice.tags[kind][which]:
		if t.begins_with("@"):
			said_about = t
	_show("_speak", [kind, which, loud, Voice.lines.names.find(to.person_name + "!") if to else -1])


var said_about := ""            # the topic of what they last asked


## What is true for them right now: who they are, the time, the weather, what weapon they see, their friend.
func _now(about := "") -> Dictionary:
	var n := {info.sex.left(1): true, ("night" if Town.kind == "night" else "day"): true}
	var me := nature
	if me.brave > 0.6:
		n.brave = true
	elif me.brave < 0.35:
		n.timid = true
	if me.kind > 0.6:
		n.kind = true
	elif me.kind < 0.35:
		n.rude = true
	if me.kind < 0.5:
		n.dark = true
	if me.calm > 0.6:
		n.calm = true
	elif me.calm < 0.3:
		n.jumpy = true
	if me.social > 0.6:
		n.social = true
	elif me.social < 0.3:
		n.shy = true
	for t: String in ["nosy", "lively", "drinker"]:
		if float(me.get(t)) > 0.6:
			n[t] = true
	if me.temper > 0.6:
		n.hot = true
	if game.weather and game.weather.amount > 0.4 or Town.kind == "night":
		n.rain = true
	if mate and is_instance_valid(mate) and mate.state != State.DEAD:
		n.mate = true
	if mind:
		if mind._texting > 0.0:
			n.texting = true
		if mind.now() < mind._unsure_until:
			n.unsure = true
	var seen := 40.0
	var weapon := -1
	for a: Dictionary in game.armed():
		if a.gun and a.at.distance_to(global_position) < seen:
			seen = a.at.distance_to(global_position)
			weapon = a.get("weapon", -1)
	var what := Voice.weapon_tag(weapon)
	if what:
		n[what] = true
	if about:
		n["@"] = about
	return n
var _asked := false
var _greeted := false


func _speak(kind: String, which: int, loud: float, name_: int) -> void:
	if not Voice.lines.has(kind) or which < 0 or which >= Voice.lines[kind].size() or _words.number < 0:
		return
	var text: String = Voice.lines[kind][which]
	var time := 0.0
	_words.position = Vector3(0, 1.6, 0)
	if name_ >= 0 and name_ < Voice.lines.names.size():
		text = Voice.lines.names[name_] + " " + text
		time = _words.say("names", name_, loud)
		time += _words.say(kind, which, loud, true)
	else:
		time = _words.say(kind, which, loud)
	if kind.begins_with("job_") or kind.begins_with("hello"):
		met = true
		text = person_name + "\n" + text
	if Settings.subtitles:
		_say(text, time + 0.7)


## They lean into a bend and into running, and take small steps when they turn on the spot.
func _sway(delta: float) -> void:
	var turned := wrapf(rotation.y - _heading, -PI, PI) / maxf(delta, 0.001)
	_heading = rotation.y
	_turning = lerpf(_turning, clampf(turned, -6.0, 6.0), 1.0 - exp(-7.0 * delta))
	var speed := (velocity.length() if not Net.joined else (global_position - _was_at).length() / maxf(delta, 0.001))
	_was_at = global_position
	_low.lean = Vector2(clampf(_turning * minf(speed, 4.0) * 0.045, -0.24, 0.24), clampf((speed - _low.pace) * 0.10, -0.16, 0.20))
	_low.pace = lerpf(_low.pace, minf(speed, 6.0), 1.0 - exp(-2.5 * delta))


## Words above the head, for as long as it takes to read them.
func _say(text: String, time := 4.0) -> void:
	_label.text = text
	_label.visible = text != ""
	if text != "":
		await get_tree().create_timer(time, false, true).timeout
		if _label.text == text:
			_label.visible = false


## A bullet went through, as found by body.trace(), fired by player number `by`.
func shot(hit: Dictionary, dir: Vector3, by := Net.me) -> void:
	_wound(hit, dir)
	if Net.online:
		Net.tell_shot(self, hit, dir)
	if not Net.joined:
		hurt(hit, dir, by)


## What everybody sees of it.
func _wound(hit: Dictionary, dir: Vector3) -> void:
	var gore := Gore.here
	if hit.has("melee"):
		_struck(hit, dir)
		return
	if hit.group == 0:
		var small: bool = hit.get("burst", 0) == 0
		var brainy := body.through_brain(hit)
		body.pierce(hit, 0.0065 if small else 0.010, (0.024 if small else 0.044) if Settings.brains and brainy else 0.013)
		if hit.get("burst", 0) > 0:
			body.burst(hit.burst, hit)
		gore.spray(hit.to, dir, 0.9 if small else 1.5)
		gore.spray(hit.from, -dir, 0.5, 1.2)
		_leaks("nose", randf_range(0.2, 0.8))
		body.pepper(hit.get("more", PackedVector3Array()), hit.get("bones", PackedInt32Array()))
		if Settings.brains and brainy:
			gore.chunks("brain", randi_range(2, 4) if small else randi_range(9, 13), hit.to, dir, 4.2)
			gore.chunks("skull", randi_range(1, 3) if small else randi_range(4, 6), hit.to, dir, 4.8)
			gore.sound("sounds/gore_0.mp3", hit.to, 2.0, randf_range(0.9, 1.1))
			if not small:
				game.special()
		elif Settings.brains and hit.to.y - hit.from.y < 1.0 and body.skeleton.get_bone_name(hit.bone_in) == "head":       # through the jaw
			gore.chunks("skull", randi_range(2, 4), hit.to, dir, 3.2, 0.5, 0.5)
			_leaks("mouth", 0.1)
	else:
		var pellets: int = hit.get("pellets", 0)
		if pellets:
			var size := minf(0.008 + 0.004 * pellets, 0.034)
			body.pierce(hit, size, size * 0.9)
			body.pepper(hit.more, hit.bones)
			if pellets > 3:
				gore.chunks("meat", pellets / 2, hit.from, -dir, 3.0, 0.8, 0.6)
		else:                           # every gun its own hole: small and neat, or torn wide open at the back
			var power: float = hit.get("power", 1.0)
			body.pierce(hit, 0.0046 + 0.0013 * power, 0.0105 * power if power <= 1.2 else minf(0.0115 + 0.0155 * pow(power - 1.0, 0.7), 0.032 if hit.group == -1 else 0.026))
		gore.spray(hit.to, dir, 0.8 * hit.get("power", 1.0))
		gore.spray(hit.from, -dir, 0.35 + 0.1 * pellets, 1.0 + 0.1 * pellets)
		if state != State.DEAD:
			body.splash(0.04)
		if hit.group == -1 and hit.a.y > body.rest_of("chest").y:       # through a lung
			_leaks("mouth", randf_range(1.0, 2.5))
	if hit.group > 0 and hit.get("power", 1.0) > 1.2 and Settings.wounds and randf() < 0.45:       # a rifle breaks the bone
		_snap(body.skeleton.get_bone_name(hit.bone_in), hit.b)


## What a knife, a bat, an axe or a saw does to the body.
func _struck(hit: Dictionary, dir: Vector3) -> void:
	var gore := Gore.here
	var which: int = hit.melee
	match which:
		Weapon.KNIFE:
			body.gash(hit, 0.011, 0.0034, 0.035, 0.9)
			gore.spray(hit.from, -dir, 0.28, 0.8)
			gore.sound("weapon/hit_person.wav", hit.from, -6.0, randf_range(1.1, 1.3))
		Weapon.AXE:
			body.gash(hit, 0.048, 0.0105, 0.05, 1.8, 0.011, 0.6)
			gore.spray(hit.from, -dir, 0.9, 1.4)
			gore.sound("weapon/hit_person.wav", hit.from, 4.0, randf_range(0.75, 0.9))
			if hit.group >= 0:
				gore.sound("sounds/bone.wav", hit.from, 0.0, randf_range(0.8, 0.95))
			gore.chunks("meat", 3, hit.from, -dir, 2.6, 0.8, 0.6)
		Weapon.SAW:
			if randf() < 0.34:
				body.gash(hit, randf_range(0.025, 0.05), 0.0085, 0.045, 1.2, 0.030, 1.0)
			gore.spray(hit.from, (-dir + Vector3(randfn(0, 0.5), 0.6, randfn(0, 0.5))).normalized(), 0.55, 1.6)
			if randf() < 0.4:
				gore.chunks("meat", 1, hit.from, -dir, 3.4, 0.9, 0.5)
		Weapon.FIST:
			gore.sound("weapon/hit_person.wav", hit.from, -2.0, randf_range(1.0, 1.2))
			body.bruise(hit, randf_range(0.028, 0.038), 0.6)
			if hit.group == 0 and randf() < 0.45:
				_leaks("nose", randf_range(0.1, 0.5))
				gore.spray(hit.from, dir, 0.12, 0.6)
		_:
			gore.sound("weapon/hit_person.wav", hit.from, 4.0, randf_range(0.8, 1.0))
			body.bruise(hit, randf_range(0.045, 0.06), 1.0)
			if hit.group == 0:
				if which == Weapon.BAT:                # the skin splits over the bone
					body.gash(hit, randf_range(0.008, 0.015), 0.0013, 0.004, 0.35, 0.0)
				gore.sound("sounds/bone.wav", hit.from, 0.0, randf_range(0.8, 1.0))
				_leaks("nose", randf_range(0.1, 0.4))
				gore.spray(hit.from, dir, 0.45, 1.0)
				if randf() < 0.5:
					_leaks("mouth", randf_range(0.2, 0.6))
			if which == Weapon.SPIKED and Settings.wounds:
				var rest := body.skeleton.get_bone_global_rest(hit.bone_in).basis * body.pose()[hit.bone_in].basis.inverse()
				var skin: TriangleMesh = body._shape().hit[hit.bone_in]
				var line: Vector3 = (rest * (hit.line as Vector3)).normalized()
				var d := (rest * dir).normalized()
				var side := d.cross(line).normalized()
				for i in 4:                        # the nails
					var on := skin.intersect_ray(hit.a + line * randf_range(-0.05, 0.05) + side * randf_range(-0.02, 0.02) - d * 0.05, d)
					if on:
						var one := hit.duplicate()
						one.a = on.position
						one.na = on.normal
						body.gash(one, 0.004, 0.0026, 0.02, 0.35, 0.007, 1.0)
				gore.spray(hit.from, -dir, 0.4, 1.0)
	if state != State.DEAD:
		body.splash(0.015)


## Nobody there, as far as they know: they walk, stand or sit, and it comes from behind.
func off_guard(dir: Vector3) -> bool:
	var flat := (dir * Vector3(1, 0, 1)).normalized()
	return not self is Friend and state < State.FLEE and mind.fear < 0.3 and flat.dot(-global_basis.z) > 0.35


## Only the host: how badly. A stab in the back of somebody who knows nothing is over at once, and quiet.
func _beaten(hit: Dictionary, dir: Vector3, by: int) -> void:
	var which: int = hit.melee
	var head: bool = hit.group == 0
	var quiet := which == Weapon.KNIFE and off_guard(dir)
	_shot_by = by
	for other: Npc in game.people:                  # those who see it happen
		if other != self and other.state < State.STUNNED and other.global_position.distance_to(global_position) < 15.0 and other.mind.sees(middle_of()):
			other._react(SEES, other.panic)
	if quiet:
		health = 0
		_show("_quiet_now")
		die(hit.from, dir * 12.0)
		return
	var tears: float = {Weapon.AXE: 0.62, Weapon.SAW: 0.32}.get(which, 0.0)
	if which == Weapon.AXE and body.skeleton.get_bone_name(hit.bone_in) == "neck":
		tears = 1.3
	if tears > 0.0 and _comes_off(hit, dir, by, tears * randf_range(0.8, 1.2)):
		return
	if state == State.DEAD:
		if body.doll:
			_push(hit.from, dir * float({Weapon.KNIFE: 6.0, Weapon.SAW: 5.0, Weapon.FIST: 14.0}.get(which, 40.0)))
		return
	var harm: Array = {Weapon.KNIFE: [34, 75, 20], Weapon.BAT: [30, 62, 24], Weapon.SPIKED: [42, 85, 32], Weapon.AXE: [72, 130, 45], Weapon.SAW: [11, 25, 7], Weapon.FIST: [8, 17, 5]}[which]
	health -= int(harm[1 if head else 0 if hit.group == -1 else 2])
	if health <= 0:
		_react(FEELS, scream.bind(0.6))
		die(hit.from, dir * float({Weapon.KNIFE: 14.0, Weapon.SAW: 8.0, Weapon.FIST: 22.0}.get(which, 60.0)))
		return
	if state == State.STUNNED:
		return
	_react(FEELS, func() -> void:
		if state >= State.STUNNED:
			return
		scream()
		panic())
	if which == Weapon.SAW and health > 45:
		return
	if which == Weapon.FIST:
		if head and randf() < 0.22 and state < State.STUNNED:          # out for a moment
			_fall(hit.from, dir * 24.0)
			state = State.STUNNED
			_twitch = 0.0
			_timer = randf_range(2.0, 3.6)
		return
	_cripple(hit, dir)
	if which == Weapon.BAT:
		_clot = minf(_clot, 0.6)                 # no hole, hardly any blood
	if which in [Weapon.BAT, Weapon.SPIKED, Weapon.AXE] and state < State.STUNNED and (head or randf() < 0.55):
		_fall(hit.from, dir * 34.0)
		state = State.STUNNED
		_twitch = 0.0
		_timer = randf_range(1.8, 3.4)


var _torn_by := {}                # how much each part of them has been hacked at


## Every hard hit in the same place does more, until it comes off.
func _comes_off(hit: Dictionary, dir: Vector3, by: int, much: float) -> bool:
	if not Settings.limbs or _is_spared():
		return false
	_torn_by[hit.group] = float(_torn_by.get(hit.group, 0.0)) + much
	var middle := middle_of()
	var damage := {"center": hit.from - dir * 0.5, "middle": middle, "distance": 1.0, "limbs": [], "broken": [], "shot": true}
	if hit.group == -1:
		if not hit.has("melee") or _torn_by[-1] < 2.4 or body.waist != Vector4.ZERO:
			return false
		if body.doll == null:
			_fall(hit.from, dir * 10.0)
		damage.waist = body.plan_waist()
		Net.last_piece += 1
		damage.half = [(dir + Vector3(randfn(0, 0.2), 0.35, randfn(0, 0.2))) * 0.9, Net.last_piece]
		_show("_torn", [damage])
		if state != State.DEAD:
			_after_tear(damage, middle)
		return true
	if _torn_by[hit.group] < 1.0 or body.cut.has(hit.group):
		return false
	_torn_by[hit.group] = 0.0
	var bone: String = "neck" if hit.group == 0 else body.skeleton.get_bone_name(hit.bone_in).replace("hand", "forearm").replace("foot", "shin")
	if not Body.CUTS.has(bone):
		return false
	if body.doll == null:
		_fall(hit.from, dir * 14.0)
	damage.limbs = [_plan_limb(bone, damage.center)]
	damage.limbs[0][1] *= 0.3
	Net.score(by, "limbs")
	_show("_torn", [damage])
	if state == State.DEAD:
		return true
	_shot_by = by
	if hit.group == 0:
		die(hit.from, dir * 10.0)
		return true
	health -= 60
	_worst = [bone, body.rest_of(bone), Vector3.DOWN]
	bleeding = randf_range(10.0, 17.0)
	if health <= 0:
		die(hit.from, Vector3.ZERO)
		return true
	wounded = "crawl" if hit.group >= 3 else "hold_belly"
	state = State.STUNNED
	_twitch = 0.0
	_timer = randf_range(1.5, 2.6)
	_react(FEELS, scream)
	return true


func _is_spared() -> bool:
	return false


func _leaks(where: String, after: float) -> void:
	var life := _life
	await get_tree().create_timer(after).timeout
	if life == _life:
		body.leak(where)


## What it does to them. Only the host decides that.
func hurt(hit: Dictionary, dir: Vector3, by: int) -> void:
	if hit.has("melee"):
		_beaten(hit, dir, by)
		return
	if hit.get("tears", 0.0) > 0.0 and _comes_off(hit, dir, by, float(hit.tears) * randf_range(0.7, 1.3)):
		return
	var head: bool = hit.group == 0
	var pellets: int = hit.get("pellets", 0)
	var close: bool = pellets >= 4 and hit.distance < 4.5 and not head
	if state == State.DEAD:
		if body.doll:
			_push(hit.from, dir * (30.0 + 12.0 * pellets))
			if close:
				_shred(hit, dir, by)
		return
	if close and _shred(hit, dir, by):
		return
	if head and not pellets and not self is Friend and health > 0 and hit.get("burst", 0) == 0 and not body.through_brain(hit) and not _through_neck_bone(hit):
		_choke(hit, dir, by)
		return
	if pellets:
		health -= 100 if head and pellets > 1 else (18 if hit.group == -1 else 11) * pellets
	else:
		health -= 100 if head else roundi((50 if hit.group == -1 else 34) * float(hit.get("power", 1.0)))
	if health > 0:
		if state == State.STUNNED:
			return
		_shot_by = by
		if state == State.FLEE and not head and not wounded and randf() < 0.35:
			# running for their life, they do not feel it yet: then they notice the blood
			_react(randf_range(2.0, 5.0), func() -> void:
				if state >= State.STUNNED or health <= 0:
					return
				if randf() < 0.6:
					speak("unaware", 3.0, true)
				else:
					scream()
				_cripple(hit, dir)
				panic())
			return
		_react(FEELS, func() -> void:
			if state >= State.STUNNED:
				return
			if state == State.COWER:
				state = State.WALK
			scream()
			panic())
		_cripple(hit, dir)
		return
	if head:
		Net.score(by, "headshots")
	else:
		_react(FEELS, scream.bind(0.6))
	_shot_by = by
	die(hit.from, dir * (55.0 + 14.0 * pellets))


func die(at: Vector3, impulse: Vector3) -> void:
	if state == State.DEAD:
		return
	if body.doll:
		_push(at, impulse)
	else:
		_fall(at, impulse)
	Net.score(_shot_by, "kills")
	_show("_dead")
	_come_back(_life)


func _dead() -> void:
	state = State.DEAD
	_died_at = Time.get_ticks_msec()
	if body.cut.has(0):
		_quiet_now()
	_clutch = false
	_tending = null
	_mopping = 0.0
	_puddle(_life)
	_ageing(_life)
	if body._wound_a:
		_leaks("mouth", randf_range(0.8, 2.0))


func _push(at: Vector3, impulse: Vector3) -> void:
	var nearest: PhysicalBone3D = null
	for part: PhysicalBone3D in body.doll.get_children():
		if nearest == null or part.global_position.distance_to(at) < nearest.global_position.distance_to(at):
			nearest = part
	nearest.apply_impulse(impulse, at - nearest.global_position)


## Go limp.
func _fall(at: Vector3, impulse: Vector3) -> void:
	if partner:
		end_chat()
	_talking = false
	_show("_limp", [velocity, at, impulse])


func _limp(speed: Vector3, at: Vector3, impulse: Vector3) -> void:
	if body.doll or stashed:
		return
	if _things:
		_things.drop_all(impulse)
	velocity = Vector3.ZERO
	_label.visible = false
	_shape.set_deferred("disabled", true)
	_agent.avoidance_enabled = false
	_blend.active = false
	_anim.pause()
	_upright = body.pose()
	if body.bent:                      # the physics has to start from what is seen
		var s := body.skeleton
		for b in s.get_bone_count():
			var parent := s.get_bone_parent(b)
			s.set_bone_pose(b, (body.bent[parent].affine_inverse() if parent >= 0 else Transform3D.IDENTITY) * body.bent[b])
		body.bent.clear()
	_low.want = false
	_low.amount = 0.0
	_upright_at = Engine.get_physics_frames()
	var brain: Vector3 = _upright[body.skeleton.find_bone("head")] * Vector3(0, 0.08, 0)
	body.doll = Ragdoll.start(body.skeleton, speed, at, impulse)
	if brain.distance_to(at) > 0.17 and impulse.length() < 70.0 and not body.cut.has(0):
		body.doll.tense(randf_range(0.6, 1.1))
	get_tree().create_timer(0.6).timeout.connect(func() -> void:
		if body.doll:
			var where: Vector3 = body.doll.get_node("pelvis").global_position
			Gore.here.sound({"grass": "sounds/fall_grass.wav", "road": "sounds/fall_road.wav"}.get(Town.ground_at(where), "weapon/fall.wav"), where, 0.0, randf_range(0.9, 1.1)))


func _puddle(life: int) -> void:
	await get_tree().create_timer(2.2).timeout
	if life != _life or not body.doll or not Settings.blood or body._wound_a.is_empty() and body.cut.is_empty():
		return
	var from: Vector3 = body.doll.get_node("chest").global_position
	var worst := 0.0
	for i in body._wound_a.size():          # under the biggest hole
		var b := body._wound_b[i]
		if b.w > worst and body.still_there(Vector3(b.x, b.y, b.z), body._wound_bone[i], 1.0):
			worst = b.w
			from = body.place_of(body._wound_bone[i], Vector3(b.x, b.y, b.z))
	Gore.here.pool(from, randf_range(0.9, 1.5))
	if body.cut.has(0):
		Gore.here.pool(body.pose()[body.skeleton.find_bone("neck")].origin, 0.9)
	for i in 8:
		await get_tree().create_timer(2.0).timeout
		if life != _life:
			return
		_mess.settle()


## A shotgun from close by: tears them in half, opens the body or takes a limb off.
func _shred(hit: Dictionary, dir: Vector3, by: int) -> bool:
	var middle := middle_of()
	var damage := {"center": hit.from - dir * 0.5, "middle": middle, "distance": 1.0, "limbs": [], "broken": [], "shot": true}
	var bone: String = body.skeleton.get_bone_name(hit.bone_in)
	if body.doll == null:
		_fall(hit.from, dir * (40.0 + 8.0 * hit.pellets))
	if hit.group == -1:
		if hit.pellets >= 6 and hit.distance < 3.2 and body.waist == Vector4.ZERO and randf() < 0.6:
			damage.waist = body.plan_waist()
			Net.last_piece += 1
			damage.half = [(dir + Vector3(randfn(0, 0.2), 0.35, randfn(0, 0.2))) * randf_range(1.2, 2.4), Net.last_piece]
		elif not body._torso_open:
			damage.torso = body.plan_torso(hit.from - dir)
		else:
			return false
	else:
		bone = bone.replace("hand", "forearm").replace("foot", "shin")
		if not Body.CUTS.has(bone) or body.cut.has(hit.group):
			return false
		damage.limbs = [_plan_limb(bone, damage.center)]
		damage.limbs[0][1] *= 0.45
		Net.score(by, "limbs")
	_show("_torn", [damage])
	if state == State.DEAD:
		return true
	_shot_by = by
	if hit.group == -1:
		_after_tear(damage, middle)
		return true
	health -= 60
	_worst = [bone, body.rest_of(bone), Vector3.DOWN]
	bleeding = randf_range(10.0, 17.0)
	if health <= 0:
		die(hit.from, Vector3.ZERO)
		return true
	wounded = "crawl" if hit.group >= 3 else "hold_belly"
	state = State.STUNNED
	_twitch = 0.0
	_timer = randf_range(1.5, 2.6)
	_react(FEELS, scream)
	return true


## Dead, or the top half is still alive for a little while.
func _after_tear(damage: Dictionary, middle: Vector3) -> void:
	if damage.has("waist") and not self is Friend and randf() < 0.4 and not damage.has("head") and damage.limbs.all(func(l: Array) -> bool: return not l[0].contains("arm") and l[0] != "neck"):
		state = State.STUNNED
		wounded = "crawl"
		health = 1
		_twitch = 0.0
		_timer = randf_range(1.6, 2.6)
		bleeding = randf_range(9.0, 16.0)
		_worst = ["spine", body.rest_of("spine"), Vector3.DOWN]
		scream()
	else:
		die(middle, Vector3.ZERO)
	for other: Npc in game.people:         # somebody saw that
		if other != self and other.global_position.distance_to(middle) < 25.0:
			other.witness()


# -- fire ------------------------------------------------------------------------------------------

## Set somebody on fire.
func ignite(by := Net.me) -> void:
	if alight:
		return
	if Net.joined:
		Net.ask_ignite(self)
		return
	_fire_by = by
	_burnt = 0.0
	_pain = 0.0
	_rolling = 0.0
	_burn_left = randf_range(8.0, 14.0)
	_roll_at = randf_range(2.2, 4.5) if randf() < 0.5 and not self is Friend else INF
	_show("_catch_fire")
	if state == State.DEAD:
		return
	_react(FEELS, func() -> void:
		if alight and state != State.DEAD:
			_voice.stop()
			scream()
			if state < State.STUNNED:
				state = State.WALK
				panic())
	if self is Friend:
		return
	for other: Npc in game.people:
		if other == self or other.global_position.distance_to(global_position) > 14.0 or other.state >= State.STUNNED or other.alight:
			continue
		if not other.wounded and not other._helping and other.global_position.distance_to(global_position) < 11.0 and randf() < 0.22:
			other._react(SEES + 0.7, other._go_help.bind(self))
		else:
			other._react(SEES, other.panic)


func _catch_fire() -> void:
	alight = true
	if _fire:
		_fire._stop()
	_fire = Flames.on(body)


func _fire_out() -> void:
	alight = false
	if is_instance_valid(_fire):
		_fire._stop()
		body.char_skin(0.0, 0.0)
	_fire = null


## Only on the host: what the fire does to them.
func _burn(delta: float) -> void:
	_burnt += delta
	if state == State.DEAD:
		_burn_left -= delta
		if _burn_left < 0.0:
			_show("_fire_out")
		return
	_pain += delta * (5.0 if _rolling > 0.0 else 11.5)
	if _pain >= 1.0:
		health -= int(_pain)
		_pain -= int(_pain)
	if health <= 0:
		_shot_by = _fire_by
		_burn_left = randf_range(9.0, 15.0)
		die(middle_of(), Vector3.ZERO)
		return
	if self is Friend:
		if _burnt > 3.5:
			_show("_fire_out")
		return
	if randf() < delta * 0.35:
		speak("hurt_fire", 5.0)
	elif randf() < delta * 0.9:
		scream()
	if state == State.FLEE and not _helping and (randf() < delta * 1.3 or _agent.is_navigation_finished()):      # this way, that way
		_agent.target_position = global_position + Vector3(randfn(0, 1), 0, randfn(0, 1)).normalized() * randf_range(3.0, 8.0)
		_timer = 9.0
	if randf() < delta * 0.8:
		for other: Npc in game.everyone():
			if not other.alight and other != self and other.middle_of().distance_to(middle_of()) < 0.75 and not other is Friend:
				other.ignite(_fire_by)
	if _burnt > _roll_at and state < State.STUNNED:
		_roll_at = INF
		_fall(middle_of(), -global_basis.z * 14.0)
		state = State.STUNNED
		_twitch = 0.0
		_rolling = randf_range(2.6, 3.6)
		_timer = _rolling + randf_range(0.8, 2.0)
	if state != State.STUNNED:
		_rolling = 0.0
	elif _rolling > 0.0:
		_rolling -= delta
		body.doll.roll(7.5 * (1.0 if fmod(_rolling, 1.7) > 0.75 else -1.0))
		if _rolling <= 0.3:
			_rolling = 0.0
			if randf() < 0.75:
				_saved_from_fire()


func _saved_from_fire() -> void:
	_show("_fire_out")
	if not wounded and health < 60 and randf() < 0.6:
		wounded = "limp"
		_pick_gait("run")


func _go_help(who: Npc) -> void:
	if state >= State.STUNNED or alight or wounded or not who.alight:
		return
	if partner:
		end_chat()
	_helping = who
	_help_time = 0.0
	_patting = 0.0


## Run to somebody on fire and beat the flames out.
func _help(delta: float) -> void:
	_help_time += delta
	if not _helping.alight or _helping.state == State.DEAD or _help_time > 12.0 or alight:
		_helping = null
		_patting = 0.0
		_face = Vector3.ZERO
		_timer = randf_range(8.0, 14.0)
		if state < State.STUNNED:
			_run_away()
		return
	var to := _helping.middle_of() - global_position
	to.y = 0.0
	if to.length() < 1.15:
		state = State.IDLE
		_timer = 5.0
		_face = _helping.middle_of()
		_patting += delta
		if _helping.state == State.FLEE:         # hold still!
			_helping.state = State.COWER
			_helping._timer = 5.0
		if _patting > 2.2:
			_helping._saved_from_fire()
	else:
		_patting = 0.0
		_face = Vector3.ZERO
		if state != State.FLEE:
			_gait = "run"
			_pick_gait("run")
		state = State.FLEE
		_timer = 5.0
		_agent.target_position = global_position + to


## The electric kind of hit: down, cramping and screaming, but they get up again.
func tase(at: Vector3, dir: Vector3) -> void:
	if Net.joined:
		Net.ask_tase(self, at, dir)
		return
	if state == State.DEAD:
		return
	if state != State.STUNNED:
		_fall(at, dir * 6.0)
	state = State.STUNNED
	_twitch = 3.6
	_timer = randf_range(5.2, 7.0)
	_show("_quiet_now")
	_react(FEELS, func() -> void:          # the muscles cramp at once, the scream takes a moment
		if state == State.STUNNED:
			scream(1.0, true))


## An explosion at `center`: tears apart whoever is close and knocks over the others.
func blast(center: Vector3, by := Net.me) -> void:
	var middle := middle_of()
	var distance := maxf(0.0, middle.distance_to(center) - 0.25)
	if distance > 9.0 or stashed:
		return
	if body.doll == null:
		_fall(center, Vector3.ZERO)
	body.doll.blast(center, 15.0 if distance < 6.0 else 7.0)
	if distance > 5.5:
		if state != State.DEAD:
			state = State.STUNNED
			_twitch = 0.0
			_timer = randf_range(2.5, 4.5)
			scream()
		return
	# what breaks is decided here, so that it is the same on every PC
	var damage := {"center": center, "middle": middle, "distance": distance, "limbs": []}
	if distance < 3.6:
		if randf() < 0.6:
			damage.head = body.plan_head(center)
		var chance := clampf(1.15 - distance * 0.27, 0.2, 1.0)
		for pair: Array in [["neck"], ["upper_arm_L", "forearm_L"], ["upper_arm_R", "forearm_R"], ["thigh_L", "shin_L"], ["thigh_R", "shin_R"]]:
			if randf() < chance * (0.5 if pair[0] == "neck" else 0.85):
				damage.limbs.append(_plan_limb(pair.pick_random(), center))
		if distance < 2.2 or randf() < 0.3:
			damage.torso = body.plan_torso(center)
	if distance < 2.6 and body.waist == Vector4.ZERO and randf() < (0.9 if distance < 1.5 else 0.5):
		damage.erase("torso")
		damage.waist = body.plan_waist()
		Net.last_piece += 1
		damage.half = [((middle - center).normalized() + Vector3(randfn(0, 0.3), 0.5, randfn(0, 0.3))) * randf_range(1.5, 4.0), Net.last_piece]
	damage.broken = []
	for bone: String in ["shin_L", "shin_R", "forearm_L", "forearm_R", "thigh_L", "thigh_R", "upper_arm_L", "upper_arm_R"]:
		if distance < 4.5 and randf() < 0.35 and not damage.limbs.any(func(l: Array) -> bool: return Body.CUTS[l[0]][0] == Body.CUTS[bone][0]):
			damage.broken.append(bone)
	Net.score(by, "limbs", damage.limbs.filter(func(l: Array) -> bool: return not body.cut.has(Body.CUTS[l[0]][0])).size())
	_show("_torn", [damage])
	if state != State.DEAD:
		_shot_by = by
		_after_tear(damage, middle)


## The pose to tear apart: just gone limp, the physics bodies need a moment to take it over.
func _whole() -> Array[Transform3D]:
	return _upright if _upright and Engine.get_physics_frames() - _upright_at < 3 else body.pose()


## [bone, how it flies, how it spins, its number]
func _plan_limb(bone: String, center: Vector3) -> Array:
	var at := _whole()[body.skeleton.find_bone(bone)].origin
	var away := (at - center).normalized()
	Net.last_piece += 1
	return [bone, (away + Vector3(randfn(0, 0.35), randf_range(0.35, 1.0), randfn(0, 0.35))).normalized() * randf_range(5.0, 11.0),
		Vector3(randfn(0, 7), randfn(0, 7), randfn(0, 7)), Net.last_piece]


func _torn(damage: Dictionary) -> void:
	var distance: float = damage.distance
	var middle: Vector3 = damage.middle
	var away := (middle - damage.center as Vector3).normalized()
	if distance < 4.5 and not damage.has("shot"):
		body.burn(0.75 / (1.0 + distance * 0.5))
		body.splash(0.5 / (1.0 + distance * 0.35))
	for bone: String in damage.broken:
		body.doll.snap(bone)
		if Settings.wounds and randf() < 0.6:
			var along := body.rest_of(Body.CUTS[bone][1]) - body.rest_of(bone)
			body.bone_end(bone, body.rest_of(bone) + along * randf_range(0.35, 0.7) + Vector3(0, 0, 0.035), Vector3(randfn(0, 0.5), -0.3, 1))
	if distance >= 3.6:
		return
	Gore.here.spray(middle, (away + Vector3.UP * 0.5).normalized(), 2.4, 6.0)
	if damage.get("head"):
		body.break_head(damage.head[0], damage.head[1])
	if not Settings.limbs:
		return
	var now := _whole()
	for limb: Array in damage.limbs:
		_lose_limb(limb, damage.center, now)
	if damage.has("waist") or damage.has("torso") or damage.get("head") or damage.limbs.size() > 2:
		game.special()
	if damage.has("waist"):
		var half := body.halve(damage.waist, damage.half[0], now)
		if half:
			Net.know_half(damage.half[1], half)
			Gore.here.chunks("meat", 14, middle, (away + Vector3.UP * 0.8).normalized(), 5.0, 0.9, 1.2)
	if damage.has("torso"):
		body.break_torso(damage.torso[0], damage.torso[1])
		Gore.here.chunks("meat", 12, middle, (away + Vector3.UP * 0.6).normalized(), 6.0, 0.7, 1.3)
	Gore.here.sound("sounds/sever.mp3", middle, 3.0)


func _lose_limb(limb: Array, center: Vector3, now: Array[Transform3D]) -> void:
	var at := body.cut_at(limb[0], now)
	var away := (at - center).normalized()
	var piece := body.sever(limb[0], limb[1], now)
	if piece == null:
		return
	piece.angular_velocity = limb[2]
	Net.know_piece(limb[3], piece)
	Gore.here.add_piece(piece)
	Gore.here.bleed(piece, at)
	Gore.here.spray(at, away, 1.3, 5.0)
	Gore.here.chunks("meat", 4, at, away, 5.0, 0.6)


func middle_of() -> Vector3:
	return body.doll.get_node("chest").global_position if body.doll else global_position + Vector3(0, 1.1, 0)


func _pick_gait(which: String) -> void:
	_gait = wounded if wounded else which
	if _gait == "walk" and mind.fear > 0.25 and _gaits.has("scared"):
		_gait = "scared"                    # still shaken: slow, looking about
	_speed = _gaits[_gait][1] * randf_range(0.95, 1.1) * (1.25 if wounded else 1.0)
	if _gait == "scared":
		_speed = clampf(_speed, 0.45, 1.0)
	elif _gait == "walk":
		_speed = clampf(_speed, 0.75, 1.7)
	elif _gait == "crawl":
		_speed = randf_range(0.3, 0.42)


## A shot that does not kill at once: what can they still do?
func _cripple(hit: Dictionary, dir: Vector3) -> void:
	var bone: String = body.skeleton.get_bone_name(hit.bone_in)
	var at: Vector3 = hit.a
	var spine: bool = hit.group == -1 and Vector2(hit.b.x, hit.b.z + 0.035).distance_to(Vector2.ZERO) < 0.35 and absf(at.lerp(hit.b, 0.5).x) < 0.022
	var knee: bool = hit.group >= 3 and minf(at.distance_to(body.rest_of("shin_L")), at.distance_to(body.rest_of("shin_R"))) < 0.1
	_worst = [bone, at, (at - hit.b).normalized() if at.distance_to(hit.b) > 0.01 else Vector3.BACK]
	if spine or knee or bone.begins_with("shin") or bone.begins_with("foot"):
		wounded = "crawl"
		bleeding = randf_range(12.0, 19.0) if bleeding <= 0.0 else bleeding * 0.6
		_show("_snap", [bone, at])
		_fall(hit.from, dir * 22.0)
		state = State.STUNNED
		_twitch = 0.0
		_timer = randf_range(1.2, 2.2)
	elif hit.group >= 3:
		wounded = "drag_leg" if wounded == "limp" or randf() < 0.4 else "limp"
		bleeding = randf_range(20.0, 35.0) if bleeding <= 0.0 else bleeding * 0.7
		_gives_way = randf_range(5.0, 14.0) if wounded == "limp" else randf_range(3.0, 8.0)
		if randf() < 0.45:
			_clot = bleeding * randf_range(0.4, 0.8)
		if bone.begins_with("thigh"):
			_show("_hold_at", [at, bone])
	elif hit.group > 0:
		bleeding = randf_range(28.0, 50.0) if bleeding <= 0.0 else bleeding * 0.7
		if randf() < 0.75:
			_clot = bleeding * randf_range(0.3, 0.7)
		if not wounded:
			_show("_hold_at", [at, bone])
	elif hit.group == -1 and wounded != "crawl":
		wounded = "hold_belly"
		bleeding = randf_range(11.0, 19.0)
		_show("_hold_at", [(at if at.z > hit.b.z else hit.b as Vector3)])


func _hold_at(place: Vector3, bone := "spine") -> void:
	_low.bone = bone
	_low.hands = 0
	_clutch = bone != "spine"
	if _clutch:
		var left := bone.ends_with("_L")
		if bone.contains("arm") or bone.begins_with("hand"):         # the other hand
			_low.hands = -1 if left else 1
		elif bone.begins_with("thigh"):
			_low.hands = 1 if left else -1
		_low.wound = place
		var along := body.rest_of(bone)
		_low.out = ((place - along) * Vector3(1, 0, 1)).normalized() if (place - along).length() > 0.01 else Vector3.BACK
		if bone in ["neck", "head"]:
			_low.out = Vector3(_low.out.x * 0.5, 0, 1).normalized()
			_low.wound = Vector3(clampf(place.x, -0.05, 0.05), place.y, maxf(place.z, along.z + (0.05 if bone == "neck" else 0.07)))
		return
	_low.wound = Vector3(clampf(place.x, -0.1, 0.1), clampf(place.y, 0.98, 1.3), maxf(place.z, 0.08))


func _snap(bone: String, at: Vector3) -> void:
	Gore.here.sound("sounds/bone.wav", middle_of(), 0.0, randf_range(0.85, 1.15))
	if Settings.wounds and not bone in ["spine", "chest", "pelvis"]:
		body.bone_end(bone, at, Vector3(0, -0.4, 1))


## What a wound does while they still live: it bleeds, less and less; the leg gives way; they call for somebody.
func _suffer(delta: float) -> void:
	_hurt_for += delta
	_gives_way -= delta
	if _gives_way < 0.0 and state < State.STUNNED and wounded in ["limp", "drag_leg"]:
		_gives_way = INF
		_fall(global_position, -global_basis.z * 20.0)
		wounded = "crawl"
		state = State.STUNNED
		_twitch = 0.0
		_timer = randf_range(1.2, 2.4)
		scream(0.5)
	if not _called and _hurt_for > 1.6 and state < State.STUNNED and bleeding > 0.0 and not alight:
		_called = true
		_cry_for_help()
	if bleeding <= 0.0:
		return
	_moan -= delta
	if _moan < 0.0 and state < State.STUNNED and _called:
		_moan = randf_range(5.0, 11.0)
		speak("dying" if bleeding < 7.0 and _clot > bleeding else ["hurt", {"crawl": "hurt_leg", "limp": "hurt_leg", "drag_leg": "hurt_leg"}.get(wounded, "hurt")].pick_random() if wounded else "hurt_arm")
	bleeding -= delta
	_ebb = move_toward(_ebb, 0.3, delta * 0.03)
	_next_ooze -= delta
	if _next_ooze < 0.0 and _worst:
		_next_ooze = 3.0 + 3.0 * (1.0 - _ebb)
		_show("_ooze", _worst + [_ebb])
	_clot -= delta
	if _clot < 0.0:                          # it has stopped: they will live
		_stop_bleeding()
	elif bleeding <= 0.0:
		health = 0
		die(middle_of(), Vector3.ZERO)


var _moan := 2.5


func _stop_bleeding() -> void:
	bleeding = 0.0
	_clot = INF


func _ooze(bone: String, at: Vector3, out: Vector3, strength := 1.0) -> void:
	body._pour(body.skeleton.find_bone(bone), at, out, 0.6 * strength, 3.5)
	if Settings.blood and body.doll == null:
		Blood.here.pour(global_position + Vector3(randfn(0, 0.06), 0.0, randfn(0, 0.06)), Vector3.UP, randf_range(2.0, 5.0) * strength)


func _through_neck_bone(hit: Dictionary) -> bool:
	if body.skeleton.get_bone_name(hit.bone_in) != "neck" and body.skeleton.get_bone_name(hit.bone_out) != "neck":
		return false
	var middle := body.rest_of("neck") + Vector3(0, 0.04, -0.02)
	return Geometry3D.get_closest_point_to_segment(middle, hit.a, hit.b).distance_to(middle) < 0.022


## Shot through the throat or the jaw, but not the brain: both hands on it, and not long to live.
func _choke(hit: Dictionary, dir: Vector3, by: int) -> void:
	_shot_by = by
	health = maxi(health - 70, 1)
	var bone: String = body.skeleton.get_bone_name(hit.bone_in)
	_worst = [bone, hit.a, (hit.a - hit.b).normalized() if hit.a.distance_to(hit.b) > 0.01 else Vector3.BACK]
	bleeding = randf_range(8.0, 13.0) if bone == "neck" else randf_range(14.0, 24.0)
	_clot = INF
	if state >= State.STUNNED:
		return
	wounded = "hold_belly"
	_show("_hold_at", [hit.a if hit.a.z > hit.b.z else hit.b, bone])
	_react(FEELS, func() -> void:
		if state == State.DEAD:
			return
		if state < State.STUNNED:
			_run_away())
	_gives_way = INF
	var life := _life
	await get_tree().create_timer(bleeding * 0.55).timeout
	if life == _life and state < State.STUNNED and wounded == "hold_belly":        # down on the ground for the last bit
		_fall(hit.from, dir * 8.0)
		wounded = "crawl"
		state = State.STUNNED
		_twitch = 0.0
		_timer = randf_range(1.0, 2.0)


# -- friends ------------------------------------------------------------------------------------------

func _cry_for_help() -> void:
	if mate == null or mate.state >= State.STUNNED or mate.stashed:
		speak("help_alone" if bleeding > 8.0 or randf() < 0.4 else "dying", 2.0)
		return
	speak("help_friend", 4.0, false, mate)
	if mate.global_position.distance_to(global_position) < 42.0:
		mate._react(HEARS + randf_range(0.3, 1.2), mate._come_to.bind(self), global_position.distance_to(mate.global_position) / SOUND_SPEED)


func _come_to(who: Npc) -> void:
	if state >= State.STUNNED or alight or wounded or bleeding > 0.0 or who.state == State.DEAD or randf() < 0.15:
		return
	if partner:
		end_chat()
	_begging = false
	_hiding = false
	_tending = who
	_patting = 0.0
	_help_time = 0.0


## Run to a wounded friend and press on the wound. Sometimes that is enough.
func _tend(delta: float) -> void:
	_help_time += delta
	var who := _tending
	if who.state == State.DEAD or who.stashed:
		_tending = null
		_patting = 0.0
		if who.middle_of().distance_to(global_position) < 6.0 and state < State.STUNNED:
			_mourn(who)
		elif state < State.STUNNED:
			_run_away()
			_timer = randf_range(8.0, 14.0)
		return
	if state >= State.STUNNED or alight or wounded or who.bleeding <= 0.0 and who.wounded == "" or who.alight or _help_time > 30.0:
		_tending = null
		_patting = 0.0
		if state < State.STUNNED:
			_run_away()
			_timer = randf_range(8.0, 14.0)
		return
	var to := who.middle_of() - global_position
	to.y = 0.0
	if to.length() < 1.2 and who.state != State.GETUP:
		if _patting == 0.0:
			speak("patching" if who == mate or randf() < 0.5 else "help_stranger", 1.0, true, who if who == mate and randf() < 0.6 else null)
		state = State.IDLE
		_timer = 5.0
		_face = who.middle_of()
		_patting += delta
		who._tended = 0.4
		if _patting > 4.5:
			_patting = 0.0
			if randf() < 0.65:
				who._stop_bleeding()
			if game.quiet_for() > 8.0 and game.nearest_player(global_position).distance_to(global_position) > 18.0 and _help_time < 25.0:
				return                   # it is over for now: they stay with them
			_tending = null
			_run_away()
			_timer = randf_range(8.0, 14.0)
	else:
		_patting = 0.0
		_face = Vector3.ZERO
		if state != State.FLEE:
			_pick_gait("run")
		state = State.FLEE
		_timer = 5.0
		_agent.target_position = who.middle_of() * Vector3(1, 0, 1) + Vector3(0, global_position.y, 0)


## On their knees next to somebody who did not make it.
func _mourn(who: Npc) -> void:
	state = State.COWER
	_mourning = true
	_begging = false
	_face = who.middle_of()
	_timer = randf_range(9.0, 20.0)
	speak("mourning", 3.0, true, who)


# -- dead for a while --------------------------------------------------------------------------------

func _ageing(life: int) -> void:
	var time := 0.0
	while true:
		await get_tree().create_timer(2.0).timeout
		if life != _life or body.doll == null:
			return
		time += 2.0
		body.pale(clampf(time / 75.0, 0.0, 1.0))
		if time > 50.0:
			body.doll.stiffen(clampf((time - 50.0) / 110.0, 0.0, 1.0))
		if time > 40.0 and int(time) % 10 == 0 and not alight and Settings.blood:
			Flies.on(self)


## Pull the body by this bone to that place, for a moment. Only on the host's PC.
func drag(bone: String, to: Vector3) -> void:
	_drag_bone = bone
	_drag_to = to
	_drag_until = Time.get_ticks_msec() / 1000.0 + 0.25


func _dragged() -> void:
	var part := body.doll.get_node_or_null(_drag_bone) as PhysicalBone3D
	if part == null or Time.get_ticks_msec() / 1000.0 > _drag_until:
		_drag_bone = ""
		return
	var pull := (_drag_to - part.global_position) * 9.0
	part.linear_velocity = part.linear_velocity.lerp(pull.limit_length(4.0), 0.5)
	for other: String in ["pelvis", "chest"]:              # heavy, but it comes along
		var heavy := body.doll.get_node(other) as PhysicalBone3D
		var off := part.global_position - heavy.global_position
		if off.length() > 0.5:
			heavy.linear_velocity = heavy.linear_velocity.lerp(off.normalized() * minf(pull.length(), 2.4) + Vector3(0, heavy.linear_velocity.y, 0), 0.25)


## Into a bin or a cupboard: nobody will find them there.
func _hide_away() -> void:
	stashed = true
	_drop_doll()
	visible = false
	global_position = Vector3(0, -30, 0)
	reset_physics_interpolation()


# -- with a mop -----------------------------------------------------------------------------------------

func _next_stain() -> void:
	var at := Blood.here.dirtiest(global_position, global_position.y)
	if at == Vector3.INF or game.quiet_for() < 20.0:
		_agent.target_position = game.random_place()
		if at == Vector3.INF and not game.seen(global_position):
			rest()
		return
	var off := (global_position - at) * Vector3(1, 0, 1)
	_agent.target_position = at + off.normalized() * 0.75


func _start_mopping() -> void:
	var at := Blood.here.dirtiest(global_position, global_position.y, 2.2)
	state = State.IDLE
	_timer = randf_range(2.0, 5.0)
	if at == Vector3.INF:
		return
	_face = at
	_mopping = randf_range(4.5, 6.5)
	_timer = _mopping
	Gore.here.sound("sounds/mop.wav", at, -6.0, randf_range(0.9, 1.1))


func _scrub_on(delta: float) -> void:
	var before := _mopping
	_mopping -= delta
	if state != State.IDLE:
		_mopping = 0.0
	elif floorf(before / 0.6) != floorf(_mopping / 0.6):
		_show("_scrub", [_face + Vector3(randfn(0, 0.16), 0, randfn(0, 0.16))])


func _scrub(at: Vector3) -> void:
	Blood.here.wash(at, Vector3.UP, 0.55, 0.42)


## The mop comes along in their right hand.
func _take_mop(yes: bool) -> void:
	if _mop:
		_mop.queue_free()
		_mop = null
	if not yes:
		return
	var mop := Mop.new()
	mop.body = body
	mop.of = self
	_mop = mop
	add_child(mop)


func _get_up() -> void:
	var limp := body.pose()
	var skeleton := body.skeleton
	var pelvis := limp[skeleton.find_bone("pelvis")]
	var clip := "moves/crawl" if wounded == "crawl" else "getup_back" if pelvis.basis.z.y > 0.0 else "getup_front"
	# stand so that the clip starts where the hips are, with the head pointing the same way
	var anim := _anim.get_animation(clip)
	var path := String(_anim.get_node(_anim.root_node).get_path_to(skeleton)) + ":pelvis"
	var hips: Vector3 = anim.position_track_interpolate(anim.find_track(path, Animation.TYPE_POSITION_3D), 0.0)
	var up: Vector3 = anim.rotation_track_interpolate(anim.find_track(path, Animation.TYPE_ROTATION_3D), 0.0) * Vector3.UP
	var lies := limp[skeleton.find_bone("chest")].origin - pelvis.origin
	var turn := atan2(lies.x, lies.z) - atan2(up.x, up.z)
	var place := pelvis.origin - Basis(Vector3.UP, turn) * hips
	place.y = game.ground_height(place)
	_show("_rise", [clip, place, turn - PI])
	scream(0.3)


func _rise(clip: String, place: Vector3, yaw: float) -> void:
	var limp := body.pose()
	var skeleton := body.skeleton
	_drop_doll()
	rotation = Vector3(0, yaw, 0)
	global_position = place
	_track.clear()
	reset_physics_interpolation()
	skeleton.force_update_transform()
	var pose: Array[Transform3D] = []
	for b in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(b)
		pose.append((limp[parent] if parent >= 0 else skeleton.global_transform).affine_inverse() * limp[b])
	_blend.begin(pose, 0.8)
	_anim.speed_scale = 1.15
	_anim.play(clip, 0.0)
	_anim.seek(0.0, true)
	state = State.GETUP
	_timer = 0.8 if clip == "moves/crawl" else _anim.get_animation(clip).length / 1.15 - 0.15


## How many dead lie here longer.
func _older_ones() -> int:
	return game.people.filter(func(p: Npc) -> bool: return p.state == State.DEAD and p._died_at < _died_at).size()


## After a while a newcomer takes their place, somewhere out of the way, when nobody is looking.
func _come_back(life: int) -> void:
	await get_tree().create_timer(40.0).timeout
	while life == _life and state == State.DEAD:
		if stashed or not game.seen(middle_of()) and game.people.filter(func(p: Npc) -> bool: return p.state == State.DEAD).size() - _older_ones() > game.BODIES:
			break
		await get_tree().create_timer(1.0).timeout
	if life == _life and state == State.DEAD:
		renew()


func renew() -> void:
	if not zombie and not home and not cleaner and not stashed and game.remembers(middle_of()):
		_show("_remember", [middle_of() * Vector3(1, 0, 1) + Vector3(0, Town.CURB, 0)])
	mind.fresh()
	health = 100
	_called = false
	_ebb = 1.0
	_clot = INF
	_gives_way = INF
	_hurt_for = 0.0
	_tended = 0.0
	_tending = null
	_mourning = false
	wounded = ""
	bleeding = 0.0
	_helping = null
	_patting = 0.0
	_show("_anew", [home.hides.pick_random() if home else game.random_place()])
	_stroll()


## Somebody left flowers.
func _remember(place: Vector3) -> void:
	Memorial.at(place, person_name, game)


## Say nothing more than that they are there; the rest is up to them.
func cowers_quietly() -> bool:
	return state == State.COWER and not _begging and not _mourning and not wounded and game.nearest_player(global_position).distance_to(global_position) < 14.0


func _anew(place: Vector3) -> void:
	asleep = false
	zombie = false
	_low.lurch = Vector3.ZERO
	_prey = null
	_torn_by.clear()
	_peeking = false
	_greeted = false
	if _things:
		_things.fresh()
	_life += 1
	stashed = false
	visible = true
	_clutch = false
	_low.bone = "spine"
	_low.hands = 0
	_drag_bone = ""
	_leave = Vector3.ZERO
	_drop_doll()
	_fire_out()
	body.heal()
	_quiet_now()
	_anim.speed_scale = 1.0
	_anim.play("idle")
	met = false
	state = State.IDLE
	global_position = place
	_track.clear()
	reset_physics_interpolation()
	_shape.set_deferred("disabled", false)
	_agent.avoidance_enabled = true


func _drop_doll() -> void:
	if body.doll:
		body.doll.physical_bones_stop_simulation()
		body.doll.queue_free()
		body.doll = null


# -- on the PC of somebody who joined --------------------------------------------------------------

## Do as the host says.
func _follow(delta: float) -> void:
	if body.doll:
		body.doll.follow(body.skeleton)
		return
	if state == State.GETUP:
		_timer -= delta
		if _timer < 0.0:
			_shape.disabled = false
			_anim.speed_scale = 1.0
			state = State.IDLE
		return
	if not _track.at(Net.now() - NetTrack.BEHIND):
		return
	global_position = _track.place
	rotation.y = _track.yaw
	Gore.here.walk(self, rotation.y)
	var now: Dictionary = _track.data
	state = now.state
	_anim.speed_scale = now.speed
	if _anim.assigned_animation != now.anim:
		if _things:
			_things.doing(now.anim)
		_anim.play(now.anim, 0.15 if state in [State.FLEE, State.COWER] else 0.3)
