class_name Flat
extends RefCounted
## Somebody's home: what there is to do in it, where they hide, and the door that is locked.

var room: Room
var area := Rect2()               # [x, d] in the room
var spots: Array[Dictionary] = []      # {at, yaw, move, seat, taken}; in the world
var hides: Array[Vector3] = []
var people: Array[Npc] = []
var open := false                 # somebody kicked the door in


func _init(p_room: Room, p_area: Rect2) -> void:
	room = p_room
	area = p_area


func has(place: Vector3) -> bool:
	var at := room.global_transform.affine_inverse() * place
	return at.y > -0.6 and at.y < 2.6 and area.has_point(Vector2(at.x, -at.z))


## Something to do: `move` is the animation, `seat` how high they sit or lie (0: they stand).
## They look the way a piece of furniture with this yaw does.
func spot(x: float, d: float, yaw: float, move: String, seat := 0.0) -> void:
	spots.append({"at": room.global_transform * room.p(x, d), "yaw": room.global_rotation.y + yaw + PI, "move": move, "seat": seat, "taken": null, "stand": null})


func hide(x: float, d: float) -> void:
	hides.append(room.global_transform * room.p(x, d))


func free_spot(who: Npc, last: Dictionary) -> Dictionary:
	var left := spots.filter(func(s: Dictionary) -> bool: return s != last and (s.taken == null or s.taken == who or s.taken._spot != s or s.taken.state >= Npc.State.FLEE))
	if left.is_empty():
		return last
	var best: Dictionary = left.pick_random()
	best.taken = who
	return best


## The hiding place farthest from there.
func farthest(from: Vector3) -> Vector3:
	var best := hides[0]
	for place in hides:
		if place.distance_to(from) > best.distance_to(from):
			best = place
	return best
