class_name Blood
extends Node3D
## Blood on the ground and on walls: a thin layer of liquid that the graphics card lets flow
## (blood_flow.glsl). The world is covered with patches, made where blood lands. Patches of the
## ground are drawn by the ground itself (look/ground.gdshader), all others by a film in front.

enum Kind { DROP, SOURCE, SMEAR, SHOE, HAND, MIST, WASH }

const N := 512                  # cells along one side of a patch
const LAYERS := 64
const GROUND := 2.0             # size of a patch, m
const WALL := 1.6
const STOREYS := 5               # floors above each other, each with its own square of the map
const SMALL := 0.7              # on a bench, a lamp post...
const MASK := 25
const MAX_MARKS := 260          # in one step
const STEP := 1.0 / 60.0

static var here: Blood

## A patch. `key` is empty for a small one that has no neighbours.
class Patch:
	var layer := 0
	var key := []
	var size := GROUND
	var ground := false
	var place := Transform3D()         # corner; x and z run along the surface, y is the normal
	var down := Vector2.ZERO
	var awake := 0.0                   # until when it has to be worked out
	var used := 0.0
	var base := Vector2i.ZERO
	var soak := 0.0
	var node: MeshInstance3D
	var mask: PackedFloat32Array
	var fresh := true
	var dirt := PackedFloat32Array()   # roughly how bloody, in 8 by 8 squares
	var open := -1                     # can rain get there? -1: nobody looked yet

var now := 10.0
var _rd: RenderingDevice
var _patches := {}                     # key -> Patch
var _small: Array[Patch] = []
var _free: Array[int] = []
var _marks: Array = []                 # waiting for the graphics card
var _sources: Array = []               # puddles that still grow: [at, mm per second, until, size]
var raining := 0.0                     # 0 to 1
var _rained := 0.0
var _rain_next := 0
var _time := 0.0
var _read_at := 0.0
var _reading := false
var _deep := PackedFloat32Array()      # how deep it is, in squares of 1/32 of a patch
var _map: Image
var _map_texture: ImageTexture
var _tiles: Texture2DArrayRD
var _looks: Array[ShaderMaterial] = []
var _a: RID
var _b: RID
var _sum: RID
var _pipes := {}
var _shaders := {}
var _sets := {}
var _owned: Array[RID] = []


func _ready() -> void:
	here = self
	name = "Blood"
	_deep.resize(LAYERS * 1024)
	for i in LAYERS:
		_free.append(LAYERS - 1 - i)
	_map = Image.create_empty(64, 64 * STOREYS, false, Image.FORMAT_RF)
	_map_texture = ImageTexture.create_from_image(_map)
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:                    # no graphics card: no blood on the ground
		return
	var look := RDTextureFormat.new()
	look.width = N
	look.height = N
	look.array_layers = LAYERS
	look.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY
	look.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	look.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	_a = _rd.texture_create(look, RDTextureView.new())
	_b = _rd.texture_create(look, RDTextureView.new())
	_sum = _rd.storage_buffer_create(LAYERS * 4096)
	_owned = [_a, _b, _sum]
	for file: String in ["bake", "flow", "mark", "sum"]:
		var shader := _rd.shader_create_from_spirv((load("res://gore/blood_%s.glsl" % file) as RDShaderFile).get_spirv())
		_shaders[file] = shader
		_pipes[file] = _rd.compute_pipeline_create(shader)
	_sets.there = _rd.uniform_set_create([_image(0, _a), _image(1, _b)], _shaders.flow, 0)
	_sets.back = _rd.uniform_set_create([_image(0, _b), _image(1, _a)], _shaders.flow, 0)
	_sets.mark = _rd.uniform_set_create([_image(0, _a)], _shaders.mark, 0)
	_sets.sum = _rd.uniform_set_create([_image(0, _a), _buffer(1, _sum)], _shaders.sum, 0)
	_tiles = Texture2DArrayRD.new()
	_tiles.texture_rd_rid = _a
	for look_ in Town.wet:
		teach(look_)


