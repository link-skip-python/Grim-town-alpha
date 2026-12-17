class_name Person
## Shared by the player and the townspeople: their models, clothes and movements.

## Clothes that belong to their owner's neck and shoulders, and somebody whose head fits no other clothes.
const OWN := ["Female_Adult_01", "Female_Adult_11", "Female_Adult_03", "Female_Adult_06", "Female_Adult_17", "Sports_Female_02", "Male_Adult_19"]
const ONLY_OWN := ["Male_Adult_19"]

static var _dressed := {}         # "head+clothes" -> ArrayMesh


static var _infos := []


static func infos() -> Array:
	if _infos.is_empty():
		_infos = JSON.parse_string(FileAccess.get_file_as_string("res://people/people.json"))
	return _infos.duplicate(true)


static func info_of(name: String) -> Dictionary:
	if _infos.is_empty():
		infos()
	for info: Dictionary in _infos:
		if info.name == name:
			return info.duplicate(true)
	return {}


## Whose clothes fit: the same sex, and the same of the two body shapes.
static func wardrobe(name: String) -> Array[String]:
	var me := info_of(name)
	var out: Array[String] = []
	for info: Dictionary in infos():
		if info.name == name or (info.sex == me.sex and info.run_speed == me.run_speed and not info.name in OWN and not name in ONLY_OWN):
			out.append(info.name)
	return out


## The model of `name`, in the clothes of `clothes`.
static func build(name: String, clothes := "") -> Node3D:
	var model := _model(name, clothes)
	for view: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for s in view.mesh.get_surface_count():
			var mat := view.mesh.surface_get_material(s) as BaseMaterial3D
			if mat and mat.resource_name.ends_with("_head") and not mat.subsurf_scatter_enabled:
				mat.subsurf_scatter_enabled = true        # light goes into skin, and through ears
				mat.subsurf_scatter_skin_mode = true
				mat.subsurf_scatter_strength = 0.28
				mat.subsurf_scatter_transmittance_enabled = true
				mat.subsurf_scatter_transmittance_color = Color(0.65, 0.12, 0.05)
				mat.subsurf_scatter_transmittance_depth = 0.04
	return model


static func _model(name: String, clothes: String) -> Node3D:
	if clothes == "" or clothes == name:
		return load("res://people/%s.glb" % name).instantiate()
	var model: Node3D = load("res://people/%s.glb" % clothes).instantiate()
	var view: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var key := name + "+" + clothes
	if not _dressed.has(key):
		var other: Node3D = load("res://people/%s.glb" % name).instantiate()
		_dressed[key] = _dress(other.find_children("*", "MeshInstance3D", true, false)[0].mesh, view.mesh)
		other.free()
	view.mesh = _dressed[key]
	return model


## The body of one and the head and hair of another, made to fit at the neck and to have the same skin.
static func _dress(head: ArrayMesh, body: ArrayMesh) -> ArrayMesh:
	var mine := _seam(head)
	var theirs := _seam(body)
	var move := PackedVector3Array()
	for p in mine.ring:
		var best: Vector3 = theirs.ring[0]
		for q: Vector3 in theirs.ring:
			if q.distance_squared_to(p) < best.distance_squared_to(p):
				best = q
		move.append(best - p)
	var out := ArrayMesh.new()
	var arrays := body.surface_get_arrays(0)
	var ratio := Vector3.ONE
	for k in 3:
		ratio[k] = clampf(mine.skin[k] / maxf(theirs.skin[k], 0.01), 0.3, 3.0)
	var top := maxf(maxf(ratio.x, ratio.y), maxf(ratio.z, 1.0))
	var cloth: BaseMaterial3D = body.surface_get_material(0).duplicate()
	var image := _pixels(cloth)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colors := PackedColorArray()
	for uv in uvs:
		var like := _likeness(_pixel(image, uv), theirs.skin)
		var c := Vector3.ONE.lerp(ratio, like) / top
		colors.append(Color(c.x, c.y, c.z))
	arrays[Mesh.ARRAY_COLOR] = colors
	cloth.vertex_color_use_as_albedo = true
	cloth.albedo_color = Color(top, top, top)
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Body.CUSTOM_FORMAT)
	out.surface_set_material(0, cloth)
	for s in range(1, head.get_surface_count()):
		var a := head.surface_get_arrays(s)
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var rest: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
		for i in verts.size():
			var near := INF
			var which := 0
			for r in mine.ring.size():
				var d: float = mine.ring[r].distance_squared_to(verts[i])
				if d < near:
					near = d
					which = r
			var pull := 1.0 - smoothstep(0.0, 0.055, sqrt(near))
			if pull > 0.0:
				verts[i] += move[which] * pull
				for k in 3:
					rest[i * 4 + k] = verts[i][k]
		a[Mesh.ARRAY_VERTEX] = verts
		a[Mesh.ARRAY_CUSTOM0] = rest
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Body.CUSTOM_FORMAT)
		out.surface_set_material(s, head.surface_get_material(s))
	return out


