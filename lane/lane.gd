class_name Lane
extends Object
## A quiet street behind the north end of town: six modern houses with gardens. It runs west from the corner at x = -3.

const EAST := -3.0
const WEST := -63.0
const MIDDLE := -94.5             # z of the middle of the road
const LOT := 20.0
const SHRUB_DOWN := 0.34          # how high the pot of a plant is
const BACK := 15.2                # how far from the curb line the back fences are

static var town: Town
static var shrubs: Array[Vector3] = []
static var _rng := RandomNumberGenerator.new()
static var _rng2 := RandomNumberGenerator.new()        # for plants and the like: the boxes must not move, or the light has to be worked out again


## `side` 1: the houses on the north side look south, -1: the others look north. `x`: from the left end of a plot, seen
## from the road; `d`: from the edge of the pavement inwards.
static func at(plot: int, side: float, x: float, d: float, y := 0.0) -> Vector3:
	var left := WEST + plot * LOT + x if side > 0.0 else EAST - plot * LOT - x
	return Vector3(left, y, MIDDLE - side * (4.7 + d))


static func area(plot: int, side: float, x0: float, d0: float, x1: float, d1: float) -> Rect2:
	var a := at(plot, side, x0, d0)
	var b := at(plot, side, x1, d1)
	return Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2(absf(a.x - b.x), absf(a.z - b.z)))


static func build(t: Town, asphalt: Material, curb: Material) -> void:
	town = t
	_rng.seed = 515
	_rng2.seed = 77
	shrubs.clear()
	LaneLight.forget()
	var stage := Stage.new()                  # what stands outside and gets its light worked out ahead too
	stage.town = t
	t.add_child(stage)
	asphalt = asphalt.duplicate()             # newer than the streets in town: fewer patches and cracks, nearly dry
	asphalt.set_shader_parameter("road", 0.3)
	asphalt.set_shader_parameter("puddles", 0.12)
	t.wet.append(asphalt)
	curb = Room.plain(Color(0.50, 0.49, 0.46), 0.85)
	var pavers := t._floor("concrete_pavers", 2.2, Vector3(2.0, 1.9, 1.8), 0.020, 0.1)
	var long := EAST - WEST + 2.0
	var x := (EAST + WEST) / 2.0 - 1.0
	stage.slab(Rect2(WEST - 2.0, MIDDLE - 3.2, long, 6.4), 0.0, asphalt)
	t.roads.append(Rect2(WEST - 2.0, MIDDLE - 3.2, long, 6.4))
	t._walkable(WEST - 1.5, MIDDLE - 4.7, EAST + 1.0, MIDDLE - 3.2)
	t._walkable(WEST - 1.5, MIDDLE + 3.2, EAST + 1.0, MIDDLE + 4.7)
	t._walkable(-40.0, MIDDLE - 3.3, -37.0, MIDDLE + 3.3)            # they cross here
	t._walkable(-3.0, -90.2, 18.2, -89.8)
	t._walkable(-3.2, -90.6, 18.6, -89.4)
	for s: float in [-1.0, 1.0]:
		stage.slab(Rect2(WEST - 2.0, MIDDLE + s * 3.95 - 0.75, long, 1.5), Town.CURB, pavers)
		stage.add(Vector3(x, Town.CURB / 2 + 0.004, MIDDLE + s * 3.3), Vector3(long, Town.CURB + 0.01, 0.2), curb)
	# the end of the street: a low wall with trees behind it
	var white := Villa.render(Villa.WHITE, true)
	stage.wall(Vector3(WEST - 2.1, 0.0, MIDDLE), Vector3(0.25, 1.5, 9.4), white)
	var number := 0
	for side: float in [1.0, -1.0]:
		for plot in 3:
			_plot(stage, plot, side, number, pavers, white)
			number += 1
	for s: float in [-1.0, 1.0]:              # the rest of the edges
		for end: float in [WEST - 2.1, EAST + 0.1]:
			stage.wall(Vector3(end, 0.0, MIDDLE + s * (4.7 + BACK / 2)), Vector3(0.2, 1.9, BACK), white)
	for i in 4:
		t._lamp(Vector3(-13.0 - i * 14.0, Town.CURB, MIDDLE + (3.75 if i % 2 else -3.75)))
	stage.finish()
	_beyond(white)
	if LaneLight.missing:
		print("lane: ", LaneLight.missing, " boxes without light, bake again")


