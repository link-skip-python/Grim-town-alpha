class_name Belongings
## What people carry: a telephone or a cup while they use it, glasses, hats and bags all the time. It falls when they do.

const IN_HAND := {"moves/phone": "phone", "moves/phone_b": "phone", "moves/drink": "cup", "moves/eat": "sandwich"}

static var _shapes := {}

var me: Npc
var _worn := {}                 # kind -> BoneAttachment3D
var _held := ""


func _init(p_me: Npc) -> void:
	me = p_me


## Everybody gets their own, the same on every PC.
func pack() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(me.person_name) + me.net_id * 7
	var plain: bool = me.info.name.contains("_Adult_") or me.info.name.begins_with("Business")
	if not me.body.face_of().is_empty() and not me.info.name.begins_with("Police_F") and not me.info.name.begins_with("Fire") and dice.randf() < 0.22:
		wear("glasses" if dice.randf() < 0.65 else "sunglasses")
	if plain and not me.home and me.info.sex == "female" and dice.randf() < 0.5:
		wear("handbag")
	elif plain and not me.home and dice.randf() < 0.3:
		wear("backpack")
	elif me.info.name.begins_with("Business") and dice.randf() < 0.6:
		wear("briefcase")


func wear(kind: String) -> void:
	if _worn.has(kind) and is_instance_valid(_worn[kind]):
		return
	var s := me.body.skeleton
	var holder := BoneAttachment3D.new()
	s.add_child(holder)
	holder.bone_name = {"glasses": "head", "sunglasses": "head", "backpack": "chest", "handbag": "hand_L", "phone": "hand_R", "cup": "hand_R", "sandwich": "hand_R", "briefcase": "hand_L"}[kind]
	var thing := make(kind)
	holder.add_child(thing)
	if kind == "backpack":
		_straps(thing)
	var rest := s.get_bone_global_rest(s.find_bone(holder.bone_name)).origin
	match kind:
		"glasses", "sunglasses":
			var eye: Array = me.body.face_of().eye
			thing.position = Vector3(0, eye[1] + 0.004, eye[2] + 0.027) - rest
			thing.scale = Vector3.ONE * (eye[0] / 0.032)
		"backpack": thing.position = Vector3(0, 0.02, -0.17)
		"handbag":
			thing.position = Vector3(0.0, -0.10, 0.0)
		"briefcase":
			thing.position = Vector3(0.0, -0.10, 0.0)
		"phone":
			thing.position = Vector3(0.012, -0.085, 0.028)
			thing.rotation = Vector3(0.1, 0.0, 0.0)
		"cup": thing.position = Vector3(0.035, -0.085, 0.035)
		"sandwich": thing.position = Vector3(0.02, -0.095, 0.03)
	_worn[kind] = holder


## Bags hang straight down, whatever the hand does.
func hang() -> void:
	for kind: String in ["briefcase", "handbag"]:
		if _worn.has(kind) and is_instance_valid(_worn[kind]):
			var thing := (_worn[kind] as Node3D).get_child(0) as Node3D
			var along := -me.global_basis.z
			var tilt := clampf(me.velocity.length() * 0.06, 0.0, 0.3) * sin(Time.get_ticks_msec() * 0.006)
			thing.global_basis = Basis(me.global_basis.x.normalized(), tilt) * Basis.looking_at(along)


static var _fronts := {}         # avatar -> how far the chest sticks out, from the top of the shoulder down


