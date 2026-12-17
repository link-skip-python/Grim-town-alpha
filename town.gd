class_name Town
extends Node3D
## Builds the square from Easy3D's props: plaza, road, crosswalks, apartment fronts and the
## navigation mesh people walk on.

const PLAZA := 18.0          # half size of the plaza
const ROAD := 25.0           # outer edge of the road
const WALL := 33.0           # building fronts
const CURB := 0.12           # pavement height above the road
const STOREY := 3.2
const CROSSINGS := [-9.0, 9.0]
const CROSSING_HALF := 1.7
const TINTS := [Color(1.3, 1.3, 1.3), Color(1.7, 2.6, 2.6), Color(0.8, 1.0, 1.2), Color(1.7, 2.7, 3.1), Color(1.2, 1.9, 2.4)]
const SHOPS := ["BAKERY", "ELM HOUSE", "CAFÉ LUNA", "ROSE COURT", "GROCERY", "KING'S HOUSE", "RECORDS", "MAPLE HOUSE", "MILL FLATS", "PHARMACY", "TOYS", "APARTMENTS", "HILL HOUSE", "PARK FLATS", "LION HOUSE", "ASH COURT"]
const AWNINGS := [Color(0.55, 0.12, 0.12), Color(0.1, 0.3, 0.22), Color(0.13, 0.2, 0.38), Color(0.7, 0.5, 0.16)]

## What the map picker shows: name -> [title, what it is].
const MAPS := {
	"town": ["Town square", "Shops, a park and houses full of people"],
	"night": ["Night street", "The same town after dark, with rain and neon"],
	"hospital": ["Abandoned hospital", "Dark hallways, operating rooms and a morgue"],
	"subway": ["Subway station", "Two tracks, one platform, and a train to hide in"],
	"mall": ["Shopping mall", "Glass fronts, a fountain and a lot of shoppers"],
	"factory": ["Old factory", "Presses, conveyor belts and barrels that blow up"],
}
static var place: Town           # the map that is played on
static var kind := "town"        # which one that is

var inside := false              # a map without a sky
var crowd := 40                  # how many people are there

var _rooms := {2: Cafe, 4: Grocery, 9: Pharmacy}     # the buildings you can walk into; most others are houses
var _closed := [0, 6, 10]
var flats: Array[Flat] = []
var spots: Array[Dictionary] = []      # things to do for people who are out, like those in a flat

static var lawns: Array[Rect2] = []
static var wet: Array[ShaderMaterial] = []      # what blood can lie on

var _nav := NavigationMeshSourceGeometryData3D.new()
var _region: NavigationRegion3D
var _rng := RandomNumberGenerator.new()
var _kit: Array[Dictionary] = []
var _tinted := {}
var _leaves := {}            # the models' leaf materials -> ours, that move in the wind
var _tuft: ArrayMesh
var _batches := {}           # [mesh, tint] -> transforms: the fronts are drawn as multimeshes


static func make(which: String) -> Town:
	kind = which if MAPS.has(which) else "town"
	place = Town.new() if kind == "town" else load("res://maps/%s.gd" % kind).new()
	return place


## Things of the last map are forgotten.
func _begin() -> void:
	place = self
	_rng.seed = 7
	lawns.clear()
	wet.clear()
	Room.all.clear()
	spots.clear()
	Memorial.all.clear()
	Apartments.houses.clear()
	Thing.all.clear()
	Stash.all.clear()


## How high the floor is inside, for maps that are one building.
func floor_at(_p: Vector3) -> float:
	return 0.0


## Where player number `seat` starts.
func start(seat: int) -> Vector3:
	return Vector3(seat * 1.6 - 2.4, CURB, 12)


## Once everything is there: the blood that was there before you.
func stains() -> void:
	pass


func build() -> void:
	_begin()
	_ground()
	await _buildings()
	_furniture()
	await get_tree().process_frame
	progress = 0.5
	_bake()


static func storey(y: float) -> int:
	return 0 if y < 2.0 else clampi(floori((y + 0.2) / STOREY), 0, Blood.STOREYS - 1)


