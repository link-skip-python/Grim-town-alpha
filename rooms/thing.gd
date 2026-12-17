class_name Thing
extends Node3D
## Something you can use with E: a light switch, a television, a tap. Everybody in the game sees the same.

const REACH := 2.1

static var all: Array[Thing] = []

var says := ["Turn on", "Turn off"]      # what E does when it is off, and when it is on
var on := false
var works := true                        # until somebody shoots it
var breaks := 0.0                        # how big it is for a bullet, 0: it does not break
var change: Callable                     # change.call(on) shows it
var breaking: Callable
var number := 0
var quiet := false                       # nothing to do with E


func _init(words: Array, what: Callable) -> void:
	says = words
	change = what


func _enter_tree() -> void:
	number = all.size()
	all.append(self)


func text() -> String:
	return says[1 if on else 0]


func turn(to: bool) -> void:
	if not works:
		return
	on = to
	change.call(on)


func shatter() -> void:
	if works:
		turn(false)          # a locked door is open then
		works = false
		if breaking.is_valid():
			breaking.call()


## What somebody looks at from here, if it is in reach.
static func looked_at(from: Vector3, dir: Vector3) -> Thing:
	var best: Thing = null
	var most := 0.93
	for thing in all:
		var to := thing.global_position - from
		var far := to.length()
		if not thing.works or thing.quiet or far > REACH or far < 0.01:
			continue
		var straight := to.dot(dir) / far + 0.02 * (REACH - far)
		if straight > most:
			most = straight
			best = thing
	return best