## Over the shoulders and down the chest, along their own body.
func _straps(thing: Node3D) -> void:
	var s := me.body.skeleton
	var rest := s.get_bone_global_rest(s.find_bone("chest")).origin
	if not _fronts.has(me.info.name):
		_fronts[me.info.name] = _measure(s, rest)
	var dark := Room.plain(Color(0.03, 0.04, 0.06), 0.9, 0.0, true)
	var all := SurfaceTool.new()
	all.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var line: Array = _fronts[me.info.name]
		for i in line.size() - 1:
			var a: Vector3 = (line[i] as Vector3) * Vector3(side, 1, 1) - Vector3(0, 0.02, -0.17)
			var b: Vector3 = (line[i + 1] as Vector3) * Vector3(side, 1, 1) - Vector3(0, 0.02, -0.17)
			if a.distance_to(b) < 0.004:
				continue
			var box := BoxMesh.new()
			box.size = Vector3(0.042, 0.010, a.distance_to(b) + 0.010)
			all.append_from(box, 0, Transform3D(Basis.looking_at(b - a, Vector3(0, 0.3, 1) if absf((b - a).normalized().dot(Vector3(0, 0.3, 1).normalized())) < 0.95 else Vector3.UP), (a + b) / 2))
	var m := MeshInstance3D.new()
	m.mesh = all.commit()
	m.material_override = dark
	m.layers = 2
	m.visibility_range_end = 35.0
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	thing.add_child(m)


## Points over the shoulder at x = 0.10, from behind to the front and down to the ribs, seen from the chest bone.
static func _measure(s: Skeleton3D, rest: Vector3) -> Array:
	var top := {}
	var front := {}
	for mesh: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		if not mesh.mesh is ArrayMesh or mesh.skin == null:
			continue
		for k in mesh.mesh.get_surface_count():
			for v: Vector3 in mesh.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
				var p := v - rest
				if absf(absf(p.x) - 0.10) > 0.028 or p.y > 0.22 or p.y < -0.30:
					continue
				var deep := roundi(p.z / 0.04)
				top[deep] = maxf(top.get(deep, -1.0), p.y)
				var low := roundi(p.y / 0.05)
				front[low] = maxf(front.get(low, -1.0), p.z)
	var out := []
	var high := -1.0
	for d: int in top:
		high = maxf(high, top[d])
	for d in range(-3, 4):
		if top.has(d) and top[d] > high - 0.07:
			out.append(Vector3(0.10, top[d] + 0.006, d * 0.04))
	if out.is_empty():
		return []
	for y in range(floori((out[-1].y - 0.03) / 0.05), -6, -1):
		if front.has(y):
			out.append(Vector3(0.10 + (2 - y) * 0.004, y * 0.05, maxf(front[y], out[-1].z - 0.03) + 0.006))
	return out


func take_off(kind: String) -> void:
	if _worn.has(kind):
		if is_instance_valid(_worn[kind]):
			_worn[kind].queue_free()
		_worn.erase(kind)


## The right thing in the hand for what they do.
func doing(anim: String) -> void:
	var now: String = IN_HAND.get(anim, "")
	if now == _held:
		return
	if _held:
		if me.state in [Npc.State.FLEE, Npc.State.COWER]:
			drop(_held)
		else:
			take_off(_held)
	_held = now
	if now:
		wear(now)


## It falls to the ground.
func drop(kind: String, push := Vector3.ZERO) -> void:
	if not _worn.has(kind) or not is_instance_valid(_worn[kind]):
		return
	var holder: Node3D = _worn[kind]
	var at: Transform3D = (holder.get_child(0) as Node3D).global_transform
	take_off(kind)
	var piece := RigidBody3D.new()
	piece.collision_layer = Gore.LAYER
	piece.collision_mask = Ragdoll.WORLD
	piece.mass = 0.2 if kind in ["phone", "glasses", "sunglasses", "cup", "sandwich"] else 1.6
	piece.continuous_cd = true
	var thing := make(kind)
	piece.add_child(thing)
	thing.scale = at.basis.get_scale()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var size: AABB = thing.get_meta("box")
	box.size = size.size.max(Vector3.ONE * 0.012)
	shape.shape = box
	shape.position = size.get_center()
	piece.add_child(shape)
	Gore.here.add_child(piece)
	piece.global_transform = at.orthonormalized()
	piece.linear_velocity = me.velocity + push + Vector3(randfn(0, 0.5), 0.6, randfn(0, 0.5))
	piece.angular_velocity = Vector3(randfn(0, 4), randfn(0, 4), randfn(0, 4))
	Gore.here.add_piece(piece)