## Height of the ground under a point: the road is a curb lower than the pavement, and houses have floors and stairs.
static func height_at(p: Vector3) -> float:
	if place and place.inside:
		return CURB + place.floor_at(p)
	var r := maxf(absf(p.x), absf(p.z))
	if r > WALL:
		for house in Apartments.houses:
			var at := house.back * p
			if at.x > 0.0 and at.x < house.wide and at.z < 0.0 and at.z > -house.deep:
				return CURB + house.level(at)
		return CURB
	return 0.0 if r > PLAZA and r < ROAD else CURB


## What somebody there stands on: "road", "grass" or "stone".
static func ground_at(p: Vector3) -> String:
	if place and place.inside:
		return "stone"
	if height_at(p) == 0.0:
		return "road"
	for area: Rect2 in lawns:
		if area.has_point(Vector2(p.x, p.z)):
			return "grass"
	return "stone"


## Something to do here, with that animation; `seat`: how high they sit. `say`: what they talk about then.
func spot(at: Vector3, yaw: float, move: String, seat := 0.0, say := "", long := false) -> void:
	spots.append({"at": at, "yaw": yaw + PI, "move": move, "seat": seat, "taken": null, "stand": null, "say": say, "long": long})


## One nearby that nobody uses, or nothing.
func free_spot(who: Npc, last: Dictionary) -> Dictionary:
	var left := spots.filter(func(s: Dictionary) -> bool: return s != last and s.at.distance_to(who.global_position) < 34.0 and (s.taken == null or s.taken == who or s.taken._spot != s or s.taken.state >= Npc.State.FLEE))
	if left.is_empty():
		return {}
	var best: Dictionary = left.pick_random()
	best.taken = who
	return best


## The navigation server takes a few frames to pick up the new mesh.
func ready_to_walk() -> bool:
	if inside:
		return NavigationServer3D.region_get_random_point(_region.get_rid(), 1, true) != Vector3.ZERO
	var corner := Vector3(WALL - 4, 0, WALL - 1.5)
	var found := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, corner)
	return found.distance_to(corner) < 2.0


func random_place() -> Vector3:
	for i in 20:
		var p := NavigationServer3D.region_get_random_point(_region.get_rid(), 1, true)
		if p.y < 1.0 and height_at(p) > 0 and not flats.any(func(f: Flat) -> bool: return f.has(p)):
			return p
	return Vector3(start(0).x, 0, start(0).z) if inside else Vector3(0, 0, 5)


static var _models := {}           # file -> PackedScene: reading one from the disk again and again takes long
var _floors := {}
var progress := 0.0             # how much of everything is there, from 0 to 1


static func model(file: String) -> Node3D:
	if not _models.has(file):
		_models[file] = load("res://props/%s.glb" % file)
	return _models[file].instantiate()


# -- helpers -----------------------------------------------------------------------------------

func _material(file: String, texture_size: float, tint := Color.WHITE) -> StandardMaterial3D:
	var scene: Node = load("res://textures/%s.glb" % file).instantiate()
	var mesh: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var mat: StandardMaterial3D = mesh.mesh.surface_get_material(0).duplicate()
	scene.free()
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE / texture_size
	mat.uv1_offset = Vector3.ZERO
	mat.albedo_color = tint
	return mat


## Ground with depth, see look/ground.gdshader.
func _floor(file: String, texture_size: float, tint: Vector3, depth: float, puddles: float) -> ShaderMaterial:
	var key := [file, texture_size, tint, depth, puddles]
	if _floors.has(key):
		return _floors[key]
	var mat := ShaderMaterial.new()
	_floors[key] = mat
	mat.shader = preload("res://look/ground.gdshader")
	mat.set_shader_parameter("colour", load("res://textures/%s_0.png" % file))
	mat.set_shader_parameter("map", load("res://textures/%s_map.png" % file))
	mat.set_shader_parameter("bumps", load("res://textures/%s_2.webp" % file))
	mat.set_shader_parameter("size", texture_size)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("depth", depth)
	mat.set_shader_parameter("puddles", puddles)
	wet.append(mat)
	return mat


