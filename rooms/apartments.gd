class_name Apartments
extends Fittings
## A hall with a flat on each side. The wide houses have a large flat on the left; the others two small ones.
## Every house gets its own colours and habits from its number.

const WALLS := [Color(0.50, 0.44, 0.34), Color(0.30, 0.38, 0.40), Color(0.46, 0.36, 0.33), Color(0.40, 0.43, 0.33), Color(0.52, 0.49, 0.44), Color(0.30, 0.36, 0.44), Color(0.45, 0.33, 0.24)]
const CLOTHS := [Color(0.32, 0.10, 0.08), Color(0.16, 0.20, 0.22), Color(0.55, 0.50, 0.38), Color(0.10, 0.19, 0.12), Color(0.22, 0.13, 0.22), Color(0.38, 0.26, 0.10)]
const RUGS := [Color(4.2, 3.2, 2.2), Color(3.0, 0.6, 0.5), Color(1.3, 1.6, 2.3), Color(1.2, 2.2, 1.3), Color(4.0, 4.0, 3.8)]

const RUN := 2.24            # length of half a flight of stairs
const FOOT := 6.9            # how deep in the hall they begin
const STEPS := 8

static var houses: Array[Apartments] = []

var number := 0
var floors := 0              # above the street
var storey := 0
var mid := 10.5              # middle of the hall
var glass := Vector2(0.69, 2.32)       # where the windows upstairs are in their 3 metres
var back: Transform3D
var flats: Array[Flat] = []
var upstairs: Array[Apartments] = []
var lived_in := false        # people have been put in the flats upstairs

var _rng := RandomNumberGenerator.new()
var _x := 0.0                # the small flat is written down for the right of a wide house: where its wall is here,
var _side := 1.0             # and 1 to the right of the hall or -1 to the left
var _first_lamp := 1
var _hull: Array[Node3D] = []          # what hides the rooms upstairs while nobody is near
var _look := 0.0


func build() -> void:
	deep = 10.5
	_rng.seed = 100 + number * 7 + storey * 131
	var wide_house := wide > 16.0
	mid = 10.5 if wide_house else 7.5
	if storey == 0:
		back = transform.affine_inverse()
		houses.append(self)
	var tiles: String = ["Tiles060", "Tiles012", "Terrazzo012"][number % 3]
	var paper := plain(Color(0.46, 0.42, 0.36), 0.85)
	var door := (3 if wide_house else 2) if storey == 0 else -1
	shell(door, town._floor(tiles, 1.8, Vector3(0.80, 0.80, 0.76), 0.001, 0.0), paper, plain(Color(0.68, 0.66, 0.62), 0.9),
		Rect2(mid - 1.4, FOOT, 2.8, deep - FOOT), storey > 0, storey < floors)
	if storey > 0:
		_windows()
	_hall()
	_stairs()
	if wide_house:
		_large()
	else:
		_x = mid - 1.4
		_side = -1.0
		_small()
	_x = mid + 1.4
	_side = 1.0
	_small()