static func _plot(stage: Stage, plot: int, side: float, number: int, pavers: Material, white: Material) -> void:
	var t := town
	var yaw := 0.0 if side > 0.0 else PI
	var grass := t._floor("grass", 2.0, Vector3(0.95, 0.62, 0.9), 0.0, 0.0)
	var slate := t._floor("concrete_floor_worn_001", 2.4, Vector3(1.0, 0.99, 0.97), 0.002, 0.0)
	var deck := Room.plain(Color(0.36, 0.25, 0.16), 0.75)
	var flip := number % 2 == 1
	const FRONT := 4.4                       # how deep the front garden is
	var left := 1.2 if not flip else 6.8     # where the house begins
	var gate := left + (7.0 if not flip else 5.0)
	var drive := 16.2 if not flip else 3.4   # the middle of the driveway
	# ground: lawn in front and behind, a path, a driveway
	var y := Town.CURB
	for piece: Array in [[0.0, 0.0, minf(gate - 0.7, drive - 1.6), FRONT], [minf(gate, drive) + (0.7 if gate < drive else 1.6), 0.0, maxf(gate, drive) - (1.6 if gate < drive else 0.7), FRONT], [maxf(gate + 0.7, drive + 1.6), 0.0, LOT, FRONT], [0.0, FRONT + 9.0, LOT, BACK]]:
		if piece[2] - piece[0] < 0.3:
			continue
		var lawn := area(plot, side, piece[0], piece[1], piece[2], piece[3])
		stage.slab(lawn, y, grass)
		t.lawns.append(lawn)
		_grass(lawn)
	stage.slab(area(plot, side, gate - 0.7, 0.0, gate + 0.7, FRONT), y + 0.01, slate)
	stage.slab(area(plot, side, drive - 1.6, 0.0, drive + 1.6, FRONT + 9.0), y + 0.01, slate)
	for strip: Array in [[0.0, left], [left + 12.0, LOT]]:            # beside the house
		for part: Array in [[strip[0], minf(strip[1], drive - 1.6)], [maxf(strip[0], drive + 1.6), strip[1]]]:
			if part[1] - part[0] > 0.2:
				stage.slab(area(plot, side, part[0], FRONT, part[1], FRONT + 9.0), y, pavers)
	for walk: Array in [[gate - 0.7, 0.0, gate + 0.7, FRONT + 0.3], [drive - 1.6, 0.0, drive + 1.6, FRONT + 9.2], [0.4, FRONT + 9.0, LOT - 0.4, BACK - 0.5]]:
		var r := area(plot, side, walk[0], walk[1], walk[2], walk[3])
		t._walkable(r.position.x, r.position.y - 0.1, r.end.x, r.end.y + 0.1)
	# the house
	var villa := Villa.new()
	villa.town = t
	villa.number = number
	villa.flip = flip
	villa.position = at(plot, side, left, FRONT, y)
	villa.rotation.y = yaw
	t.add_child(villa)
	Room.all.append(villa)
	villa.build()
	villa.merge()
	# a roof for the car
	var dark := Room.plain(villa.dark, 0.5)
	var mid := at(plot, side, drive + (0.2 if flip else -0.2), FRONT + 3.4)
	stage.add(mid + Vector3(0, 2.62, 0), Vector3(4.0, 0.16, 5.8), white)
	stage.add(mid + Vector3(0, 2.72, 0), Vector3(4.06, 0.05, 5.86), dark)
	for s: float in [-1.0, 1.0]:
		var post := mid + Vector3((1.85 if flip == (side > 0.0) else 1.85) * (1.0 if (side > 0.0) != flip else -1.0), 0, s * 2.6)
		stage.add(post + Vector3(0, 1.27, 0), Vector3(0.09, 2.54, 0.09), dark)
		t._solid(post + Vector3(0, 1.27, 0), Vector3(0.12, 2.54, 0.12))
	if number != 2:
		t.park(at(plot, side, drive, FRONT + 3.2, 0.13), yaw + (PI if number % 3 == 1 else 0.0), ["sedan", "wagon", "pickup", "sedan", "van", "wagon"][number])
	# between the gardens: a hedge of boards behind, a low wall in front
	if plot > 0:
		var c := at(plot, side, 0.0, 0.0)
		stage.wall(Vector3(c.x, 0.0, MIDDLE - side * (4.7 + FRONT / 2)), Vector3(0.2, 0.75, FRONT), white)
		_boards(stage, at(plot, side, 0.0, FRONT + 9.0), at(plot, side, 0.0, BACK))
	_boards(stage, at(plot, side, 0.0, BACK), at(plot, side, LOT, BACK))
	# behind: a deck with a table, plants
	stage.slab(area(plot, side, left + 1.0, FRONT + 9.0, left + 6.0, FRONT + 11.4), y + 0.05, deck)
	t._prop("outdoor_table_chair_set_01", at(plot, side, left + 3.4, FRONT + 10.2, y + 0.05), yaw + _rng.randf_range(-0.2, 0.2))
	t._block(at(plot, side, left + 3.4, FRONT + 10.2), Vector2(2.2, 2.0), yaw)
	_tree(at(plot, side, 2.6 if flip else 17.8 if gate < drive else 3.0, FRONT + 11.9, y), 1.25)
	_tree(at(plot, side, 9.0 if flip else 11.6, 1.9, y), 1.0)
	for i in 3:
		t._prop("potted_plant_02", at(plot, side, gate + (1.1 if i else -1.1) + (0.55 if i == 2 else 0.0), FRONT - 0.35, y), i * 1.4 + number, 1.0 + 0.25 * (i % 2))
	# things people leave about
	t._prop("metal_trash_can", at(plot, side, drive + (1.3 if not flip else -1.3), FRONT + 7.6, y), yaw + PI / 2, 1.0, func(b: AABB) -> bool: return b.get_center().x < -0.15)
	match number:
		0: t._prop("cardboard_box_01", at(plot, side, gate - 1.4, FRONT - 0.5, y), 0.4, 1.0)
		1: t._prop("hand_truck", at(plot, side, drive - 1.3, FRONT + 7.0, y), yaw + 0.3)
		2: t._prop("cement_bag", at(plot, side, drive, FRONT + 2.4, y), 0.7)
		3: t._prop("plastic_monobloc_chair_01", at(plot, side, gate - 3.4, 2.4, y + 0.02), yaw + 0.5)
		4: t._prop("old_tyre", at(plot, side, drive - 1.2, FRONT + 8.0, y), 0.2)
		5: t._prop("wooden_crate_01", at(plot, side, gate + 2.0, FRONT - 0.5, y), 0.3)
	# shrubs under the windows and along the wall; their pots are in the ground
	for spot: Array in [[gate + 2.6, FRONT - 0.55], [gate + 3.5, FRONT - 0.45], [gate + 4.5, FRONT - 0.6]] if not flip else [[gate - 2.6, FRONT - 0.55], [gate - 3.5, FRONT - 0.45], [gate - 4.5, FRONT - 0.6]]:
		_shrub(at(plot, side, spot[0], spot[1], y))
	for i in 3:
		_shrub(at(plot, side, 1.0 + i * 1.1 + _rng2.randf() * 0.4 if flip else LOT - 1.0 - i * 1.1, 0.75 + _rng2.randf() * 0.3, y) if absf((1.0 + i * 1.1 if flip else LOT - 1.0 - i * 1.1) - drive) > 2.2 else at(plot, side, left + 6.6 + i * 0.9, BACK - 0.8, y))
	# what is lying about in the garden and under the roof for the car
	var house := left if flip else left + 12.0
	for thing: Array in CLUTTER[number]:
		t._prop(thing[0], at(plot, side, {"drive": drive, "deck": left + 3.4, "gate": gate, "house": house}[thing[1]] + thing[2] * (-1.0 if flip and thing[1] != "deck" else 1.0), thing[3], y + thing[4]), yaw + thing[5], thing[6])
	# a letter box at the path
	var post := at(plot, side, gate + 0.95, 0.25, y)
	stage.add(post + Vector3(0, 0.5, 0), Vector3(0.07, 1.0, 0.07), dark)
	stage.add(post + Vector3(0, 1.08, 0), Vector3(0.2, 0.2, 0.42), Room.plain(villa.paint, 0.4))


