extends "res://tools/export_guns.gd"
# Makes the newer weapons: revolver, smg, mg, sniper, chainsaw, laser, bat, spiked_bat, axe, grenade and switchblade.glb.
#   godot --path . res://tools/export_guns2.tscn -- <folder with the unpacked library models> <folder with the Poly Haven ones>

const FORWARD := Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0))        # -Z becomes +X
const BACK := Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, -1))          # the other way round
const UPRIGHT := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))     # +Y becomes +X


func _ready() -> void:
	from = OS.get_cmdline_user_args()[0]
	var haven := OS.get_cmdline_user_args()[1]
	_parts_of("revolver", from + "/revolver.glb", {"trigger": [3], "hammer": [2], "drum": [12, 13, 14]}, [], FORWARD, 1.0)
	_parts_of("smg", from + "/smg.glb", {"magazine": [2]}, [], FORWARD, 1.0, Vector3.ZERO, func(c: Vector3) -> bool: return c.y < 0.005)
	_parts_of("mg", from + "/mg.glb", {}, [1, 2, 3, 4], BACK, 1.0, Vector3(0, -0.2, 0.195))
	_parts_of("sniper", from + "/sniper.glb", {"bolt": [27], "magazine": [14]}, [], FORWARD, 0.034)
	_parts_of("chainsaw", from + "/chainsaw.glb", {}, [], BACK * FORWARD, 0.061, Vector3(0, -0.13, -0.02))
	_parts_of("laser", from + "/laser.glb", {}, [], FORWARD, 0.115)
	_parts_of("bat", haven + "/baseball_bat/baseball_bat.gltf", {}, [], UPRIGHT, 1.0)
	_parts_of("axe", haven + "/wooden_axe_03/wooden_axe_03.gltf", {}, [], UPRIGHT, 1.0)
	_parts_of("grenade", haven + "/stick_grenade/stick_grenade.gltf", {}, [], UPRIGHT, 1.0)
	_spiked(haven)
	_switchblade()
	_red_dot()
	get_tree().quit()


## The bat again, with nails through the thick end.
func _spiked(haven: String) -> void:
	var out := _parts_of("spiked_bat", haven + "/baseball_bat/baseball_bat.gltf", {}, [], UPRIGHT, 1.0, Vector3.ZERO, Callable(), false)
	var rusty := _mat(Color(0.20, 0.13, 0.10), 0.55, 0.8)
	seed(4)
	for i in 26:
		var x := 0.36 + 0.265 * i / 26.0
		var turn := Basis(Vector3.RIGHT, i * 2.4 + randf_range(-0.3, 0.3)) * Basis(Vector3.BACK, PI / 2 + randf_range(-0.22, 0.22))
		var long := randf_range(0.055, 0.072)
		_turned(out, "nail%d" % i, rusty, [[-long + 0.012, 0.0], [-long + 0.012, 0.0052], [-long + 0.015, 0.0052], [-long + 0.015, 0.0021], [long - 0.012, 0.0019], [long, 0.0]], Vector3(x, 0, 0), turn)
	_save(out, "spiked_bat")


## Folded to one side; the part "blade" turns about its own place (Z) to come out.
func _switchblade() -> void:
	var out := Node3D.new()
	out.name = "switchblade"
	var steel := _mat(Color(0.62, 0.63, 0.65), 0.22, 1.0)
	var dark := _mat(Color(0.035, 0.03, 0.03), 0.35, 0.1)
	var bolster := _mat(Color(0.5, 0.5, 0.5), 0.3, 1.0)
	var flat := Basis(Vector3.BACK, -PI / 2)                  # _block is tall: this lays it along X
	for side: float in [-1.0, 1.0]:
		_block(out, "scale%d" % int(side), dark, Vector3(0, 0, side * 0.0052), Vector3(0.019, 0.082, 0.0055), flat)
		_block(out, "end%d" % int(side), bolster, Vector3(0.050, 0, side * 0.0052), Vector3(0.0195, 0.020, 0.0062), flat)
		_block(out, "butt%d" % int(side), bolster, Vector3(-0.048, 0, side * 0.0052), Vector3(0.0185, 0.016, 0.0062), flat)
		for x: float in [-0.025, 0.02]:
			_turned(out, "pin%d%d" % [int(side), int(x * 1000)], bolster, [[-0.0005, 0.0], [-0.0005, 0.0018], [0.0005, 0.0018], [0.0005, 0.0]], Vector3(x, 0, side * 0.0081), Basis(Vector3.UP, PI / 2))
	_block(out, "back", steel, Vector3(-0.004, -0.0078, 0), Vector3(0.002, 0.10, 0.005), flat)
	_turned(out, "button", bolster, [[-0.0012, 0.0], [-0.0012, 0.0032], [0.0012, 0.0028], [0.0012, 0.0]], Vector3(0.034, 0.001, 0.0086), Basis(Vector3.UP, -PI / 2))
	_turned(out, "pivot", bolster, [[-0.0092, 0.0], [-0.0092, 0.0034], [0.0092, 0.0034], [0.0092, 0.0]], Vector3(0.052, 0, 0), Basis(Vector3.UP, PI / 2))
	for side: float in [-1.0, 1.0]:                           # the two little guards
		_block(out, "guard%d" % int(side), bolster, Vector3(0.058, side * 0.0125, 0), Vector3(0.004, 0.010, 0.008))
	# the blade: back edge on top, cutting edge below, a long point
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := [[0.0, 0.006, -0.006], [0.012, 0.0072, -0.0078], [0.070, 0.0070, -0.0078], [0.088, 0.0050, -0.0062], [0.100, 0.0022, -0.0035], [0.109, -0.0006, -0.0008]]
	for side: float in [1.0, -1.0]:
		tool.set_smooth_group(-1)
		for i in rows.size() - 1:
			var a: Array = rows[i]
			var b: Array = rows[i + 1]
			var lines := []
			for r: Array in [a, b]:
				var thick := 0.0016 * (1.0 if r[0] < 0.08 else 0.6 if r[0] < 0.105 else 0.1)
				var mid := lerpf(r[1], r[2], 0.45)
				lines.append([Vector3(r[0], r[1], side * thick), Vector3(r[0], mid, side * thick), Vector3(r[0], r[2], 0)])
			for k in 2:
				var quad := [lines[0][k], lines[1][k], lines[1][k + 1], lines[0][k + 1]]
				for n: int in ([0, 1, 2, 0, 2, 3] if side > 0 else [0, 2, 1, 0, 3, 2]):
					tool.add_vertex(quad[n])
			if side > 0:                                          # the flat back
				var other := func(v: Vector3) -> Vector3: return Vector3(v.x, v.y, -v.z)
				for v: Vector3 in [lines[0][0], other.call(lines[0][0]), lines[1][0], lines[1][0], other.call(lines[0][0]), other.call(lines[1][0])]:
					tool.add_vertex(v)
	_add(out, "blade", tool, steel, Vector3(0.052, 0, 0))
	_save(out, "switchblade")