## The floors above. They are only there to be seen while somebody is in the house or at its door.
func raise() -> void:
	for k in range(1, floors + 1):
		var up := Apartments.new()
		up.town = town
		up.wide = wide
		up.paint = paint
		up.number = number
		up.floors = floors
		up.storey = k
		up.glass = glass
		up.transform = transform.translated(Vector3(0, k * Town.STOREY, 0))
		town.add_child(up)
		Room.all.append(up)
		up.build()
		up.merge()
		up.visible = false
		up.set_process(false)
		upstairs.append(up)
		flats.append_array(up.flats)
	var top := (floors + 1) * Town.STOREY
	var dark := plain(Color(0.035, 0.04, 0.05), 0.9)
	# the roof and the back throw their shadow all the time
	for part: Array in [[p(wide / 2, deep / 2, top + 0.3), Vector3(wide, 0.6, deep)], [p(wide / 2, deep + 0.1, top / 2), Vector3(wide, top, 0.2)],
			[p(0.04, deep / 2, (top + 3.2) / 2), Vector3(0.08, top - 3.2, deep - 0.4)], [p(wide - 0.04, deep / 2, (top + 3.2) / 2), Vector3(0.08, top - 3.2, deep - 0.4)]]:
		box(part[0], part[1], dark)
	merge()
	solid(p(wide / 2, deep / 2, top + 0.3), Vector3(wide, 0.6, deep))
	var warm := glow(Color(0.95, 0.62, 0.32), 0.55)
	var blind := plain(Color(0.10, 0.095, 0.085), 0.9)
	for k in range(1, floors + 1):
		for i in int(wide / 3.0):
			var at := p(i * 3.0 + 1.5, 0.42, k * Town.STOREY + 1.35)
			_hull.append(box(at, Vector3(2.9, 2.4, 0.02), warm if _rng.randf() < 0.35 else dark if _rng.randf() < 0.6 else blind))
	_hull.append(box(p(mid, deep / 2, Town.STOREY + 0.5), Vector3(2.9, 0.1, deep), dark))
	_boxes.clear()
	var behind := OccluderInstance3D.new()
	var b := BoxOccluder3D.new()
	b.size = Vector3(wide, top - 3.3, deep - 1.2)
	behind.occluder = b
	behind.position = p(wide / 2, deep / 2 + 0.3, (top + 3.3) / 2)
	add_child(behind)
	_hull.append(behind)


## How high the floor is here (in the house: x, how deep is -z), for somebody whose feet are about at y.
func level(at: Vector3) -> float:
	if at.x < mid - 1.4 or at.x > mid + 1.4 or at.z > -FOOT:
		return clampi(floori((at.y + 0.6) / Town.STOREY), 0, floors) * Town.STOREY
	var step := clampf(floorf((-at.z - FOOT) / (RUN / STEPS)) + 1.0, 0.0, STEPS) * 0.2
	var off := 1.6 if -at.z > FOOT + RUN else step if at.x < mid else Town.STOREY - step
	var k := clampi(floori((at.y + 0.6 - off) / Town.STOREY), 0, maxi(floors - 1, 0))
	return k * Town.STOREY + off


func _process(delta: float) -> void:
	super(delta)
	if storey > 0 or game == null:
		return
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.15
	var camera := get_viewport().get_camera_3d()
	var near := camera != null and Rect2(-1.0, -5.0, wide + 2.0, deep + 5.5).has_point(_flat(camera.global_position))
	if upstairs and upstairs[0].visible != near:
		for up in upstairs:
			up.visible = near
			up.set_process(near)
		for node in _hull:
			node.visible = not near


func house_of() -> Apartments:
	for house in houses:
		if house == self or self in house.upstairs:
			return house
	return self


func _flat(place: Vector3) -> Vector2:
	var at := back * place
	return Vector2(at.x, -at.z)


func has_inside(place: Vector3) -> bool:
	return Rect2(0, 0, wide, deep).has_point(_flat(place))


## The wall behind the windows of the facade, and their glass.
func _windows() -> void:
	var paper := _wall_paint()
	var sill := plain(Color(0.60, 0.57, 0.50), 0.5)
	for i in int(wide / 3.0):
		var a := glass
		if absf(i * 3.0 + 1.5 - mid) < 0.1:
			a = Vector2(1.18, 1.82)
		var x := i * 3.0
		var left := x + a.x
		var right := x + a.y
		for part: Array in [[x, left, 0.0, HIGH], [right, x + 3.0, 0.0, HIGH], [left, right, 0.0, 0.57], [left, right, 2.03, HIGH]]:
			var at := p((part[0] + part[1]) / 2, 0.22, (part[2] + part[3]) / 2)
			var size := Vector3(part[1] - part[0], part[3] - part[2], WALL)
			box(at, size, paper)
			solid(at, size)
		for side: float in [left + 0.02, right - 0.02]:
			box(p(side, 0.19, 1.30), Vector3(0.04, 1.46, 0.2), sill)
		box(p((left + right) / 2, 0.22, 0.57), Vector3(right - left + 0.1, 0.04, 0.26), sill)
		box(p((left + right) / 2, 0.19, 2.01), Vector3(right - left, 0.04, 0.2), sill)
		_pane(Vector2(right - left, 1.46), p((left + right) / 2, 0.10, 1.30))
	block(wide / 2, 0.15, wide, 0.3)


