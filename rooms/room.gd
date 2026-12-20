class_name Room
extends Node3D
## The inside of one building. Places are [x, d]: x along the front from the left, d how deep behind it.
## The front looks along +Z of this node, and the floor lies at y = 0. What is in it: rooms/fittings.gd.

const HIGH := 3.05
const WALL := 0.14

static var all: Array[Room] = []
static var game: Node3D

var town: Town
var wide := 15.0
var tall := HIGH                 # of the walls that come next
var deep := 9.0
var paint: Color                     # of the shop front
var panes: Array[Pane] = []
var goods: Array[Goods] = []
var doors: Array[Dictionary] = []
var loose: Array[RigidBody3D] = []
var _boxes: Array[MeshInstance3D] = []
var breakable: Array[Dictionary] = []     # that a rocket can break: at, size, mat, other, right, looks, body
var _outer := false                   # building walls that stay
var lamps: Array[Dictionary] = []    # {light, shine, ok, on, group}
var _probe: ReflectionProbe
var _tick := 0.0
var _people: Array[Node3D] = []
static var _cube := BoxMesh.new()      # one metre, stretched for everything that is merged
static var _looks := {}


## A shot goes from here to there: whatever is in its way breaks or falls. Every PC does this for itself.
static func shot_along(from: Vector3, to: Vector3) -> void:
	for room in all:
		room._shot(from, to)


static func blast_all(at: Vector3) -> void:
	for room in all:
		if room.global_position.distance_to(at) < 45.0:
			room._blast(at)


func _exit_tree() -> void:
	all.erase(self)


func build() -> void:
	pass


# -- places --------------------------------------------------------------------------------------------

func p(x: float, d: float, y := 0.0) -> Vector3:
	return Vector3(x, y, -d)


## Something to do for those who come in. They look the way a piece of furniture with this yaw does.
func spot(x: float, d: float, yaw: float, move: String, seat := 0.0, say := "", long := false) -> void:
	town.spot(global_transform * p(x, d), global_rotation.y + yaw, move, seat, say, long)


