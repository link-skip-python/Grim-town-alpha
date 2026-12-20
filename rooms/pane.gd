class_name Pane
extends MeshInstance3D
## A window. Every shot splits the glass into pieces along the cracks; what has nothing to hold on to falls out, and at
## last all of it does. Lies in its own XY plane.

## One piece that is still in the frame.
class Bit:
	var shape := PackedVector2Array()
	var mid := Vector2.ZERO
	var wide := 0.0
	var framed := false
	var tilt := Color.WHITE
	var near: Array[Bit] = []
	var gone := false

const LAYER := 256              # stops people, not bullets

static var _glass: ShaderMaterial      # all whole windows share it: one shader for the driver to build

var size := Vector2.ONE
var whole := true
var _harm := 0.0              # at 1 it falls apart
var _hits := PackedVector4Array()
var _bits: Array[Bit] = []
var _fresh: Array[Bit] = []       # whose neighbours are not known yet
var _chance := RandomNumberGenerator.new()
var _waiting := false
var _last := Vector3.FORWARD
var _stains := PackedVector4Array()
var _look: ShaderMaterial
var _body: StaticBody3D


func _init(wide: float, high: float) -> void:
	size = Vector2(wide, high)
	if _glass == null:
		_glass = ShaderMaterial.new()
		_glass.shader = preload("res://look/glass.gdshader")
	var quad := QuadMesh.new()
	quad.size = size
	mesh = quad
	material_override = _glass
	set_instance_shader_parameter("size", size)
	set_instance_shader_parameter("grime", randf_range(0.25, 0.9))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body = StaticBody3D.new()
	_body.collision_layer = LAYER
	_body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, high, 0.03)
	shape.shape = box
	_body.add_child(shape)
	add_child(_body)


## New glass: flat and clean.
func new_one() -> void:
	set_instance_shader_parameter("grime", 0.12)
	set_instance_shader_parameter("wavy", 0.12)


## Does this line (in the world) go through it?
func crossed(from: Vector3, to: Vector3) -> bool:
	if not whole:
		return false
	var a := global_transform.affine_inverse() * from
	var b := global_transform.affine_inverse() * to
	if a.z * b.z > 0.0 or absf(a.z - b.z) < 1e-6:
		return false
	var p := a.lerp(b, a.z / (a.z - b.z))
	return absf(p.x) < size.x / 2 and absf(p.y) < size.y / 2


## A bullet goes through here: first it only cracks.
func hit(from: Vector3, to: Vector3) -> void:
	if not whole:
		return
	var inv := global_transform.affine_inverse()
	var a := inv * from
	var b := inv * to
	var at := a.lerp(b, a.z / (a.z - b.z))
	var place := Vector2(at.x, at.y)
	_last = (to - from).normalized()
	if not _crack(place):
		return                                       # through a hole that is there already
	_harm += _chance.randf_range(0.30, 0.52) / clampf(sqrt(size.x * size.y), 0.6, 1.5)
	if _hits.size() >= 8:
		_hits.remove_at(0)
	_hits.append(Vector4(at.x, at.y, _chance.randf(), 0.03))
	for bit: Bit in _bits.duplicate():               # what is right at the hole often goes too
		var far := bit.mid.distance_to(place)
		if far < 0.016 or far < 0.12 and bit.wide < 0.06 and _chance.randf() < 0.4:
			_fall(bit, 1.6)
	Gore.here.sound("sounds/glass_crack_%d.wav" % (randi() % 3), global_transform * Vector3(at.x, at.y, 0), 0.0, randf_range(0.9, 1.15))
	if not _waiting:                                 # all pellets of a shotgun at once
		_waiting = true
		_after.call_deferred()