## A small tube with a window; the dot itself is drawn by the game.
func _red_dot() -> void:
	var out := Node3D.new()
	out.name = "red_dot"
	var black := _mat(Color(0.03, 0.03, 0.032), 0.5, 0.4)
	_block(out, "foot", black, Vector3(0, 0.006, 0), Vector3(0.022, 0.06, 0.012), Basis(Vector3.BACK, -PI / 2) * Basis(Vector3.UP, PI / 2))
	_turned(out, "tube", black, [[-0.034, 0.0135], [-0.034, 0.0175], [-0.024, 0.0180], [-0.018, 0.0160], [0.016, 0.0160], [0.022, 0.0182], [0.034, 0.0182], [0.034, 0.0135]], Vector3(0, 0.030, 0))
	_turned(out, "inside", _mat(Color(0.01, 0.01, 0.01), 0.9, 0.0), [[0.034, 0.0135], [-0.034, 0.0135]], Vector3(0, 0.030, 0))
	_turned(out, "knob", black, [[0.0, 0.007], [0.008, 0.007], [0.009, 0.006], [0.009, 0.0]], Vector3(0, 0.045, 0), Basis(Vector3.BACK, PI / 2))
	_turned(out, "knob2", black, [[0.0, 0.007], [0.008, 0.007], [0.009, 0.006], [0.009, 0.0]], Vector3(0, 0.030, 0.015), Basis(Vector3.UP, -PI / 2))
	_save(out, "red_dot")


## `moving`: name -> numbers of meshes; everything else but `out_` becomes "body". `only`: the triangles that really move.
func _parts_of(name_: String, file: String, moving: Dictionary, out_: Array, turn: Basis, size: float, by := Vector3.ZERO, only := Callable(), save := true) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(file, state)
	var scene := doc.generate_scene(state)
	add_child(scene)
	var all := scene.find_children("*", "MeshInstance3D", true, false)
	var groups := {"body": []}
	for i in all.size():
		var group := "body"
		for part: String in moving:
			if i in moving[part]:
				group = part
		if not i in out_:
			groups.get_or_add(group, []).append(all[i])
			if group != "body" and only.is_valid():
				groups.body.append(all[i])
	var out := Node3D.new()
	out.name = name_
	for part: String in groups:
		var by_mat := {}
		for source: MeshInstance3D in groups[part]:
			for s in source.mesh.get_surface_count():
				by_mat.get_or_add(source.get_active_material(s), []).append([source, s])
		var mesh := ArrayMesh.new()
		for mat: Material in by_mat:
			var tool := SurfaceTool.new()
			for pair: Array in by_mat[mat]:
				var place: Transform3D = Transform3D(turn.scaled(Vector3.ONE * size), by) * pair[0].global_transform
				if only.is_valid() and groups.values().filter(func(g: Array) -> bool: return pair[0] in g).size() > 1:
					tool.append_from(_some(pair[0].mesh, pair[1], place, only, part != "body"), 0, place)
				else:
					tool.append_from(pair[0].mesh, pair[1], place)
			tool.commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		var m := MeshInstance3D.new()
		m.name = part
		m.mesh = mesh
		out.add_child(m)
		m.owner = out
	if save:
		_save(out, name_)
	scene.queue_free()
	return out


## Only those triangles of it whose middle passes the test, or only the others.
func _some(mesh: Mesh, surface: int, place: Transform3D, test: Callable, yes: bool) -> ArrayMesh:
	var data := mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var keep := PackedInt32Array()
	var index: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	for i in range(0, index.size(), 3):
		if test.call(place * ((points[index[i]] + points[index[i + 1]] + points[index[i + 2]]) / 3.0)) == yes:
			keep.append_array([index[i], index[i + 1], index[i + 2]])
	data[Mesh.ARRAY_INDEX] = keep
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return out