## What you see over the fences: more houses and trees, only to look at.
static func _beyond(white: Material) -> void:
	var far := Far.new()
	far.town = town
	town.add_child(far)
	var grass := town._floor("grass", 2.0, Vector3(0.95, 0.62, 0.9), 0.0, 0.0)
	var dark := Room.plain(Color(0.035, 0.037, 0.04), 0.5)
	var north := MIDDLE - 4.7 - BACK
	far.box(Vector3(-35.0, -0.06, north - 30.2), Vector3(130.0, 0.3, 60.0), grass)
	far.box(Vector3(WEST - 33.2, -0.06, MIDDLE + 5.0), Vector3(62.0, 0.3, 50.0), grass)
	var spots := []
	for i in 6:
		spots.append([Vector3(-82.0 + i * 17.5, 0.1, north - 9.0 - 3.0 * (i % 3)), false])
	for i in 2:
		spots.append([Vector3(WEST - 14.0 - i * 2.0, 0.1, MIDDLE - 9.0 + i * 17.0), true])
	for one: Array in spots:
		var c: Vector3 = one[0]
		var size := Vector3(_rng.randf_range(10.0, 13.0), 3.1, 8.5)
		if one[1]:
			size = Vector3(size.z, size.y, size.x)
		var high := _rng.randf_range(0.0, 1.0) > 0.5
		far.box(c + Vector3(0, 1.55, 0), size, white)
		far.box(c + Vector3(0, 3.22, 0), size + Vector3(1.0, -2.85, 1.0), white)
		far.box(c + Vector3(0, 3.38, 0), size + Vector3(1.08, -3.04, 1.08), dark)
		if high:
			far.box(c + Vector3(-1.5, 4.5, 0), Vector3(size.x * 0.55, 2.3, size.z * 0.7), white)
			far.box(c + Vector3(-1.5, 5.7, 0), Vector3(size.x * 0.55 + 0.4, 0.08, size.z * 0.7 + 0.4), dark)
		var face := Vector3(1, 0, 0) if one[1] else Vector3(0, 0, 1)
		var along := Vector3(0, 0, 1) if one[1] else Vector3(1, 0, 0)
		for w: Array in [[-3.2, 2.6], [0.8, 1.2], [3.4, 2.2]]:
			far.box(c + face * ((size.x if one[1] else size.z) / 2) + along * float(w[0]) + Vector3(0, 1.75, 0), along * float(w[1]) + Vector3(0, 1.3, 0) + face * 0.06, Room.plain(Color(0.05, 0.06, 0.07), 0.12))
	for i in 15:
		var c := Vector3(-92.0 + i * 6.6 + _rng.randf_range(-1.5, 1.5), 0.05, north - 3.4 - _rng.randf() * 2.0)
		town._prop("tree_small_02", c, _rng.randf() * TAU, _rng.randf_range(1.3, 1.9))
	for i in 5:
		town._prop("tree_small_02", Vector3(WEST - 5.0 - _rng.randf() * 2.5, 0.05, MIDDLE - 11.0 + i * 5.2), _rng.randf() * TAU, _rng.randf_range(1.3, 1.8))
	far.merge()