func curtains(i: int, color: Color) -> void:
	if storey == 0:
		super(i, color)
		return
	drape(i * 3.0 + glass.x - 0.12, i * 3.0 + glass.y + 0.12, 0.36, 2.2, 0.42, color)


# -- the stairs ----------------------------------------------------------------------------------------------

func _stairs() -> void:
	var near := mid - 1.33
	var far := mid + 1.33
	var paper := plain(Color(0.46, 0.42, 0.36), 0.85)
	var rail := plain(Color(0.11, 0.065, 0.04), 0.45)
	var iron := plain(Color(0.04, 0.04, 0.045), 0.5, 0.6)
	# the gap between two floors
	if storey < floors:
		for x: float in [mid - 1.4, mid + 1.4]:
			box(p(x, (FOOT + deep) / 2, 3.12), Vector3(WALL, 0.17, deep - FOOT), paper)
		box(p(mid, deep - 0.07, 3.12), Vector3(2.8, 0.17, WALL), paper)
		box(p(mid, FOOT, 3.12), Vector3(2.8, 0.17, 0.03), rail)
	if storey == floors:
		if floors > 0:             # nothing goes up from here
			_railing(Vector2(near, FOOT + 0.04), Vector2(mid, FOOT + 0.04), 0.0, 0.0)
			solid(p((near + mid) / 2, FOOT + 0.04, 0.5), Vector3(mid - near, 1.0, 0.06))
		else:
			wall(Vector2(near, FOOT), Vector2(far, FOOT), paper)
		return
	var stone := stuff("Terrazzo006", 1.2)
	var edge := plain(Color(0.10, 0.09, 0.08), 0.6)
	var tread := RUN / STEPS
	for i in STEPS:
		for run: Array in [[(near + mid) / 2 - 0.01, FOOT + tread * (i + 0.5), 0.2 * (i + 1)], [(far + mid) / 2 + 0.01, FOOT + RUN - tread * (i + 0.5), 1.6 + 0.2 * (i + 1)]]:
			box(p(run[0], run[1], run[2] - 0.14), Vector3(1.30, 0.28, tread + 0.005), stone)
			var lip: float = -1.0 if run[0] < mid else 1.0
			box(p(run[0], run[1] + lip * (tread / 2 - 0.02), run[2] - 0.012), Vector3(1.31, 0.028, 0.05), edge)
	box(p(mid, (FOOT + RUN + deep) / 2 - 0.05, 1.5), Vector3(2.68, 0.2, deep - FOOT - RUN - 0.1), stone)
	solid(p(mid, (FOOT + RUN + deep) / 2, 1.5), Vector3(2.8, 0.2, deep - FOOT - RUN), 8)
	var tilt := atan2(1.6, RUN)
	var slope := Vector2(RUN, 1.6).length()
	for s: float in [-1.0, 1.0]:              # bullets and bodies meet a slope
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(1.32, 0.2, slope)
		shape.shape = b
		body.collision_layer = 8
		body.add_child(shape)
		body.position = p(mid + s * 0.67, FOOT + RUN / 2, 0.8 if s < 0.0 else 2.4) + Vector3(0, -0.02, 0)
		body.rotation.x = tilt if s < 0.0 else -tilt
		add_child(body)
	_railing(Vector2(mid, FOOT), Vector2(mid, FOOT + RUN), 0.0, 1.6)
	_railing(Vector2(mid, FOOT + RUN), Vector2(mid, FOOT), 1.6, 3.2)
	solid(p(mid, FOOT + RUN / 2, 2.1), Vector3(0.06, 4.2, RUN), Pane.LAYER)
	if storey == 0:                            # a cupboard under the stairs
		# not up to the ceiling: whoever comes up the stairs walks over it
		var across := Vector3(far - mid, 2.95, WALL)
		box(p((mid + far) / 2, FOOT, 1.475), across, paper)
		solid(p((mid + far) / 2, FOOT, 1.25), across - Vector3(0, 0.45, 0))
		block((mid + far) / 2, FOOT, across.x, WALL)
		box(p(mid, FOOT + RUN / 2, 0.75), Vector3(0.05, 1.5, RUN), paper)
	# where people walk
	var y := position.y - Town.CURB
	var a := [p(near - 0.07, FOOT), p(mid - 0.04, FOOT), p(mid - 0.04, FOOT + RUN, 1.6), p(near - 0.07, FOOT + RUN, 1.6)]
	var c := [p(mid + 0.04, FOOT, 3.2), p(far + 0.07, FOOT, 3.2), p(far + 0.07, FOOT + RUN, 1.6), p(mid + 0.04, FOOT + RUN, 1.6)]
	var e := [p(near - 0.07, FOOT + RUN, 1.6), p(far + 0.07, FOOT + RUN, 1.6), p(far + 0.07, deep, 1.6), p(near - 0.07, deep, 1.6)]
	var lower := Transform3D(Basis.IDENTITY, Vector3(0, y - position.y, 0)) * transform
	for quad: Array in [a, c, e]:
		town._nav.add_faces(PackedVector3Array([quad[0], quad[2], quad[1], quad[0], quad[3], quad[2]].map(func(v: Vector3) -> Vector3: return lower * v)), Transform3D.IDENTITY)
	# a lamp on the wall of the landing
	var light := OmniLight3D.new()
	var shine := box(p(mid, deep - 0.18, 3.75), Vector3(0.34, 0.14, 0.08), glow(Color(1.0, 0.82, 0.58), 2.4))
	shine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.position = p(mid, deep - 0.6, 3.6)
	light.light_color = Color(1.0, 0.82, 0.58)
	light.light_energy = 1.1
	light.omni_range = 5.0
	light.light_volumetric_fog_energy = 0.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 18.0
	add_child(light)