func _exit_tree() -> void:
	if _rd == null:
		return
	_tiles.texture_rd_rid = RID()
	for shader: RID in _shaders.values():
		_rd.free_rid(shader)               # takes the pipelines and sets along
	for thing in _owned:
		_rd.free_rid(thing)


func _image(binding: int, what: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u.binding = binding
	u.add_id(what)
	return u


func _buffer(binding: int, what: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	u.binding = binding
	u.add_id(what)
	return u


## A material that shows the blood lying on it.
func teach(material: ShaderMaterial) -> void:
	if _rd == null:
		return
	material.set_shader_parameter("blood_tiles", _tiles)
	material.set_shader_parameter("blood_map", _map_texture)
	_looks.append(material)


# -- what leaves blood ------------------------------------------------------------------------------

## A drop that lands with this speed. `size`: half its width as a stain, in metres.
func drop(at: Vector3, normal: Vector3, speed: Vector3, size: float, depth := 0.35) -> void:
	var along := speed - normal * speed.dot(normal)
	var steep := clampf(absf(speed.normalized().dot(normal)), 0.16, 1.0)       # flat: long drops
	_mark(Kind.DROP, at, normal, along, size, size / steep, depth, randf() * 50.0)


## It pours in here: `ml` millilitres.
func pour(at: Vector3, normal: Vector3, ml: float, size := 0.0) -> void:
	if size <= 0.0:
		size = clampf(0.010 + 0.006 * pow(ml, 0.4), 0.010, 0.05)
	_mark(Kind.SOURCE, at, normal, Vector3.ZERO, size, size, ml / (size * size * 1000.0 * 1.3), randf() * 50.0)


## Pours slowly, for a puddle about this wide.
func puddle(at: Vector3, normal: Vector3, wide: float, seconds := 14.0) -> void:
	_sources.append([at, normal, wide * wide * 620.0 / seconds, now + seconds, now, seconds, wide])


func smear(from: Vector3, to: Vector3, normal: Vector3, width: float, amount: float) -> void:
	_mark(Kind.SMEAR, from, normal, to - from, width * 0.5, from.distance_to(to), clampf(amount, 0.0, 1.0), fmod(width * 77.0, 9.0))


func shoe(at: Vector3, forward: Vector3, side: float, amount: float) -> void:
	_mark(Kind.SHOE, at, Vector3.UP, forward, 0.15, 0.15, amount, side * randf_range(0.1, 1.0))


func hand(at: Vector3, normal: Vector3, forward: Vector3, side: float, amount: float) -> void:
	_mark(Kind.HAND, at, normal, forward, 0.12, 0.12, amount, side * randf_range(0.1, 1.0))


## Hundreds of specks, away from the shot.
func mist(at: Vector3, normal: Vector3, dir: Vector3, size: float, amount: float) -> void:
	var along := dir - normal * dir.dot(normal)
	var steep := clampf(absf(dir.normalized().dot(normal)), 0.28, 1.0)
	_mark(Kind.MIST, at, normal, along, size, size / steep, amount, randf() * 9.0)


## Takes blood away: what is here already, never a new patch. `amount` 1: all of it.
func wash(at: Vector3, normal: Vector3, size: float, amount: float) -> void:
	_mark(Kind.WASH, at, normal, Vector3.ZERO, size, size, amount, randf() * 9.0)


## The nearest place on the ground that is still bloody, or INF. `height`: of the floor.
func dirtiest(from: Vector3, height: float, reach := 90.0) -> Vector3:
	var best := Vector3.INF
	var least := reach
	for patch: Patch in _patches.values():
		if not patch.ground or absf(patch.place.origin.y - Town.storey(height) * Town.STOREY) > 0.5:
			continue
		for i in patch.dirt.size():
			if patch.dirt[i] < 0.12:
				continue
			var at := patch.place.origin + Vector3((i % 8 + 0.5) * GROUND / 8.0, 0, (i / 8 + 0.5) * GROUND / 8.0)
			var far := Vector2(at.x - from.x, at.z - from.z).length()
			if far < least:
				least = far
				best = Vector3(at.x, Town.height_at(Vector3(at.x, height, at.z)), at.z)
	return best


func _soil(patch: Patch, local: Vector3, kind: Kind, size: float, amount: float) -> void:
	if not patch.ground:
		return
	if patch.dirt.is_empty():
		patch.dirt.resize(64)
	var wide := patch.size / 8.0
	for i in 64:
		var off := Vector2((i % 8 + 0.5) * wide - local.x, (i / 8 + 0.5) * wide - local.z).length()
		if kind == Kind.WASH:
			if off < size:
				patch.dirt[i] *= 1.0 - amount
		elif off < maxf(size, wide * 0.71):
			patch.dirt[i] = minf(1.0, patch.dirt[i] + minf(size * size * 260.0, 0.3) + 0.02)


## Rain thins it, one patch after the other.
func _rain(delta: float) -> void:
	_rained += delta
	if _rained < 0.1:
		return
	_rained = 0.0
	var all: Array = _patches.values() + _small
	if all.is_empty():
		return
	for i in mini(3, all.size()):
		_rain_next = (_rain_next + 1) % all.size()
		var patch: Patch = all[_rain_next]
		var middle := patch.place * Vector3(patch.size * 0.5, 0, patch.size * 0.5)
		if patch.open < 0:
			var from := middle + patch.place.basis.y * 0.25 + Vector3.UP * 0.1
			patch.open = 0 if Town.place.inside or get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 40.0, 1)) else 1
		if patch.open == 1:
			wash(middle, patch.place.basis.y, patch.size * 1.4, (0.035 if patch.ground else 0.02) * raining * maxf(1.0, all.size() / 12.0))