## A patch of grass, only there while you are near.
func _blades(at: Vector3, wide: float, round_ := 0.0) -> void:
	if not _tuft:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 6:
			var a := _rng.randf() * TAU
			var across := Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.0016, 0.0028)
			var lean := Vector3(-sin(a), 0, cos(a)) * _rng.randf_range(-0.03, 0.03) + across * _rng.randf_range(-4, 4)
			var foot := Vector3(_rng.randf_range(-0.04, 0.04), -0.005, _rng.randf_range(-0.04, 0.04))
			var tall := _rng.randf_range(0.035, 0.07)
			var mid := foot + lean * 0.35 + Vector3.UP * tall * 0.6
			var tip := foot + lean + Vector3.UP * tall
			var out := across.cross(Vector3.UP).normalized()
			for corner: Array in [[foot - across, 0.0], [foot + across, 0.0], [mid + across * 0.8, 0.6], [foot - across, 0.0], [mid + across * 0.8, 0.6], [mid - across * 0.8, 0.6], [mid - across * 0.8, 0.6], [mid + across * 0.8, 0.6], [tip, 1.0]]:
				tool.set_uv(Vector2(0.5, corner[1]))
				tool.set_normal(out)
				tool.add_vertex(corner[0])
		_tuft = tool.commit()
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://look/grass.gdshader")
		_tuft.surface_set_material(0, mat)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _tuft
	many.instance_count = int(wide * wide * 230.0)
	for i in many.instance_count:
		var p := Vector3(_rng.randf_range(-0.5, 0.5) * wide, 0, _rng.randf_range(-0.5, 0.5) * wide)
		if round_ > 0.0 and p.length() > round_:
			p = p.normalized() * round_ * sqrt(_rng.randf())
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.3)), p))
	var m := MultiMeshInstance3D.new()
	m.multimesh = many
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 20.0
	m.add_to_group("near_only")
	add_child(m)


## Leaves that come down from a tree now and then.
func _falling(at: Vector3, box: Vector3, count: int) -> void:
	var p := GPUParticles3D.new()
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	move.emission_box_extents = box
	move.gravity = Vector3(0.12, -0.16, 0.08)
	move.initial_velocity_min = 0.0
	move.initial_velocity_max = 0.3
	move.damping_min = 0.02
	move.damping_max = 0.05
	move.turbulence_enabled = true
	move.turbulence_noise_strength = 0.7
	move.turbulence_noise_scale = 2.0
	move.scale_min = 0.7
	move.scale_max = 1.3
	move.angle_min = 0.0
	move.angle_max = 360.0
	p.process_material = move
	p.amount = count
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.local_coords = false
	var quad := QuadMesh.new()
	quad.size = Vector2(0.045, 0.075)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://look/falling.gdshader")
	quad.material = mat
	p.draw_pass_1 = quad
	p.position = at
	p.visibility_aabb = AABB(-box - Vector3(3, 7, 3), box * 2.0 + Vector3(6, 9, 6))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)


