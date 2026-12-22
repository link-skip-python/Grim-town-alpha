class_name Strand
extends MeshInstance3D
## Something soft that hangs out of a body and drags behind it: a gut, or a torn strip of clothing.

const MAX_AWAKE := 14
const CURL := 7
static var _awake := 0

var _points := PackedVector3Array()
var _old := PackedVector3Array()
var _step := 0.04
var _radius := 0.013
var _holder: Node3D
var _hold := Vector3.ZERO            # where it is attached, in the holder's space
var _other: Node3D                   # the other end, until it tears
var _other_at := Vector3.ZERO
var _tears := 0.0
var _flat := false
var _twist := 0.0                    # a strip of cloth turns a little along its length
var _fold := 0.0                     # and is not flat across
var _uv := Vector2.ZERO
var _still := 0.0
var _up := false


static func gut(parent: Node, holder: Node3D, at: Vector3, length: float, push: Vector3, other: Node3D = null, other_at := Vector3.ZERO) -> Strand:
	var s := Strand.new()
	s._radius = randf_range(0.009, 0.0125)
	s._other = other
	s._other_at = other_at
	s._tears = randf_range(0.5, 1.6)
	var m := ShaderMaterial.new()
	m.shader = preload("res://gore/gut.gdshader")
	m.set_shader_parameter("seed", randf() * 20.0)
	s.material_override = m
	s._begin(parent, holder, at, length, push, 0.024)
	return s


## A strip of what they wear, with the colours at `uv` of their clothes.
static func rag(parent: Node, holder: Node3D, at: Vector3, length: float, cloth: Texture2D, uv: Vector2) -> Strand:
	var s := Strand.new()
	s._flat = true
	s._radius = randf_range(0.006, 0.013)
	s._uv = uv
	s._twist = randf_range(-1.6, 1.6)
	s._fold = randf_range(-1.0, 1.0)
	var m := ShaderMaterial.new()
	m.shader = preload("res://gore/rag.gdshader")
	m.set_shader_parameter("cloth", cloth)
	m.set_shader_parameter("seed", randf() * 50.0)
	m.set_shader_parameter("blood", 1.0 if Settings.blood else 0.0)
	s.material_override = m
	s._begin(parent, holder, at, length, Vector3.ZERO, 0.02)
	return s


func _begin(parent: Node, holder: Node3D, at: Vector3, length: float, push: Vector3, step: float) -> void:
	_holder = holder
	_hold = at
	_step = step
	layers = 2
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	extra_cull_margin = 3.0
	parent.add_child(self)
	global_transform = Transform3D.IDENTITY
	var start := holder.global_transform * at
	for i in maxi(3, int(length / step)):
		var p := start + push.normalized() * step * i * 0.4 + Vector3(randfn(0, 0.006), randfn(0, 0.006), randfn(0, 0.006)) * i
		_points.append(p)
		_old.append(p - push / 60.0)
	_set_awake(true)


func _set_awake(yes: bool) -> void:
	if yes != _up:
		_up = yes
		_awake += 1 if yes else -1
	set_physics_process(yes)


