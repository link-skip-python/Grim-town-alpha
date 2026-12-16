class_name Gore
extends Node3D
## Blood, chunks and explosions: everything that flies off and what it leaves behind.

const LAYER := 32               # loose pieces
const MAX_DECALS := 220
const MAX_PIECES := 150

signal splashed(drops: int)        # blood hits the eyes of whoever is looking

static var here: Gore

var _mute := false
var _layer := 0

var _decals: Array[Node3D] = []
var _walkers := {}
var _pieces: Array[RigidBody3D] = []
var _splats: Array[Texture2D] = []
static var _soft: PhysicsMaterial


func _ready() -> void:
	here = self
	for i in 4:
		_splats.append(load("res://gore/splat_%d.png" % i))


static func wet(blood: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://gore/inside.gdshader")
	m.set_shader_parameter("blood", blood if Settings.blood else 0.0)
	return m


static func soft() -> PhysicsMaterial:
	if _soft == null:
		_soft = PhysicsMaterial.new()
		_soft.friction = 0.9
		_soft.bounce = 0.12
	return _soft


## Show everything once, under the ground in front of the camera, so that nothing has to be loaded or
## compiled when the first shot is fired.
func warm_up(camera: Camera3D, person: Npc) -> void:
	_mute = true
	var kept: Array[bool] = [Settings.blood, Settings.wounds, Settings.brains, Settings.limbs]
	Settings.use_preset(Settings.Level.FULL)
	var ahead := -camera.global_basis.z
	ahead.y = 0
	var at := camera.global_position + ahead.normalized() * 14.0
	at.y = -3.0
	var home := person.global_position
	person.global_position = at
	person.force_update_transform()
	var bones := person.body.pose()
	var chest := bones[person.body.skeleton.find_bone("chest")].origin
	for hit: Dictionary in person.body.trace(chest + Vector3(0, 0, 2), Vector3.FORWARD, 4.0):
		person.body.pierce(hit, 0.012, 0.02)
	person.body._show_head()
	person.body.open_torso(chest + Vector3(0, 0, 2))
	add_piece(person.body.sever("forearm_L", Vector3.ZERO))
	spray(at, Vector3.UP, 1.0)
	stain(at, Vector3.UP, 1.0)
	for kind: String in ["brain", "skull", "meat"]:
		chunks(kind, 2, at, Vector3.UP, 1.0)
	explosion(at, Vector3.UP)
	Flames.patch(at, Vector3.UP, 1)
	var fire := Flames.on(person.body)
	person.body.char_skin(1.0)
	for file: String in ["gore_0.mp3", "gore_1.mp3", "sever.mp3", "crowd.mp3"]:
		sound("sounds/" + file, at)
	for file: String in ["head_m", "head_f"]:
		Body.parts(file)
	var ready: Array[Resource] = []
	for file: String in ["scream_m0", "scream_m1", "scream_m2", "scream_m3", "scream_f0", "scream_f1", "scream_f2", "scream_f3", "shock_m", "shock_f", "motor"]:
		ready.append(load("res://sounds/%s.wav" % file))
	ready.append(load("res://weapon/fall.wav"))
	ready.append(load("res://weapon/hit_wall.wav"))
	set_meta("ready", ready)
	for i in 5:
		await get_tree().process_frame
	fire._stop()
	person.body.heal()
	person.global_position = home
	person.reset_physics_interpolation()
	clear()
	for child in get_children():
		if not child.is_queued_for_deletion() and child is CPUParticles3D:
			child.visible = false
	Settings.blood = kept[0]
	Settings.wounds = kept[1]
	Settings.brains = kept[2]
	Settings.limbs = kept[3]
	_mute = false


func clear() -> void:
	for d in _decals:
		d.queue_free()
	for p in _pieces:
		if is_instance_valid(p):
			p.queue_free()
	for node in get_children():
		if node is Half:
			node.queue_free()
	_decals.clear()
	_pieces.clear()
	Flames.clear()


func sound(file: String, at: Vector3, volume := 0.0, pitch := 1.0, bus := &"Master") -> AudioStreamPlayer3D:
	var out := AudioStreamPlayer3D.new()
	if _mute:
		volume = -80.0
	out.stream = load("res://" + file)
	out.volume_db = volume
	out.pitch_scale = pitch
	out.unit_size = 12.0
	out.bus = bus
	add_child(out)
	out.global_position = at
	out.play()
	out.finished.connect(out.queue_free)
	return out


# -- blood -------------------------------------------------------------------------------------------

## Droplets and a fine mist out of a wound, and stains where they land.
func spray(at: Vector3, dir: Vector3, amount: float, reach := 3.5) -> void:
	if not Settings.blood:
		return
	var drops := _burst(at, dir, int(46 * amount) + 8, 0.9, 32.0)
	drops.initial_velocity_min = 0.6
	drops.initial_velocity_max = 2.6 + 2.4 * amount
	drops.gravity = Vector3(0, -9.8, 0)
	drops.scale_amount_min = 0.35
	drops.scale_amount_max = 1.5
	var drop := SphereMesh.new()
	drop.radius = 0.0065
	drop.height = 0.018
	drop.radial_segments = 6
	drop.rings = 3
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.30, 0.008, 0.006)
	red.roughness = 0.3
	drop.material = red
	drops.mesh = drop
	var mist := _burst(at, dir, int(9 * amount) + 3, 0.5, 26.0)
	mist.initial_velocity_min = 0.5
	mist.initial_velocity_max = 2.4
	mist.gravity = Vector3(0, -1.5, 0)
	mist.damping_min = 2.0
	mist.damping_max = 4.0
	_puffs(mist, "smoke_04", 0.16 + 0.14 * amount, Color(0.34, 0.01, 0.01, 0.55), false)

	var eyes := get_viewport().get_camera_3d()
	if eyes and not _mute:                # in your face
		var to := eyes.global_position - at
		if to.length() < 2.6 and to.normalized().dot(dir.normalized()) > -0.35 and to.normalized().dot(eyes.global_basis.z) > 0.2:
			splashed.emit(int((2.7 - to.length()) * 3.5 * amount))
	for i in int(1 + 3 * amount):       # on whatever is behind, then on the ground
		var away := (dir + Vector3(randfn(0, 0.22), randfn(-0.05, 0.22), randfn(0, 0.22))).normalized()
		if not _stain_along(at, away, reach, randf_range(0.18, 0.5) * (0.7 + 0.5 * amount)):
			_stain_along(at + away * randf_range(0.3, 1.6), Vector3.DOWN, 4.0, randf_range(0.14, 0.42) * (0.7 + 0.5 * amount))