## Where head and body meet, and the colour of the skin there.
static func _seam(mesh: ArrayMesh) -> Dictionary:
	var body := {}
	for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		body[v.snapped(Vector3.ONE * 0.0002)] = true
	var a := mesh.surface_get_arrays(1)
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var image := _pixels(mesh.surface_get_material(1))
	var ring: Array[Vector3] = []
	var face: Array[Vector3] = []
	var middle := Vector3(0, 1.455, -0.04) if _small(verts) else Vector3(0, 1.522, 0.01)
	for i in verts.size():
		if body.has(verts[i].snapped(Vector3.ONE * 0.0002)) and verts[i].distance_to(middle) < 0.15:
			ring.append(verts[i])
		var from := verts[i] - middle
		if from.y > 0.09 and from.y < 0.2 and from.z > 0.07:
			face.append(_pixel(image, a[Mesh.ARRAY_TEX_UV][i]))
	face.sort_custom(func(x: Vector3, y: Vector3) -> bool: return x.x + x.y + x.z < y.x + y.y + y.z)
	var skin := Vector3(0.3, 0.2, 0.15)
	if face.size() > 8:             # the middle of the range: no beards, no highlights
		skin = Vector3.ZERO
		for i in range(face.size() / 4, face.size() * 3 / 4):
			skin += face[i] / (face.size() * 3 / 4 - face.size() / 4)
	return {"ring": ring, "skin": skin}


static func _small(head: PackedVector3Array) -> bool:
	var top := 0.0
	for v in head:
		top = maxf(top, v.y)
	return top < 1.765


static func _pixels(material: BaseMaterial3D) -> Image:
	var image := material.albedo_texture.get_image()
	if image.is_compressed():
		image.decompress()
	return image


static func _pixel(image: Image, uv: Vector2) -> Vector3:
	var c := image.get_pixel(posmod(int(uv.x * image.get_width()), image.get_width()), posmod(int(uv.y * image.get_height()), image.get_height())).srgb_to_linear()
	return Vector3(c.r, c.g, c.b)


## 1 for the colour of somebody's skin in any light, 0 for cloth.
static func _likeness(c: Vector3, skin: Vector3) -> float:
	var sum := c.x + c.y + c.z
	if sum < 0.02:
		return 0.0
	var hue := (c / sum).distance_to(skin / (skin.x + skin.y + skin.z))
	var light := absf(log(sum / (skin.x + skin.y + skin.z)))
	return (1.0 - smoothstep(0.05, 0.11, hue)) * (1.0 - smoothstep(0.7, 1.2, light))


static func prepare_animations(body: Node) -> AnimationPlayer:
	var player: AnimationPlayer = body.find_child("AnimationPlayer", true, false)
	for anim in player.get_animation_list():
		if anim != "wave" and not anim.begins_with("getup"):
			player.get_animation(anim).loop_mode = Animation.LOOP_LINEAR
	teach(player)
	return player


static var _moves := {}            # what everybody can do: skeleton path and size -> AnimationLibrary
static var _speeds := {}


## Give somebody all the movements of tools/export_moves.py, as "moves/limp" and so on.
static func teach(player: AnimationPlayer) -> void:
	var skeleton: Skeleton3D = player.get_parent().find_children("*", "Skeleton3D", true, false)[0]
	var path := String(player.get_node(player.root_node).get_path_to(skeleton))
	var hips := skeleton.get_bone_rest(skeleton.find_bone("pelvis")).origin
	var key := "%s %.2f" % [path, hips.y]
	if not _moves.has(key):
		_moves[key] = _read_moves(path, hips)
		_moves[key].add_animation("lie", _lying(player.get_animation("idle"), path))
		_moves[key].add_animation("hands_up", _hands_up(player.get_animation("idle"), path, skeleton))
	player.add_animation_library("moves", _moves[key])