## One colour, but blood shows on it. The colour is in light, not as you see it.
func _bare(colour: Vector3, rough: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://look/plain.gdshader")
	mat.set_shader_parameter("colour", colour)
	mat.set_shader_parameter("rough_", rough)
	wet.append(mat)
	return mat


func _plain(color: Color, roughness := 0.8) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat


func _box(center: Vector3, size: Vector3, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	m.mesh = box
	m.material_override = mat
	m.position = center
	parent.add_child(m)
	return m


## What stands behind this is not drawn. A little smaller than the wall itself.
func _hide_behind(center: Vector3, size: Vector3, parent: Node3D = self) -> void:
	var node := OccluderInstance3D.new()
	var box := BoxOccluder3D.new()
	box.size = size
	node.occluder = box
	node.position = center
	parent.add_child(node)


## The ground only matters to bullets: walking uses height_at().
func _bullet_stop(center: Vector3, size: Vector3) -> void:
	_solid(center, size, 0.0, 8)


func _solid(center: Vector3, size: Vector3, yaw := 0.0, layer := 1) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.collision_layer = layer
	body.add_child(shape)
	body.position = center
	body.rotation.y = yaw
	add_child(body)


## Keeps townspeople out of a rectangle.
func _block(center: Vector3, size: Vector2, yaw := 0.0) -> void:
	var base := floorf(center.y / STOREY + 0.1) * STOREY
	var pts := PackedVector3Array()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		pts.append(Vector3(center.x, 0, center.z) + Vector3(c.x * size.x / 2, 0, c.y * size.y / 2).rotated(Vector3.UP, yaw))
	_nav.add_projected_obstruction(pts, base - 0.5, 2.0, false)


func _walkable(xa: float, za: float, xb: float, zb: float, y := 0.0) -> void:
	var x0 := minf(xa, xb)
	var x1 := maxf(xa, xb)
	var z0 := minf(za, zb)
	var z1 := maxf(za, zb)
	_nav.add_faces(PackedVector3Array([Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1),
		Vector3(x0, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]), Transform3D.IDENTITY)


## The nearest place to walk on that is on this side of the walls.
func free_near(at: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	var space := get_world_3d().direct_space_state
	for reach: float in [0.0, 0.3, 0.5, 0.7, 0.9, 1.15, 1.4, 1.8]:
		for k in (1 if reach == 0.0 else 14):
			var want := at + Vector3(sin(k * TAU / 14), 0, cos(k * TAU / 14)) * reach
			var found := NavigationServer3D.map_get_closest_point(map, want)
			if Vector2(found.x - want.x, found.z - want.z).length() > 0.12 or absf(found.y - at.y) > 1.0:
				continue
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.3, 0), Vector3(found.x, at.y + 1.3, found.z), Ragdoll.WORLD)
			if reach == 0.0 or space.intersect_ray(ray).is_empty():
				return Vector3(found.x, at.y, found.z)
	return at


func _prop(file: String, at: Vector3, yaw := 0.0, size := 1.0, keep := Callable()) -> void:
	var p := model(file)
	if keep.is_valid():
		for m: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
			if not keep.call(_bounds(m, p)):
				m.free()
	var holder := Node3D.new()
	holder.add_child(p)
	_brighten_leaves(p)
	holder.position = at
	holder.rotation.y = yaw
	holder.scale = Vector3.ONE * size
	add_child(holder)


## The scanned leaves are very dark and let no light through.
func _brighten_leaves(p: Node3D) -> void:
	for m: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s) as StandardMaterial3D
			if mat.resource_name.ends_with("leaves"):
				if not _leaves.has(mat):
					var new := ShaderMaterial.new()
					new.shader = preload("res://look/leaves.gdshader")
					new.set_shader_parameter("colour", mat.albedo_texture)
					new.set_shader_parameter("bumps", mat.normal_texture)
					new.set_shader_parameter("scale", mat.uv1_scale)
					new.set_shader_parameter("offset", mat.uv1_offset)
					new.set_shader_parameter("tint", Vector3(3.4, 3.5, 2.6))
					_leaves[mat] = new
				m.set_surface_override_material(s, _leaves[mat])


func _xform(node: Node3D, root: Node) -> Transform3D:
	var xf := node.transform
	var n := node.get_parent()
	while n != root and n != null:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


func _bounds(m: MeshInstance3D, root: Node) -> AABB:
	return _xform(m, root) * m.get_aabb()


# -- ground ------------------------------------------------------------------------------------