## How deep the blood is here, in mm (a moment ago).
func depth_at(at: Vector3) -> float:
	var patch: Patch = _patches.get(["g", floori(at.x / GROUND), floori(at.z / GROUND), Town.storey(at.y)])
	if patch == null:
		return 0.0
	var s := Vector2i(int(fposmod(at.x, GROUND) * 16.0), int(fposmod(at.z, GROUND) * 16.0))
	return _deep[patch.layer * 1024 + mini(s.y, 31) * 32 + mini(s.x, 31)]


func clear() -> void:
	for patch: Patch in _patches.values() + _small:
		_drop_patch(patch)
	_marks.clear()
	_sources.clear()


func _mark(kind: Kind, at: Vector3, normal: Vector3, along: Vector3, size: float, length: float, amount: float, own: float) -> void:
	if _rd == null or not Settings.blood or amount <= 0.0 or _marks.size() > 4000:
		return
	_marks.append([kind, at, normal, along.normalized() if along.length_squared() > 1e-8 else Vector3.ZERO, size, length, amount, own])


# -- patches --------------------------------------------------------------------------------------------

## The height of the visible ground, or INF when a place is not on it.
static func _is_ground(at: Vector3, normal: Vector3) -> bool:
	if normal.y < 0.85 or maxf(absf(at.x), absf(at.z)) > 44.0:
		return false
	var lawn := maxf(absf(absf(at.x) - 10.5), absf(absf(at.z) - 10.5)) < 4.66
	return absf(at.y - (0.2 if lawn else Town.height_at(at))) < 0.05


