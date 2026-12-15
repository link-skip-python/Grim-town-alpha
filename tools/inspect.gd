extends SceneTree
func box(n: Node, xf: Transform3D, out: Array) -> void:
	if n is Node3D: xf = xf * n.transform
	if n is MeshInstance3D: out.append([n.name, xf * n.get_aabb(), n.mesh.get_faces().size() / 3])
	for c in n.get_children(): box(c, xf, out)
func _init() -> void:
	run.call_deferred()
func run() -> void:
	for dir in ["res://props", "res://textures", "res://people"]:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".glb"): continue
			var ps = load(dir + "/" + f)
			if ps == null:
				print("MISSING ", f); continue
			var s = ps.instantiate()
			var out := []; box(s, Transform3D(), out)
			print("== ", f)
			if dir != "res://people" or f.begins_with("Male_Adult_05"):
				for o in out: print("  ", o[0], " pos ", o[1].position.snapped(Vector3.ONE*0.01), " size ", o[1].size.snapped(Vector3.ONE*0.01), " tris ", o[2])
			var ap = s.find_child("AnimationPlayer", true, false)
			if ap: print("  anims ", ap.get_animation_list())
			s.free()
	quit()