func solid(at: Vector3, size: Vector3, layer := 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	body.collision_layer = layer
	body.position = at
	body.add_child(shape)
	add_child(body)
	return body


## Nobody walks here.
func block(x: float, d: float, w: float, l: float) -> void:
	town._block(transform * p(x, d), Vector2(w, l), rotation.y)


func box(at: Vector3, size: Vector3, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = at
	parent.add_child(m)
	if not parent.has_meta("moves"):
		_boxes.append(m)
	return m


## All boxes of one colour become one mesh: hundreds of walls, planks and frames are slow to draw one by one.
func merge() -> void:
	var tools := {}
	var bars := {}
	var back := global_transform.affine_inverse()
	for m in _boxes:
		if not is_instance_valid(m) or not m.visible:
			continue
		var key := [m.material_override, m.cast_shadow]
		var at := back * m.global_transform
		if m.mesh is BoxMesh:
			if not bars.has(key):
				bars[key] = []
			bars[key].append([at * Transform3D(Basis.from_scale(m.mesh.size), Vector3.ZERO), m.get_meta("wall", {})])
		else:
			if not tools.has(key):
				tools[key] = SurfaceTool.new()
				tools[key].begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[key].append_from(m.mesh, 0, at)
		m.free()
	_boxes.clear()
	for key: Array in bars:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _cube
		many.instance_count = bars[key].size()
		for i in many.instance_count:
			many.set_instance_transform(i, bars[key][i][0])
			if bars[key][i][1]:
				bars[key][i][1].looks.append([many, i])
		var all_ := MultiMeshInstance3D.new()
		all_.multimesh = many
		all_.set_meta("at", bars[key].map(func(one: Array) -> Transform3D: return one[0]))     # without a window a MultiMesh forgets them
		_add_merged(all_, key)
	for key: Array in tools:
		var all_ := MeshInstance3D.new()
		all_.mesh = tools[key].commit()
		_add_merged(all_, key)


func _add_merged(all_: GeometryInstance3D, key: Array) -> void:
	all_.material_override = key[0]
	all_.cast_shadow = key[1]
	add_child(all_)


static func plain(color: Color, rough := 0.6, metal := 0.0, carried := false) -> StandardMaterial3D:
	var key := [color, rough, metal, carried]
	if not _looks.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = metal
		if not carried:             # the wear stays in its place in the world
			Town.worn(m)
		_looks[key] = m
	return _looks[key]


static func glow(color: Color, strength: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = strength
	return m


func stuff(file: String, size: float, tint := Color.WHITE) -> StandardMaterial3D:
	var key := [file, size, tint]
	if not _looks.has(key):
		_looks[key] = town._material(file, size, tint)
		if file == "PaintedPlaster012":
			_looks[key].normal_scale = 0.9
			_looks[key].roughness = 1.0
	return _looks[key]


## Put a piece of furniture down. With a `size` (wide, high, long) it is solid and people walk around it.
func put(file: String, x: float, d: float, yaw := 0.0, y := 0.0, scale_ := 1.0, size := Vector3.ZERO, keep := Callable()) -> Node3D:
	var n := Town.model(file)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if keep.is_valid() and not keep.call(town._bounds(m, n)):
			m.free()
			continue
		m.visibility_range_end = 60.0 if size != Vector3.ZERO else 26.0
		if file.begins_with("potted_plant"):
			town._brighten_leaves(n)
		if size == Vector3.ZERO:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holder := Node3D.new()
	holder.add_child(n)
	holder.position = p(x, d, y)
	holder.rotation.y = yaw
	holder.scale = Vector3.ONE * scale_
	add_child(holder)
	if file == "drawer_cabinet" or file == "painted_wooden_cabinet" and scale_ > 0.9:
		Stash.put(global_transform * p(x, d, y + 0.7), "cupboard")
	if size == Vector3.ZERO and y < 0.05 and not keep.is_valid():       # nobody walks through anything
		var all_ := AABB()
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = town._bounds(m, n)
			all_ = b if all_.size == Vector3.ZERO else all_.merge(b)
		if all_.size.y * scale_ > 0.35:
			size = all_.size * scale_ * Vector3(0.9, 1.0, 0.9)
	if size != Vector3.ZERO:
		var across := absf(sin(yaw)) > 0.7
		var w := size.z if across else size.x
		var l := size.x if across else size.z
		solid(p(x, d, y + size.y / 2), Vector3(w, size.y, l))
		block(x, d, w, l)
	return holder


## Something small that rolls away when it is hit.
func drop_in(file: String, x: float, d: float, y: float, yaw := 0.0, mass := 0.5, scale_ := 1.0) -> void:
	var n := Town.model(file)
	var piece := RigidBody3D.new()
	var whole := AABB()
	var first := true
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = town._bounds(m, n)
		whole = b if first else whole.merge(b)
		first = false
		m.visibility_range_end = 24.0
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.scale = Vector3.ONE * scale_
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = (whole.size * scale_).max(Vector3.ONE * 0.02)
	shape.shape = b
	shape.position = whole.get_center() * scale_
	piece.add_child(n)
	piece.add_child(shape)
	piece.collision_layer = Gore.LAYER
	piece.collision_mask = Ragdoll.WORLD
	piece.mass = mass
	piece.freeze = true
	piece.position = p(x, d, y - whole.position.y * scale_)
	piece.rotation.y = yaw
	piece.set_meta("middle", shape.position)
	add_child(piece)
	loose.append(piece)
	if mass >= 1.5 and y < 0.05:                  # in the way until somebody shoots it
		piece.collision_layer = Gore.LAYER | 1
		block(x, d, b.size.x, b.size.z)


# -- walls ------------------------------------------------------------------------------------------------

## A straight wall from a to b (both [x, d]), with openings: [place along it, width, height].
func wall(a: Vector2, b: Vector2, mat: Material, holes := [], other: Material = null) -> void:
	var along := (b - a).normalized()
	var long := a.distance_to(b)
	var from := 0.0
	var trim := plain(Color(0.60, 0.57, 0.50), 0.5)
	holes = holes.duplicate()
	holes.sort()
	for hole: Array in holes + [[long + 1.0, 0.0, 0.0]]:
		var start: float = minf(hole[0] - hole[1] / 2, long)
		if start > from + 0.01:
			_wall_piece(a + along * from, a + along * start, 0.0, tall, mat, other)
		if hole[1] > 0.0:
			_wall_piece(a + along * start, a + along * (start + hole[1]), hole[2], tall, mat, other)
			for side: float in [start + 0.03, start + hole[1] - 0.03]:
				var at := a + along * side
				box(p(at.x, at.y, hole[2] / 2), Vector3(0.06 + absf(along.y) * 0.12, hole[2], 0.06 + absf(along.x) * 0.12), trim)
			var mid: Vector2 = a + along * float(hole[0])
			box(p(mid.x, mid.y, hole[2] - 0.03), Vector3(absf(along.x) * hole[1] + absf(along.y) * 0.18, 0.06, absf(along.y) * hole[1] + absf(along.x) * 0.18), trim)
		from = start + hole[1]


func _wall_piece(a: Vector2, b: Vector2, low: float, high: float, mat: Material, other: Material) -> void:
	var mid := (a + b) / 2
	var flat := (b - a).abs()
	var size := Vector3(flat.x + (WALL if flat.x < 0.01 else 0.0), high - low, flat.y + (WALL if flat.y < 0.01 else 0.0))
	var at := p(mid.x, mid.y, (low + high) / 2)
	wall_box(at, size, mat, other, (p(b.x, b.y) - p(a.x, a.y)).normalized().cross(Vector3.UP))
	if low < 1.0:
		block(mid.x, mid.y, size.x, size.z)
		box(p(mid.x, mid.y, 0.05), Vector3(size.x + (0.02 if flat.x < 0.01 else -0.02), 0.1, size.z + (0.02 if flat.y < 0.01 else -0.02)), plain(Color(0.50, 0.47, 0.42), 0.5))


## With another colour on the right hand side.
func wall_box(at: Vector3, size: Vector3, mat: Material, other: Material, right: Vector3) -> void:
	var all_: Array[MeshInstance3D] = []
	if other:
		var half := size - right.abs() * WALL / 2
		all_ = [box(at - right * WALL / 4, half, mat), box(at + right * WALL / 4, half, other)]
	else:
		all_ = [box(at, size, mat)]
	var body := solid(at, size)
	if _outer:
		return
	var e := {"at": at, "size": size, "mat": mat, "other": other, "right": right, "looks": [], "body": body}
	breakable.append(e)
	for m in all_:
		m.set_meta("wall", e)


## Floor, ceiling, the walls around it and the front with its windows.
## `well`: where the stairs are, [x, d]; `down`: they come up through this floor, `up`: they go on.
func shell(door: int, ground: Material, sides: Material, above: Material, well := Rect2(), down := false, up := false) -> void:
	var mid := p(wide / 2, deep / 2)
	_slab(-0.05, 0.1, ground, well if down else Rect2())
	_slab(-0.5 if not down and position.y < 1.0 else -0.08, 1.0 if position.y < 1.0 else 0.15, null, well if down else Rect2(), 8)
	_slab(tall + 0.06, 0.12, above, well if up else Rect2())
	_slab(tall + 0.075, 0.15, null, well if up else Rect2(), 8)      # not for people: their heads come past its edge on the stairs
	var y := position.y - Town.CURB
	for area in _around(well):
		var a := transform * p(area.position.x, area.position.y - (0.3 if position.y < 1.0 else 0.0))
		var b := transform * p(area.end.x, area.end.y)
		town._walkable(a.x, a.z, b.x, b.z, y)
	var e := WALL / 2
	_outer = true
	wall(Vector2(e, 0.2), Vector2(e, deep), sides)
	wall(Vector2(wide - e, 0.2), Vector2(wide - e, deep), sides)
	wall(Vector2(0, deep - e), Vector2(wide, deep - e), sides)
	_outer = false
	if door >= 0:
		_front(door)
	_probe = ReflectionProbe.new()
	_probe.size = Vector3(wide, tall + 0.1, deep)
	_probe.position = mid + Vector3(0, tall / 2, 0)
	_probe.origin_offset = Vector3(0, 0.1, 0)
	_probe.box_projection = true
	_probe.interior = true
	_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	_probe.ambient_color = Color(1.0, 0.93, 0.84)
	_probe.ambient_color_energy = 0.30
	_probe.blend_distance = 0.4
	_probe.cull_mask = 1
	add_child(_probe)


## A floor or a ceiling. Without a colour it is only solid.
func _slab(y: float, thick: float, mat: Material, hole: Rect2, layer := 1) -> void:
	for area in _around(hole):
		var at := p(area.get_center().x, area.get_center().y, y)
		var size := Vector3(area.size.x, thick, area.size.y)
		if mat:
			box(at, size, mat)
		else:
			solid(at, size, layer)


## All of the floor except a hole at the back.
func _around(hole: Rect2) -> Array[Rect2]:
	if hole.size.x == 0.0:
		return [Rect2(0, 0, wide, deep)]
	return [Rect2(0, 0, hole.position.x, deep), Rect2(hole.end.x, 0, wide - hole.end.x, deep), Rect2(hole.position.x, 0, hole.size.x, hole.position.y)]


func _front(door: int) -> void:
	var frame := plain(paint.darkened(0.25), 0.45)
	var top := 3.2
	for i in int(wide / 3.0) + 1:
		var x := clampf(i * 3.0, 0.14, wide - 0.14)
		box(p(x, 0.12, top / 2), Vector3(0.28, top, 0.34), frame)
		solid(p(x, 0.12, top / 2), Vector3(0.28, top, 0.34))
		block(x, 0.1, 0.28, 0.5)
	box(p(wide / 2, 0.12, top - 0.21), Vector3(wide, 0.42, 0.30), frame)
	solid(p(wide / 2, 0.12, top - 0.21), Vector3(wide, 0.42, 0.30))
	for i in int(wide / 3.0):
		var mid := i * 3.0 + 1.5
		if i == door:
			for s: float in [-1.0, 1.0]:
				box(p(mid + s * 1.14, 0.12, 1.4), Vector3(0.44, 2.8, 0.24), frame)
				solid(p(mid + s * 1.14, 0.12, 1.4), Vector3(0.44, 2.8, 0.24))
				block(mid + s * 1.14, 0.1, 0.44, 0.5)
			box(p(mid, 0.12, 2.22), Vector3(1.9, 0.10, 0.2), frame)
			_pane(Vector2(1.84, 0.46), p(mid, 0.12, 2.5))
			box(p(mid, 0.1, 0.004), Vector3(1.8, 0.02, 0.5), plain(Color(0.65, 0.62, 0.55), 0.3, 0.9))
			swing(mid, 0.12, 1.84, 0.0, true)
			continue
		box(p(mid, 0.12, 0.24), Vector3(2.72, 0.48, 0.26), frame)
		box(p(mid, 0.12, 0.5), Vector3(2.72, 0.05, 0.36), frame)
		solid(p(mid, 0.12, 0.26), Vector3(2.72, 0.52, 0.26))
		block(mid, 0.1, 2.8, 0.5)
		box(p(mid, 0.12, 2.16), Vector3(2.72, 0.06, 0.12), frame)
		box(p(mid, 0.12, 1.32), Vector3(0.05, 1.62, 0.08), frame)
		for s: float in [-1.0, 1.0]:
			_pane(Vector2(1.32, 1.6), p(mid + s * 0.69, 0.12, 1.33))
		_pane(Vector2(2.72, 0.58), p(mid, 0.12, 2.48))


func _pane(size: Vector2, at: Vector3, parent: Node3D = self) -> Pane:
	var pane := Pane.new(size.x, size.y)
	pane.position = at
	parent.add_child(pane)
	panes.append(pane)
	return pane


# -- doors ------------------------------------------------------------------------------------------------

## A door that opens for whoever comes close, away from them. `turn` 0: in a wall along x, PI / 2: along d.
## The wide ones have two leaves.
var door_color := Color(0.42, 0.40, 0.36)

func swing(x: float, d: float, width: float, turn: float, glass := false, flat: Flat = null) -> void:
	var leaves := []
	var locked: AnimatableBody3D
	var stops: Array[PhysicsBody3D] = []        # what is in the way while the door is shut
	var two := width > 1.5
	var w := width / 2 if two else width - 0.1
	var mat := plain(paint.darkened(0.25), 0.45) if glass else plain(door_color, 0.5)
	var brass := plain(Color(0.70, 0.55, 0.28), 0.3, 1.0)
	var at := Node3D.new()
	at.position = p(x, d)
	at.rotation.y = turn
	add_child(at)
	for s: float in ([-1.0, 1.0] if two else [-1.0]):
		var hinge := Node3D.new()
		hinge.position = Vector3(s * (width / 2 if two else w / 2), 0, 0)
		at.add_child(hinge)
		var leaf := Node3D.new()
		leaf.position = Vector3(-s * w / 2, 0, 0)
		hinge.add_child(leaf)
		leaf.set_meta("moves", true)
		var high := 2.14 if glass else 2.02
		if glass:
			for e: float in [-1.0, 1.0]:
				box(Vector3(e * (w / 2 - 0.045), high / 2, 0), Vector3(0.09, high, 0.05), mat, leaf)
			box(Vector3(0, 0.14, 0), Vector3(w - 0.18, 0.26, 0.05), mat, leaf)
			box(Vector3(0, high - 0.06, 0), Vector3(w - 0.18, 0.12, 0.05), mat, leaf)
			stops.append(_pane(Vector2(w - 0.18, high - 0.39), Vector3(0, high / 2 + 0.07, 0), leaf)._body)
		else:
			box(Vector3(0, high / 2, 0), Vector3(w, high, 0.045), mat, leaf)
			for y: float in [0.55, 1.45]:
				for f: float in [-1.0, 1.0]:
					box(Vector3(0, y, f * 0.024), Vector3(w - 0.28, 0.62, 0.012), plain(door_color.darkened(0.14), 0.5), leaf)
			var body := AnimatableBody3D.new()            # only bullets and blood care
			body.collision_layer = 8
			body.sync_to_physics = false
			var shape := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = Vector3(w, high, 0.045)
			shape.shape = b
			shape.position.y = high / 2
			body.add_child(shape)
			leaf.add_child(body)
			if flat:
				body.collision_layer = 8 | Pane.LAYER
				locked = body
				stops.append(body)
		for f: float in [-1.0, 1.0]:
			box(Vector3(s * -(w / 2 - 0.07), 1.02, f * 0.055), Vector3(0.03, 0.30 if glass else 0.03, 0.03), brass, leaf)
			if not glass:
				box(Vector3(s * -(w / 2 - 0.12), 1.02, f * 0.07), Vector3(0.12, 0.022, 0.02), brass, leaf)
		leaves.append([hinge, s])
	doors.append({"node": at, "leaves": leaves, "angle": 0.0, "to": 0.0, "bell": glass, "reach": 1.9 if glass else 1.6, "flat": flat, "body": locked, "stops": stops, "broken": false})
	if flat:
		_lock(doors[-1])


## Kick it twice, or shoot the lock.
func _lock(door: Dictionary) -> void:
	var t := Thing.new(["Kick the door", "Kick it again"], func(kicked: bool) -> void: _kicked(door, kicked))
	t.position = door.node.position + Basis(Vector3.UP, door.node.rotation.y) * Vector3(0.40, 1.02, 0)
	t.breaks = 0.15
	door.thing = t
	add_child(t)


func _kicked(door: Dictionary, first: bool) -> void:
	if door.broken:
		return
	var at: Vector3 = (door.thing as Thing).global_position
	var here: Vector3 = game.player.global_position
	if here.distance_to(at) < 3.0:
		game.player.shake(0.03 if first else 0.045)
	if first:
		Gore.here.sound("sounds/kick.wav", at, 4.0, randf_range(0.92, 1.05))
		var hinge: Node3D = door.leaves[0][0]
		var shiver := create_tween()
		shiver.tween_property(hinge, "rotation:y", 0.035, 0.03)
		shiver.tween_property(hinge, "rotation:y", 0.0, 0.16)
		return
	door.broken = true
	(door.thing as Thing).works = false
	(door.body as AnimatableBody3D).collision_layer = 8
	var flat: Flat = door.flat
	flat.open = true
	var middle := p(flat.area.get_center().x, flat.area.get_center().y)
	door.to = 1.72 if (door.node.transform.affine_inverse() * middle).z < 0.0 else -1.72
	Gore.here.sound("sounds/door_breaks.wav", at, 7.0, randf_range(0.94, 1.06))
	_splinters(door.thing.position)
	game.raided(flat)


func _splinters(at: Vector3) -> void:
	var s := CPUParticles3D.new()
	s.one_shot = true
	s.amount = 34
	s.lifetime = 0.9
	s.explosiveness = 1.0
	s.spread = 85.0
	s.initial_velocity_min = 0.6
	s.initial_velocity_max = 3.6
	s.particle_flag_rotate_y = true
	s.angle_max = 360.0
	s.scale_amount_min = 0.4
	s.scale_amount_max = 1.5
	var bit := BoxMesh.new()
	bit.size = Vector3(0.008, 0.06, 0.012)
	bit.material = plain(Color(0.46, 0.32, 0.18), 0.9)
	s.mesh = bit
	s.position = at
	add_child(s)
	s.emitting = true
	get_tree().create_timer(1.5).timeout.connect(s.queue_free)


func _process(delta: float) -> void:
	if game == null:
		return
	var camera := get_viewport().get_camera_3d()
	var middle := global_transform * p(wide / 2, deep / 2)
	if not is_visible_in_tree():
		return
	var far := camera != null and camera.global_position.distance_to(middle) > 45.0      # doors open there too
	_tick -= delta
	var look := _tick < 0.0
	if look:
		_tick = 0.25 if far else 0.1
		_people.clear()
		var reach := pow(maxf(15.0, Vector2(wide, deep).length() / 2.0 + 2.0), 2.0)
		if game.player.global_position.distance_squared_to(middle) < reach:
			_people.append(game.player)
		for who: Npc in game.everyone():
			if who.body.doll == null and who.global_position.distance_squared_to(middle) < reach:
				_people.append(who)
	for door: Dictionary in doors:
		if look:
			_mind(door)
		if door.angle != door.to:
			var was: float = door.angle
			door.angle = move_toward(lerpf(door.angle, door.to, 1.0 - exp((-16.0 if door.broken else -11.0) * delta)), door.to, delta * 0.15)
			for leaf: Array in door.leaves:
				(leaf[0] as Node3D).rotation.y = leaf[1] * door.angle
			if door.angle == 0.0 and was != 0.0 and not door.broken:
				_in_the_way(door, true)


## An open door holds nobody up.
func _in_the_way(door: Dictionary, yes: bool) -> void:
	for body in door.stops:                    # shot glass is gone
		if is_instance_valid(body):
			body.set_deferred("collision_layer", (body.collision_layer | Pane.LAYER) if yes else (body.collision_layer & ~Pane.LAYER))


## Does anybody want to go through?
func _mind(door: Dictionary) -> void:
	if door.broken:
		return
	var node: Node3D = door.node
	var nearest := INF
	var side := 1.0
	for who in _people:
		if door.flat and (not who is Npc or (who as Npc).home != door.flat):       # only who lives there has a key
			continue
		var at := node.global_transform.affine_inverse() * who.global_position
		if at.length_squared() < nearest:
			nearest = at.length_squared()
			side = 1.0 if at.z > 0.0 else -1.0
	if door.to == 0.0 and nearest < door.reach * door.reach:
		door.to = side * 1.65
		_in_the_way(door, false)
		Gore.here.sound("sounds/door.wav", node.global_position, -9.0, randf_range(0.9, 1.1))
		if door.bell:
			Gore.here.sound("sounds/shop_bell.wav", node.global_position, -14.0)
	elif door.to != 0.0 and nearest > (door.reach + 0.5) * (door.reach + 0.5):
		door.to = 0.0


# -- light ------------------------------------------------------------------------------------------------

## `kind`: "hang" a lamp on a cord, "ball", or "tube" on the ceiling.
func lamp(kind: String, x: float, d: float, group := 0, power := 1.0, color := Color(1.0, 0.84, 0.64), shadow := false) -> void:
	var light := OmniLight3D.new()
	var y := tall - 0.3
	var shine := glow(color, 2.6)
	var face := MeshInstance3D.new()
	if kind == "tube":
		box(p(x, d, tall - 0.03), Vector3(0.30, 0.06, 1.26), plain(Color(0.82, 0.83, 0.82), 0.4))
		var strip := BoxMesh.new()
		strip.size = Vector3(0.22, 0.03, 1.18)
		face.mesh = strip
		face.position = p(x, d, tall - 0.07)
	else:
		var ball := SphereMesh.new()
		ball.radius = 0.045 if kind == "hang" else 0.15
		ball.height = ball.radius * 2.0
		face.mesh = ball
		if kind == "hang":
			put("hanging_industrial_lamp", x, d, 0.0, tall, 0.72)
			face.position = p(x, d, tall - 0.90)
			y = tall - 1.02
		else:
			box(p(x, d, tall - 0.09), Vector3(0.02, 0.18, 0.02), plain(Color(0.6, 0.5, 0.3), 0.3, 1.0))
			face.position = p(x, d, tall - 0.32)
			y = tall - 0.55
	face.material_override = shine
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)
	light.position = p(x, d, y)
	light.light_color = color
	light.light_energy = 1.5 * power
	light.omni_range = 6.5
	light.omni_attenuation = 1.1
	light.light_specular = 0.5
	light.light_volumetric_fog_energy = 0.0
	light.shadow_enabled = shadow
	light.distance_fade_enabled = true
	light.distance_fade_begin = 32.0
	light.distance_fade_length = 8.0
	light.distance_fade_shadow = 14.0
	add_child(light)
	lamps.append({"light": light, "shine": shine, "ok": true, "on": true, "group": group})


func switch(x: float, d: float, yaw: float, group := 0, y := 1.2) -> void:
	var t := Thing.new(["Light on", "Light off"], func(on: bool) -> void:
		Gore.here.sound("sounds/switch.wav", global_transform * p(x, d, y), -6.0)
		for one in lamps:
			if one.group == group:
				one.on = on
				_show_lamp(one))
	t.on = not lamps.any(func(one: Dictionary) -> bool: return one.group == group and not one.on)
	t.position = p(x, d, y)
	t.rotation.y = yaw
	add_child(t)
	box(Vector3.ZERO, Vector3(0.085, 0.085, 0.016), plain(Color(0.88, 0.87, 0.83), 0.4), t)
	box(Vector3(0, 0, 0.012), Vector3(0.03, 0.045, 0.014), plain(Color(0.95, 0.94, 0.90), 0.35), t)


func _show_lamp(one: Dictionary) -> void:
	var lit: bool = one.on and one.ok
	(one.light as Light3D).visible = lit
	(one.shine as StandardMaterial3D).emission_energy_multiplier = 2.6 if lit else 0.0
	var left := lamps.filter(func(l: Dictionary) -> bool: return l.on and l.ok).size()
	_probe.ambient_color_energy = 0.05 + 0.25 * left / maxf(lamps.size(), 1.0)


# -- shots ------------------------------------------------------------------------------------------------

func _shot(from: Vector3, to: Vector3) -> void:
	var inv := global_transform.affine_inverse()
	if not AABB(p(0, deep), Vector3(wide, maxf(3.4, tall + 0.4), deep + 2.0)).intersects_segment(inv * from, inv * to):
		return
	for pane in panes:
		if pane.crossed(from, to):
			pane.hit(from, to)
	for shelf in goods:
		shelf.shot(from, to)
	for piece in loose:
		if _near(piece.global_transform * (piece.get_meta("middle") as Vector3), from, to) < 0.10:
			_wake(piece, (to - from).normalized() * 2.2 + Vector3(0, 0.8, 0))
	for one in lamps:
		if one.ok and _near((one.light as Node3D).global_position + Vector3(0, 0.15, 0), from, to) < 0.2:
			_break_lamp(one)
	for thing in Thing.all:
		if thing.breaks > 0.0 and thing.works and _near(thing.global_position, from, to) < thing.breaks:
			thing.shatter()


static func _near(at: Vector3, from: Vector3, to: Vector3) -> float:
	return Geometry3D.get_closest_point_to_segment(at, from, to).distance_to(at)


func _wake(piece: RigidBody3D, speed: Vector3) -> void:
	piece.freeze = false
	piece.collision_layer = Gore.LAYER
	piece.linear_velocity = speed
	piece.angular_velocity = Vector3(randfn(0, 6), randfn(0, 6), randfn(0, 6))


func _break_lamp(one: Dictionary) -> void:
	one.ok = false
	_show_lamp(one)
	Gore.here.sound("sounds/glass.wav", (one.light as Node3D).global_position, -6.0, 1.6)
	sparks((one.light as Node3D).position)


func sparks(at: Vector3) -> void:
	var s := CPUParticles3D.new()
	s.one_shot = true
	s.amount = 26
	s.lifetime = 0.6
	s.explosiveness = 0.9
	s.spread = 80.0
	s.initial_velocity_min = 1.0
	s.initial_velocity_max = 4.0
	var dot := BoxMesh.new()
	dot.size = Vector3(0.006, 0.02, 0.006)
	dot.material = glow(Color(1.0, 0.75, 0.35), 5.0)
	s.mesh = dot
	s.position = at
	add_child(s)
	s.emitting = true
	get_tree().create_timer(1.2).timeout.connect(s.queue_free)


func _blast(at: Vector3) -> void:
	Breach.open(self, at)
	for pane in panes:
		if pane.global_position.distance_to(at) < 9.0:
			pane.burst(pane.global_position - at)
	for shelf in goods:
		shelf.blast(at)
	for piece in loose:
		var away := piece.global_position - at
		if away.length() < 5.0:
			_wake(piece, (away.normalized() + Vector3(0, 0.4, 0)) * (7.0 - away.length()))
	for one in lamps:
		if one.ok and (one.light as Node3D).global_position.distance_to(at) < 5.0:
			_break_lamp(one)
	for thing in Thing.all:
		if thing.breaks > 0.0 and thing.global_position.distance_to(at) < 4.0:
			thing.shatter()