## All patches under a circle on a surface.
func _under(at: Vector3, normal: Vector3, reach: float) -> Array[Patch]:
	var out: Array[Patch] = []
	if _is_ground(at, normal):
		for x in range(floori((at.x - reach) / GROUND), floori((at.x + reach) / GROUND) + 1):
			for z in range(floori((at.z - reach) / GROUND), floori((at.z + reach) / GROUND) + 1):
				out.append(_ground_patch(x, z, Town.storey(at.y)))
		return out
	var axis := normal.abs().max_axis_index()
	if absf(normal[axis]) > 0.985 and axis != Vector3.AXIS_Y:
		var side := signf(normal[axis])
		var level := roundi(at[axis] * 40.0)
		var flat := at.z if axis == Vector3.AXIS_X else at.x
		for u in range(floori((flat - reach) / WALL), floori((flat + reach) / WALL) + 1):
			for v in range(floori((at.y - reach) / WALL), floori((at.y + reach) / WALL) + 1):
				var patch := _wall_patch(axis, side, level, u, v, at[axis])
				if patch:
					out.append(patch)
		return out
	for patch in _small:
		if patch.place.basis.y.dot(normal) > 0.93:
			var local := patch.place.affine_inverse() * at
			if absf(local.y) < 0.03 and local.x > 0.0 and local.z > 0.0 and local.x < SMALL and local.z < SMALL:
				out.append(patch)
				return out
	var right := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
	var place := Transform3D(Basis(right, normal, right.cross(normal)), at)
	place.origin = place * Vector3(-SMALL * 0.5, 0, -SMALL * 0.5)
	var made := _make([], SMALL, place)
	if made:
		_small.append(made)
		out.append(made)
	return out


## The patches that are there already.
func _there(at: Vector3, normal: Vector3, reach: float) -> Array[Patch]:
	var out: Array[Patch] = []
	for patch: Patch in _patches.values() + _small:
		if patch.place.basis.y.dot(normal) < 0.9:
			continue
		var local := patch.place.affine_inverse() * at
		if absf(local.y) < (0.6 if patch.ground else 0.05) and local.x > -reach and local.z > -reach and local.x < patch.size + reach and local.z < patch.size + reach:
			out.append(patch)
	return out


func _ground_patch(x: int, z: int, storey: int) -> Patch:
	var key := ["g", x, z, storey]
	var patch: Patch = _patches.get(key)
	if patch == null:
		patch = _make(key, GROUND, Transform3D(Basis.IDENTITY, Vector3(x * GROUND, storey * Town.STOREY, z * GROUND)), true)
		patch.base = Vector2i(x, z) * N
		patch.soak = 0.0006 if Town.ground_at(patch.place * Vector3(1, 0, 1)) == "grass" else 0.00002
		_map.set_pixel(clampi(x + 32, 0, 63), clampi(z + 32, 0, 63) + 64 * storey, Color(patch.layer + 1, 0, 0))
		_map_texture.update(_map)
	return patch


func _wall_patch(axis: int, side: float, level: int, u: int, v: int, exact: float) -> Patch:
	var key := ["w", axis, side, level, u, v]
	for near: int in [0, -1, 1]:                       # the same wall, rounded the other way
		key[3] = level + near
		if _patches.has(key):
			return _patches[key]
	key[3] = level
	var normal := Vector3.ZERO
	normal[axis] = side
	# x along the wall, z down
	var right := Vector3.BACK if axis == Vector3.AXIS_X else Vector3.RIGHT
	var corner := Vector3(0, (v + 1) * WALL, 0)
	corner[axis] = exact
	corner += right * u * WALL
	var place := Transform3D(Basis(right, normal, Vector3.DOWN), corner)
	var patch := _make(key, WALL, place)
	if patch:
		patch.base = Vector2i(u, -v) * N + Vector2i(level * 37, level * 91)
	return patch


func _make(key: Array, size: float, place: Transform3D, ground := false) -> Patch:
	var patch := Patch.new()
	patch.key = key
	patch.size = size
	patch.place = place
	patch.ground = ground
	if not ground:
		patch.mask = _feel(place, size)
		if patch.mask.count(1.0) < 6:
			return null
		var fall := Vector3.DOWN
		patch.down = Vector2(fall.dot(place.basis.x), fall.dot(place.basis.z))
		if patch.down.length() < 0.15:
			patch.down = Vector2.ZERO
	if _free.is_empty():
		_drop_patch(_oldest())
	patch.layer = _free.pop_back()
	patch.used = now
	if key:
		_patches[key] = patch
	if not ground:
		var film := ShaderMaterial.new()
		film.shader = preload("res://gore/film.gdshader")
		film.set_shader_parameter("layer", float(patch.layer))
		film.set_shader_parameter("size", size)
		film.set_shader_parameter("blood_tiles", _tiles)
		film.set_shader_parameter("blood_now", now)
		patch.node = MeshInstance3D.new()
		var sheet := PlaneMesh.new()
		sheet.size = Vector2(size, size)
		patch.node.mesh = sheet
		patch.node.material_override = film
		patch.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.node.layers = 2
		add_child(patch.node)
		var middle := place * Vector3(size * 0.5, 0.0035, size * 0.5)
		var basis_ := place.basis
		if basis_.determinant() < 0.0:                 # mirrored: turn the picture instead of the sheet
			basis_.x = -basis_.x
			film.set_shader_parameter("mirror", true)
		patch.node.global_transform = Transform3D(basis_, middle)
	return patch


