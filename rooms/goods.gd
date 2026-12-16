class_name Goods
extends Node3D
## Everything on one shelf or table. It is drawn in one go, until somebody shoots it or a blast comes by: what is
## hit falls down as a real thing.

const FALLING := 60              # at most this many loose things in the whole town

static var _fallen: Array[RigidBody3D] = []
static var _looks := {}

var _kinds := {}                 # mesh -> {list, many, centre, round_}
var _box := AABB()
var _first := true


func put(mesh: Mesh, at: Transform3D, label := 0) -> void:
	var kind: Dictionary = _kinds.get_or_add(mesh, {"list": []})
	kind.list.append([at, label, true])
	var box := at * mesh.get_aabb()
	_box = box if _first else _box.merge(box)
	_first = false


func finish() -> void:
	for mesh: Mesh in _kinds:
		var kind: Dictionary = _kinds[mesh]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = mesh
		many.instance_count = kind.list.size()
		for i in kind.list.size():
			many.set_instance_transform(i, kind.list[i][0])
			many.set_instance_custom_data(i, Color(kind.list[i][1], 0, 0))
		var m := MultiMeshInstance3D.new()
		m.multimesh = many
		m.visibility_range_end = 34.0
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		kind.many = many


func shot(from: Vector3, to: Vector3) -> void:
	var a := global_transform.affine_inverse() * from
	var b := global_transform.affine_inverse() * to
	if not _box.grow(0.02).intersects_segment(a, b):
		return
	var found := []
	for mesh: Mesh in _kinds:
		var kind: Dictionary = _kinds[mesh]
		var box := mesh.get_aabb()
		for i in kind.list.size():
			var item: Array = kind.list[i]
			var at: Transform3D = item[0]
			if not item[2]:
				continue
			var middle := at * box.get_center()
			if Geometry3D.get_closest_point_to_segment(middle, a, b).distance_squared_to(middle) < 0.04 and box.grow(0.004).intersects_segment(at.affine_inverse() * a, at.affine_inverse() * b):
				found.append([a.distance_squared_to(middle), mesh, i])
	found.sort()
	var push := (to - from).normalized()
	for hit: Array in found.slice(0, 3):
		_drop(hit[1], hit[2], push * randf_range(1.2, 2.6) + Vector3(randfn(0, 0.4), randf_range(0.3, 1.2), randfn(0, 0.4)))


func blast(at: Vector3) -> void:
	var here := global_transform.affine_inverse() * at
	if _box.get_center().distance_to(here) > 4.5 + _box.size.length() / 2:
		return
	var loose := 0
	for mesh: Mesh in _kinds:
		for i in _kinds[mesh].list.size():
			var item: Array = _kinds[mesh].list[i]
			var away := (item[0] as Transform3D).origin - here
			if item[2] and away.length() < 3.8 and randf() < 1.25 - away.length() * 0.27:
				loose += 1
				_drop(mesh, i, global_basis * (away.normalized() + Vector3(0, 0.35, 0)) * (7.0 - away.length() * 1.2), loose < 26)


func _drop(mesh: Mesh, i: int, speed: Vector3, real := true) -> void:
	var kind: Dictionary = _kinds[mesh]
	var item: Array = kind.list[i]
	item[2] = false
	kind.many.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), Vector3(0, -2, 0)))
	if not real:
		return
	var at: Transform3D = global_transform * item[0]
	var grow := at.basis.get_scale()
	var piece := RigidBody3D.new()
	piece.collision_layer = Gore.LAYER
	piece.collision_mask = Ragdoll.WORLD
	piece.mass = 0.4
	piece.continuous_cd = true
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.scale = grow
	if mesh.surface_get_material(0) is ShaderMaterial:
		if not _looks.has(item[1]):
			_looks[item[1]] = mesh.surface_get_material(0).duplicate()
			_looks[item[1]].set_shader_parameter("label", item[1])
		m.material_override = _looks[item[1]]
	piece.add_child(m)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = (mesh.get_aabb().size * grow).max(Vector3.ONE * 0.02)
	shape.shape = box
	shape.position = mesh.get_aabb().get_center() * grow
	piece.add_child(shape)
	Gore.here.add_child(piece)
	piece.global_transform = at.orthonormalized()
	piece.reset_physics_interpolation()
	piece.linear_velocity = speed
	piece.angular_velocity = Vector3(randfn(0, 8), randfn(0, 8), randfn(0, 8))
	_fallen.append(piece)
	while _fallen.size() > FALLING:
		var old: Variant = _fallen.pop_front()
		if is_instance_valid(old):
			old.queue_free()


