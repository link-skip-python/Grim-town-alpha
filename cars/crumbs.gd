class_name Crumbs
extends MultiMeshInstance3D
## A car window that crumbles: little cubes fall out from the hole outwards, bounce, and stay on the road.

const KEPT := 14
static var _all: Array = []
static var _cube: BoxMesh

var _at := PackedVector3Array()
var _speed := PackedVector3Array()
var _wait := PackedFloat32Array()
var _ground := PackedFloat32Array()      # not known yet: -1000
var _turn: Array[Basis] = []
var _spin := PackedVector3Array()
var _inside := PackedByteArray()
var _busy: Array[int] = []
var _car: Car
var _time := 0.0


## The pane as it stands now, hit at `hole` (in the world) by something that flew along dir.
static func fall(car: Car, pane: MeshInstance3D, hole: Vector3, dir: Vector3, hard: float, many: int, pace: float) -> void:
	var one := Crumbs.new()
	one._car = car
	car.get_parent().add_child(one)
	one.global_transform = Transform3D.IDENTITY
	one._start(pane, hole, dir, hard, many, pace)
	_all = _all.filter(func(c: Variant) -> bool: return is_instance_valid(c))
	_all.append(one)
	if _all.size() > KEPT:
		(_all.pop_front() as Node).queue_free()


func _start(pane: MeshInstance3D, hole: Vector3, dir: Vector3, hard: float, many: int, pace: float) -> void:
	if _cube == null:
		_cube = BoxMesh.new()
		_cube.size = Vector3(0.011, 0.010, 0.006)
		var look := StandardMaterial3D.new()
		look.albedo_color = Color(0.66, 0.84, 0.80, 0.62)
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.roughness = 0.06
		look.metallic_specular = 0.8
		_cube.material = look
	var faces := pane.mesh.get_faces()
	var sums := PackedFloat32Array()
	var sum := 0.0
	for i in range(0, faces.size(), 3):
		sum += (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length()
		sums.append(sum)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _cube
	multimesh.instance_count = many
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var middle := _car.global_position + Vector3(0, 0.8, 0)
	for i in many:
		var k := mini(sums.bsearch(randf() * sum), sums.size() - 1) * 3
		var a := sqrt(randf())
		var b := randf()
		var p := pane.global_transform * (faces[k] * (1.0 - a) + faces[k + 1] * a * (1.0 - b) + faces[k + 2] * a * b)
		var far := p.distance_to(hole)
		_at.append(p)
		_wait.append(far / pace + randf() * 0.05)
		# most drop right there; close to the hole they fly along
		var out := ((p - middle) * Vector3(1, 0, 1)).normalized()
		var along := dir * hard * randf() * (0.35 + exp(-far * 6.0))
		var side := out * randfn(0.12, 0.35)
		if _car.driving and (along + side).dot(out) < 0.0:
			side = out * 0.5 - along
		_speed.append(along + side + Vector3(randfn(0, 0.15), randfn(0, 0.25), randfn(0, 0.15)))
		_spin.append(Vector3(randfn(0, 9), randfn(0, 9), randfn(0, 9)))
		_turn.append(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3.ONE * randf_range(0.6, 1.5)))
		_ground.append(-1000.0)
		_inside.append(0)
		_busy.append(i)
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), p))
	custom_aabb = AABB(hole - Vector3(5, 4, 5), Vector3(10, 7, 10))


func _physics_process(delta: float) -> void:
	_time += delta
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = Ragdoll.WORLD
	var car := is_instance_valid(_car)
	if car:
		ray.exclude = [_car._body.get_rid()]
	var left: Array[int] = []
	for i in _busy:
		if _time < _wait[i]:
			left.append(i)
			continue
		var p := _at[i]
		var v := _speed[i]
		if _ground[i] < -999.0:
			var end := p + v * 0.4
			ray.from = Vector3(end.x, p.y, end.z)
			ray.to = ray.from + Vector3.DOWN * 4.0
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			_ground[i] = (hit.position as Vector3).y if hit else Town.height_at(end)
			if car:
				var l := _car.global_transform.affine_inverse() * end
				if absf(l.x) < 0.72 and absf(l.z) < _car.long_() / 2 - 0.6:     # onto the seats
					_ground[i] = _car.global_position.y + 0.45
					_inside[i] = 1
		v.y -= 9.8 * delta
		p += v * delta
		var floor_ := _ground[i] + 0.004
		if p.y < floor_:
			p.y = floor_
			if v.y < -0.5:
				v = Vector3(v.x * 0.55 + randfn(0, 0.12), -v.y * randf_range(0.12, 0.34), v.z * 0.55 + randfn(0, 0.12))
				_spin[i] *= 0.6
			else:
				var lies := Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, PI / 2)
				var big := 0.0001 if _inside[i] == 1 else _turn[i].x.length()      # nobody sees those, and the car may leave
				multimesh.set_instance_transform(i, Transform3D(lies.scaled(Vector3.ONE * big), p))
				continue
		_at[i] = p
		_speed[i] = v
		var s := _spin[i]
		var fast := s.length()
		if fast > 0.1:
			_turn[i] = Basis(s / fast, fast * delta) * _turn[i]
		multimesh.set_instance_transform(i, Transform3D(_turn[i], p))
		left.append(i)
	_busy = left
	if left.is_empty():
		set_physics_process(false)