## A handrail on bars, from one place to another; the feet stand at these heights.
func _railing(from: Vector2, to: Vector2, y0: float, y1: float) -> void:
	var rail := plain(Color(0.11, 0.065, 0.04), 0.45)
	var iron := plain(Color(0.04, 0.04, 0.045), 0.5, 0.6)
	var count := int(from.distance_to(to) / 0.14)
	for i in count + 1:
		var at := from.lerp(to, float(i) / count)
		box(p(at.x, at.y, lerpf(y0, y1, float(i) / count) + 0.47), Vector3(0.016, 0.94, 0.016), iron)
	var a := p(from.x, from.y, y0 + 0.95)
	var b := p(to.x, to.y, y1 + 0.95)
	var bar := box((a + b) / 2, Vector3(0.05, 0.05, a.distance_to(b) + 0.05), rail)
	bar.basis = Basis.looking_at(b - a, Vector3.UP)


func _wall_paint() -> StandardMaterial3D:
	return plain(WALLS[_rng.randi() % WALLS.size()], 0.85)


func _hall() -> void:
	var left := _wall_paint()
	var right := _wall_paint()
	var near := mid - 1.4
	var far := mid + 1.4
	wall(Vector2(near, 0.2), Vector2(near, 10.36), _wall_paint(), [[3.3, 1.2, 2.1]], left)
	wall(Vector2(far, 10.36), Vector2(far, 0.2), _wall_paint(), [[6.86, 1.2, 2.1]], right)
	board(str(storey * 2 + 1), near + 0.09, 3.5, 2.28, PI / 2, 60)
	board(str(storey * 2 + 2), far - 0.09, 3.5, 2.28, -PI / 2, 60)
	if storey == 0:
		var steel := plain(Color(0.45, 0.42, 0.36), 0.35, 0.9)           # letter boxes
		for i in 8:
			box(p(near + 0.12, 5.0 + (i % 4) * 0.34, 1.25 + (i / 4) * 0.30), Vector3(0.12, 0.28, 0.32), steel)
			box(p(near + 0.185, 5.0 + (i % 4) * 0.34, 1.32 + (i / 4) * 0.30), Vector3(0.01, 0.02, 0.2), plain(Color(0.02, 0.02, 0.02), 0.9))
	put("ornate_mirror_01", far - 0.08, 5.6, -PI / 2, 1.6, 1.5)
	if _rng.randf() < 0.6:
		put("potted_plant_02", mid + 1.0, 0.8, 1.0, 0.0, 1.0, Vector3(0.4, 0.5, 0.4))
	if _rng.randf() < 0.5:
		drop_in("cardboard_box_01", mid - 1.0, 1.4, 0.0, 0.5, 2.0)
	rug(mid, 3.9, 1.2, 4.6, stuff("Carpet012", 1.2, RUGS[_rng.randi() % RUGS.size()]))
	lamp("ball", mid, 1.9, 0, 0.9, Color(1.0, 0.82, 0.58))
	lamp("ball", mid, 5.4, 0, 0.9, Color(1.0, 0.82, 0.58))
	switch(near + 0.09, 2.5, PI / 2, 0)


