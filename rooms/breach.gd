class_name Breach
extends RefCounted
## A rocket against a wall between two rooms: a ragged hole that you can walk through. Every PC works it out for
## itself; the place of the explosion decides what the edge looks like, so it is the same everywhere.

const REACH := 1.9
const ROW := 0.17

static var _dice := RandomNumberGenerator.new()


static func open(room: Room, at: Vector3) -> void:
	var here := room.global_transform.affine_inverse() * at
	_dice.seed = hash((at * 50.0).round())
	var broke := false
	for e: Dictionary in room.breakable.duplicate():
		var half: Vector3 = e.size / 2
		var d: Vector3 = here - e.at
		var far := (d - d.clamp(-half, half)).length()
		if far > REACH - 0.3:
			continue
		room.breakable.erase(e)
		for look: Array in e.looks:                    # it was drawn together with others
			(look[0] as MultiMesh).set_instance_transform(look[1], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
		if is_instance_valid(e.body):
			e.body.queue_free()
		_cut(room, e, d, minf(1.25, sqrt(REACH * REACH - far * far)))
		broke = true
	if broke:
		room.merge()
		Acoustics.changed(true)
		Gore.here.sound("sounds/debris.mp3", at, 6.0, 0.8)


static func _cut(room: Room, e: Dictionary, d: Vector3, r: float) -> void:
	var size: Vector3 = e.size
	var along := 0 if size.x > size.z else 2
	var half := size / 2
	var u: float = d[along]
	var v := d.y
	var floor_: bool = v + half.y < 1.5 and e.at.y - half.y < 0.4           # down to the ground
	var top := -half.y
	var solid_from := -half.y
	var band := Vector2(INF, -INF)
	var rows := []
	while top < half.y - 0.01:
		var up := minf(top + ROW, half.y)
		var off := (top + up) / 2 - v
		var w := 0.0
		if off < 0.0 and floor_:
			w = r * maxf(0.8, sqrt(maxf(0.0, 1.0 - off * off / (r * r))))
		elif absf(off) < r:
			w = sqrt(r * r - off * off)
		if w > 0.0:
			band = Vector2(minf(band.x, top), maxf(band.y, up))
			rows.append([top, up, w])
		top = up
	if rows.is_empty():
		_piece(room, e, along, -half[along], half[along], -half.y, half.y)
		return
	solid_from = maxf(-half.y, band.x)
	_piece(room, e, along, -half[along], half[along], -half.y, solid_from)
	_piece(room, e, along, -half[along], half[along], band.y, half.y)
	var reach := r + 0.16
	_piece(room, e, along, -half[along], minf(u - reach, half[along]), band.x, band.y)
	_piece(room, e, along, maxf(u + reach, -half[along]), half[along], band.x, band.y)
	var brick := Room.plain(Color(0.23, 0.10, 0.07), 0.95)
	for row: Array in rows:
		for side: float in [-1.0, 1.0]:
			var a: float = u + side * (row[2] + _dice.randf_range(-0.13, 0.15))
			var b := u + side * reach
			_piece(room, e, along, clampf(minf(a, b), -half[along], half[along]), clampf(maxf(a, b), -half[along], half[along]), row[0], row[1])
			var c: float = a - side * _dice.randf_range(0.03, 0.13)              # the bricks stick out from under the plaster
			var x0 := clampf(minf(c, b), -half[along], half[along])
			var x1 := clampf(maxf(c, b), -half[along], half[along])
			if x1 - x0 > 0.02:
				var s := size * 0.55
				s[along] = x1 - x0
				s.y = row[1] - row[0] - 0.015
				var at: Vector3 = e.at
				at[along] += (x0 + x1) / 2
				at.y += (row[0] + row[1]) / 2
				room.box(at, s, brick)
	var push := Vector3.ZERO
	push[2 - along] = -signf(d[2 - along]) if d[2 - along] else 1.0
	for i in 12:
		var at: Vector3 = e.at
		at[along] += clampf(u + randfn(0, r * 0.5), -half[along], half[along])
		at.y += clampf(v + randfn(0, r * 0.5), -half.y, half.y)
		_rubble(room, at + push * 0.2, push, brick if i % 3 else e.mat)


static func _piece(room: Room, e: Dictionary, along: int, u0: float, u1: float, v0: float, v1: float) -> void:
	if u1 - u0 < 0.03 or v1 - v0 < 0.03:
		return
	var size: Vector3 = e.size
	size[along] = u1 - u0
	size.y = v1 - v0
	var at: Vector3 = e.at
	at[along] += (u0 + u1) / 2
	at.y += (v0 + v1) / 2
	room.wall_box(at, size, e.mat, e.other, e.right)


static func _rubble(room: Room, at: Vector3, push: Vector3, mat: Material) -> void:
	var piece := RigidBody3D.new()
	var size := Vector3(randf_range(0.08, 0.24), randf_range(0.05, 0.11), randf_range(0.08, 0.16))
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.visibility_range_end = 40.0
	piece.add_child(m)
	var shape := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	shape.shape = s
	piece.add_child(shape)
	piece.collision_layer = Gore.LAYER
	piece.collision_mask = Ragdoll.WORLD
	piece.mass = 1.5
	Gore.here.add_child(piece)
	piece.global_transform = room.global_transform * Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), at)
	piece.linear_velocity = room.global_basis * (push * randf_range(1.0, 6.0) + Vector3(randfn(0, 1.2), randf_range(0, 2.5), randfn(0, 1.2)))
	piece.angular_velocity = Vector3(randfn(0, 8), randfn(0, 8), randfn(0, 8))
	Gore.here.add_piece(piece)