## Splits the piece that was hit: cracks run away from the hole, and others go around it.
func _crack(place: Vector2) -> bool:
	if _bits.is_empty():
		_chance.seed = hash(Vector3i(global_position * 50.0))        # the same cracks on every PC
		var all := Bit.new()
		var half := size / 2
		all.shape = PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
		_bits.append(all)
	var old: Bit = null
	for bit in _bits:
		if Geometry2D.is_point_in_polygon(place, bit.shape):
			old = bit
			break
	if old == null:
		return false
	var reach := 0.0
	for p in old.shape:
		reach = maxf(reach, p.distance_to(place))
	var rays := _chance.randi_range(9, 15) if reach > 0.3 else _chance.randi_range(5, 8)
	var turn := _chance.randf() * TAU
	var angles: Array[float] = []
	for i in rays:
		angles.append(turn + TAU * (i + _chance.randf_range(-0.38, 0.38)) / rays)
	# how far out the rings could be: close together at the hole, far apart further out
	var radii: Array[float] = [0.0]
	var r := _chance.randf_range(0.008, 0.016)
	while r < reach:
		radii.append(r)
		r *= _chance.randf_range(1.6, 2.5)
	radii.append(20.0)
	# every crack that runs out wanders a little, the same way for both pieces beside it
	var spokes: Array[PackedVector2Array] = []
	for i in rays:
		var line := PackedVector2Array([place])
		var bent := 0.0
		for k in range(1, radii.size()):
			bent = clampf(bent + _chance.randfn(0.0, 0.045), -0.13, 0.13)
			line.append(place + Vector2.from_angle(angles[i] + bent) * radii[k])
		spokes.append(line)
	_remove(old)
	for i in rays:
		var j := (i + 1) % rays
		var span := wrapf(angles[j] - angles[i], 0.0, TAU)
		var from := 0
		var inner := Vector2.ZERO
		for k in range(1, radii.size()):
			var last := k == radii.size() - 1
			if not last and k > 1 and _chance.randf() < 0.3 + 0.62 * smoothstep(0.03, 0.3, radii[k]):
				continue                                  # no crack across here
			var cell := PackedVector2Array()
			for m in range(from, k + 1):                  # out along one crack,
				if m > 0 or cell.is_empty():
					cell.append(spokes[i][m])
			var outer := place + Vector2.from_angle(angles[i] + span * _chance.randf_range(0.35, 0.65)) * radii[k] * _chance.randf_range(1.03, 1.18)
			if not last:                              # round the bend of the ring,
				cell.append(outer)
			for m in range(k, from - 1, -1):           # and back along the other
				if m > 0:
					cell.append(spokes[j][m])
			if from > 0:                              # the ring before, the other way round
				cell.append(inner)
			for shape in Geometry2D.intersect_polygons(old.shape, cell):
				if Shards.area(shape) > 2e-5:
					_add(shape)
			from = k
			inner = outer
	return true


func _add(shape: PackedVector2Array) -> void:
	var bit := Bit.new()
	bit.shape = shape
	bit.mid = Shards.middle(shape)
	for p in shape:
		bit.wide = maxf(bit.wide, p.distance_to(bit.mid))
	bit.tilt = Color(_chance.randf(), _chance.randf(), _chance.randf())
	_bits.append(bit)
	_fresh.append(bit)


func _remove(bit: Bit) -> void:
	bit.gone = true
	_bits.erase(bit)
	for other in bit.near:
		other.near.erase(bit)
	bit.near.clear()


## Which pieces hold each other, and which ones the frame holds.
func _join() -> void:
	var half := size / 2 - Vector2.ONE * 0.0015
	for bit in _fresh:
		if bit.gone:
			continue
		var n := bit.shape.size()
		for i in n:
			var a := bit.shape[i]
			var b := bit.shape[(i + 1) % n]
			var out := (b - a).orthogonal().normalized() * 0.002
			if out.dot((a + b) / 2 - bit.mid) < 0.0:
				out = -out
			for t: float in ([0.5] if a.distance_to(b) < 0.12 else [0.2, 0.5, 0.8]):
				var p := a.lerp(b, t) + out
				if absf(p.x) > half.x or absf(p.y) > half.y:
					bit.framed = true
					continue
				for other in _bits:
					if absf(p.x - other.mid.x) < other.wide and absf(p.y - other.mid.y) < other.wide and other != bit and Geometry2D.is_point_in_polygon(p, other.shape):
						if not other in bit.near:
							bit.near.append(other)
						if not bit in other.near:
							other.near.append(bit)
						break
	_fresh.clear()


