class_name Villa
extends Fittings
## A modern house of one floor: white walls, a flat roof, large windows. Living room and kitchen in front, bedroom, bathroom
## and study behind. Its light is worked out ahead (lane/light.gd, tools/bake_lane.py).

const HIGH_WIN := 2.55
const WHITE := Color(0.80, 0.79, 0.76)
const ACCENTS := [Color(0.16, 0.22, 0.24), Color(0.34, 0.20, 0.13), Color(0.24, 0.27, 0.20), Color(0.40, 0.34, 0.26), Color(0.13, 0.17, 0.25), Color(0.36, 0.28, 0.22)]
const FLOORS := ["WoodFloor051", "WoodFloor057", "WoodFloor027"]
const FLOOR_TINT := [Vector3(2.3, 2.2, 2.1), Vector3(1.5, 1.45, 1.4), Vector3(1.6, 1.55, 1.5)]
const TILES := ["Tiles036", "Terrazzo012", "Tiles012"]

var number := 0
var flip := false                # the plan the other way round
var dark := Color(0.035, 0.037, 0.04)
var _rng := RandomNumberGenerator.new()


## Painted plaster, clean. `outside`: rain has run down it and splashed against it.
static func render(color: Color, outside := false) -> StandardMaterial3D:
	var key := ["render", color, outside]
	if not _looks.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.9
		m.normal_enabled = true
		m.normal_texture = preload("res://textures/worn_n.png")
		m.normal_scale = 0.45
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / 0.7
		m.set_meta("weather", 1.0 if outside else 0.0)
		m.set_meta("uneven", 1.0)
		_looks[key] = m
	return _looks[key]


static func _rug(i: int) -> Color:
	var c: Color = Apartments.RUGS[[0, 4, 2, 3, 1][i % 5]]
	return Color(c.r * 1.4, c.g * 1.4, c.b * 1.4)


func build() -> void:
	wide = 12.0
	deep = 9.0
	tall = HIGH
	_rng.seed = 4100 + number * 17
	paint = ACCENTS[number % ACCENTS.size()]
	_hull()
	_inside()
	if number % 3 == 0:
		_study_office()
	elif number % 3 == 1:
		_study_child()
	else:
		_study_guest()


# the plan is written down for a door right of the middle; half of the houses have it the other way round
func _x(x: float) -> float:
	return wide - x if flip else x


func _y(yaw: float) -> float:
	return -yaw if flip else yaw


func _put(file: String, x: float, d: float, yaw := 0.0, y := 0.0, scale_ := 1.0, size := Vector3.ZERO) -> Node3D:
	return put(file, _x(x), d, _y(yaw), y, scale_, size)


func _box(x: float, d: float, y: float, size: Vector3, mat: Material) -> MeshInstance3D:
	return box(p(_x(x), d, y), size, mat)


## A wall along x or along d, with windows and doors: [middle, width, from, to]. `out` faces the garden.
func facade(a: Vector2, b: Vector2, inner: Material, out: Material, holes: Array) -> void:
	var along := (b - a).normalized()
	var long := a.distance_to(b)
	var x_way := absf(along.x) > 0.5
	var normal := Vector2(-along.y, along.x)          # to the outside
	var from := 0.0
	var frame := plain(dark, 0.35, 0.4)
	holes = holes.duplicate()
	holes.sort()
	for hole: Array in holes + [[long + 50.0, 0.0, 0.0, 0.0]]:
		var start := minf(hole[0] - hole[1] / 2, long)
		if start > from + 0.01:
			_part(a, along, normal, from, start, 0.0, tall, inner, out)
		if hole[1] > 0.0:
			var end: float = start + hole[1]
			if hole[2] > 0.01:
				_part(a, along, normal, start, end, 0.0, hole[2], inner, out)
			if hole[3] < tall - 0.01:
				_part(a, along, normal, start, end, hole[3], tall, inner, out)
			var mid: Vector2 = a + along * float(hole[0])
			var high: float = hole[3] - hole[2]
			for s: float in [-1.0, 1.0]:              # the frame, as deep as the wall and a little more
				var at: Vector2 = mid + along * s * (hole[1] / 2 - 0.025)
				box(p(at.x, at.y, hole[2] + high / 2), Vector3(0.05 if x_way else 0.20, high, 0.20 if x_way else 0.05), frame)
				box(p(mid.x, mid.y, (hole[2] + 0.025) if s < 0.0 else hole[3] - 0.025), Vector3(hole[1] if x_way else 0.20, 0.05, 0.20 if x_way else hole[1]), frame)
			if hole.size() > 4:                       # the door
				from = start + hole[1]
				continue
			var n := maxi(1, roundi(hole[1] / 1.7))
			var one: float = (hole[1] - 0.1) / n
			for i in n:
				var at: Vector2 = mid + along * (one * (i + 0.5) - (hole[1] - 0.1) / 2)
				var glass := _pane(Vector2(one - 0.05, high - 0.1), p(at.x, at.y, hole[2] + high / 2))
				glass.new_one()
				if not x_way:
					glass.rotation.y = PI / 2
				if i > 0:
					var bar: Vector2 = at - along * one / 2
					box(p(bar.x, bar.y, hole[2] + high / 2), Vector3(0.05 if x_way else 0.10, high - 0.1, 0.10 if x_way else 0.05), frame)
			block(mid.x, mid.y, hole[1] if x_way else 0.3, 0.3 if x_way else hole[1])
		from = start + hole[1]