func _stain_along(from: Vector3, dir: Vector3, reach: float, size: float) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, from + dir * reach, Ragdoll.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return false
	stain(hit.position, hit.normal, size)
	return true


func stain(at: Vector3, normal: Vector3, size: float, picture := "") -> Node3D:
	if not Settings.blood and picture != "scorch":
		return null
	var wall := absf(normal.y) < 0.5
	var mark: Node3D
	if picture == "scorch":
		var d := Decal.new()
		d.texture_albedo = load("res://fx/scorch_01.png")
		d.modulate = Color(0.02, 0.018, 0.015)
		d.size = Vector3(size, 0.35, size)
		d.upper_fade = 0.05
		d.lower_fade = 0.05
		d.normal_fade = 0.3
		d.cull_mask = 1
		mark = d
	else:                           # a real surface, so that it can mirror its surroundings
		var file := picture if picture else "streak" if wall and randf() < 0.45 else ""
		var look: Texture2D = load("res://gore/%s.png" % file) if file else _splats.pick_random()
		var film := ShaderMaterial.new()
		film.shader = load("res://gore/puddle.gdshader")
		film.set_shader_parameter("shape", look)
		film.set_shader_parameter("bumps", load(look.resource_path.replace(".png", "_normal.png")))
		film.set_shader_parameter("seed", randf() * 9.0)
		film.set_shader_parameter("born", fmod(Time.get_ticks_msec() / 1000.0, 3600.0))
		var m := MeshInstance3D.new()
		m.mesh = PlaneMesh.new()
		m.mesh.size = Vector2.ONE
		m.material_override = film
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = 2
		mark = m
		picture = file
		size = _room(at, normal, size)
		_layer = (_layer + 1) % 24
		at += normal * (0.003 + _layer * 0.00025)      # overlapping stains do not flicker
	add_child(mark)
	var z := Vector3.DOWN if wall else Vector3.BACK
	z = (z - normal * z.dot(normal)).normalized()
	var basis_ := Basis(normal.cross(z), normal, z)
	if picture != "streak":
		basis_ = basis_ * Basis(Vector3.UP, randf() * TAU)
	mark.global_transform = Transform3D(basis_ if mark is Decal else basis_.scaled_local(Vector3(size, 1, size)), at)
	if not mark is Decal:           # spreads as it lands
		var full := mark.scale
		mark.scale = Vector3(full.x * 0.3, 1, full.z * 0.3)
		if picture not in ["pool", "step"]:
			mark.create_tween().tween_property(mark, "scale", full, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_decals.append(mark)
	if _decals.size() > MAX_DECALS:
		_decals.pop_front().queue_free()
	return mark


## Somebody walks: blood that they step in leaves about ten footprints, each lighter than the last.
func walk(who: Node3D, yaw: float) -> void:
	var at := who.global_position
	var steps: Dictionary = _walkers.get_or_add(who.get_instance_id(), {"last": at, "left": 0, "side": 1.0})
	if steps.last.distance_squared_to(at) < 0.42:
		return
	var far: float = steps.last.distance_to(at)
	steps.last = at
	if far > 3.0 or not Settings.blood:
		return
	for mark in _decals:
		if is_instance_valid(mark) and mark is MeshInstance3D and mark.scale.x > 0.28 and mark.global_basis.y.y > 0.9 and not mark.has_meta("step") \
				and Vector2(mark.global_position.x - at.x, mark.global_position.z - at.z).length() < mark.scale.x * 0.36:
			if steps.left < 9:
				sound("sounds/step_wet.wav", at, -8.0, randf_range(0.9, 1.15))
			steps.left = 10
			return
	if steps.left <= 0:
		return
	steps.side = -steps.side
	var forward := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(-forward.z, 0, forward.x)
	var spot: Vector3 = at + right * 0.10 * steps.side
	var mark := stain(Vector3(spot.x, Town.height_at(spot) + 0.002, spot.z), Vector3.UP, 0.3, "step")
	mark.set_meta("step", true)
	mark.scale = Vector3.ONE * 0.3
	mark.global_basis = Basis(right * -1.0, Vector3.UP, -forward).scaled_local(Vector3(0.3 * steps.side, 1, 0.3))
	(mark.material_override as ShaderMaterial).set_shader_parameter("amount", steps.left / 11.0)
	steps.left -= 1


## How large a stain can be here without sticking out over an edge.
func _room(at: Vector3, normal: Vector3, size: float) -> float:
	var side := normal.cross(Vector3.BACK if absf(normal.z) < 0.8 else Vector3.RIGHT).normalized()
	var space := get_world_3d().direct_space_state
	for attempt in 4:
		var fits := true
		for i in 8:
			var edge := at + side.rotated(normal, TAU * i / 8) * size * 0.38
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(edge + normal * 0.05, edge - normal * 0.03, Ragdoll.WORLD))
			fits = fits and not hit.is_empty()
		if fits:
			break
		size *= 0.65
	return size


