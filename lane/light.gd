class_name LaneLight
## The light of the new street, worked out ahead in Blender (tools/bake_lane.py): how much of the sky every spot sees, and what
## the sun throws back from walls, floors and grass. The sun itself, lamps and shadows of people stay live.
## Every side of every box has its place in the two pictures. The boxes are found by where they are, see key().

const RECTS := "res://lane/rects.json"
static var _rects := {}                 # key -> [row of the table]
static var _table: ImageTexture
static var _mats := {}
static var _sky: Texture2D
static var _sun: Texture2D
static var missing := 0


static func ready() -> bool:
	if _table == null and _rects.is_empty() and FileAccess.file_exists(RECTS) and ResourceLoader.exists("res://lane/sky_light.exr"):
		var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RECTS))
		var rows: Array = all.rects
		var picture := Image.create_empty(6, rows.size(), false, Image.FORMAT_RGBAF)
		for i in rows.size():
			for f in 6:
				var r: Array = rows[i][f]
				picture.set_pixel(f, i, Color(r[0], r[1], r[2], r[3]))
		_table = ImageTexture.create_from_image(picture)
		for i in all.keys.size():
			_rects[all.keys[i]] = i
		_sky = load("res://lane/sky_light.exr")
		_sun = load("res://lane/sun_light.exr")
	return _table != null


static func key(at: Transform3D) -> String:
	var s := at.basis.get_scale()
	var o := at.origin
	return "%d %d %d %d %d %d" % [roundi(o.x * 200.0), roundi(o.y * 200.0), roundi(o.z * 200.0), roundi(s.x * 200.0), roundi(s.y * 200.0), roundi(s.z * 200.0)]


## Gives a heap of boxes its light. What shines or is made of metal stays as it is.
static func dress(all: GeometryInstance3D, mat: Material) -> void:
	if not all is MultiMeshInstance3D:
		return
	all.set_meta("boxes", true)
	all.set_meta("was", mat)
	if not ready():
		return
	var new := _like(mat)
	if new == null:
		return
	var old := (all as MultiMeshInstance3D).multimesh
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = old.mesh
	many.instance_count = old.instance_count
	var whole := all.global_transform
	var places: Array = all.get_meta("at")
	for i in old.instance_count:
		var at: Transform3D = places[i]
		many.set_instance_transform(i, at)
		var row: int = _rects.get(key(whole * at), -1)
		missing += int(row < 0)
		many.set_instance_custom_data(i, Color(row, 0, 0, 0))
	for room in Room.all:                     # walls that can break know where they are drawn
		for wall: Dictionary in room.breakable:
			for look: Array in wall.looks:
				if look[0] == old:
					look[0] = many
	(all as MultiMeshInstance3D).multimesh = many
	all.material_override = new


static func _like(mat: Material) -> Material:
	if _mats.has(mat):
		return _mats[mat]
	var new: ShaderMaterial = null
	if mat is StandardMaterial3D and not mat.emission_enabled and (mat.metallic < 0.5 or mat.metallic_texture):
		new = ShaderMaterial.new()
		new.shader = preload("res://lane/baked.gdshader")
		new.set_shader_parameter("colour", mat.albedo_texture)
		new.set_shader_parameter("tint", Vector3(mat.albedo_color.srgb_to_linear().r, mat.albedo_color.srgb_to_linear().g, mat.albedo_color.srgb_to_linear().b))
		new.set_shader_parameter("rough_map", mat.roughness_texture)
		new.set_shader_parameter("rough", mat.roughness)
		new.set_shader_parameter("rough_channel", [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 0, 0, 1), Vector4(0.33, 0.33, 0.34, 0)][mat.roughness_texture_channel])
		new.set_shader_parameter("bumps", mat.normal_texture)
		new.set_shader_parameter("bump", mat.normal_scale if mat.normal_enabled else 0.0)
		new.set_shader_parameter("size", 1.0 / mat.uv1_scale.x)
		new.set_shader_parameter("weather", mat.get_meta("weather", 0.0))
		new.set_shader_parameter("uneven", mat.get_meta("uneven", 0.0))
	elif mat is ShaderMaterial and mat.shader.resource_path.ends_with("look/ground.gdshader"):
		new = ShaderMaterial.new()
		new.shader = preload("res://lane/ground_baked.gdshader")
		for u: Dictionary in mat.shader.get_shader_uniform_list():
			var v: Variant = mat.get_shader_parameter(u.name)
			if v != null:
				new.set_shader_parameter(u.name, v)
		Town.wet.append(new)
	if new:
		new.set_shader_parameter("places", _table)
		new.set_shader_parameter("sky_light", _sky)
		new.set_shader_parameter("sun_light", _sun)
	_mats[mat] = new
	return new


static func forget() -> void:
	_mats.clear()
	missing = 0