## Where is there something to lie on?
func _feel(place: Transform3D, size: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(MASK * MASK)
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = Ragdoll.WORLD
	var normal := place.basis.y
	for z in MASK:
		for x in MASK:
			var at := place * Vector3((x + 0.5) * size / MASK, 0, (z + 0.5) * size / MASK)
			ray.from = at + normal * 0.06
			ray.to = at - normal * 0.025
			var hit := space.intersect_ray(ray)
			out[z * MASK + x] = 1.0 if hit and (hit.normal as Vector3).dot(normal) > 0.9 and absf((hit.position as Vector3 - at).dot(normal)) < 0.02 else 0.0
	return out


func _oldest() -> Patch:
	var eyes := get_viewport().get_camera_3d()
	var best: Patch
	var most := -INF
	for patch: Patch in _patches.values() + _small:
		var age := now - patch.used
		var far := eyes.global_position.distance_to(patch.place * Vector3(1, 0, 1)) if eyes else 0.0
		if age + far * 8.0 > most:
			most = age + far * 8.0
			best = patch
	return best


func _drop_patch(patch: Patch) -> void:
	if patch.key:
		_patches.erase(patch.key)
	_small.erase(patch)
	_free.append(patch.layer)
	for i in 1024:
		_deep[patch.layer * 1024 + i] = 0.0
	if patch.ground:
		_map.set_pixel(clampi(int(patch.key[1]) + 32, 0, 63), clampi(int(patch.key[2]) + 32, 0, 63) + 64 * int(patch.key[3]), Color(0, 0, 0))
		_map_texture.update(_map)
	if patch.node:
		patch.node.queue_free()


func _near(patch: Patch) -> PackedInt32Array:
	var out := PackedInt32Array([-1, -1, -1, -1])
	if patch.key.is_empty():
		return out
	for i in 4:
		var key := patch.key.duplicate()
		var n := key.size()
		if i < 2:
			key[n - 2] += [-1, 1][i]
		else:
			key[n - 1] += ([-1, 1][i - 2]) * (1 if patch.ground else -1)
		var other: Patch = _patches.get(key)
		if other and not other.fresh:
			out[i] = other.layer
	return out


# -- each frame ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _rd == null:
		return
	now += delta
	for look in _looks:
		look.set_shader_parameter("blood_now", now)
	for i in range(_sources.size() - 1, -1, -1):
		var s: Array = _sources[i]
		if now > s[3]:
			_sources.remove_at(i)
		elif now - s[4] > 0.1:
			var grown: float = 1.0 - (s[3] - now) / s[5]          # it wells up over a wider and wider place
			var off: Vector3 = Vector3(randfn(0, 1), 0, randfn(0, 1)) * s[6] * 0.13 * grown
			pour(s[0] + off, s[1], s[2] * (now - s[4]), 0.05 + s[6] * 0.14 * grown)
			s[4] = now
	if raining > 0.0:
		_rain(delta)
	_send_marks()
	_time = minf(_time + delta, STEP * 2)
	if _time >= STEP:
		_time -= STEP
		_flow()
	if now - _read_at > 0.35 and not _reading:
		_read()


func _send_marks() -> void:
	if _marks.is_empty():
		return
	var orders := []
	var made := 0
	var taken := 0
	for mark: Array in _marks:
		if taken >= MAX_MARKS or made > 2:
			break
		taken += 1
		var before := _free.size()
		var at: Vector3 = mark[1]
		var kind: Kind = mark[0]
		var size: float = mark[4] * 1000.0
		var length: float = mark[5] * 1000.0
		var reach: float = [maxf(size * 2.8, length * 2.2), size, size * 1.4, 150.0, 120.0, length * 1.5, size][kind]
		if kind == Kind.SMEAR:
			at += mark[3] * mark[5] * 0.5
			reach = size * 1.4 + length * 0.6
		for patch in (_there(at, mark[2], reach / 1000.0) if kind == Kind.WASH else _under(at, mark[2], reach / 1000.0)):
			var local: Vector3 = patch.place.affine_inverse() * (mark[1] as Vector3) * 1000.0
			_soil(patch, local / 1000.0, kind, reach / 1000.0 if kind == Kind.SMEAR else mark[4], mark[6])
			var way := Vector2((mark[3] as Vector3).dot(patch.place.basis.x), (mark[3] as Vector3).dot(patch.place.basis.z))
			way = way.normalized() if way.length() > 0.01 else Vector2.RIGHT.rotated(mark[7])
			var texel := patch.size * 1000.0 / N
			var middle := Vector2(local.x, local.z) + (way * length * 0.5 if kind == Kind.SMEAR else Vector2.ZERO)
			var first := Vector2i(((middle - Vector2.ONE * reach) / texel).floor()).clampi(0, N - 1)
			var last := Vector2i(((middle + Vector2.ONE * reach) / texel).ceil()).clampi(0, N - 1)
			if last.x <= first.x or last.y <= first.y:
				continue
			var order := PackedByteArray()
			order.resize(64)
			order.encode_s32(0, first.x)
			order.encode_s32(4, first.y)
			order.encode_s32(8, last.x)
			order.encode_s32(12, last.y)
			order.encode_float(16, local.x)
			order.encode_float(20, local.z)
			order.encode_float(24, way.x)
			order.encode_float(28, way.y)
			order.encode_float(32, size)
			order.encode_float(36, length)
			order.encode_float(40, mark[6])
			order.encode_float(44, mark[7])
			order.encode_float(48, now)
			order.encode_float(52, texel)
			order.encode_s32(56, kind)
			order.encode_s32(60, patch.layer)
			orders.append([order, last - first + Vector2i.ONE])
			if kind != Kind.WASH:
				patch.used = now
				patch.awake = maxf(patch.awake, now + (2.0 if kind >= Kind.SMEAR else 25.0))
		made += maxi(0, before - _free.size())
	_marks = _marks.slice(taken)
	_bake()
	if orders.is_empty():
		return
	var list := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, _pipes.mark)
	_rd.compute_list_bind_uniform_set(list, _sets.mark, 0)
	for order: Array in orders:
		_rd.compute_list_set_push_constant(list, order[0], 64)
		_rd.compute_list_dispatch(list, (order[1].x + 7) / 8, (order[1].y + 7) / 8, 1)
	_rd.compute_list_end()