func _ground() -> void:
	var asphalt := _floor("asphalt_02", 3.0, Vector3(0.8, 0.8, 0.82), 0.006, 0.75)
	var paving := _floor("patterned_paving", 2.4, Vector3(3.0, 2.75, 2.5), 0.016, 0.35)
	var pavers := _floor("concrete_pavers", 2.2, Vector3(2.0, 1.9, 1.8), 0.020, 0.45)
	var grass := _floor("grass", 2.0, Vector3(0.95, 0.62, 0.9), 0.0, 0.0)
	grass.set_shader_parameter("specular", 0.1)
	var curb := _bare(Vector3(0.32, 0.31, 0.27), 0.8)
	var paint := _bare(Vector3(0.69, 0.69, 0.64), 0.7)

	_box(Vector3(0, -0.1, 0), Vector3(WALL * 2 + 4, 0.2, WALL * 2 + 4), asphalt)
	_bullet_stop(Vector3(0, -0.5, 0), Vector3(WALL * 2, 1, WALL * 2))
	_bullet_stop(Vector3(0, CURB / 2, 0), Vector3(PLAZA * 2, CURB, PLAZA * 2))
	_box(Vector3(0, CURB / 2, 0), Vector3(PLAZA * 2, CURB, PLAZA * 2), paving)
	_walkable(-PLAZA, -PLAZA, PLAZA, PLAZA)
	var mid := (ROAD + WALL) / 2
	var depth := WALL - ROAD
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0, CURB / 2, s * mid), Vector3(WALL * 2, CURB, depth), pavers)
		_box(Vector3(s * mid, CURB / 2, 0), Vector3(depth, CURB, ROAD * 2), pavers)
		_bullet_stop(Vector3(0, CURB / 2, s * mid), Vector3(WALL * 2, CURB, depth))
		_bullet_stop(Vector3(s * mid, CURB / 2, 0), Vector3(depth, CURB, ROAD * 2))
		_walkable(-WALL, s * ROAD, WALL, s * WALL)
		_walkable(s * ROAD, -ROAD, s * WALL, ROAD)
		for edge: float in [PLAZA - 0.1, ROAD + 0.1]:
			_box(Vector3(0, CURB / 2 + 0.005, s * edge), Vector3(edge * 2 + 0.2, CURB + 0.01, 0.2), curb)
			_box(Vector3(s * edge, CURB / 2 + 0.006, 0), Vector3(0.2, CURB + 0.01, edge * 2 + 0.2), curb)
		for c: float in CROSSINGS:
			_walkable(c - CROSSING_HALF, s * PLAZA, c + CROSSING_HALF, s * ROAD)
			_walkable(s * PLAZA, c - CROSSING_HALF, s * ROAD, c + CROSSING_HALF)
			for i in 6:
				var o := PLAZA + 0.75 + i * 1.1
				_box(Vector3(c, 0.004, s * o), Vector3(CROSSING_HALF * 2, 0.01, 0.55), paint)
				_box(Vector3(s * o, 0.004, c), Vector3(0.55, 0.01, CROSSING_HALF * 2), paint)
		var road_mid := s * (PLAZA + ROAD) / 2
		for i in range(-9, 10):      # the road's centre line
			if absf(absf(i * 2.2) - 9.0) > 2.6:
				_box(Vector3(i * 2.2, 0.003, road_mid), Vector3(1.1, 0.008, 0.12), paint)
				_box(Vector3(road_mid, 0.003, i * 2.2), Vector3(0.12, 0.008, 1.1), paint)

	# four lawns with trees, and the old tree in the middle
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var c := Vector3(x * 10.5, 0, z * 10.5)
			_box(c + Vector3(0, 0.09, 0), Vector3(9.3, 0.18, 9.3), curb)
			_box(c + Vector3(0, 0.1, 0), Vector3(9.0, 0.2, 9.0), grass)
			lawns.append(Rect2(c.x - 4.5, c.z - 4.5, 9, 9))
			for gx in 3:
				for gz in 3:
					_blades(c + Vector3(gx * 3.0 - 3.0, 0.2, gz * 3.0 - 3.0), 3.0)
			_block(c, Vector2(9.3, 9.3))
			_prop("tree_small_02", c + Vector3(x * 1.8, 0.18, z * 1.6), _rng.randf() * TAU, _rng.randf_range(1.45, 1.7))
			_prop("tree_small_02", c + Vector3(-x * 2.2, 0.18, -z * 1.9), _rng.randf() * TAU, _rng.randf_range(1.15, 1.35))
			_falling(c + Vector3(x * 0.2, 4.0, z * 0.2), Vector3(3.6, 1.0, 3.6), 6)
			_solid(c + Vector3(x * 1.8, 1.2, z * 1.6), Vector3(0.5, 2.4, 0.5))
			_solid(c + Vector3(-x * 2.2, 1.2, -z * 1.9), Vector3(0.4, 2.4, 0.4))
	_ring(2.5, 0.55, curb)
	_ring(2.2, 0.57, grass)
	_solid(Vector3(0, 0.4, 0), Vector3(4.2, 0.8, 4.2))
	_block(Vector3.ZERO, Vector2(4.6, 4.6))
	_blades(Vector3(0, 0.63, 0), 4.2, 2.1)
	_prop("island_tree_01", Vector3(0, 0.55, 0), 0.6, 1.45)
	_falling(Vector3(0, 5.5, 0), Vector3(3.5, 1.5, 3.5), 10)