func drop_all(push := Vector3.ZERO) -> void:
	for kind: String in _worn.keys():
		if kind == "backpack":
			continue                # that stays on
		if kind in ["glasses", "sunglasses"] and randf() < 0.3:
			continue
		drop(kind, push * 0.02)
	_held = ""


## Back to how they came.
func fresh() -> void:
	for kind: String in _worn.keys():
		take_off(kind)
	_held = ""
	pack()


static func make(kind: String) -> Node3D:
	if not _shapes.has(kind):
		_shapes[kind] = _build(kind)
	var out := Node3D.new()
	var box := AABB()
	for part: Array in _shapes[kind]:
		var m := MeshInstance3D.new()
		m.mesh = part[0]
		m.material_override = part[1]
		m.transform = part[2]
		m.layers = 2
		m.visibility_range_end = 35.0 if kind in ["backpack", "handbag", "briefcase"] else 14.0
		if m.visibility_range_end < 20.0:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.add_child(m)
		var b: AABB = part[2] * m.mesh.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	out.set_meta("box", box)
	return out


static func _box(size: Vector3, at: Vector3, mat: Material, turn := Vector3.ZERO) -> Array:
	var b := BoxMesh.new()
	b.size = size
	return [b, mat, Transform3D(Basis.from_euler(turn), at)]


static func _tube(radius_a: float, radius_b: float, height: float, at: Vector3, mat: Material, turn := Vector3.ZERO) -> Array:
	var c := CylinderMesh.new()
	c.top_radius = radius_a
	c.bottom_radius = radius_b
	c.height = height
	c.radial_segments = 20
	c.rings = 1
	return [c, mat, Transform3D(Basis.from_euler(turn), at)]


static func _ring(inner: float, outer: float, at: Vector3, mat: Material, scale_ := Vector3.ONE, turn := Vector3.ZERO) -> Array:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 24
	t.ring_segments = 8
	return [t, mat, Transform3D(Basis.from_euler(turn) * Basis.from_scale(scale_), at)]


## A bag with soft corners.
static func _soft(size: Vector3, at: Vector3, mat: Material) -> Array:
	var c := CapsuleMesh.new()
	c.radius = 0.5
	c.height = 1.9
	c.radial_segments = 20
	c.rings = 6
	return [c, mat, Transform3D(Basis.from_scale(size / Vector3(1, 1.9, 1)), at)]