const CLUTTER := [
	[["cardboard_box_01", "drive", 1.35, 11.6, 0.0, 0.3, 1.1], ["cardboard_box_01", "drive", 1.2, 11.5, 0.42, 0.9, 0.8], ["metal_toolbox", "drive", -1.2, 11.9, 0.0, 0.2, 1.0], ["trashbag", "drive", 1.4, 12.6, 0.0, 1.2, 0.9], ["wine_bottles_01", "deck", 0.2, 14.6, 0.73, 0.3, 0.8]],
	[["old_tyre", "drive", -1.25, 12.0, 0.0, 0.3, 1.0], ["plastic_crate_01", "drive", 1.3, 11.2, 0.0, 0.4, 1.0], ["plastic_crate_02", "drive", 1.3, 11.2, 0.27, 0.1, 1.0], ["boombox", "deck", -0.2, 14.6, 0.73, 0.4, 0.9], ["plastic_monobloc_chair_01", "gate", 2.6, 2.2, 0.0, 2.4, 1.0]],
	[["tool_cart", "drive", 1.2, 9.5, 0.0, 1.4, 1.0], ["small_lpg_tank", "drive", -1.3, 11.8, 0.0, 0.0, 1.0], ["cement_bag", "drive", -1.1, 10.9, 0.0, 1.4, 1.0], ["tea_set_01", "deck", 0.1, 14.6, 0.73, 0.8, 1.0]],
	[["trashbag", "drive", 1.35, 12.4, 0.0, 0.4, 1.0], ["trashbag", "drive", 0.9, 12.7, 0.0, 2.4, 0.85], ["food_apple_01", "deck", 0.15, 14.6, 0.73, 0.4, 1.0], ["wooden_crate_01", "drive", -1.3, 11.5, 0.0, 0.2, 0.9]],
	[["plastic_crate_01", "gate", -1.5, 4.0, 0.0, 0.3, 1.0], ["bleach_bottle", "gate", -1.5, 4.0, 0.12, 0.8, 1.0], ["metal_tool_chest", "drive", 1.25, 11.9, 0.0, 1.57, 1.0], ["wine_bottles_01", "deck", -0.3, 14.7, 0.73, 1.0, 0.8]],
	[["cardboard_box_01", "gate", 1.9, 4.0, 0.0, 0.5, 1.0], ["old_tyre", "drive", 1.2, 12.3, 0.0, 0.6, 1.0], ["portable_generator", "drive", -1.2, 11.9, 0.0, 0.3, 1.0]],
]


