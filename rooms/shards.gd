class_name Shards
extends Node3D
## Pieces of glass that fall: each has its own shape and turns, tips over, breaks again and stays where it ends up.

const MOST := 260               # moving at once
const KEPT := 36                # heaps that stay

static var here: Shards
static var _look: StandardMaterial3D


class Piece:
	var shape := PackedVector2Array()
	var at := Vector3.ZERO
	var turned := Basis.IDENTITY
	var speed := Vector3.ZERO
	var spin := Vector3.ZERO
	var wide := 0.004
	var red := false
	var broke := 0
	var age := 0.0
	var calm := 0
	var up := Vector3.ZERO          # the ground below, as it was found last: none yet
	var ground := Vector3.ZERO
	var seen := Vector3.ZERO        # from where
	var looks := 0                  # steps until it looks again
	var node: MeshInstance3D


var _moving: Array[Piece] = []
var _still: Array[Piece] = []
var _heaps: Array[MeshInstance3D] = []
var _quiet := 0.0
var _since := 0.0


static func get_here() -> Shards:
	if not is_instance_valid(here) or not here.is_inside_tree():
		here = Shards.new()
		Gore.here.get_parent().add_child(here)
	return here


## A piece of a window (its outline in the plane of the window) comes loose.
func drop(outline: PackedVector2Array, window: Transform3D, speed: Vector3, spin: Vector3, red := false, broke := 0) -> void:
	if outline.size() < 3 or _moving.size() >= MOST:
		return
	var mid := middle(outline)
	var one := Piece.new()
	for p in outline:
		one.shape.append(p - mid)
		one.wide = maxf(one.wide, p.distance_to(mid))
	one.at = window * Vector3(mid.x, mid.y, 0)
	one.turned = window.basis.orthonormalized()
	one.speed = speed
	one.spin = spin
	one.red = red
	one.broke = broke
	one.node = MeshInstance3D.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_build(tool, one, Transform3D.IDENTITY)
	one.node.mesh = tool.commit()
	one.node.material_override = look()
	one.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(one.node)
	one.node.global_transform = Transform3D(one.turned, one.at)
	_moving.append(one)


static func middle(shape: PackedVector2Array) -> Vector2:
	var mid := Vector2.ZERO
	for p in shape:
		mid += p
	return mid / shape.size()


static func area(shape: PackedVector2Array) -> float:
	var sum := 0.0
	for i in shape.size():
		sum += shape[i].cross(shape[(i + 1) % shape.size()])
	return absf(sum) / 2


static func look() -> StandardMaterial3D:
	if _look == null:
		_look = StandardMaterial3D.new()
		_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_look.vertex_color_use_as_albedo = true
		_look.roughness = 0.05
		_look.metallic_specular = 0.8
		_look.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _look


## A face, and the edge that catches the light.
static func _build(tool: SurfaceTool, one: Piece, where: Transform3D) -> void:
	var n := one.shape.size()
	var thick := 0.0022
	var face := Color(0.16, 0.006, 0.004, 0.88) if one.red else Color(0.66, 0.78, 0.75, 0.17)
	var edge := Color(0.20, 0.01, 0.008, 0.95) if one.red else Color(0.70, 0.92, 0.86, 0.62)
	tool.set_color(face)
	tool.set_normal((where.basis * Vector3.BACK).normalized())
	for i in range(1, n - 1):
		for p: Vector2 in [one.shape[0], one.shape[i], one.shape[i + 1]]:
			tool.add_vertex(where * Vector3(p.x, p.y, thick))
	tool.set_color(edge)
	for i in n:
		var a := one.shape[i]
		var b := one.shape[(i + 1) % n]
		var out := (b - a).orthogonal().normalized()
		tool.set_normal((where.basis * Vector3(out.x, out.y, 0.3)).normalized())
		var a1 := where * Vector3(a.x, a.y, -thick)
		var a2 := where * Vector3(a.x, a.y, thick)
		var b1 := where * Vector3(b.x, b.y, -thick)
		var b2 := where * Vector3(b.x, b.y, thick)
		for p: Vector3 in [a1, b1, b2, a1, b2, a2]:
			tool.add_vertex(p)


var cost := 0                    # microseconds, for the tests


func _physics_process(delta: float) -> void:
	var started := Time.get_ticks_usec()
	_run(delta)
	cost = Time.get_ticks_usec() - started


func _run(delta: float) -> void:
	_quiet -= delta
	_since += delta
	if _still.size() > 0 and (_moving.is_empty() or _still.size() > 60 or _since > 3.0):
		_settle()
	if _moving.is_empty():
		return
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = Ragdoll.WORLD
	var left: Array[Piece] = []
	var before := _moving
	_moving = left                       # what breaks off now joins these
	for one in before:
		if _step(one, delta, space, ray):
			left.append(one)