## A puddle that slowly spreads under somebody.
func pool(at: Vector3, size: float) -> void:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 3.0, Ragdoll.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return
	var d := stain(hit.position, hit.normal, size, "pool")
	if d:
		var tween := d.create_tween()
		var full := Vector3(d.scale.x / 0.3, 1, d.scale.z / 0.3)
		d.scale = Vector3(full.x * 0.1, 1, full.z * 0.1)
		tween.tween_property(d, "scale", full, 9.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# -- pieces ----------------------------------------------------------------------------------------------

func add_piece(piece: RigidBody3D) -> void:
	_pieces.append(piece)
	while _pieces.size() > MAX_PIECES:
		var old: RigidBody3D = _pieces.pop_front()
		if is_instance_valid(old):
			old.queue_free()


## Throw `count` bits ("brain", "skull" or "meat") out of a wound.
func chunks(kind: String, count: int, at: Vector3, dir: Vector3, speed: float, spread := 0.45, size := 1.0) -> void:
	var bits := Body.parts("bits")
	for i in count:
		var piece := RigidBody3D.new()
		piece.collision_layer = LAYER
		piece.collision_mask = Ragdoll.WORLD
		piece.mass = 0.05
		piece.linear_damp = 0.2
		piece.angular_damp = 3.0
		piece.continuous_cd = true
		piece.physics_material_override = soft()
		var m := MeshInstance3D.new()
		m.mesh = bits["%s_%d" % [kind, randi() % (3 if kind == "skull" else 4)]]
		m.material_override = wet(0.30 if kind == "brain" else 0.42)
		m.layers = 2
		var grow := randf_range(0.55, 1.25) * size
		m.scale = Vector3.ONE * grow
		piece.add_child(m)
		var shape := CollisionShape3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.008 if kind == "skull" else 0.013 * grow
		shape.shape = ball
		piece.add_child(shape)
		add_child(piece)
		piece.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), at + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 0.025)
		piece.reset_physics_interpolation()
		piece.linear_velocity = (dir + Vector3(randfn(0, spread), randfn(0.25, spread), randfn(0, spread))) * speed * randf_range(0.35, 1.15)
		piece.angular_velocity = Vector3(randfn(0, 14), randfn(0, 14), randfn(0, 14))
		add_piece(piece)
		if Settings.blood and i % 2 == 0:       # leaves a mark where it first lands
			piece.contact_monitor = true
			piece.max_contacts_reported = 1
			piece.body_entered.connect(func(_body: Node) -> void:
				_stain_along(piece.global_position, Vector3.DOWN, 0.4, randf_range(0.08, 0.2)), CONNECT_ONE_SHOT)