func _after() -> void:
	_waiting = false
	if not whole:
		return
	_join()
	# what the frame does not hold any more, not even through others, falls
	var held := {}
	var edge: Array[Bit] = []
	for bit in _bits:
		if bit.framed:
			held[bit] = true
			edge.append(bit)
	while edge:
		var bit: Bit = edge.pop_back()
		for other in bit.near:
			if not held.has(other):
				held[other] = true
				edge.append(other)
	var left := 0.0
	for bit: Bit in _bits.duplicate():
		if held.has(bit):
			left += Shards.area(bit.shape)
		else:
			_fall(bit, 0.5)
	if _harm >= 1.0 or left < size.x * size.y * 0.55:
		burst(_last, 1.1)
	else:
		_redraw()
		_show()
		_loosen()


## Small pieces near a hole that the frame hardly holds: after a few seconds of creaking, some of them drop out.
func _loosen() -> void:
	for bit: Bit in _bits:
		if bit.framed or bit.wide > 0.09 or bit.near.size() > 2:
			continue
		var close := false
		for h in _hits:
			close = close or bit.mid.distance_to(Vector2(h.x, h.y)) < 0.25
		if not close or randf() > 0.5:
			continue
		var later := randf_range(1.2, 6.0)
		get_tree().create_timer(later).timeout.connect(func() -> void:
			if whole and bit in _bits:
				Gore.here.sound("sounds/glass_crack_%d.wav" % (randi() % 3), global_transform * Vector3(bit.mid.x, bit.mid.y, 0), -14.0, randf_range(1.3, 1.6))
				_fall(bit, 0.3)
				_redraw()
				_show())


func _red(bit: Bit) -> bool:
	for one in _stains:
		if bit.mid.distance_to(Vector2(one.x, one.y)) < one.z * 0.6:
			return true
	return false


func _fall(bit: Bit, hard: float) -> void:
	_remove(bit)
	if bit.wide < 0.009 or bit.wide < 0.02 and randf() < 0.4:
		return
	var spin := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * minf(0.35 / maxf(bit.wide, 0.03), 7.0)
	Shards.get_here().drop(bit.shape, global_transform, _last * hard * randf_range(0.15, 1.0) + Vector3(randfn(0, 0.15), randfn(0, 0.1), randfn(0, 0.15)), spin, _red(bit))


## Blood flies against it from here.
func stain(at: Vector3, wide: float) -> void:
	if not whole or not Settings.blood:
		return
	var here := global_transform.affine_inverse() * at
	if _stains.size() >= 6:
		_stains.remove_at(0)
	_stains.append(Vector4(here.x, here.y, wide, Time.get_ticks_msec() / 1000.0))
	_show()
	get_tree().create_timer(14.0).timeout.connect(set_process.bind(false))
	set_process(true)


func _ready() -> void:
	set_process(false)


func _process(_delta: float) -> void:
	if _look:
		_look.set_shader_parameter("now", Time.get_ticks_msec() / 1000.0)


func _show() -> void:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = preload("res://look/glass.gdshader")
		material_override = _look
	_look.set_shader_parameter("now", Time.get_ticks_msec() / 1000.0)
	_look.set_shader_parameter("hit_count", _hits.size())
	_look.set_shader_parameter("broken", not _bits.is_empty())
	_look.set_shader_parameter("stain_count", _stains.size())
	if _hits:
		_look.set_shader_parameter("hits", _hits)
	if _stains:
		_look.set_shader_parameter("stains", _stains)