## Asleep on their back, breathing.
static func _lying(from: Animation, path: String) -> Animation:
	var out := Animation.new()
	out.length = 4.0
	out.loop_mode = Animation.LOOP_LINEAR
	for i in from.get_track_count():
		var type := from.track_get_type(i)
		if type != Animation.TYPE_POSITION_3D and type != Animation.TYPE_ROTATION_3D:
			continue
		var k := out.add_track(type)
		out.track_set_path(k, from.track_get_path(i))
		if type == Animation.TYPE_POSITION_3D:
			out.position_track_insert_key(k, 0.0, from.position_track_interpolate(i, 0.0))
			continue
		var turn := from.rotation_track_interpolate(i, 0.0)
		if String(from.track_get_path(i)) == path + ":pelvis":
			turn = Quaternion(Vector3.RIGHT, -PI / 2) * turn
		out.rotation_track_insert_key(k, 0.0, turn)
		if String(from.track_get_path(i)) == path + ":chest":
			out.rotation_track_insert_key(k, 1.7, turn * Quaternion(Vector3.RIGHT, -0.035))
			out.rotation_track_insert_key(k, 4.0, turn)
	return out


static func _hands_up(idle: Animation, path: String, skeleton: Skeleton3D) -> Animation:
	var out: Animation = idle.duplicate(true)
	out.loop_mode = Animation.LOOP_LINEAR
	for side: String in ["L", "R"]:
		var upper := skeleton.find_bone("upper_arm_" + side)
		var around := Quaternion.IDENTITY                 # how the shoulder is turned already
		var b := skeleton.get_bone_parent(upper)
		while b >= 0:
			var k := idle.find_track(path + ":" + skeleton.get_bone_name(b), Animation.TYPE_ROTATION_3D)
			if k >= 0:
				around = idle.rotation_track_interpolate(k, 0.0) * around
			b = skeleton.get_bone_parent(b)
		var s := signf(skeleton.get_bone_global_rest(upper).origin.x)
		var first := Quaternion(skeleton.get_bone_rest(skeleton.find_bone("forearm_" + side)).origin.normalized(), Vector3(s * 0.85, 0.22, 0.30).normalized())
		var second := Quaternion(skeleton.get_bone_rest(skeleton.find_bone("hand_" + side)).origin.normalized(), Vector3(-s * 0.12, 1.0, 0.12).normalized())
		for pair: Array in [["upper_arm_", around.inverse() * first], ["forearm_", first.inverse() * second], ["hand_", Quaternion.IDENTITY]]:
			var name := NodePath(path + ":" + pair[0] + side)
			var old := out.find_track(name, Animation.TYPE_ROTATION_3D)
			if old >= 0:
				out.remove_track(old)
			old = out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(old, name)
			out.rotation_track_insert_key(old, 0.0, pair[1])
	return out


static func moves() -> Dictionary:
	if _speeds.is_empty():
		var head: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://people/moves.json"))
		for name: String in head.moves:
			_speeds[name] = head.moves[name].speed
	return _speeds


static func _read_moves(path: String, hips: Vector3) -> AnimationLibrary:
	var head: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://people/moves.json"))
	var data := FileAccess.get_file_as_bytes("res://people/moves.bin")
	var out := AnimationLibrary.new()
	for name: String in head.moves:
		var move: Dictionary = head.moves[name]
		var anim := Animation.new()
		anim.length = move["keys"][-1]
		anim.loop_mode = Animation.LOOP_LINEAR if move.loop else Animation.LOOP_NONE
		var place := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(place, path + ":pelvis")
		for bone: String in head.bones:
			anim.track_set_path(anim.add_track(Animation.TYPE_ROTATION_3D), path + ":" + bone)
		var at := int(move.at) * 2
		var back := name == "crawl"          # that recording goes backwards: turn it round and play it from the end
		for key: float in move["keys"]:
			var time: float = anim.length - key if back else key
			var off := Vector3(data.decode_s16(at), data.decode_s16(at + 2), data.decode_s16(at + 4)) / 8000.0
			anim.position_track_insert_key(place, time, hips + (off * Vector3(-1, 1, -1) if back else off))
			at += 6
			for b in head.bones.size():
				var turn := Quaternion(data.decode_s16(at) / 32767.0, data.decode_s16(at + 2) / 32767.0, data.decode_s16(at + 4) / 32767.0, data.decode_s16(at + 6) / 32767.0).normalized()
				anim.rotation_track_insert_key(b + 1, time, Quaternion(Vector3.UP, PI) * turn if back and head.bones[b] == "pelvis" else turn)
				at += 8
		out.add_animation(name, anim)
	return out
