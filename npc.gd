class_name Npc
extends CharacterBody3D
## A townsperson: strolls between random places on the pavement, pauses, chats with others,
## waves when you come close and talks back when you greet them. Gunshots make them run or
## cower. A taser drops them until they get up again; bullets and rockets do worse.

enum State { WALK, IDLE, MEET, CHAT, WAVE, GREET, FLEE, COWER, STUNNED, GETUP, DEAD }

## Average human reaction times, in seconds: to a touch or pain, to a sound, to something seen.
const FEELS := 0.15
const HEARS := 0.16
const SEES := 0.25
const SOUND_SPEED := 343.0

const LINES := {
	"Business": ["Late for a meeting. Again.", "Have you seen a good coffee place?", "I should have worn other shoes."],
	"Construction": ["That building? Built it myself. Mostly.", "Measure twice, cut once.", "Break time is the best time."],
	"Delivery": ["Are you number 14? No? Darn.", "Forty parcels down, forty to go."],
	"Fire": ["All quiet today. Just how I like it.", "Check your smoke alarm, yeah?"],
	"Gardener": ["I planted that big tree, you know.", "Please stay off the grass!"],
	"Medical": ["Remember to drink some water.", "Twelve-hour shift. I need a bench."],
	"Pilot": ["Clear skies. Perfect flying weather.", "Feels odd being on the ground."],
	"Police": ["Everything all right?", "Use the crosswalks, please.", "Quiet day on the square."],
	"Sports": ["Ten laps around the square, every day!", "Race you to the big tree?"],
	"": ["Lovely day, isn't it?", "Oh, hi there!", "I just love this square.", "Nice to see a friendly face.", "Just stretching my legs."],
}
const NAMES := {
	"female": ["Anna", "Maya", "Lucia", "Sofia", "Grace", "Nora", "Ivy", "Clara", "Ruth", "Zoe", "Emma", "Hana", "Lily", "Rosa", "Alice", "Petra", "Yuki", "Elena", "Dana", "Mina"],
	"male": ["Marcus", "Leo", "Daniel", "Omar", "Victor", "Sam", "Felix", "Tom", "Ravi", "Hugo", "Ben", "Carl", "Nico", "Adam", "Max", "Jon", "Theo", "Pablo", "Igor", "Yusuf", "Karl", "Dev", "Otto", "Paul", "Eric", "Noah"],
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
var _track := NetTrack.new()   # where the host says they are
var _life := 0                 # counts newcomers, so that old timers leave them alone

static var _voices := 0
var _timer := 0.0
var _speed := 1.3
var _gait := "walk"
var _face := Vector3.ZERO       # point to look at while standing (ZERO: nowhere in particular)
var _safe := Vector3.ZERO
var _wave_cooldown := 0.0
var _stuck_time := 0.0
var _stuck_pos := Vector3.ZERO
var _talking := false
var _turn_timer := 0.0
var _lines: Array


func setup(p_game: Node3D, p_info: Dictionary, p_name: String) -> void:
	game = p_game
	info = p_info
	person_name = p_name
	collision_layer = 2
	collision_mask = 0
	var job := String(info.name).get_slice("_", 0)
	_lines = LINES.get(job, LINES[""])

	var clothes: String = info.get("clothes", info.name)
	var model := Person.build(info.name, clothes)
	model.rotation.y = PI        # the models face +Z, Godot's forward is -Z
	add_child(model)
	_anim = Person.prepare_animations(model)
	add_child(body)
	body.setup(model, info.name if clothes == info.name else info.name + "+" + clothes)
	body.skeleton.add_child(_blend)
	_blend.active = false
	_pitch = randf_range(0.9, 1.12)
	_voice = AudioStreamPlayer3D.new()
	_voice.unit_size = 9.0
	_voice.max_db = 3.0
	_voice.bus = &"Screams"
	_voice.position.y = 1.6
	_voice.finished.connect(_quiet)
	add_child(_voice)

	_shape = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = info.height
	_shape.shape = capsule
	_shape.position.y = info.height / 2
	add_child(_shape)

	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.6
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
	_play(_gait)
	_anim.seek(randf() * _anim.current_animation_length)


func _physics_process(delta: float) -> void:
	if Net.joined:
		_follow(delta)
		return
	if state == State.DEAD:
		return
	_timer -= delta
	if state == State.STUNNED:
		if _twitch > 0.0:
			_twitch -= delta
			body.doll.twitch(0.55 * minf(_twitch, 1.0))
		elif _timer < 0.0:
			_get_up()
		return
	if state == State.GETUP:
		if _timer < 0.0:
			_shape.disabled = false
			_agent.avoidance_enabled = true
			_anim.speed_scale = 1.0
			_run_away()
			_timer = randf_range(10.0, 18.0)
			scream(0.5)
		return
	chat_cooldown -= delta
	_wave_cooldown -= delta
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
		State.IDLE, State.COWER:
			if _timer < 0:
				_stroll()
		State.CHAT:
			_chat(delta)
		State.WAVE, State.GREET:
			_face = game.nearest_player(global_position)
			if _timer < 0:
				_stroll()
	wish = _around(wish)
	_agent.velocity = wish
	_move(wish, delta)


## Walk around people who lie on the ground, not through them.
func _around(wish: Vector3) -> Vector3:
	if wish == Vector3.ZERO:
		return wish
	const ROOM := 0.95
	var speed := wish.length()
	for other: Npc in game.everyone():
		if other == self or other.body.doll == null or other.global_position.distance_squared_to(global_position) > 400.0:
			continue
		var here := Vector2(global_position.x, global_position.z)
		var line: Array[Vector2] = []
		for part: String in ["head", "pelvis", "shin_L", "shin_R", "forearm_L", "forearm_R"]:
			var at: Vector3 = (other.body.doll.get_node(part) as Node3D).global_position
			line.append(Vector2(at.x, at.z))
		if (other.body.doll.get_node("pelvis") as Node3D).global_position.y > global_position.y + 1.2 or here.distance_to(line[1]) > 2.5:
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


func _move(wish: Vector3, delta: float) -> void:
	# avoidance steers walkers around each other; people standing still hold their ground
	var target := _safe if wish != Vector3.ZERO else Vector3.ZERO
	var hurry := 1.6 if state == State.FLEE else 1.0
	velocity = velocity.lerp(Vector3(target.x, 0, target.z), 1.0 - exp(-8.0 * hurry * delta))
	var pos := global_position + velocity * delta
	var on_mesh := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, pos)
	pos.x = on_mesh.x
	pos.z = on_mesh.z
	pos.y = lerpf(global_position.y, game.ground_height(pos), 1.0 - exp(-14.0 * delta))
	global_position = pos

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

	if state == State.WAVE:
		_play("wave")
	elif state == State.COWER:
		_play("cower")
	elif speed > (0.2 if _anim.assigned_animation == _gait else 0.4):
		_play(_gait, speed / float(info[_gait + "_speed"]))
	elif _talking:
		_play("talk")
	else:
		_play("idle")


