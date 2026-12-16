extends Node
# Makes weapon/ak.glb, shotgun.glb, silencer.glb and flamer.glb: metres, barrel +X, up +Y, parts with names.
# Unpack the three library models first:  gltfpack -i <in>.glb -o <folder>/<same name>.glb -noq -kn -km
#   godot --path . res://tools/export_guns.tscn -- <folder>

var from: String


func _ready() -> void:
	from = OS.get_cmdline_user_args()[0]
	# the AKM is 88 cm long, muzzle at -Z; the sling (1) stays out
	_make("ak", "akm_free_lowpoly_409c8845.glb", {0: "body", 2: "bolt", 3: "magazine", 4: "trigger", 5: "selector"}, Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), 0.0658)
	_make("shotgun", "shotgun_mr_133_animated_567b79c2.glb", {0: "bolt", 1: "body", 2: "pump", 3: "trigger"}, Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), 0.0038)
	_make("silencer", "silencers_pack_1_e96a0197.glb", {4: "body"}, Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), 0.000058)
	_flamer()
	get_tree().quit()


func _make(name_: String, file: String, parts: Dictionary, turn: Basis, size: float) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(from + "/" + file, state)
	var scene := doc.generate_scene(state)
	add_child(scene)
	var out := Node3D.new()
	out.name = name_
	var wanted := {}
	var all := scene.find_children("*", "MeshInstance3D", true, false)
	for i: int in parts:
		wanted[parts[i]] = all[i]
	for part: String in wanted:
		var source: MeshInstance3D = wanted[part]
		var xf := Transform3D(turn.scaled(Vector3.ONE * size), Vector3.ZERO) * source.global_transform
		var m := MeshInstance3D.new()
		m.name = part
		m.mesh = _baked(source, xf)
		out.add_child(m)
		m.owner = out
	_save(out, name_)


## The mesh with its place in the world worked into the points.
func _baked(source: MeshInstance3D, xf: Transform3D) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for s in source.mesh.get_surface_count():
		var tool := SurfaceTool.new()
		tool.append_from(source.mesh, s, xf)
		tool.commit(mesh)
		mesh.surface_set_material(s, source.get_active_material(s))
	return mesh


func _save(out: Node3D, name_: String) -> void:
	var box := AABB()
	for m: MeshInstance3D in out.find_children("*", "MeshInstance3D", true, false):
		box = m.transform * m.get_aabb() if box.size == Vector3.ZERO else box.merge(m.transform * m.get_aabb())
	print(name_, " ", box)
	for m: MeshInstance3D in out.find_children("*", "MeshInstance3D", true, false):
		print("   ", m.name, " ", m.transform * m.get_aabb())
	var doc := GLTFDocument.new()
	doc.image_format = "JPEG"
	doc.lossy_quality = 0.92
	var state := GLTFState.new()
	doc.append_from_scene(out, state)
	doc.write_to_filesystem(state, "res://weapon/%s.glb" % name_)


# -- flamethrower: home-made, out of round parts ---------------------------------------------------------

var _steel := _mat(Color(0.16, 0.16, 0.17), 0.38, 0.9)
var _brass := _mat(Color(0.55, 0.40, 0.18), 0.35, 1.0)
var _red := _mat(Color(0.42, 0.035, 0.025), 0.42, 0.1)
var _rubber := _mat(Color(0.03, 0.03, 0.03), 0.75, 0.0)
var _wood := _mat(Color(0.17, 0.085, 0.04), 0.6, 0.0)
var _burnt := _mat(Color(0.10, 0.085, 0.08), 0.6, 0.7)