func eye(at: Vector3, velocity: Vector3) -> void:
	var piece := RigidBody3D.new()
	piece.collision_layer = LAYER
	piece.collision_mask = Ragdoll.WORLD
	piece.mass = 0.03
	piece.angular_damp = 1.0
	piece.continuous_cd = true
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = 0.0125
	piece.add_child(shape)
	for part: Array in [[0.0125, Vector3.ZERO, Color(0.85, 0.80, 0.76)], [0.0066, Vector3(0, 0, 0.0068), Color(0.16, 0.22, 0.2)], [0.0035, Vector3(0, 0, 0.0102), Color(0.01, 0.01, 0.01)]]:
		var m := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = part[0]
		ball.height = part[0] * 2.0
		ball.radial_segments = 20
		ball.rings = 10
		m.mesh = ball
		m.position = part[1]
		var look := StandardMaterial3D.new()
		look.albedo_color = part[2]
		look.roughness = 0.12
		m.material_override = look
		m.layers = 2
		piece.add_child(m)
	add_child(piece)
	piece.global_position = at
	piece.reset_physics_interpolation()
	piece.linear_velocity = velocity
	piece.angular_velocity = Vector3(randfn(0, 12), randfn(0, 12), randfn(0, 12))
	add_piece(piece)


## A trail of blood behind a flying limb.
func bleed(piece: RigidBody3D, at: Vector3) -> void:
	if not Settings.blood:
		return
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 0.7
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_max = 1.2
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.5
	var drop := SphereMesh.new()
	drop.radius = 0.007
	drop.height = 0.016
	drop.radial_segments = 6
	drop.rings = 3
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.30, 0.008, 0.006)
	red.roughness = 0.3
	drop.material = red
	p.mesh = drop
	piece.add_child(p)
	p.global_position = at
	var later := piece.create_tween()         # goes when the piece goes
	later.tween_callback(p.set_emitting.bind(false)).set_delay(1.6)
	later.tween_callback(func() -> void: pool(piece.global_position, randf_range(0.35, 0.7))).set_delay(1.4)