func _play(anim: String, speed := 1.0) -> void:
	_anim.speed_scale = clampf(speed, 0.5, 1.5)
	if _anim.assigned_animation != anim:
		_anim.play(anim, 0.15 if state in [State.FLEE, State.COWER] else 0.3)


func _stroll() -> void:
	state = State.WALK
	_talking = false
	_face = Vector3.ZERO
	_gait = "walk"
	_speed = info[_gait + "_speed"] * randf_range(0.92, 1.06)
	_agent.target_position = game.random_place()
	_stuck_time = 0.0
	_stuck_pos = global_position


func _arrived() -> void:
	if state == State.MEET:
		_face = partner.global_position
		if partner.state == State.MEET and partner._agent.is_navigation_finished():
			start_chat(true)
			partner.start_chat(false)
	elif state == State.FLEE:
		if _timer > 0:
			_run_away()
		else:
			_stroll()
	elif randf() < 0.55:
		state = State.IDLE
		_timer = randf_range(2.5, 8.0)
	else:
		_stroll()


func _check_stuck(delta: float) -> void:
	_stuck_time += delta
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


# -- chatting with each other ------------------------------------------------------------------

func can_chat() -> bool:
	return chat_cooldown < 0 and state in [State.WALK, State.IDLE]


func meet(other: Npc, place: Vector3) -> void:
	partner = other
	state = State.MEET
	_gait = "walk"
	_speed = info.walk_speed
	_timer = 9.0
	_stuck_time = 0.0
	_stuck_pos = global_position
	_agent.target_position = place