static func _shrub(where_: Vector3) -> void:
	var size := _rng2.randf_range(1.25, 1.7)
	shrubs.append(where_)
	town._prop("potted_plant_02", where_ - Vector3(0, SHRUB_DOWN * size, 0), _rng2.randf() * TAU, size)


static func _tree(where_: Vector3, size: float) -> void:
	town._prop("tree_small_02", where_, _rng.randf() * TAU, size * _rng.randf_range(0.95, 1.15))
	town._solid(where_ + Vector3(0, 1.2, 0), Vector3(0.35, 2.4, 0.35))
	town._block(where_, Vector2(0.6, 0.6))
	town._falling(where_ + Vector3(0, 3.4 * size, 0), Vector3(2.0, 0.6, 2.0), 3)


static func _grass(lawn: Rect2) -> void:
	var n := Vector2i(maxi(1, roundi(lawn.size.x / 2.0)), maxi(1, roundi(lawn.size.y / 2.0)))
	var one := minf(lawn.size.x / n.x, lawn.size.y / n.y)
	n = Vector2i(maxi(1, roundi(lawn.size.x / one)), maxi(1, roundi(lawn.size.y / one)))
	var step := lawn.size / Vector2(n)
	for i in n.x:
		for k in n.y:
			var c := lawn.position + step * Vector2(i + 0.5, k + 0.5)
			town._blades(Vector3(c.x, Town.CURB, c.y), minf(step.x, step.y) if minf(step.x, step.y) > 1.2 else 1.2)


## A fence of upright boards.
static func _boards(stage: Stage, a: Vector3, b: Vector3) -> void:
	var wood := Room.plain(Color(0.30, 0.215, 0.14), 0.8)
	var along := (b - a).normalized()
	var long := a.distance_to(b)
	var flat := absf(along.x) > 0.5
	for y: float in [0.45, 1.5]:
		stage.add((a + b) / 2 + Vector3(0, y, 0), Vector3(long if flat else 0.05, 0.08, 0.05 if flat else long), wood)
	var n := int(long / 0.16)
	for i in n:
		var c := a + along * (i + 0.5) * long / n
		var high := 1.82 + _rng.randf_range(-0.015, 0.015)
		stage.add(c + Vector3(0, 0.12 + high / 2, 0) + (Vector3(0, 0, 0.035) if flat else Vector3(0.035, 0, 0)), Vector3(0.135 if flat else 0.022, high, 0.022 if flat else 0.135), wood)
	town._solid((a + b) / 2 + Vector3(0, 1.0, 0), Vector3(long if flat else 0.12, 2.0, 0.12 if flat else long))
	town._block((a + b) / 2, Vector2(long if flat else 0.3, 0.3 if flat else long))


class Far:
	extends Room

	func _process(_delta: float) -> void:
		pass


## Boxes out in the street, merged like those of a room.
class Stage:
	extends Room

	func add(where_: Vector3, size: Vector3, mat: Material) -> void:
		box(where_, size, mat)

	func slab(r: Rect2, top: float, mat: Material) -> void:
		var c := r.get_center()
		box(Vector3(c.x, top - 0.15, c.y), Vector3(r.size.x, 0.3, r.size.y), mat)
		town._bullet_stop(Vector3(c.x, top - 0.5, c.y), Vector3(r.size.x, 1.0, r.size.y))

	func wall(where_: Variant, size: Variant, mat: Material, _holes := [], _other: Material = null) -> void:
		var at_: Vector3 = where_ + Vector3(0, (size as Vector3).y / 2, 0)
		box(at_, size, mat)
		town._solid(at_, size)
		town._block(at_, Vector2(size.x, size.z))

	func finish() -> void:
		merge()

	func _process(_delta: float) -> void:
		pass

	func _add_merged(all_: GeometryInstance3D, key: Array) -> void:
		super(all_, key)
		LaneLight.dress(all_, key[0])