static func _build(kind: String) -> Array:
	var black := Room.plain(Color(0.02, 0.02, 0.022), 0.35, 0.0, true)
	var steel := Room.plain(Color(0.55, 0.53, 0.50), 0.3, 0.9, true)
	match kind:
		"phone":
			return [_box(Vector3(0.070, 0.145, 0.008), Vector3.ZERO, black), _box(Vector3(0.064, 0.134, 0.001), Vector3(0, 0, -0.0046), Room.glow(Color(0.25, 0.45, 0.75), 0.6)), _box(Vector3(0.022, 0.022, 0.002), Vector3(0.018, 0.052, 0.005), steel)]
		"cup":
			return [_tube(0.041, 0.030, 0.105, Vector3.ZERO, Room.plain(Color(0.85, 0.82, 0.76), 0.8, 0.0, true)), _tube(0.0385, 0.035, 0.050, Vector3(0, 0.0, 0), Room.plain(Color(0.30, 0.19, 0.11), 0.95, 0.0, true), Vector3.ZERO), _tube(0.040, 0.043, 0.012, Vector3(0, 0.057, 0), black)]
		"sandwich":
			var bread := Room.plain(Color(0.62, 0.42, 0.20), 0.9, 0.0, true)
			return [_soft(Vector3(0.055, 0.13, 0.026), Vector3(0, 0, 0.012), bread), _soft(Vector3(0.055, 0.13, 0.026), Vector3(0, 0, -0.012), bread), _box(Vector3(0.06, 0.115, 0.008), Vector3.ZERO, Room.plain(Color(0.14, 0.32, 0.07), 0.8, 0.0, true)), _tube(0.032, 0.036, 0.07, Vector3(0, -0.04, 0), Room.plain(Color(0.86, 0.85, 0.82), 0.9, 0.0, true))]
		"glasses", "sunglasses":
			var out := []
			var frame := black if kind == "sunglasses" else Room.plain(Color(0.06, 0.035, 0.02), 0.3, 0.0, true)
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(0.01, 0.01, 0.012, 0.9) if kind == "sunglasses" else Color(0.8, 0.9, 1.0, 0.07)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.roughness = 0.03
			glass.metallic_specular = 0.8
			for s: float in [-1.0, 1.0]:
				out.append(_ring(0.0205, 0.0232, Vector3(s * 0.033, -0.002, 0), frame, Vector3(1.12, 1.0, 0.92), Vector3(PI / 2, 0, 0)))
				out.append(_tube(0.0222, 0.0222, 0.0012, Vector3(s * 0.033, -0.002, 0), glass, Vector3(PI / 2, 0, 0)))
				out.append(_box(Vector3(0.0028, 0.0045, 0.115), Vector3(s * 0.0665, 0.006, -0.056), frame, Vector3(0.03, s * 0.09, 0)))
				out.append(_box(Vector3(0.011, 0.005, 0.003), Vector3(s * 0.061, 0.006, 0.0), frame))
			out.append(_box(Vector3(0.018, 0.0032, 0.003), Vector3(0, 0.004, 0.001), frame))
			return out
		"backpack":
			var cloth := Room.plain(Color(0.07, 0.10, 0.16), 0.9, 0.0, true)
			var dark := Room.plain(Color(0.03, 0.04, 0.06), 0.9, 0.0, true)
			return [_soft(Vector3(0.30, 0.46, 0.19), Vector3(0, -0.08, -0.06), cloth), _soft(Vector3(0.24, 0.22, 0.12), Vector3(0, -0.17, -0.13), dark)]
		"handbag":
			var leather := Room.plain(Color(0.20, 0.05, 0.035), 0.45, 0.0, true)
			return [_soft(Vector3(0.10, 0.20, 0.29), Vector3(0, -0.25, 0), leather), _box(Vector3(0.108, 0.02, 0.05), Vector3(0, -0.21, 0), steel),
				_ring(0.075, 0.087, Vector3(0.022, -0.10, 0), leather, Vector3(1, 1, 1.25), Vector3(0, 0, PI / 2)), _ring(0.075, 0.087, Vector3(-0.022, -0.10, 0), leather, Vector3(1, 1, 1.25), Vector3(0, 0, PI / 2))]
		"briefcase":
			var brown := Room.plain(Color(0.07, 0.035, 0.018), 0.4, 0.0, true)
			return [_box(Vector3(0.085, 0.29, 0.41), Vector3(0, -0.20, 0), brown), _box(Vector3(0.09, 0.012, 0.42), Vector3(0, -0.12, 0), black), _box(Vector3(0.018, 0.016, 0.13), Vector3(0, -0.015, 0), black),
				_box(Vector3(0.018, 0.045, 0.014), Vector3(0, -0.035, 0.06), black), _box(Vector3(0.018, 0.045, 0.014), Vector3(0, -0.035, -0.06), black), _box(Vector3(0.094, 0.02, 0.03), Vector3(0, -0.12, 0.11), steel), _box(Vector3(0.094, 0.02, 0.03), Vector3(0, -0.12, -0.11), steel)]
	return []