func _mat(color: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


func _flamer() -> void:
	var out := Node3D.new()
	out.name = "flamer"
	# the barrel: a pipe in a jacket with holes, and a wide burnt mouth
	_turned(out, "barrel", _steel, [[0.02, 0.0], [0.02, 0.017], [0.06, 0.017], [0.06, 0.012], [0.52, 0.012], [0.52, 0.0]], Vector3(0, 0.05, 0))
	_turned(out, "jacket", _steel, [[0.10, 0.012], [0.10, 0.021], [0.115, 0.023], [0.30, 0.023], [0.315, 0.021], [0.315, 0.012]], Vector3(0, 0.05, 0))
	for i in 4:
		_turned(out, "rib%d" % i, _burnt, [[0.34 + i * 0.028, 0.012], [0.341 + i * 0.028, 0.019], [0.349 + i * 0.028, 0.019], [0.35 + i * 0.028, 0.012]], Vector3(0, 0.05, 0))
	_turned(out, "mouth", _burnt, [[0.50, 0.013], [0.51, 0.021], [0.58, 0.026], [0.585, 0.024], [0.52, 0.010], [0.515, 0.0]], Vector3(0, 0.05, 0))
	# the little pipe that keeps a flame burning in front
	_turned(out, "pilot", _brass, [[0.16, 0.0], [0.16, 0.0045], [0.575, 0.0045], [0.58, 0.007], [0.60, 0.007], [0.60, 0.0]], Vector3(0, 0.018, 0))
	# fuel: two bottles under the back, and the gas that pushes it out
	for s: float in [-1.0, 1.0]:
		_turned(out, "bottle%d" % int(s), _red, [[-0.30, 0.0], [-0.297, 0.018], [-0.285, 0.030], [-0.265, 0.036], [-0.10, 0.036], [-0.082, 0.030], [-0.07, 0.016], [-0.05, 0.013], [-0.05, 0.0]], Vector3(0, 0.045, s * 0.038))
		_turned(out, "cap%d" % int(s), _brass, [[-0.062, 0.0], [-0.062, 0.018], [-0.04, 0.018], [-0.036, 0.008], [0.0, 0.008], [0.0, 0.0]], Vector3(0, 0.045, s * 0.038))
		_turned(out, "band%d" % int(s), _steel, [[-0.23, 0.036], [-0.23, 0.039], [-0.212, 0.039], [-0.212, 0.036]], Vector3(0, 0.045, s * 0.038))
	_turned(out, "gas", _steel, [[-0.26, 0.0], [-0.255, 0.014], [-0.24, 0.019], [-0.11, 0.019], [-0.095, 0.012], [-0.06, 0.008], [0.0, 0.008], [0.0, 0.0]], Vector3(0, 0.092, 0))
	_block(out, "valve", _steel, Vector3(0.02, 0.062, 0), Vector3(0.075, 0.062, 0.05))
	_block(out, "rail", _steel, Vector3(-0.12, 0.045, 0), Vector3(0.26, 0.016, 0.012))
	_turned(out, "gauge", _brass, [[-0.006, 0.0], [-0.006, 0.017], [0.006, 0.017], [0.006, 0.0]], Vector3(0.02, 0.105, 0), Basis(Vector3.UP, 0.0) * Basis(Vector3.BACK, PI * 0.35))
	# pistol grip with a trigger, and a wooden handle in front
	_block(out, "grip", _wood, Vector3(-0.022, -0.022, 0), Vector3(0.036, 0.105, 0.028), Basis(Vector3.BACK, -0.28))
	_block(out, "trigger", _steel, Vector3(0.025, 0.012, 0), Vector3(0.006, 0.028, 0.008), Basis(Vector3.BACK, 0.3))
	_block(out, "guard", _steel, Vector3(0.028, -0.004, 0), Vector3(0.055, 0.004, 0.010))
	_turned(out, "handle", _wood, [[0.20, 0.012], [0.205, 0.024], [0.22, 0.027], [0.36, 0.027], [0.375, 0.024], [0.38, 0.012]], Vector3(0, 0.018, 0))
	_hose(out, [Vector3(-0.02, 0.092, 0.012), Vector3(0.06, 0.12, 0.045), Vector3(0.12, 0.09, 0.05), Vector3(0.12, 0.055, 0.02)])
	_hose(out, [Vector3(0.0, 0.045, -0.038), Vector3(0.05, 0.02, -0.055), Vector3(0.10, 0.015, -0.045), Vector3(0.165, 0.018, -0.004)])
	_save(out, "flamer")


func _add(out: Node3D, name_: String, tool: SurfaceTool, mat: Material, at: Vector3, turn := Basis.IDENTITY) -> void:
	tool.index()
	tool.generate_normals()
	var m := MeshInstance3D.new()
	m.name = name_
	m.mesh = tool.commit()
	m.mesh.surface_set_material(0, mat)
	m.transform = Transform3D(turn, at)
	out.add_child(m)
	m.owner = out


## [x, radius] points turned around the X axis.
func _turned(out: Node3D, name_: String, mat: Material, line: Array, at: Vector3, turn := Basis.IDENTITY) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 20
	for i in line.size() - 1:
		tool.set_smooth_group(i if absf(line[i][1] - line[i + 1][1]) > 0.004 or i == 0 else 99)
		for k in sides:
			var corner := func(a: int, b: int) -> Vector3:
				var angle := TAU * (k + b) / sides
				return Vector3(line[i + a][0], cos(angle) * line[i + a][1], sin(angle) * line[i + a][1])
			for p: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				tool.add_vertex(corner.call(p.x, p.y))
	_add(out, name_, tool, mat, at, turn)


func _block(out: Node3D, name_: String, mat: Material, at: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size / 2
	var b := minf(minf(h.x, h.y), h.z) * 0.35
	# an eight-sided cross-section (bevelled along its longest edges), with smaller ends
	var ring := [Vector2(h.x - b, h.z), Vector2(h.x, h.z - b), Vector2(h.x, -h.z + b), Vector2(h.x - b, -h.z), Vector2(-h.x + b, -h.z), Vector2(-h.x, -h.z + b), Vector2(-h.x, h.z - b), Vector2(-h.x + b, h.z)]
	var rows := [[-h.y, 0.0], [-h.y, 1.0 - b / h.x * 0.5], [-h.y + b, 1.0], [h.y - b, 1.0], [h.y, 1.0 - b / h.x * 0.5], [h.y, 0.0]]
	for r in rows.size() - 1:
		for k in 8:
			tool.set_smooth_group(-1)
			for p: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var c: Vector2 = ring[(k + p.y) % 8] * rows[r + p.x][1]
				tool.add_vertex(Vector3(c.x, rows[r + p.x][0], c.y))
	_add(out, name_, tool, mat, at, turn)


func _hose(out: Node3D, way: Array) -> void:
	var curve := Curve3D.new()
	for i in way.size():
		var next: Vector3 = way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]
		curve.add_point(way[i], -next / 6.0, next / 6.0)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(1)
	var steps := 24
	var ring := func(i: int, k: int) -> Vector3:
		var xf := curve.sample_baked_with_rotation(curve.get_baked_length() * i / steps)
		return xf * (Vector3(cos(TAU * k / 8.0), sin(TAU * k / 8.0), 0) * 0.0055)
	for i in steps:
		for k in 8:
			for p: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				tool.add_vertex(ring.call(i + p.x, k + p.y))
	_add(out, "hose", tool, _rubber, Vector3.ZERO)
