class_name Splat
## Blood on things that the flowing blood cannot lie on: goods on a shelf, loose things, plates of food.

const MOST := 8


static func on(view: GeometryInstance3D, at: Vector3, size: float, moves := false) -> void:
	if not Settings.blood:
		return
	var look := view.material_overlay as ShaderMaterial
	if look == null:
		look = ShaderMaterial.new()
		look.shader = preload("res://gore/splat.gdshader")
		look.set_shader_parameter("moves", moves)
		look.set_meta("spots", PackedVector4Array())
		view.material_overlay = look
	var place := at
	if moves:
		place = view.global_transform.orthonormalized().affine_inverse() * at
	var spots: PackedVector4Array = look.get_meta("spots")
	if spots.size() >= MOST:
		spots.remove_at(0)
	spots.append(Vector4(place.x, place.y, place.z, size))
	look.set_meta("spots", spots)
	look.set_shader_parameter("count", spots.size())
	look.set_shader_parameter("spots", spots)


## Whatever stands in the way of a spray from here.
static func around(at: Vector3, dir: Vector3, amount: float) -> void:
	for room in Room.all:
		var here := room.global_transform.affine_inverse() * at
		if here.x < -1.0 or here.x > room.wide + 1.0 or here.z > 2.0 or here.z < -room.deep - 1.0 or absf(here.y - 1.2) > 3.0:
			continue
		for shelf in room.goods:
			var box := shelf.global_transform * shelf._box
			var near := at.clamp(box.position, box.end)
			if not _reached(at, near, dir):
				continue
			for view in shelf.get_children():
				if view is GeometryInstance3D:
					on(view, near, randf_range(0.22, 0.4) * minf(1.0 + amount * 0.3, 1.8))
		for piece in room.loose:
			if is_instance_valid(piece) and _reached(at, piece.global_position, dir):
				for view: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
					on(view, piece.global_position + (at - piece.global_position).normalized() * 0.1, 0.3, true)


static func _reached(from: Vector3, to: Vector3, dir: Vector3) -> bool:
	var away := to - from
	return away.length() < 0.35 or away.length() < 2.1 and away.normalized().dot(dir) > 0.72