func _part(a: Vector2, along: Vector2, normal: Vector2, from: float, to: float, low: float, high: float, inner: Material, out: Material) -> void:
	var mid := a + along * (from + to) / 2
	var flat := (along * (to - from)).abs()
	var size := Vector3(maxf(flat.x, 0.1), high - low, maxf(flat.y, 0.1))
	for side: Array in [[-0.05, inner], [0.05, out]]:
		var at: Vector2 = mid + normal * float(side[0])
		box(p(at.x, at.y, (low + high) / 2), size, side[1])
	solid(p(mid.x, mid.y, (low + high) / 2), Vector3(maxf(flat.x, 0.2), high - low, maxf(flat.y, 0.2)))
	if low < 1.0:
		block(mid.x, mid.y, maxf(flat.x, 0.2), maxf(flat.y, 0.2))


func _hull() -> void:
	var white := render(WHITE, true)
	var inner := render(Color(0.90, 0.89, 0.86))
	var wood := stuff("WoodFloor051", 1.6, Color(0.95, 0.80, 0.66))
	var trim := plain(dark, 0.5)
	var e := 0.1
	# floor, ceiling and roof
	var ground := town._floor(FLOORS[number % 3], 2.3, FLOOR_TINT[number % 3], 0.0008, 0.0)
	var tiles := town._floor(TILES[number % 3], 1.4, Vector3(0.85, 0.86, 0.86), 0.0015, 0.0)
	_slab(-0.05, 0.1, ground, Rect2())
	_slab(-0.5, 1.0, null, Rect2(), 8)
	box(p(wide / 2, deep / 2, tall + 0.05), Vector3(wide, 0.1, deep), render(Color(0.95, 0.94, 0.92)))
	_box(6.5, 7.15, 0.004, Vector3(2.9, 0.008, 3.6), tiles)
	box(p(wide / 2, deep / 2 - 0.35, tall + 0.24), Vector3(wide + 0.8, 0.28, deep + 1.5), white)         # it sticks out over the windows
	box(p(wide / 2, deep / 2 - 0.35, tall + 0.40), Vector3(wide + 0.86, 0.05, deep + 1.56), trim)
	solid(p(wide / 2, deep / 2, tall + 0.2), Vector3(wide, 0.4, deep), 1 | 8)
	var behind := OccluderInstance3D.new()           # what is behind the roof edge is not drawn
	var b := BoxOccluder3D.new()
	b.size = Vector3(wide, 0.3, deep)
	behind.occluder = b
	behind.position = p(wide / 2, deep / 2, tall + 0.2)
	add_child(behind)
	# a higher part over the living room
	_box(3.1, 3.2, tall + 0.92, Vector3(6.2, 1.0, 6.0), white)
	_box(3.1, 3.2, tall + 1.45, Vector3(6.5, 0.07, 6.3), trim)
	_box(3.1, 0.19, tall + 0.95, Vector3(5.2, 0.42, 0.02), plain(Color(0.02, 0.025, 0.03), 0.12))

	# front: a window from the floor to the ceiling, the door, and a long one over the worktop
	var front := [[3.1, 4.8, 0.06, HIGH_WIN], [7.0, 1.2, 0.0, 2.1, true], [9.9, 2.8, 1.05, 2.15]]
	facade(Vector2(0, e), Vector2(wide, e), inner, white, _mirror(front, wide))
	facade(Vector2(wide, deep - e), Vector2(0, deep - e), inner, white, _mirror([[wide - 2.5, 3.2, 0.06, HIGH_WIN], [wide - 6.5, 0.9, 1.7, 2.3], [wide - 10.0, 2.4, 0.75, 2.2]], wide))
	var side := [] if number % 2 else [[2.6, 2.2, 0.9, 2.15]]
	var left := side if flip else []
	var right := [] if flip else side
	facade(Vector2(e, deep - 0.2), Vector2(e, 0.2), inner, white, left.map(func(h: Array) -> Array: return [deep - 0.4 - h[0], h[1], h[2], h[3]]))
	facade(Vector2(wide - e, 0.2), Vector2(wide - e, deep - 0.2), inner, white, right)
	_hang_door()
	# wood beside the door
	for i in 9:
		_box(5.72 + i * 0.075, -0.03, tall / 2, Vector3(0.055, tall, 0.06), wood)
	for i in 8:
		_box(7.70 + i * 0.075, -0.03, tall / 2, Vector3(0.055, tall, 0.06), wood)
	_box(7.0, -0.55, -0.02, Vector3(1.9, 0.06, 1.1), plain(Color(0.36, 0.355, 0.34), 0.8))         # the step
	_box(8.35, -0.02, 1.75, Vector3(0.16, 0.22, 0.02), trim)
	board(str(number * 2 + 1 if number < 3 else number * 2 - 4), _x(8.35), -0.04, 1.75, 0.0, 44)

	var y := position.y - Town.CURB
	var c1 := transform * p(0, -0.6)
	var c2 := transform * p(wide, deep)
	town._walkable(c1.x, c1.z, c2.x, c2.z, y)
	_probe = ReflectionProbe.new()
	_probe.size = Vector3(wide, tall + 0.1, deep)
	_probe.position = p(wide / 2, deep / 2, tall / 2)
	_probe.origin_offset = Vector3(0, 0.1, 1.5)
	_probe.box_projection = true
	_probe.interior = true
	_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	_probe.ambient_color = Color(1.0, 0.97, 0.92)
	_probe.ambient_color_energy = DAY
	_probe.blend_distance = 0.4
	_probe.cull_mask = 1
	add_child(_probe)