func start_chat(leads: bool) -> void:
	state = State.CHAT
	_timer = randf_range(10.0, 24.0)
	_talking = leads
	_turn_timer = randf_range(2.5, 5.0) if leads else INF


func _chat(delta: float) -> void:
	_face = partner.global_position
	_turn_timer -= delta
	if _timer < 0:
		end_chat()
	elif _talking and _turn_timer < 0:   # hand the word to the other one
		_talking = false
		partner._talking = true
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
	if _wave_cooldown < 0 and state in [State.WALK, State.IDLE]:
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
	_show("_say", ["%s\n%s" % [person_name, _lines.pick_random()]])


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
func hear(from: Vector3) -> void:
	_react(HEARS, panic, global_position.distance_to(from) / SOUND_SPEED)


## Something terrible happened in front of them.
func witness() -> void:
	_react(SEES, func() -> void:
		if state < State.STUNNED:
			scream(0.25))


## Somebody fired a gun near here.
func panic() -> void:
	if state >= State.STUNNED:
		return
	if state != State.FLEE and state != State.COWER:
		scream(0.35)
	if partner:
		end_chat()
	if _label.visible:
		_show("_say", [""])
	_talking = false
	_face = Vector3.ZERO
	if state == State.COWER or (state != State.FLEE and randf() < 0.25):
		state = State.COWER
		_timer = randf_range(6.0, 12.0)
	else:
		if state != State.FLEE:
			_run_away()
		_timer = randf_range(10.0, 18.0)


func _run_away() -> void:
	state = State.FLEE
	_gait = "run"
	_speed = info.run_speed * randf_range(1.0, 1.2)
	var away: Vector3 = game.nearest_player(global_position)
	var best := global_position
	for i in 6:     # of a few random places, the one farthest from the gun
		var place: Vector3 = game.random_place()
		if place.distance_to(away) > best.distance_to(away) or best == global_position:
			best = place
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
	if randf() > chance or _voice.playing or (_voices >= 5 and chance < 1.0) or body.cut.has(0):
		return
	_show("_shout", ["shock_" + info.sex.left(1) if shocked else "scream_%s%d" % [info.sex.left(1), randi() % 4], _pitch * randf_range(0.95, 1.05)])


func _shout(file: String, pitch: float) -> void:
	_quiet_now()
	_voice.stream = load("res://sounds/%s.wav" % file)
	_voice.pitch_scale = pitch
	_voices += 1
	_voice.play()


func _quiet() -> void:
	if _voice.playing:
		_voice.stop()
	_voices = maxi(0, _voices - 1)


func _quiet_now() -> void:
	if _voice.playing:
		_quiet()


## Words above the head, for as long as it takes to read them.
func _say(text: String) -> void:
	_label.text = text
	_label.visible = text != ""
	if text != "":
		met = true
		await get_tree().create_timer(4.0, false, true).timeout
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
	if hit.group == 0:
		body.pierce(hit, 0.013, 0.046 if Settings.brains else 0.02)
		gore.spray(hit.to, dir, 1.5)
		gore.spray(hit.from, -dir, 0.5, 1.2)
		if Settings.brains:
			gore.chunks("brain", randi_range(9, 13), hit.to, dir, 4.2)
			gore.chunks("skull", randi_range(4, 6), hit.to, dir, 4.8)
			gore.sound("sounds/gore_0.mp3", hit.to, 2.0, randf_range(0.9, 1.1))
	else:
		body.pierce(hit, 0.0125, 0.0215)
		gore.spray(hit.to, dir, 0.8)
		gore.spray(hit.from, -dir, 0.35, 1.0)
		if state != State.DEAD:
			body.splash(0.04)
	gore.sound("sounds/gore_1.mp3", hit.from, 0.0, randf_range(0.9, 1.15))