func _ring(radius: float, height: float, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = height
	disc.radial_segments = 48
	m.mesh = disc
	m.material_override = mat
	m.position.y = height / 2 + CURB / 2
	add_child(m)


# -- buildings ---------------------------------------------------------------------------------

## One 3 m panel of the modular apartment kit: every piece inside that cell of the kit's layout.
func _cell(x: float, y: float, height := 3.0) -> Array:
	return _kit.filter(func(k: Dictionary) -> bool:
		var box: AABB = k.box
		var c := box.get_center()
		return c.x > x and c.x < x + 3 and c.z > -0.5 and c.z < 0.3 and box.size.x < 3.2 \
			and box.position.y > y - 0.1 and box.end.y < y + height + 0.1)


func _panel(parent: Node3D, cell: Array, from: Vector3, to: Vector3, tint: Color) -> void:
	for k: Dictionary in cell:
		var key := [parent, k.mesh, tint if k.box.size.x > 2.9 else Color.WHITE]
		if not _batches.has(key):
			_batches[key] = []
		_batches[key].append(Transform3D(Basis.IDENTITY, to - from) * (k.xform as Transform3D))


func _draw_batches() -> void:
	for key: Array in _batches:
		var mesh: Mesh = key[1]
		if key[2] != Color.WHITE:
			mesh = mesh.duplicate()
			for s in mesh.get_surface_count():
				mesh.surface_set_material(s, _tint(mesh.surface_get_material(s), key[2]))
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = _batches[key].size()
		for i in many.instance_count:
			many.set_instance_transform(i, _batches[key][i])
		var m := MultiMeshInstance3D.new()
		m.multimesh = many
		key[0].add_child(m)


func _tint(mat: Material, tint: Color) -> Material:
	var key := [mat, tint]
	if not _tinted.has(key):
		var copy: BaseMaterial3D = mat.duplicate()
		copy.albedo_color = tint
		_tinted[key] = copy
	return _tinted[key]


func _buildings() -> void:
	var kit: Node = load("res://props/modular_urban_apartments_facade.glb").instantiate()
	for m: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
		_kit.append({"mesh": m.mesh, "xform": _xform(m, kit), "box": _bounds(m, kit)})
	kit.free()
	var dark := _plain(Color(0.035, 0.04, 0.05), 0.9)
	var number := 0
	for side in 4:
		var row := Node3D.new()      # local +Z faces the square
		row.rotation.y = side * PI / 2
		row.position = Vector3(0, 0, -WALL).rotated(Vector3.UP, row.rotation.y)
		add_child(row)
		var column := 0
		for width: int in [[5, 6, 5, 6], [6, 5, 6, 5], [5, 5, 6, 6], [6, 6, 5, 5]][side]:
			var floors: int = [2, 3, 2, 4, 3][(number * 2 + side) % 5]
			_building(row, -WALL + column * 3, width, floors, TINTS[number % TINTS.size()],
				SHOPS[number % SHOPS.size()], AWNINGS[number % AWNINGS.size()], dark, _rooms.get(number, null if number in _closed else Apartments), number)
			column += width
			number += 1
			progress = 0.5 * number / 16.0
			await get_tree().process_frame
	_draw_batches()


func _building(row: Node3D, x0: float, width: int, floors: int, tint: Color, shop: String, awning: Color, dark: Material, inside: GDScript, number: int) -> void:
	var door := width / 2
	var style: float = [8.0, 12.0, 16.0][_rng.randi() % 3]
	var strip := _cell(-3, 3.4, 0.2)
	var cornice := _cell(-3, 4.0, 0.75)
	var top := CURB + 3.2 + floors * 3.2
	var cloth := _plain(awning, 0.95)
	for i in width:
		var x := x0 + i * 3
		# street level: the double door, and shop windows either side (the kit's widest windows)
		var part := Vector3(8, 0, 0) if i == door else Vector3(16, 4, 0)
		if not inside:
			_panel(row, _cell(part.x, part.y), part, Vector3(x, CURB, 0), tint)
		for f in floors:
			var y := CURB + 3.2 + f * 3.2
			var col: float = 12.0 if i == door else style
			var src := 4.0 if f % 2 == 0 else 8.0
			var cell := _cell(col, src)
			if inside == Apartments:              # these get real glass
				cell = cell.filter(func(k: Dictionary) -> bool: return k.box.position.z < -0.2 or k.box.size.z < 0.02)
			_panel(row, cell, Vector3(col, src, 0), Vector3(x, y, 0), tint)
			_panel(row, strip, Vector3(-3, 3.4, 0), Vector3(x, y - 0.2, 0), Color.WHITE)
		_panel(row, strip, Vector3(-3, 3.4, 0), Vector3(x, top - 0.2, 0), Color.WHITE)
		_panel(row, cornice, Vector3(-3, 4, 0), Vector3(x, top, 0), Color.WHITE)
		if i != door:
			var a := _box(Vector3(x + 1.5, CURB + 2.72, 0.5), Vector3(2.3, 0.05, 1.15), cloth, row)
			a.rotation.x = 0.42
			_box(Vector3(x + 1.5, CURB + 2.39, 1.02), Vector3(2.3, 0.2, 0.04), cloth, row)
	var w := width * 3.0
	var low := CURB + 3.2 if inside else 0.0
	if inside == Apartments:
		low = top
	else:
		_box(Vector3(x0 + w / 2, (low + top + 0.6) / 2, -2.4), Vector3(w - 0.02, top + 0.6 - low, 4.0), dark, row)
		_hide_behind(Vector3(x0 + w / 2, (low + top) / 2, -2.4), Vector3(w, top - low, 3.8), row)
	_solid(row.transform * Vector3(x0 + w / 2, (low + 16.4) / 2, -1), Vector3(w, 16.4 - low, 2), row.rotation.y)
	if inside:
		var room: Room = inside.new()
		room.town = self
		room.wide = w
		room.paint = awning
		room.transform = row.transform * Transform3D(Basis.IDENTITY, Vector3(x0, CURB, 0))
		add_child(room)
		Room.all.append(room)
		if room is Apartments:
			room.number = number + 1
			room.floors = floors
			room.glass = {8.0: Vector2(0.69, 2.32), 12.0: Vector2(1.18, 1.82), 16.0: Vector2(0.43, 2.57)}[style]
		room.build()
		room.merge()
		if room is Apartments:
			room.raise()
			flats.append_array(room.flats)
	var sign_x := x0 + door * 3 + 1.5
	_box(Vector3(sign_x, CURB + 3.1, 0.1), Vector3(2.7, 0.5, 0.12), cloth, row)
	var text := Label3D.new()
	text.text = shop
	text.font_size = 96
	text.outline_size = 0
	text.pixel_size = 0.003
	text.modulate = Color(0.95, 0.9, 0.78)
	text.shaded = true
	text.position = Vector3(sign_x, CURB + 3.1, 0.17)
	row.add_child(text)


# -- street furniture ----------------------------------------------------------------------------

func _furniture() -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_bench(Vector3(x * 5.4, CURB, z * 8.2), -x * PI / 2)
			_bench(Vector3(x * 5.4, CURB, z * 12.4), -x * PI / 2)
			_lamp(Vector3(x * 5.2, CURB, z * 5.2))
			_lamp(Vector3(x * 17.0, CURB, z * 17.0))
			_lamp(Vector3(x * 15.0, CURB, z * 25.8))
			_lamp(Vector3(x * 25.8, CURB, z * 15.0))
			_planter(Vector3(x * 3.6, CURB, z * 32.2), 0.0)
			_planter(Vector3(x * 32.2, CURB, z * 20.0), PI / 2)
			_bin(Vector3(x * 31.4, CURB, z * 32.35), 0.0 if z < 0.0 else PI)
			_single("wooden_picnic_table", Vector3(x * 29.2, CURB, z * 28.6), 0.0, Vector2(2.3, 3.0))
		spot(Vector3(x * 16.0, CURB, x * 18.3), x * 0.7, "moves/phone", 0.0, "phone")
		spot(Vector3(x * 18.6, CURB, -x * 16.2), x * 2.0, "moves/phone_b", 0.0, "phone")
		spot(Vector3(x * 6.4, CURB, x * 5.6), x * 1.2, "moves/drink")
		spot(Vector3(-x * 6.6, CURB, x * 6.0), x * -2.2, "moves/eat")
		spot(Vector3(x * 14.0, CURB, x * 27.2), 0.4, "moves/wait")
		spot(Vector3(x * 27.4, CURB, x * 12.8), 1.9, "moves/phone", 0.0, "phone")
		_lamp(Vector3(x * 25.8, CURB, 0))
		_lamp(Vector3(0, CURB, x * 25.8))
		# these files hold two variants side by side: keep the left one and centre it
		var left := func(b: AABB) -> bool: return b.get_center().x < -0.15
		_single("fire_hydrant", Vector3(x * 26.0, CURB, x * 6.5), x * PI / 2, Vector2(0.4, 0.4), left, Vector3(0.31, 0, 0))
		_single("metal_trash_can", Vector3(x * 5.3, CURB, x * 10.3), 0.0, Vector2(0.7, 0.6), left, Vector3(0.55, 0, 0))
		_single("utility_box_01", Vector3(x * 32.5, CURB, -x * 12.0), -x * PI / 2, Vector2(0.6, 0.5))
		_prop("covered_car", Vector3(x * 24.0, 0, x * 18.0))
		_solid(Vector3(x * 24.0, 0.7, x * 18.0), Vector3(1.8, 1.4, 4.4))


func _single(file: String, at: Vector3, yaw: float, size: Vector2, keep := Callable(), offset := Vector3.ZERO) -> void:
	_prop(file, at + offset.rotated(Vector3.UP, yaw), yaw, 1.0, keep)
	_solid(at + Vector3(0, 0.5, 0), Vector3(size.x, 1.0, size.y), yaw)
	_block(at, size, yaw)


func _bench(at: Vector3, yaw: float) -> void:
	# the seating kit holds parts for several benches: keep the assembled one
	_single("modular_street_seating", at, yaw, Vector2(2.4, 0.7),
		func(b: AABB) -> bool: return b.end.x < 0.12, Vector3(1.15, 0, 0))
	for s: float in [-0.65, 0.65]:
		spot(at + Vector3(s, 0, 0.02).rotated(Vector3.UP, yaw), yaw, "moves/sit" if s < 0.0 else "moves/sit_b", 0.45, "rest")


## A steel container for rubbish, with room for more.
func _bin(at: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	add_child(n)
	var steel := _plain(Color(0.055, 0.13, 0.085), 0.55)
	steel.metallic = 0.3
	var dark := _plain(Color(0.03, 0.032, 0.035), 0.6)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(s * 0.83, 0.62, 0), Vector3(0.05, 1.0, 0.92), steel, n)
		_box(Vector3(0, 0.62, s * 0.46), Vector3(1.66, 1.0, 0.05), steel, n)
		_box(Vector3(0, 1.08, s * 0.49), Vector3(1.74, 0.08, 0.08), steel, n)
		_box(Vector3(s * 0.88, 0.78, 0), Vector3(0.10, 0.14, 0.5), steel, n)
		for k: float in [-1.0, 1.0]:
			_box(Vector3(s * 0.7, 0.07, k * 0.34), Vector3(0.06, 0.14, 0.14), dark, n)
		for k in 4:
			_box(Vector3(-0.6 + k * 0.4, 0.60, s * 0.49), Vector3(0.05, 0.9, 0.03), steel, n)
		var lid := _box(Vector3(s * 0.42, 1.16, -0.02), Vector3(0.82, 0.05, 1.0), dark, n)
		lid.rotation.x = 0.07
	_box(Vector3(0, 0.16, 0), Vector3(1.66, 0.06, 0.92), steel, n)
	_solid(at + Vector3(0, 0.58, 0), Vector3(1.8, 1.16, 1.0), yaw)
	_block(at, Vector2(1.9, 1.1), yaw)
	Stash.put(at + Vector3(0, 0.9, 0), "bin")


func _lamp(at: Vector3) -> void:
	_single("street_lamp_01", at, 0.0, Vector2(0.35, 0.35))


func _planter(at: Vector3, yaw: float) -> void:
	_single("planter_box_01", at, yaw, Vector2(0.95, 0.45))
	_prop("potted_plant_02", at + Vector3(0, 0.12, 0), yaw + 1.0, 0.8, func(b: AABB) -> bool: return b.end.y > 0.6)


# -- navigation --------------------------------------------------------------------------------

func _bake() -> void:
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.1           # finer than the walls are thick
	mesh.cell_height = 0.2
	mesh.agent_radius = 0.4
	mesh.agent_height = 1.8
	mesh.agent_max_climb = 0.2
	mesh.region_min_size = 8
	mesh.edge_max_error = 1.0
	NavigationServer3D.bake_from_source_geometry_data(mesh, _nav)
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, 0.1)
	NavigationServer3D.map_set_cell_height(map, 0.2)
	_region = NavigationRegion3D.new()
	_region.navigation_mesh = mesh
	add_child(_region)
