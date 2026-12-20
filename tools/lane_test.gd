extends "res://tools/gore_test.gd"
# Test: the new street, from outside and inside. With "dump" it writes what tools/bake_lane.py needs.
func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(6)
	Settings.police = false
	Settings.cam_text = false
	Settings.gray = FileAccess.file_exists(out + "/gray")
	Settings.brightness = 1.3
	Settings.upscaling = 5
	Settings.detail = 1.0
	Settings.shadows = 3
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	game.hud.visible = false
	if DisplayServer.get_name() == "headless" and FileAccess.file_exists(out + "/walk"):
		for r in Room.all:
			if r is Villa and r.number < 2:
				print("house ", r.number)
				await _walk_in(r)
		get_tree().quit()
		return
	if DisplayServer.get_name() == "headless":
		_dump()
		get_tree().quit()
		return
	add_child(cam)
	cam.fov = 70
	cam.attributes = pl.camera.attributes
	cam.make_current()
	pl.weapon.visible = false
	await wait(1.5)
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var views := [["street", Vector3(-5, 1.75, -94), Vector3(-60, 1.6, -95)], ["front", Vector3(-31, 1.7, -93), Vector3(-34, 1.6, -104)], ["drive", Vector3(-44, 1.7, -92.5), Vector3(-52, 1.5, -104)],
		["south", Vector3(-20, 1.7, -96.5), Vector3(-12, 1.6, -85)], ["above", Vector3(-8, 14, -78), Vector3(-40, 0, -100)], ["garden", Vector3(-26, 1.7, -113.6), Vector3(-38, 1.5, -112)]]
	var bush: Vector3 = Lane.shrubs[1]
	for name_: String in ["shrubs", "pushed"]:
		views.append([name_, bush + Vector3(0.9, 1.1, 1.7 if bush.z < -94.5 else -1.7), bush + Vector3(0, 0.3, 0)])
	var pot := Town.model("potted_plant_02")
	for m: MeshInstance3D in pot.find_children("*", "MeshInstance3D", true, false):
		print("plant ", m.name, " ", m.transform * m.get_aabb())
	views.append(["carport", Vector3(-38.6, 1.7, -105.0), Vector3(-39.9, 0.3, -112)])
	var v: Villa = null
	for r in Room.all:
		if r is Villa and (v == null or r.number == 1):
			v = r
	for one: Array in [["living", 0.7, 0.7, 5.0, 5.0], ["kitchen", 5.4, 4.6, 11.0, 0.6], ["window", 4.6, 4.9, 1.6, 0.0], ["bed", 4.6, 5.7, 1.2, 8.8], ["bath", 5.4, 5.7, 7.5, 8.8], ["study", 8.4, 5.7, 11.0, 8.6]]:
		views.append([one[0], v.global_transform * v.p(v._x(one[1]), one[2], 1.6), v.global_transform * v.p(v._x(one[3]), one[4], 1.2)])
	if Settings.gray:
		views = views.filter(func(one_: Array) -> bool: return one_[0] in ["street", "front", "living", "bed"])
	elif OS.has_environment("LANE_VIEWS"):              # only these
		views = views.filter(func(one_: Array) -> bool: return one_[0] in OS.get_environment("LANE_VIEWS").split(","))
	else:
		await _walk_in(v)
		cam.make_current()
	for view: Array in views:
		cam.look_at_from_position(view[1], view[2])
		if view[0] == "pushed":
			pl.set_physics_process(false)
			pl.global_position = bush + Vector3(0.12, 0, 0.1)
			pl.reset_physics_interpolation()
		await wait(0.9)
		var gpu := 0.0
		for i in 20:
			await get_tree().process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp) / 20.0
		print(view[0], " fps ", Engine.get_frames_per_second(), " gpu ms %.2f" % gpu, " vram MB %.0f" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), " calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		await snap(view[0])
	get_tree().quit()


## Through the front door and into every room, on foot.
func _walk_in(v: Villa) -> void:
	pl.camera.make_current()
	for to: Array in [["living room", 7.0, -2.0, 7.0, 2.0], ["bedroom", 4.3, 4.0, 4.3, 6.6], ["bathroom", 6.6, 4.0, 6.6, 6.4], ["study", 8.9, 4.0, 8.9, 6.4]]:
		var a: Vector3 = v.global_transform * v.p(v._x(to[1]), to[2], 0.1)
		var b: Vector3 = v.global_transform * v.p(v._x(to[3]), to[4], 0.1)
		pl.global_position = a
		pl.velocity = Vector3.ZERO
		pl.reset_physics_interpolation()
		pl.look_toward(b + Vector3(0, 1.6, 0))
		await wait(0.3)
		pl.look_toward(b + Vector3(0, 1.6, 0))             # now from the new place
		await wait(0.1)
		for pressed: bool in [true, false]:
			var e := InputEventKey.new()
			e.physical_keycode = KEY_W
			e.keycode = KEY_W
			e.pressed = pressed
			Input.parse_input_event(e)
			if pressed:
				for k in 8:
					await wait(0.3)
					var here := v.global_transform.affine_inverse() * pl.global_position - v.p(0, 0)
					var hits := []
					for c in pl.get_slide_collision_count():
						var o := pl.get_slide_collision(c).get_collider() as Node
						hits.append("%s of %s" % [o.name if o else "?", o.get_parent().name if o else "?"])
					print("   at ", here.snapped(Vector3.ONE * 0.1), " ", hits)
		print("into the ", to[0], ": ", "yes" if (pl.global_position - a).dot((b - a).normalized()) > a.distance_to(b) * 0.6 else "NO, stuck after %.1f m" % a.distance_to(pl.global_position))