## Gives new patches their shape.
func _bake() -> void:
	for patch: Patch in _patches.values() + _small:
		if not patch.fresh:
			continue
		patch.fresh = false
		var mask := _rd.storage_buffer_create(MASK * MASK * 4, patch.mask.to_byte_array() if patch.mask else PackedByteArray())
		var maps := RDUniform.new()
		maps.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		maps.binding = 2
		if not _sets.has("sampler"):
			var how := RDSamplerState.new()
			how.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
			how.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
			how.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
			how.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
			_sets.sampler = _rd.sampler_create(how)
			_owned.append(_sets.sampler)
			_sets.pictures = ["patterned_paving", "asphalt_02", "concrete_pavers", "grass"].map(func(f: String) -> Texture2D: return load("res://textures/%s_map.png" % f))
		for picture: Texture2D in _sets.pictures:
			maps.add_id(_sets.sampler)
			maps.add_id(RenderingServer.texture_get_rd_texture(picture.get_rid()))
		var uses := _rd.uniform_set_create([_image(0, _a), _image(1, _b), maps, _buffer(3, mask)], _shaders.bake, 0)
		var order := PackedByteArray()
		order.resize(32)
		order.encode_float(0, patch.place.origin.x)
		order.encode_float(4, patch.place.origin.z)
		order.encode_float(8, patch.size)
		order.encode_s32(12, patch.layer)
		order.encode_s32(16, 1 if patch.ground else 0)
		order.encode_s32(20, MASK)
		order.encode_float(24, randf() * 40.0)
		var list := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(list, _pipes.bake)
		_rd.compute_list_bind_uniform_set(list, uses, 0)
		_rd.compute_list_set_push_constant(list, order, 32)
		_rd.compute_list_dispatch(list, N / 8, N / 8, 1)
		_rd.compute_list_end()
		_rd.free_rid(uses)
		_rd.free_rid(mask)