# -- what they look like ------------------------------------------------------------------------------

static var _made := {}


static func carton() -> Mesh:
	if not _made.has("carton"):
		var tool := _begin()
		var half := Vector3(0.5, 0.5, 0.5)
		for turn in 4:
			var b := Basis(Vector3.UP, turn * PI / 2)
			_face(tool, b, half, Rect2(0, 0, 1, 1))
		_face(tool, Basis(Vector3.RIGHT, -PI / 2), half, Rect2(0.02, 0.02, 0.06, 0.06))
		_made.carton = _end(tool)
	return _made.carton


static func _face(tool: SurfaceTool, b: Basis, half: Vector3, uv: Rect2) -> void:
	for c: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
		tool.set_color(Color(1, 1, 1, 1))
		tool.set_normal(b * Vector3.BACK)
		tool.set_uv(uv.position + uv.size * Vector2((c.x + 1) / 2, (1 - c.y) / 2))
		tool.add_vertex(b * Vector3(c.x * half.x, c.y * half.y, half.z) + Vector3(0, 0.5, 0))


## rings: [radius, height, label 0 or 1, v]
static func _turned(name: String, rings: Array) -> Mesh:
	if not _made.has(name):
		var tool := _begin()
		const SIDES := 14
		for r in rings.size() - 1:
			for k in SIDES:
				for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var ring: Array = rings[r + c.x]
					var other: Array = rings[r + 1 - c.x]
					var a := TAU * (k + c.y) / SIDES
					var slope := Vector2(absf(ring[1] - other[1]), (float(rings[r][0]) - float(rings[r + 1][0]))).normalized()
					tool.set_color(Color(1, 1, 1, rings[r][2]))
					tool.set_normal(Vector3(sin(a) * slope.x, slope.y, cos(a) * slope.x).normalized())
					tool.set_uv(Vector2((k % 7 + c.y) / 7.0, ring[3]))
					tool.add_vertex(Vector3(sin(a) * ring[0], ring[1], cos(a) * ring[0]))
		_made[name] = _end(tool)
	return _made[name]


static func tin() -> Mesh:
	return _turned("tin", [[0.038, 0.0, 0.0, 1.0], [0.038, 0.006, 1.0, 1.0], [0.038, 0.102, 0.0, 0.0], [0.038, 0.108, 0.0, 0.0], [0.0, 0.106, 0.0, 0.0]])


static func bottle() -> Mesh:
	return _turned("bottle", [[0.036, 0.0, 1.0, 1.0], [0.036, 0.15, 1.0, 0.0], [0.034, 0.17, 1.0, 0.03], [0.013, 0.215, 0.0, 0.0], [0.013, 0.24, 0.0, 0.0], [0.0, 0.24, 0.0, 0.0]])


static func _begin() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


static func _end(tool: SurfaceTool) -> Mesh:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://rooms/product.gdshader")
	mat.set_shader_parameter("labels", load("res://textures/labels.png"))
	tool.set_material(mat)
	tool.index()
	return tool.commit()


## A scanned model with far fewer triangles: there are dozens of them.
static func light(file: String, triangles := 420) -> Mesh:
	if not _made.has(file):
		var scene: Node = load("res://props/%s.glb" % file).instantiate()
		var view: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
		var tool := SurfaceTool.new()
		tool.append_from(view.mesh, 0, _place_of(view, scene))      # the file may hold it scaled or moved
		tool.index()
		var index := tool.generate_lod(0.05, triangles * 3)
		var arrays := tool.commit_to_arrays()
		if index.size() > 0:
			arrays[Mesh.ARRAY_INDEX] = index
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(0, view.mesh.surface_get_material(0))
		scene.free()
		_made[file] = out
	return _made[file]


static func _place_of(view: Node3D, root: Node) -> Transform3D:
	var at := view.transform
	var n := view.get_parent()
	while n != null and n != root:
		at = (n as Node3D).transform * at
		n = n.get_parent()
	return at
