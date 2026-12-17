extends Node
# Test: what uses the memory?
#   godot --path . res://tools/ram_test.tscn -- <output folder>
func mb(what: String) -> void:
	print(what, " ram ", OS.get_static_memory_usage() / 1048576, " textures ", int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576), " buffers ", int(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576), " nodes ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var got := []
	OS.execute("powershell", ["-NoProfile", "-Command", "$p=Get-Process -Id %d; [int]($p.WorkingSet64/1MB); [int]($p.PrivateMemorySize64/1MB)" % OS.get_process_id()], got)
	print("   windows: in ram, reserved ", str(got[0]).split("\r\n", false))
func _ready() -> void:
	mb("start")
	var infos := Person.infos()
	mb("infos")
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	mb("town")
	while not game.ready_to_play:
		await get_tree().process_frame
	mb("game")
	await get_tree().create_timer(6.0).timeout
	mb("game after 6 s")
	var out := {}
	for m: MeshInstance3D in game.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or out.has(m.mesh): continue
		var n := 0
		if m.mesh is ArrayMesh:
			for s in m.mesh.get_surface_count(): n += m.mesh.surface_get_array_len(s)
		out[m.mesh] = [n, m.mesh.get_blend_shape_count() if m.mesh is ArrayMesh else 0, str(game.get_path_to(m)).right(50)]
	var v := out.values()
	v.sort_custom(func(a: Array, b: Array) -> bool: return a[0] * (1 + a[1]) > b[0] * (1 + b[1]))
	print("meshes ", v.size(), " vertices ", v.reduce(func(s: int, x: Array) -> int: return s + x[0] * (1 + x[1]), 0), " ", v.slice(0, 8))
	# every texture on a surface, once
	var seen := {}
	for m: MeshInstance3D in game.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null: continue
		for s in m.mesh.get_surface_count():
			for mat: Material in [m.mesh.surface_get_material(s), m.get_surface_override_material(s), m.material_override, m.material_overlay]:
				if mat == null: continue
				for q: Dictionary in mat.get_property_list():
					if q.type != TYPE_OBJECT: continue
					var t = mat.get(q.name)
					if t is Texture2D and not seen.has(t):
						var i: Image = t.get_image()
						seen[t] = [i.get_data_size() / 1048576.0 if i else 0.0, "%dx%d" % [t.get_width(), t.get_height()], i.get_format() if i else -1, t.resource_path.get_file(), str(game.get_path_to(m)).left(24)]
	var ts := seen.values()
	ts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("textures ", ts.size(), " MB ", ts.reduce(func(s: float, x: Array) -> float: return s + x[0], 0.0))
	var by := {}
	for t: Array in ts:
		var k := "%s f%d" % [t[1], t[2]]
		by[k] = [by.get(k, [0, 0.0])[0] + 1, by.get(k, [0, 0.0])[1] + t[0]]
	print("by size ", by)
	for t: Array in ts.slice(0, 14): print("T ", t)
	get_tree().quit()