func _flow() -> void:
	var orders := {}
	for patch: Patch in _patches.values() + _small:
		if patch.awake > now and not patch.fresh:
			orders[patch.layer] = patch
	if orders.is_empty():
		return
	var all := {}
	for patch: Patch in orders.values():
		all[patch] = _near(patch)
	for patch: Patch in _patches.values():              # the ones next to it take what runs over
		if not orders.has(patch.layer) and not patch.fresh:
			var near := _near(patch)
			for layer in near:
				if orders.has(layer):
					all[patch] = near
					break
	var ready := []
	for patch: Patch in all:
		var order := PackedByteArray()
		order.resize(48)
		for i in 4:
			order.encode_s32(i * 4, all[patch][i])
		order.encode_s32(16, patch.base.x & 0xffff)
		order.encode_s32(20, patch.base.y & 0xffff)
		order.encode_float(24, patch.down.x)
		order.encode_float(28, patch.down.y)
		order.encode_s32(32, patch.layer)
		order.encode_float(36, now)
		order.encode_float(40, patch.size * 1000.0 / N)
		order.encode_float(44, patch.soak)
		ready.append(order)
	for uses: RID in [_sets.there, _sets.back, _sets.there, _sets.back, _sets.there, _sets.back]:
		var list := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(list, _pipes.flow)
		_rd.compute_list_bind_uniform_set(list, uses, 0)
		for order: PackedByteArray in ready:
			_rd.compute_list_set_push_constant(list, order, 48)
			_rd.compute_list_dispatch(list, N / 8, N / 8, 1)
		_rd.compute_list_end()


func _read() -> void:
	_read_at = now
	var any := false
	var list := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, _pipes.sum)
	_rd.compute_list_bind_uniform_set(list, _sets.sum, 0)
	for patch: Patch in _patches.values():
		if patch.fresh or now - patch.used > 300.0:
			continue
		any = true
		var order := PackedByteArray()
		order.resize(16)
		order.encode_s32(0, patch.layer)
		order.encode_float(4, now)
		_rd.compute_list_set_push_constant(list, order, 16)
		_rd.compute_list_dispatch(list, 4, 4, 1)
	_rd.compute_list_end()
	if any:
		_reading = true
		_rd.buffer_get_data_async(_sum, _got)


func _got(data: PackedByteArray) -> void:
	_reading = false
	_deep = data.to_float32_array()
	# it reaches the edge of a patch: make the next one
	for patch: Patch in _patches.values():
		if patch.awake < now:
			continue
		for i in 4:
			var most := 0.0
			for k in 32:
				var s: Vector2i = [Vector2i(0, k), Vector2i(31, k), Vector2i(k, 0), Vector2i(k, 31)][i]
				most = maxf(most, _deep[patch.layer * 1024 + s.y * 32 + s.x])
			if most < 0.08:
				continue
			var step: Vector2i = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)][i]
			var next: Patch
			if patch.ground:
				next = _ground_patch(patch.key[1] + step.x, patch.key[2] + step.y, patch.key[3])
			else:
				next = _wall_patch(patch.key[1], patch.key[2], patch.key[3], patch.key[4] + step.x, patch.key[5] - step.y, patch.place.origin[patch.key[1]])
			if next:
				next.awake = maxf(next.awake, patch.awake)
	_bake()