## All of it comes down, except for some teeth in the frame.
func burst(push: Vector3, hard := 5.0) -> void:
	if not whole:
		return
	var dir := push.normalized()
	if _bits.is_empty():
		_crack(Vector2(randfn(0, 0.18) * size.x, randfn(0, 0.18) * size.y).clamp(size * -0.45, size * 0.45))
	_join()
	whole = false
	_last = dir
	_body.queue_free()
	Gore.here.sound("sounds/glass.wav", global_position, 3.0, randf_range(0.88, 1.12))
	if Room.game and Room.game.has_method("noticed"):
		Room.game.noticed(global_position, 18.0, 0.35)
	Acoustics.changed()
	var teeth: Array[Bit] = []
	for bit: Bit in _bits.duplicate():
		if bit.framed and randf() < (0.6 if hard < 2.0 else 0.35):
			_tooth(bit, teeth)
	for bit: Bit in _bits.duplicate():
		_fall(bit, hard)
	_bits = teeth
	_redraw()
	_show()
	_powder(dir, hard)


## A piece breaks off close to the frame, and what is in the frame stays.
func _tooth(bit: Bit, teeth: Array[Bit]) -> void:
	var half := size / 2
	var edge := PackedVector2Array()
	for p in bit.shape:
		if absf(p.x) > half.x - 0.002 or absf(p.y) > half.y - 0.002:
			edge.append(p)
	if edge.size() < 2:
		return
	var root := Shards.middle(edge)
	var inward := (bit.mid - root).normalized()
	var parts := Shards.cut(bit.shape, root + inward * randf_range(0.015, 0.13), inward.orthogonal().rotated(randf_range(-0.9, 0.9)))
	if parts.size() < 2:
		return
	_remove(bit)
	for part in parts:
		var one := Bit.new()
		one.shape = part
		one.mid = Shards.middle(part)
		one.tilt = bit.tilt
		for p in part:
			one.wide = maxf(one.wide, p.distance_to(one.mid))
		if one.mid.distance_to(root) < bit.mid.distance_to(root) * 0.6:
			teeth.append(one)
		else:
			_fall(one, 1.0)


## The finest bits, which glitter for a moment.
func _powder(dir: Vector3, hard: float) -> void:
	var fly := CPUParticles3D.new()
	fly.one_shot = true
	fly.amount = clampi(int(size.x * size.y * 60.0), 30, 130)
	fly.lifetime = 0.9
	fly.explosiveness = 1.0
	fly.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fly.emission_box_extents = Vector3(size.x / 2, size.y / 2, 0.01)
	fly.direction = global_basis.inverse() * dir
	fly.spread = 50.0
	fly.initial_velocity_min = 0.1
	fly.initial_velocity_max = 0.8 + hard * 0.5
	fly.gravity = Vector3(0, -9.8, 0)
	fly.particle_flag_rotate_y = true
	fly.angle_max = 360.0
	fly.angular_velocity_max = 500.0
	fly.scale_amount_min = 0.3
	var grain := BoxMesh.new()
	grain.size = Vector3(0.007, 0.005, 0.003)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.8, 0.93, 0.9, 0.6)
	m.roughness = 0.05
	grain.material = m
	fly.mesh = grain
	fly.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fly)
	fly.emitting = true
	get_tree().create_timer(1.4).timeout.connect(fly.queue_free)


## The pieces that are left. UV.x is how far it is to the nearest crack, the colour how the piece is tilted.
func _redraw() -> void:
	if _bits.is_empty():
		mesh = null
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.BACK)
	var half := size / 2 - Vector2.ONE * 0.001
	for bit in _bits:
		tool.set_color(bit.tilt)
		var n := bit.shape.size()
		for i in n:
			var a := bit.shape[i]
			var b := bit.shape[(i + 1) % n]
			var in_frame := absf(a.x) > half.x and absf(b.x) > half.x and a.x * b.x > 0.0 or absf(a.y) > half.y and absf(b.y) > half.y and a.y * b.y > 0.0
			var deep := absf((b - a).normalized().cross(bit.mid - a))
			tool.set_uv(Vector2(1.0 if in_frame else deep, 0))
			tool.add_vertex(Vector3(bit.mid.x, bit.mid.y, 0))
			tool.set_uv(Vector2(1.0 if in_frame else 0.0, 0))
			tool.add_vertex(Vector3(a.x, a.y, 0))
			tool.add_vertex(Vector3(b.x, b.y, 0))
	mesh = tool.commit()