func _exit_tree() -> void:
	_set_awake(false)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_holder) or not _holder.is_inside_tree():
		queue_free()
		return
	var anchor := _holder.global_transform * _hold
	var moved := anchor.distance_to(_points[0])
	_tears -= delta
	if _other and (not is_instance_valid(_other) or _tears < 0.0 or (_other.global_transform * _other_at).distance_to(anchor) > _step * _points.size() * 1.25):
		_other = null
	var n := _points.size()
	for i in range(1, n):
		var p := _points[i]
		var v := (p - _old[i]).limit_length(0.25) * 0.975
		_old[i] = p
		_points[i] = p + v + Vector3.DOWN * 9.8 * delta * delta
	for pass_ in 5:
		_points[0] = anchor
		if _other:
			_points[n - 1] = _other.global_transform * _other_at
		for i in n - 1:
			var d := _points[i + 1] - _points[i]
			var off := d.length() - _step
			if off > 0.0 or not _flat:
				var fix := d.normalized() * off * 0.5
				if i > 0:
					_points[i] += fix
					_points[i + 1] -= fix
				else:
					_points[1] -= fix * 2.0
	if not _flat:          # guts want to lie in loops
		for i in range(1, n - CURL):
			var d := _points[i + CURL] - _points[i]
			var off := d.length() - _step * CURL * 0.5
			if off > 0.0:
				var fix := d.normalized() * minf(off * 0.08, 0.004)
				_points[i] += fix
				_points[i + CURL] -= fix
				var mid := i + CURL / 2
				_points[mid] += d.cross(Vector3.UP).normalized() * 0.002 * (1.0 if (i / CURL) % 2 == 0 else -1.0)
	for i in range(1, n):
		var floor_ := Town.height_at(_points[i]) + (0.003 if _flat else _radius)
		if _points[i].y < floor_:
			moved = maxf(moved, (_points[i] - _old[i]).length() * 0.3)
			_points[i].y = floor_
			_old[i] = _old[i].lerp(_points[i], 0.75)          # it sticks to the ground
		moved = maxf(moved, (_points[i] - _old[i]).length() * 0.5)
	_draw_it()
	_still = _still + delta if moved < 0.0012 else 0.0
	if _still > 1.0:
		_set_awake(false)
		var check := create_tween().set_loops()       # only look now and then if the body is dragged on
		check.tween_interval(0.4)
		check.tween_callback(func() -> void:
			if not is_instance_valid(_holder):
				queue_free()
			elif (_holder.global_transform * _hold).distance_to(_points[0]) > 0.01:
				check.kill()
				_still = 0.0
				_set_awake(true))


func _draw_it() -> void:
	if _flat:
		_draw_rag()
		return
	var n := _points.size()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	var sides := 2 if _flat else 7
	var side := Vector3.RIGHT
	for i in n:
		var along := (_points[mini(i + 1, n - 1)] - _points[maxi(i - 1, 0)]).normalized()
		side = (side - along * side.dot(along)).normalized() if absf(side.dot(along)) < 0.98 else along.cross(Vector3.UP).normalized()
		var up := along.cross(side)
		var bulge := 1.0 if _flat else 0.78 + 0.26 * absf(sin(i * 1.27))        # guts have folds
		if i == n - 1:
			bulge *= 0.4
		for k in sides:
			var out := side * (1.0 if k == 0 else -1.0) if _flat else side * cos(TAU * k / sides) + up * sin(TAU * k / sides)
			verts.append(_points[i] + out * _radius * bulge)
			normals.append(up if _flat else out)
			colors.append(Color.WHITE if _flat else Color(bulge, bulge, bulge))
			uvs.append(_uv + Vector2(k * _radius * 1.4, i * _step * 0.7) if _flat else Vector2(float(k) / sides, i * _step))
		if i < n - 1:
			for k in (1 if _flat else sides):
				var a := i * sides + k
				var b := i * sides + (k + 1) % sides
				index.append_array([a, a + sides, b, b, a + sides, b + sides])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	if not mesh:
		mesh = ArrayMesh.new()
	(mesh as ArrayMesh).clear_surfaces()
	(mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


## A strip of cloth: three rows along it, the middle one a little out of line, so that it has a fold;
## narrower towards the end, and turning slowly. The shader tears its edges and end.
func _draw_rag() -> void:
	var n := _points.size()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var across := PackedVector2Array()
	var index := PackedInt32Array()
	var side := Vector3.RIGHT
	for i in n:
		var t := float(i) / float(n - 1)
		var along := (_points[mini(i + 1, n - 1)] - _points[maxi(i - 1, 0)]).normalized()
		side = (side - along * side.dot(along)).normalized() if absf(side.dot(along)) < 0.98 else along.cross(Vector3.UP).normalized()
		var s := side.rotated(along, _twist * t)
		var up := along.cross(s)
		var wide := _radius * (1.0 - 0.3 * t)
		for k in 3:
			var x := float(k) - 1.0
			verts.append(_points[i] + s * x * wide + up * (1.0 - absf(x)) * wide * 0.4 * _fold)
			normals.append((up - s * x * 0.4 * _fold).normalized())
			uvs.append(_uv + Vector2(x * 0.01, t * 0.025))
			across.append(Vector2((x + 1.0) * 0.5, t))
		if i < n - 1:
			for k in 2:
				var a := i * 3 + k
				index.append_array([a, a + 3, a + 1, a + 1, a + 3, a + 4])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = across
	arrays[Mesh.ARRAY_INDEX] = index
	if not mesh:
		mesh = ArrayMesh.new()
	(mesh as ArrayMesh).clear_surfaces()
	(mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
