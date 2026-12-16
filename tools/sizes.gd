extends SceneTree
# Prints how big every prop is:  godot --headless --path . -s tools/sizes.gd
func _init() -> void:
	for file in DirAccess.get_files_at("res://props"):
		if not file.ends_with(".glb"):
			continue
		var n: Node3D = load("res://props/" + file).instantiate()
		var box := AABB()
		var first := true
		var count := 0
		var meshes := n.find_children("*", "MeshInstance3D", true, false)
		var line := ""
		for m: MeshInstance3D in meshes:
			var xf := m.transform
			var p := m.get_parent()
			while p and p != n:
				xf = p.transform * xf
				p = p.get_parent()
			var b := xf * m.get_aabb()
			if meshes.size() > 1 and meshes.size() < 10:
				line += "  %s[%.2v %.2v]" % [m.name, b.position, b.end]
			box = b if first else box.merge(b)
			first = false
			for s in m.mesh.get_surface_count():
				count += m.mesh.surface_get_array_index_len(s) / 3
		print("%s  %.2v .. %.2v  n%d t%d%s" % [file.get_basename(), box.position, box.end, meshes.size(), count, line])
		n.free()
	quit()
