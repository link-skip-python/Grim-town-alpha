class_name Stash
## A bin or a cupboard that is big enough for a body.

static var all: Array[Stash] = []

var at := Vector3.ZERO
var says := "bin"
var full := false


static func put(place: Vector3, what: String) -> void:
	var one := Stash.new()
	one.at = place
	one.says = what
	all.append(one)


## The nearest one within reach that has room.
static func near(place: Vector3) -> Stash:
	var best: Stash = null
	var least := 1.9
	for one in all:
		var far := one.at.distance_to(place)
		if not one.full and far < least:
			least = far
			best = one
	return best