const DAY := 0.16             # how bright the daylight in here is on furniture and people


func _show_lamp(one: Dictionary) -> void:
	super(one)
	_probe.ambient_color_energy = DAY if Town.kind == "town" else 0.08


func _mirror(holes: Array, long: float) -> Array:
	if not flip:
		return holes
	return holes.map(func(h: Array) -> Array:
		var new := h.duplicate()
		new[0] = long - h[0]
		return new)


## The front door, in the colour of the house. It opens for whoever comes close.
func _hang_door() -> void:
	var other := door_color
	door_color = paint.lightened(0.06)
	swing(_x(7.0), 0.1, 1.2, 0.0)
	door_color = other


func _inside() -> void:
	var inner := render(Color(0.90, 0.89, 0.86))
	var accent := render(paint.lightened(0.25))
	var tiles := stuff("Tiles009", 1.4)
	# the wall between front and back, and the two across
	var gaps := _mirror([[4.3, 1.0, 2.1], [6.6, 1.0, 2.1], [8.9, 1.0, 2.1]], wide)
	wall(Vector2(0.2, 5.3), Vector2(wide - 0.2, 5.3), inner, gaps.map(func(h: Array) -> Array: return [h[0] - 0.2, h[1], h[2]]), inner)
	wall(Vector2(_x(5.0), 5.37), Vector2(_x(5.0), deep - 0.2), accent if not flip else tiles, [], tiles if not flip else accent)
	wall(Vector2(_x(8.0), 5.37), Vector2(_x(8.0), deep - 0.2), tiles if not flip else inner, [], inner if not flip else tiles)
	for x: float in [4.3, 6.6, 8.9]:
		swing(_x(x), 5.3, 1.0, 0.0)

	# living room
	var carpet := stuff("Carpet012", 1.3, _rug((number * 2 + 4) % Apartments.RUGS.size()))
	rug(_x(2.7), 2.9, 3.6, 2.6, carpet)
	var sofa: String = ["sofa_03", "sofa_02", "Sofa_01"][number % 3]
	_put(sofa, 2.7, 4.55, 0.0, 0.0, 1.05, Vector3(2.0, 0.36, 0.8))
	spot(_x(2.3), 4.49, 0.0, "moves/sit", 0.44, "", true)
	spot(_x(3.1), 4.49, 0.0, "moves/sit_b", 0.44, "", true)
	_put("modern_coffee_table_01", 2.7, 3.1, PI / 2, 0.0, 1.0, Vector3(0.6, 0.39, 1.2))
	drop_in("potted_plant_04", _x(2.3), 3.1, 0.39, 0.0, 0.4)
	_put(["modern_arm_chair_01", "mid_century_lounge_chair"][number % 2], 0.9, 2.6, PI / 2 - 0.3, 0.0, 1.0, Vector3(0.75, 0.36, 0.75))
	_put("modern_wooden_cabinet", 5.1, 1.55, -PI / 2, 0.0, 0.85, Vector3(2.1, 0.58, 0.45))
	television(_x(5.1), 1.55, _y(-PI / 2), 0.58, number % 2 == 0)
	_put("potted_plant_02", 0.6, 0.75, 1.0, 0.0, 1.5, Vector3(0.5, 0.6, 0.5))
	_put("hanging_picture_frame_02", 1.6, 5.2, 0.0, 1.65, 1.2)
	_put("hanging_picture_frame_03", 2.7, 5.2, 0.0, 1.65, 1.2)
	drape(_x(0.3) if not flip else _x(5.75), _x(5.75) if not flip else _x(0.3), 0.36, 2.62, 0.05, Color(0.62, 0.60, 0.55))

	# kitchen
	var fronts := plain(paint if number % 2 else Color(0.66, 0.65, 0.62), 0.35)
	var top := stuff("Marble017" if number % 2 else "Marble005", 1.4)
	counter(_x(9.1), 0.62, 1.6, PI, fronts, top)
	stove(_x(10.25), 0.62, PI)
	counter(_x(11.2), 0.62, 1.2, PI, fronts, top)
	tap(_x(9.2), 0.45, PI, 0.92, 0.9)
	spot(_x(10.25), 1.35, 0.0, "moves/type")
	counter(_x(9.9), 2.35, 2.4, 0.0, fronts, top, 0.92, 0.8)                    # the island
	for i in 3:
		_put("bar_chair_round_01", 9.2 + i * 0.7, 3.05, 0.0, 0.0, 0.95, Vector3(0.35, 0.6, 0.35))
	drop_in("food_apple_01", _x(9.4), 2.3, 0.92, 0.4, 0.2)
	drop_in("lemon", _x(9.55), 2.42, 0.92, 0.4, 0.2)
	drop_in("wine_bottles_01", _x(10.7), 2.35, 0.92, 0.6, 0.8)
	_put("vintage_microwave", 11.3, 0.62, PI, 0.92, 0.6)
	_put("round_wooden_table_01", 10.5, 4.3, 0.0, 0.0, 0.95, Vector3(1.0, 0.72, 1.0))
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		_put("dining_chair_02", 10.5 + sin(a) * 0.82, 4.3 - cos(a) * 0.72, a + PI, 0.0, 0.95, Vector3(0.4, 0.45, 0.4))
	_put("wall_clock", 6.6, 5.2, 0.0, 2.45)

	# bedroom
	_put("GothicBed_01" if number % 3 == 2 else "old_bed_frame" if number % 3 == 1 and false else "GothicBed_01", 2.2, 6.6, PI, 0.0, 1.0, Vector3(1.45, 0.46, 2.0))
	_put("ClassicNightstand_01", 3.35, 5.7, PI, 0.0, 0.8, Vector3(0.45, 0.56, 0.35))
	_put("desk_lamp_arm_01", 3.35, 5.7, PI, 0.56, 0.6)
	_put("drawer_cabinet", 0.5, 7.4, PI / 2, 0.0, 1.0, Vector3(1.0, 0.8, 0.5))
	rug(_x(3.6), 7.4, 1.4, 2.2, stuff("Carpet012", 1.3, _rug((number + 1) % Apartments.RUGS.size())))
	_put("ornate_mirror_01", 4.9, 7.4, -PI / 2, 1.6, 1.4)

	# bathroom
	bath(_x(6.5), 8.35, PI / 2)
	toilet(_x(7.55), 6.9, _y(-PI / 2))
	basin(_x(5.3), 6.9, _y(PI / 2))
	spot(_x(5.9), 6.9, _y(-PI / 2), "moves/window")
	rug(_x(6.5), 7.3, 1.0, 0.6, carpet)

	for one: Array in [[2.8, 2.9, 1.0], [10.0, 2.6, 1.0], [2.5, 7.2, 0.8], [6.5, 7.2, 0.7], [10.0, 7.2, 0.8]]:
		lamp("ball", _x(one[0]), one[1], lamps.size() + 1, one[2], Color(1.0, 0.86, 0.68))
		lamps[-1].on = Town.kind == "night"
		_show_lamp(lamps[-1])
	switch(_x(7.95), 0.23, PI, 1)
	switch(_x(8.15), 0.23, PI, 2)
	switch(_x(3.6), 5.39, PI, 3)
	switch(_x(5.8), 5.39, PI, 4)
	switch(_x(9.6), 5.39, PI, 5)