## What it does to them. Only the host decides that.
func hurt(hit: Dictionary, dir: Vector3, by: int) -> void:
	var head: bool = hit.group == 0
	if state == State.DEAD:
		if body.doll:
			_push(hit.from, dir * 30.0)
		return
	health -= 100 if head else 50 if hit.group == -1 else 34
	if health > 0:
		if state == State.STUNNED:
			return
		_react(FEELS, func() -> void:
			if state >= State.STUNNED:
				return
			if state == State.COWER:
				state = State.WALK
			scream()
			panic())
		return
	Net.score(by, "kills")
	if head:
		Net.score(by, "headshots")
	else:
		_react(FEELS, scream.bind(0.6))
	die(hit.from, dir * 55.0)


func die(at: Vector3, impulse: Vector3) -> void:
	if state == State.DEAD:
		return
	if body.doll:
		_push(at, impulse)
	else:
		_fall(at, impulse)
	_show("_dead")
	_come_back(_life)


func _dead() -> void:
	state = State.DEAD
	if body.cut.has(0):
		_quiet_now()
	_puddle(_life)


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
	if body.doll:
		return
	velocity = Vector3.ZERO
	_label.visible = false
	_shape.set_deferred("disabled", true)
	_agent.avoidance_enabled = false
	_blend.active = false
	_anim.pause()
	_upright = body.pose()
	_upright_at = Engine.get_physics_frames()
	body.doll = Ragdoll.start(body.skeleton, speed, at, impulse)
	get_tree().create_timer(0.6).timeout.connect(func() -> void:
		if body.doll:
			Gore.here.sound("weapon/fall.wav", body.doll.get_node("pelvis").global_position))


func _puddle(life: int) -> void:
	await get_tree().create_timer(2.2).timeout
	if life != _life or not body.doll or not Settings.blood or body._wound_a.is_empty() and body.cut.is_empty():
		return
	Gore.here.pool(body.doll.get_node("chest").global_position, randf_range(0.9, 1.5))
	if body.cut.has(0):
		Gore.here.pool(body.pose()[body.skeleton.find_bone("neck")].origin, 0.9)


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
	if distance > 9.0:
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
	Net.score(by, "limbs", damage.limbs.filter(func(l: Array) -> bool: return not body.cut.has(Body.CUTS[l[0]][0])).size())
	_show("_torn", [damage])
	if state != State.DEAD:
		Net.score(by, "kills")
		die(middle, Vector3.ZERO)
		for other: Npc in game.people:         # somebody saw that
			if other != self and other.global_position.distance_to(middle) < 25.0:
				other.witness()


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
	if distance < 4.5:
		body.burn(0.75 / (1.0 + distance * 0.5))
		body.splash(0.5 / (1.0 + distance * 0.35))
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
	if damage.has("torso"):
		body.break_torso(damage.torso[0], damage.torso[1])
		Gore.here.chunks("meat", 12, middle, (away + Vector3.UP * 0.6).normalized(), 6.0, 0.7, 1.3)
	Gore.here.sound("sounds/sever.mp3", middle, 3.0)


func _lose_limb(limb: Array, center: Vector3, now: Array[Transform3D]) -> void:
	var at := now[body.skeleton.find_bone(limb[0])].origin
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


func _get_up() -> void:
	var limp := body.pose()
	var skeleton := body.skeleton
	var pelvis := limp[skeleton.find_bone("pelvis")]
	var clip := "getup_back" if pelvis.basis.z.y > 0.0 else "getup_front"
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
	_timer = _anim.get_animation(clip).length / 1.15 - 0.15


## After a while a newcomer takes their place, somewhere out of the way, when nobody is looking.
func _come_back(life: int) -> void:
	await get_tree().create_timer(40.0).timeout
	while life == _life and state == State.DEAD:
		if not game.seen(middle_of()):
			break
		await get_tree().create_timer(1.0).timeout
	if life == _life and state == State.DEAD:
		renew()


func renew() -> void:
	health = 100
	_show("_anew", [game.random_place()])
	_stroll()


func _anew(place: Vector3) -> void:
	_life += 1
	_drop_doll()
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
	var now: Dictionary = _track.data
	state = now.state
	_anim.speed_scale = now.speed
	if _anim.assigned_animation != now.anim:
		_anim.play(now.anim, 0.15 if state in [State.FLEE, State.COWER] else 0.3)