func _floor_of(i: int) -> Material:
	return town._floor(["WoodFloor057", "WoodFloor051", "WoodFloor027"][i % 3], 2.3, Vector3(0.80, 0.74, 0.68), 0.0008, 0.0)


func _curtain() -> Color:
	return CLOTHS[_rng.randi() % CLOTHS.size()]


func _rug() -> StandardMaterial3D:
	return stuff("Carpet012", 1.3, RUGS[_rng.randi() % RUGS.size()])


## Some have the light off.
func _home_lamp(x: float, d: float, power: float, color: Color, off := 0.2) -> void:
	lamp("ball", x, d, _first_lamp, power, color)
	if _rng.randf() < off:
		lamps[-1].on = false
		_show_lamp(lamps[-1])


## A family home: living room and kitchen in front, bedroom and bathroom behind.
func _large() -> void:
	var flat := Flat.new(self, Rect2(0, 0.2, 9.03, 10.3))
	flats.append(flat)
	var inner := _wall_paint()
	var other := _wall_paint()
	var tiles := stuff("Tiles009", 1.4)
	box(p(4.6, 5.3, 0.003), Vector3(8.88, 0.006, 10.16), _floor_of(number + storey))
	box(p(7.35, 8.45, 0.006), Vector3(3.3, 0.008, 3.7), town._floor("Tiles036", 1.4, Vector3(0.75, 0.82, 0.85), 0.0025, 0.0))
	wall(Vector2(0.14, 6.5), Vector2(9.03, 6.5), inner, [[4.6, 1.2, 2.1], [7.2, 1.2, 2.1]], other)
	wall(Vector2(5.7, 6.5), Vector2(5.7, 10.36), tiles, [], other)
	swing(9.1, 3.5, 1.2, PI / 2, false, flat)
	swing(4.74, 6.5, 1.2, 0.0)
	swing(7.34, 6.5, 1.2, 0.0)

	# living room
	rug(2.6, 2.7, 3.2, 2.6, _rug())
	put("sofa_02", 2.5, 4.4, 0.0, 0.0, 1.0, Vector3(1.8, 0.36, 0.8))
	_lean(2.5, 4.4, 0.0, 1.8, 0.8)
	flat.spot(2.1, 4.34, 0.0, "moves/sit", 0.44)
	flat.spot(2.9, 4.34, 0.0, "moves/sit_b", 0.44)
	put("ArmChair_01", 0.75, 2.8, PI / 2 - 0.3, 0.0, 1.0, Vector3(0.75, 0.36, 0.75))
	_lean(0.75, 2.8, PI / 2 - 0.3, 0.8, 0.8)
	flat.spot(0.82, 2.78, PI / 2 - 0.3, "moves/sit", 0.44)
	put("modern_coffee_table_01", 2.5, 2.9, PI / 2, 0.0, 1.0, Vector3(0.6, 0.39, 1.2))
	drop_in("potted_plant_04", 2.1, 2.9, 0.39, 0.0, 0.4)
	put("modern_wooden_cabinet", 2.6, 0.75, PI, 0.0, 0.85, Vector3(2.1, 0.58, 0.45))
	television(2.6, 0.78, PI, 0.58, _rng.randf() < 0.75)
	radio(1.75, 0.75, PI, 0.58)
	put("wooden_bookshelf_worn", 0.45, 5.4, PI / 2, 0.0, 0.95, Vector3(1.3, 1.95, 0.55))
	for level in _rng.randi_range(1, 2):
		put("book_encyclopedia_set_01", 0.45, 5.75, PI / 2, [0.46, 0.83][level], 0.95)
	put("hanging_picture_frame_03", 1.4, 6.41, 0.0, 1.7, 1.3)
	put("wall_clock", 0.16, 3.9, PI / 2, 2.0)
	var cloth := _curtain()
	curtains(0, cloth)
	curtains(1, cloth)
	flat.spot(4.6, 2.2, 0.9, "moves/phone")
	flat.spot(4.4, 5.0, -0.5, "moves/sweep")

	# kitchen corner
	var cup := plain([Color(0.62, 0.64, 0.58), Color(0.20, 0.28, 0.30), Color(0.50, 0.40, 0.28)][number % 3], 0.4)
	var top := stuff("Marble017" if number % 2 else "Marble005", 1.4)
	counter(6.3, 0.85, 1.5, PI, cup, top)
	stove(7.33, 0.85, PI)
	counter(8.3, 0.85, 1.3, PI, cup, top)
	tap(6.2, 0.68, PI, 0.92, 0.9)
	put("vintage_microwave", 8.3, 0.85, PI, 0.92, 0.6)
	flat.spot(7.33, 1.55, 0.0, "moves/type")
	flat.spot(6.2, 1.55, 0.0, "moves/window")
	put("WoodenTable_01", 6.9, 4.9, 0.0, 0.0, 1.3, Vector3(2.2, 0.72, 0.85))
	for i in 4:
		var x := 6.35 + (i % 2) * 1.1
		put("painted_wooden_chair_01", x, 4.2 if i < 2 else 5.6, PI if i < 2 else 0.0, 0.0, 0.95, Vector3(0.4, 0.40, 0.4))
		flat.spot(x, 4.2 if i < 2 else 5.6, PI if i < 2 else 0.0, "moves/sit_b" if i % 2 else "moves/sit", 0.45)
	drop_in("pot_enamel_01", 6.9, 4.9, 0.72, 0.4, 0.8)
	drop_in("food_apple_01", 7.4, 4.8, 0.72, 0.4, 0.2)
	drop_in("lemon", 7.55, 4.95, 0.72, 0.4, 0.2)
	curtains(2, _curtain())

	# bedroom
	put("GothicBed_01", 2.0, 9.2, 0.0, 0.0, 1.0, Vector3(1.45, 0.46, 2.0))
	flat.spot(2.35, 9.2, 0.0, "moves/lie", 0.60)
	put("ClassicNightstand_01", 3.1, 10.05, 0.0, 0.0, 0.8, Vector3(0.45, 0.56, 0.35))
	drop_in("alarm_clock_01", 3.05, 10.0, 0.56, 0.2, 0.3)
	put("painted_wooden_cabinet", 0.55, 7.3, PI / 2, 0.0, 1.0, Vector3(1.2, 1.18, 0.55))
	put("ornate_mirror_01", 0.16, 7.3, PI / 2, 1.75, 1.2)
	rug(3.6, 8.6, 1.3, 2.0, _rug())
	put("ArmChair_01", 4.9, 9.7, -0.6, 0.0, 0.9, Vector3(0.7, 0.36, 0.7))
	flat.hide(3.9, 9.9)
	flat.hide(1.0, 8.4)

	# bathroom
	bath(6.75, 9.85, 0.0)
	toilet(8.65, 9.6, -PI / 2)
	basin(8.72, 8.0, -PI / 2)
	rug(7.2, 8.6, 1.0, 0.6, _rug())
	flat.spot(8.12, 8.0, PI / 2, "moves/window")
	flat.hide(7.9, 9.3)

	_home_lamp(2.6, 3.0, 1.0, Color(1.0, 0.80, 0.55))
	switch(9.01, 2.6, -PI / 2, _first_lamp)
	_first_lamp += 1
	_home_lamp(7.0, 3.4, 0.9, Color(1.0, 0.86, 0.66))
	switch(9.01, 4.5, -PI / 2, _first_lamp)
	_first_lamp += 1
	_home_lamp(2.8, 8.4, 0.8, Color(1.0, 0.76, 0.50), 0.5)
	switch(3.8, 6.6, PI, _first_lamp)
	_first_lamp += 1
	_home_lamp(7.3, 8.5, 0.8, Color(1.0, 0.95, 0.86))
	switch(6.4, 6.6, PI, _first_lamp)
	_first_lamp += 1


