class_name Indoors
extends Town
## A map that is one building.

var room: Interior


func _init() -> void:
	inside = true


func build() -> void:
	_begin()
	room = plan()
	room.town = self
	room.position = Vector3(-room.wide / 2, CURB, room.deep / 2)
	add_child(room)
	Room.all.append(room)
	progress = 0.05
	await get_tree().process_frame
	await room.build()
	room.merge()
	await get_tree().process_frame
	progress = 0.5
	_bake()


func plan() -> Interior:
	return null


func floor_at(p: Vector3) -> float:
	return room.level(room.to_local(p)) if room and room.has_method("level") else 0.0


func start(seat: int) -> Vector3:
	var at: Vector2 = room.begin if room and "begin" in room else Vector2(3, 3)
	return Vector3(-room.wide / 2 + at.x + seat * 1.1, CURB, room.deep / 2 - at.y)


func stains() -> void:
	if room.has_method("stains") and Settings.blood:
		room.stains()