# -- particles ----------------------------------------------------------------------------------------------

func _burst(at: Vector3, dir: Vector3, amount: int, life: float, spread: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.95
	p.direction = dir
	p.spread = spread
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(life + 0.6).timeout.connect(p.queue_free)
	return p


## Soft pictures that face the camera, growing and fading.
func _puffs(p: CPUParticles3D, picture: String, size: float, color: Color, glow: bool) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = load("res://fx/%s.png" % picture)
	m.vertex_color_use_as_albedo = true
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = m
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.color = color
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.6), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = fade
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(0.25, 0.8))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow


func explosion(at: Vector3, normal: Vector3) -> void:
	sound("sounds/explosion.mp3", at, 14.0, randf_range(0.92, 1.05)).unit_size = 40.0
	sound("sounds/debris.mp3", at, 2.0)
	var up := (normal + Vector3.UP).normalized()
	var fire := _burst(at + normal * 0.3, up, 60, 0.85, 85.0)
	fire.initial_velocity_min = 1.0
	fire.initial_velocity_max = 11.0
	fire.damping_min = 9.0
	fire.damping_max = 14.0
	fire.gravity = Vector3(0, 2, 0)
	_puffs(fire, "smoke_07", 2.9, Color(3.2, 1.25, 0.28), true)
	var core := _burst(at + normal * 0.3, up, 8, 0.3, 60.0)
	core.initial_velocity_max = 1.0
	_puffs(core, "light_01", 7.0, Color(3.0, 2.2, 1.3), true)
	var smoke := _burst(at + normal * 0.3, up, 70, 4.5, 75.0)
	smoke.initial_velocity_min = 0.8
	smoke.initial_velocity_max = 5.5
	smoke.damping_min = 2.0
	smoke.damping_max = 4.0
	smoke.gravity = Vector3(0.25, 0.75, 0)
	smoke.angular_velocity_min = -18.0
	smoke.angular_velocity_max = 18.0
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.5
	_puffs(smoke, "smoke_07", 3.2, Color(0.11, 0.10, 0.09, 0.95), false)
	var sparks := _burst(at + normal * 0.2, up, 70, 1.1, 80.0)
	sparks.initial_velocity_min = 5.0
	sparks.initial_velocity_max = 17.0
	sparks.gravity = Vector3(0, -12, 0)
	var ember := BoxMesh.new()
	ember.size = Vector3(0.012, 0.05, 0.012)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(3.0, 1.4, 0.4)
	ember.material = hot
	sparks.mesh = ember
	sparks.particle_flag_align_y = true
	var rubble := _burst(at + normal * 0.2, up, 44, 1.8, 55.0)
	rubble.initial_velocity_min = 3.0
	rubble.initial_velocity_max = 10.0
	rubble.gravity = Vector3(0, -9.8, 0)
	rubble.angular_velocity_max = 600.0
	rubble.scale_amount_min = 0.3
	rubble.scale_amount_max = 1.6
	var stone := BoxMesh.new()
	stone.size = Vector3(0.05, 0.035, 0.06)
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.35, 0.33, 0.31)
	stone.material = grey
	rubble.mesh = stone

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.65, 0.3)
	light.light_energy = 22.0
	light.omni_range = 20.0
	add_child(light)
	light.global_position = at + normal * 0.8
	var tween := light.create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(light.queue_free)
	if normal.y < 0.5:
		stain(at, normal, 3.0, "scorch")
	_scorch_below(at + normal * 0.6)


func _scorch_below(from: Vector3) -> void:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.5, Ragdoll.WORLD))
	if hit:
		stain(hit.position, hit.normal, 3.4, "scorch")