# -- the small flat, on either side: x counts from the hall, as if it began at 11.9 ---------------------------

func _at(x: float) -> float:
	return _x + _side * (x - 11.9)


func _turn(yaw: float) -> float:
	return yaw * _side


func _put(file: String, x: float, d: float, yaw := 0.0, y := 0.0, scale_ := 1.0, size := Vector3.ZERO) -> void:
	put(file, _at(x), d, _turn(yaw), y, scale_, size)


func _wall(a: Vector2, b: Vector2, mat: Material, holes: Array, other: Material) -> void:
	wall(Vector2(_at(a.x), a.y), Vector2(_at(b.x), b.y), mat if _side > 0.0 else other, holes, other if _side > 0.0 else mat)


## Somebody who lives alone. Some tidy up and some do not.
func _small() -> void:
	var edge := _at(17.86)
	var flat := Flat.new(self, Rect2(minf(_x, edge) - 0.2, 0.2, 6.2, 10.3))
	if _side > 0.0:
		flat.area.position.x = _x + 0.07
	else:
		flat.area.end.x = _x - 0.07
	flats.append(flat)
	var inner := _wall_paint()
	var other := _wall_paint()
	var tiles := stuff("Tiles009", 1.4)
	var messy := _rng.randf() < 0.5
	box(p(_at(14.95), 5.3, 0.003), Vector3(5.96, 0.006, 10.16), _floor_of(number + storey + (1 if _side > 0.0 else 2)))
	box(p(_at(13.2), 8.75, 0.006), Vector3(2.4, 0.008, 3.2), town._floor("Tiles012", 1.2, Vector3(0.8, 0.8, 0.78), 0.001, 0.0))
	_wall(Vector2(11.97, 7.1), Vector2(17.86, 7.1), inner, [[1.2, 1.2, 2.1], [4.2, 1.2, 2.1]], other)
	_wall(Vector2(14.5, 7.1), Vector2(14.5, 10.36), other, [], tiles)
	swing(_x, 3.5, 1.2, PI / 2, false, flat)
	swing(_at(13.17), 7.1, 1.2, 0.0)
	swing(_at(16.17), 7.1, 1.2, 0.0)

	_put("Sofa_01", 17.3, 3.6, -PI / 2, 0.0, 1.05, Vector3(1.7, 0.36, 0.7))
	_lean(_at(17.3), 3.6, _turn(-PI / 2), 1.6, 0.7)
	flat.spot(_at(17.24), 3.25, _turn(-PI / 2), "moves/sit", 0.45)
	flat.spot(_at(17.24), 3.95, _turn(-PI / 2), "moves/sit_b", 0.45)
	_put("WoodenTable_01", 15.9, 3.6, PI / 2, 0.0, 0.75, Vector3(1.35, 0.41, 0.5))
	_put("painted_wooden_cabinet", 12.35, 5.2, PI / 2, 0.0, 0.7, Vector3(0.85, 0.82, 0.4))
	television(_at(12.35), 5.2, _turn(PI / 2), 0.82, _rng.randf() < 0.75)
	rug(_at(15.6), 4.6, 2.2, 3.2, _rug())
	if messy:
		drop_in("wine_bottles_01", _at(15.75), 3.9, 0.41, 1.3, 0.8)
		drop_in("croissant", _at(15.95), 3.2, 0.41, 0.7, 0.1)
		drop_in("wooden_crate_01", _at(17.3), 5.6, 0.0, 0.4, 3.0)
		drop_in("cardboard_box_01", _at(17.3), 6.4, 0.0, 0.9, 2.0)
		drop_in("cardboard_box_01", _at(16.9), 6.6, 0.0, 0.2, 2.0, 0.9)
	else:
		drop_in("potted_plant_04", _at(15.9), 3.6, 0.41, 0.0, 0.4)
		_put("potted_plant_02", 17.4, 6.5, 1.4, 0.0, 1.3, Vector3(0.45, 0.5, 0.45))
		_put("wall_clock", 12.0, 2.2, PI / 2, 2.0)
	var cup := plain([Color(0.42, 0.30, 0.20), Color(0.60, 0.60, 0.56), Color(0.24, 0.32, 0.26)][(number + int(_side)) % 3], 0.5)
	counter(_at(16.75), 0.85, 1.9, PI, cup, plain(Color(0.55, 0.53, 0.48), 0.4))
	stove(_at(15.5), 0.85, PI)
	tap(_at(16.9), 0.68, PI, 0.92, 0.9)
	radio(_at(16.1), 0.8, PI, 0.92, _rng.randf() < 0.3)
	flat.spot(_at(15.5), 1.55, 0.0, "moves/type")
	flat.spot(_at(16.9), 1.55, 0.0, "moves/window")
	flat.spot(_at(14.2), 2.0, _turn(0.6), "moves/phone_b")
	flat.spot(_at(14.4), 5.4, _turn(0.4), "moves/drink" if messy else "moves/sweep")
	_put("hanging_picture_frame_03", 17.84, 3.6, -PI / 2, 1.8, 1.2)
	_put("potted_plant_02", 12.4, 0.8, 0.4, 0.0, 1.2, Vector3(0.45, 0.5, 0.45))
	var cloth := _curtain()
	for i in 2:
		curtains(int(_at(13.5 + i * 3.0) / 3.0), cloth)

	_put("vintage_day_bed", 16.2, 9.8, 0.0, 0.0, 1.0, Vector3(2.0, 0.36, 0.85))
	flat.spot(_at(16.2), 9.75, -PI / 2, "moves/lie", 0.50)
	_put("Shelf_01", 14.62, 8.7, PI / 2, 0.0, 0.9, Vector3(0.9, 1.9, 0.26))
	_put("ClassicNightstand_01", 17.5, 9.0, -PI / 2, 0.0, 0.75, Vector3(0.45, 0.53, 0.35))
	_put("desk_lamp_arm_01", 17.5, 9.0, -PI / 2, 0.53, 0.6)
	flat.hide(_at(15.2), 8.2)
	basin(_at(12.35), 8.2, _turn(PI / 2))
	flat.spot(_at(12.95), 8.2, _turn(-PI / 2), "moves/window")
	toilet(_at(12.45), 9.4, _turn(PI / 2))
	bath(_at(13.95), 9.5, PI / 2)
	flat.hide(_at(13.2), 9.2)

	_home_lamp(_at(14.8), 3.4, 1.0, Color(1.0, 0.82, 0.60))
	switch(_at(11.99), 2.6, _turn(PI / 2), _first_lamp)
	_first_lamp += 1
	_home_lamp(_at(16.2), 8.6, 0.8, Color(1.0, 0.74, 0.48), 0.5)
	switch(_at(15.2), 7.2, PI, _first_lamp)
	_first_lamp += 1
	_home_lamp(_at(13.2), 8.7, 0.7, Color(1.0, 0.95, 0.86))
	switch(_at(12.2), 7.2, PI, _first_lamp)
	_first_lamp += 1


## What somebody who sits there leans against.
func _lean(x: float, d: float, yaw: float, long: float, deep_: float) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(long, 0.95, 0.14)
	shape.shape = b
	body.collision_layer = 8
	body.position = p(x, d, 0.48) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -deep_ / 2 + 0.07)
	body.rotation.y = yaw
	body.add_child(shape)
	add_child(body)
