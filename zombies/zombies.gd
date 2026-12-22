class_name Zombies
extends Node
## Zombies: the dead walk, in waves that grow, and it goes on until they get you. Most of them shamble, each in a
## walk of their own; the fresh ones run. They go for you first, and tear into anyone else who is in their way.
## The people of the town are still about: they scream, run and hide. Nobody calls the police. Alone only.

static var on := false
static var best := 0                 # the most waves anybody lasted, this time the game is open

const BREAK := 9.0                   # seconds between waves
const MOST_AT_ONCE := 26
const NEAREST := 18.0                # they come from out of sight, at least this far away
const FARTHEST := 50.0

var game: Node
var wave := 0
var kills := 0
var _alive: Array[Npc] = []
var _to_come := 0                    # of this wave, still to come
var _next := 6.0
var _trickle := 0.0
var _over := false
var _board: Label


func _ready() -> void:
	game.player.weapon.away = false
	game.player.weapon._gone = 0.0
	_board = Label.new()
	_board.add_theme_font_size_override("font_size", 26)
	_board.add_theme_constant_override("outline_size", 10)
	_board.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	_board.add_theme_color_override("font_color", Color(0.80, 0.86, 0.70))
	game.hud.add_child(_board)
	_board.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 18)
	_board.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_board.grow_horizontal = Control.GROW_DIRECTION_BOTH
	game.tell("ZOMBIES\nThey are coming. Hold out as long as you can. Go for the head.", 7.0)


func _physics_process(delta: float) -> void:
	if not game.ready_to_play or _over:
		return
	for z in _alive.duplicate():
		if not is_instance_valid(z) or not z.zombie or z.state == Npc.State.DEAD or z.stashed:
			_alive.erase(z)
			if is_instance_valid(z) and z.state == Npc.State.DEAD:
				kills += 1
	if game.me.down():
		_over = true
		best = maxi(best, wave)
		game.tell("THEY GOT YOU\nWave %d   %d killed   best: wave %d" % [wave, kills, best], 6.0)
		_board.text = ""
		return
	if _to_come > 0:
		_trickle -= delta
		if _trickle <= 0.0 and _alive.size() < MOST_AT_ONCE:
			_trickle = randf_range(0.25, 0.7)
			if _rise():
				_to_come -= 1
	elif _alive.is_empty():
		_next -= delta
		if _next <= 0.0:
			_start_wave()
	_board.text = ("WAVE %d     %d left     %d killed" % [wave, _alive.size() + _to_come, kills]) if wave > 0 and (_alive.size() + _to_come) > 0 \
		else "Wave %d in %d" % [wave + 1, ceili(maxf(_next, 0.0))]


func _start_wave() -> void:
	wave += 1
	_to_come = 4 + wave * 3
	_next = BREAK
	_trickle = 0.0
	game.tell("WAVE %d" % wave, 3.0)


## One more of them, out of sight: from the dead, from those not about at the moment, or from the far side of town.
func _rise() -> bool:
	var player: Vector3 = game.player.global_position
	var best_one: Npc = null
	var best_score := -INF
	for p: Npc in game.people:
		if p is Friend or p.officer or p.cleaner or p.zombie or p.home or p.stashed or p.asleep:
			continue
		var far := p.global_position.distance_to(player)
		var score := -INF
		if p.state == Npc.State.DEAD:
			score = 2.0 if not game.seen(p.middle_of()) else -INF
		elif not p.visible or p.pooled:
			score = 1.0
		elif far > 35.0 and not game.seen(p.global_position + Vector3(0, 1, 0)):
			score = 0.5
		if score > best_score:
			best_score = score
			best_one = p
	if best_one == null or best_score == -INF:
		return false
	var place := _place(player)
	if place == Vector3.INF:
		return false
	best_one.rise_at(place)
	best_one.turn(randf() < minf(0.08 + wave * 0.05, 0.45))
	_alive.append(best_one)
	return true


func _place(player: Vector3) -> Vector3:
	for i in 24:
		var at: Vector3 = game.random_place()
		var far := at.distance_to(player)
		if far > NEAREST and far < FARTHEST and not game.seen(at + Vector3(0, 1, 0)):
			return at
	for i in 24:
		var at: Vector3 = game.random_place()
		if at.distance_to(player) > NEAREST * 0.6 and not game.seen(at + Vector3(0, 1, 0)):
			return at
	return Vector3.INF