## One small step; false when this one lies still or is gone.
func _step(one: Piece, delta: float, space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D) -> bool:
	one.age += delta
	one.speed.y -= 9.8 * delta
	var flat := one.turned.z
	one.speed -= flat * one.speed.dot(flat) * minf(0.08 * one.speed.length() * delta, 0.5)      # the air, on its flat side
	one.at += one.speed * delta
	var fast := one.spin.length()
	if fast > 0.01:
		one.turned = (Basis(one.spin / fast, minf(fast * delta, 1.0)) * one.turned).orthonormalized()
	one.looks -= 1
	if one.looks <= 0 or absf(one.at.x - one.seen.x) + absf(one.at.z - one.seen.z) > 0.09:       # rays are dear
		one.looks = 20
		one.seen = one.at
		ray.from = one.at + Vector3(0, 0.06 - minf(one.speed.y, 0.0) * delta, 0)
		ray.to = one.at - Vector3(0, 12.0, 0)
		var found := space.intersect_ray(ray)
		one.up = found.normal if found and (found.normal as Vector3).y > 0.3 else Vector3.ZERO
		one.ground = found.position if found else Vector3.ZERO
	var up := one.up
	if up != Vector3.ZERO and (one.at - one.ground).dot(up) < one.wide + 0.004:
		var floor_ := one.ground + up * 0.003
		var deepest := 0.0
		var arm := Vector3.ZERO
		for p in one.shape:
			var r := one.turned * Vector3(p.x, p.y, 0)
			var deep := (floor_ - one.at - r).dot(up)
			if deep > deepest:
				deepest = deep
				arm = r
		if deepest > 0.0:
			one.at += up * deepest
			var touch := one.speed + one.spin.cross(arm)
			var into := -touch.dot(up)
			if into > 1.9 and one.wide > 0.055 and one.broke < 2 and _moving.size() < MOST - 8:
				_break(one, arm, into)
				return false
			if into > 0.0:
				if into > 0.9:
					_tinkle(one, into)
				var heavy := maxf(one.wide * one.wide * 0.3, 1e-5)
				var lever := arm.cross(up)
				var push := (1.22 if into > 0.6 else 1.0) * into / (1.0 + lever.length_squared() / heavy)
				one.speed += up * push
				one.spin += lever * push / heavy
				var slide := touch + up * into
				var slip := slide.length()
				if slip > 0.001:
					var hold := -slide / slip * minf(push * 0.45, slip * 0.4)
					one.speed += hold
					one.spin += arm.cross(hold) / heavy
				one.spin = one.spin.limit_length(40.0)
			one.spin *= 0.95
			if absf(one.turned.z.dot(up)) > 0.93 and one.speed.length() < 0.7:
				one.calm += 1
				one.spin *= 0.8
			if one.calm > 5 or one.age > 5.0:
				_lay(one, up, floor_)
				return false
	elif one.age > 8.0:
		one.node.queue_free()
		return false
	one.node.global_transform = Transform3D(one.turned, one.at)
	return true


func _lay(one: Piece, up: Vector3, floor_: Vector3) -> void:
	var z := one.turned.z if one.turned.z.dot(up) > 0.0 else -one.turned.z
	var between := z.cross(up)
	if between.length() > 0.001:
		one.turned = (Basis(between.normalized(), z.angle_to(up)) * one.turned).orthonormalized()
	one.at += up * ((floor_ - one.at).dot(up) + randf_range(0.0, 0.004))       # some lie on others
	one.node.global_transform = Transform3D(one.turned, one.at)
	_still.append(one)


## Hits the ground too hard: two to four smaller ones.
func _break(one: Piece, arm: Vector3, hard: float) -> void:
	_tinkle(one, hard)
	var local := one.turned.inverse() * arm
	var from := Vector2(local.x, local.y)
	var parts: Array[PackedVector2Array] = [one.shape]
	for i in (1 if one.wide < 0.10 else 2 if one.wide < 0.25 else 3):
		var next: Array[PackedVector2Array] = []
		var through := from * randf_range(-0.2, 0.7)
		var way := Vector2.from_angle(from.angle() + randfn(0.0, 0.7) + (PI / 2 if i == 1 else 0.0))
		for part in parts:
			next.append_array(cut(part, through, way))
		parts = next
	for part in parts:
		var mid := middle(part)
		var off := one.turned * Vector3(mid.x, mid.y, 0)
		var away := Vector3(off.x, 0, off.z).normalized() * randf_range(0.1, 0.9)
		var speed := one.speed * Vector3(0.7, 0.0, 0.7) + away + Vector3(randfn(0, 0.2), hard * randf_range(0.03, 0.22), randfn(0, 0.2))
		drop(part, Transform3D(one.turned, one.at), speed, one.spin * 0.4 + Vector3(randfn(0, 4), randfn(0, 3), randfn(0, 4)), one.red, one.broke + 1)
	one.node.queue_free()


## Both sides of a straight crack.
static func cut(shape: PackedVector2Array, at: Vector2, way: Vector2) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var side := way.orthogonal() * 9.0
	for s: float in [1.0, -1.0]:
		var half := PackedVector2Array([at - way * 9.0, at + way * 9.0, at + way * 9.0 + side * s, at - way * 9.0 + side * s])
		for part in Geometry2D.intersect_polygons(shape, half):
			if area(part) > 3e-5:
				out.append(part)
	return out


func _tinkle(one: Piece, hard: float) -> void:
	if _quiet > 0.0:
		return
	_quiet = randf_range(0.04, 0.11)
	Gore.here.sound("sounds/glass_crack_%d.wav" % (randi() % 3), one.at, -17.0 + minf(hard, 5.0) * 1.6 + 8.0 * minf(one.wide, 0.5), randf_range(1.5, 2.3))


## Those that lie still become one thing to draw.
func _settle() -> void:
	_since = 0.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := _still[0].at
	for one in _still:
		_build(tool, one, Transform3D(one.turned, one.at - mid))
		one.node.queue_free()
	_still.clear()
	var heap := MeshInstance3D.new()
	heap.mesh = tool.commit()
	heap.material_override = look()
	heap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	heap.visibility_range_end = 32.0
	add_child(heap)
	heap.global_position = mid
	_heaps.append(heap)
	if _heaps.size() > KEPT:
		_heaps.pop_front().queue_free()