func _mean(mat: Material) -> Color:
	if mat is ShaderMaterial:
		var c: Variant = mat.get_shader_parameter("colour")
		var t: Variant = mat.get_shader_parameter("tint")
		var k := Color(1, 1, 1) if not t is Vector3 else Color(t.x, t.y, t.z)
		return _picture(c) * k if c is Texture2D else Color(0.3, 0.3, 0.3)
	if mat is StandardMaterial3D:
		return _picture(mat.albedo_texture) * mat.albedo_color.srgb_to_linear() if mat.albedo_texture else mat.albedo_color.srgb_to_linear()
	return Color(0.4, 0.4, 0.4)


var _seen := {}
func _picture(t: Texture2D) -> Color:
	if t == null:
		return Color.WHITE
	if not _seen.has(t):
		var i := t.get_image().duplicate() as Image
		if i.is_compressed():
			i.decompress()
		i.clear_mipmaps()
		i.convert(Image.FORMAT_RGBA8)
		i.resize(32, 32, Image.INTERPOLATE_BILINEAR)
		var sum := Color(0, 0, 0, 0)
		for x in 32:
			for y in 32:
				sum += i.get_pixel(x, y).srgb_to_linear()
		_seen[t] = sum / 1024.0
	return _seen[t]


func _dump() -> void:
	var boxes := []
	var near := AABB(Vector3(-72, -2, -118), Vector3(96, 22, 48))
	var tris := PackedFloat32Array()
	for m: Node in game.find_children("*", "GeometryInstance3D", true, false):
		if m is MultiMeshInstance3D and m.has_meta("boxes"):
			var mm: MultiMesh = m.multimesh
			var c := _mean(m.get_meta("was"))
			var lit: bool = LaneLight._like(m.get_meta("was")) != null
			for i in mm.instance_count:
				var at: Transform3D = m.global_transform * (m.get_meta("at")[i] as Transform3D)
				boxes.append({"key": LaneLight.key(at), "o": [at.origin.x, at.origin.y, at.origin.z], "x": [at.basis.x.x, at.basis.x.y, at.basis.x.z], "y": [at.basis.y.x, at.basis.y.y, at.basis.y.z], "z": [at.basis.z.x, at.basis.z.y, at.basis.z.z], "c": [c.r, c.g, c.b], "lit": lit})
		elif m is MeshInstance3D and m.mesh and m.is_visible_in_tree() and not m is Pane and not m.get_parent() is Skeleton3D:
			if not near.has_point(m.global_position):
				continue
			var up: Node = m
			var moves := false
			while up and up != game:
				moves = moves or up is Npc or up is Car or up.has_meta("moves") or up is Player
				up = up.get_parent()
			if moves:
				continue
			for s in m.mesh.get_surface_count():
				var mat: Material = m.get_active_material(s)
				if mat and (mat is ShaderMaterial and mat.shader.resource_path.ends_with("leaves.gdshader") or mat is StandardMaterial3D and mat.emission_enabled):
					continue
				var a: Array = m.mesh.surface_get_arrays(s)
				var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var index: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(verts.size()))
				if m.mesh is ArrayMesh and (m.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
					continue
				var c := _mean(mat)
				for i in range(0, index.size() - 2, 3):
					for k in 3:
						var v: Vector3 = m.global_transform * verts[index[i + k]]
						tris.append_array([v.x, v.y, v.z])
					tris.append_array([c.r, c.g, c.b])
	FileAccess.open(out + "/lane.json", FileAccess.WRITE).store_string(JSON.stringify(boxes))
	FileAccess.open(out + "/lane.bin", FileAccess.WRITE).store_buffer(tris.to_byte_array())
	var rooms := []
	for r in Room.all:
		if r is Villa:
			var a: Vector3 = r.global_transform * r.p(0.1, 0.1, 0.0)
			var b: Vector3 = r.global_transform * r.p(r.wide - 0.1, r.deep - 0.1, r.tall)
			rooms.append([minf(a.x, b.x), a.y, minf(a.z, b.z), maxf(a.x, b.x), b.y, maxf(a.z, b.z)])
	FileAccess.open(out + "/rooms.json", FileAccess.WRITE).store_string(JSON.stringify(rooms))
	print("boxes ", boxes.size(), " triangles ", tris.size() / 12)