func _study_office() -> void:
	_put("metal_office_desk", 10.0, 8.3, 0.0, 0.0, 1.0, Vector3(1.5, 0.75, 0.7))
	_put("desk_lamp_arm_01", 9.5, 8.35, 0.4, 0.76, 0.7)
	_put("SchoolChair_01", 10.0, 7.5, PI, 0.0, 1.0, Vector3(0.42, 0.45, 0.42))
	_put("wooden_bookshelf_worn", 11.6, 6.4, -PI / 2, 0.0, 0.95, Vector3(1.3, 1.95, 0.55))
	for level in 2:
		_put("book_encyclopedia_set_01", 11.6, 6.1 + level * 0.4, -PI / 2, [0.46, 0.83][level], 0.95)
	_put("Camera_01", 10.5, 8.3, 0.6, 0.76, 1.0)
	_put("potted_plant_02", 8.5, 8.4, 0.3, 0.0, 1.2, Vector3(0.45, 0.5, 0.45))
	spot(_x(10.0), 7.4, PI, "moves/type")


func _study_child() -> void:              # a room to play games in
	_put("sofa_02", 10.0, 6.2, PI, 0.0, 1.0, Vector3(1.8, 0.36, 0.8))
	_put("modern_wooden_cabinet", 10.0, 8.5, 0.0, 0.0, 0.75, Vector3(1.9, 0.52, 0.42))
	television(_x(10.0), 8.5, 0.0, 0.52, true)
	_put("gaming_console", 9.2, 8.45, 0.3, 0.52, 1.0)
	_put("boombox", 11.4, 8.5, 0.2, 0.0, 1.2)
	rug(_x(10.0), 7.3, 2.4, 1.6, stuff("Carpet012", 1.3, _rug(1)))
	spot(_x(9.6), 6.26, PI, "moves/sit", 0.44, "", true)


func _study_guest() -> void:
	_put("vintage_day_bed", 10.0, 8.4, 0.0, 0.0, 1.0, Vector3(2.0, 0.36, 0.85))
	_put("painted_wooden_cabinet", 11.55, 6.5, -PI / 2, 0.0, 1.0, Vector3(1.2, 1.18, 0.55))
	_put("vintage_suitcase", 8.6, 8.4, 0.5, 0.0, 1.0)
	_put("round_wooden_table_01", 8.6, 7.2, 0.0, 0.0, 0.6, Vector3(0.6, 0.5, 0.6))
	_put("tea_set_01", 8.6, 7.2, 0.5, 0.45, 1.0)


# -- light worked out ahead ------------------------------------------------------------------------------------

func _add_merged(all_: GeometryInstance3D, key: Array) -> void:
	super(all_, key)
	LaneLight.dress(all_, key[0])
