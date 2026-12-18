class_name Gore
extends Node3D
## Blood, chunks and explosions: everything that flies off and what it leaves behind.

const LAYER := 32               # loose pieces
const MAX_DECALS := 220
const MAX_PIECES := 150

signal splashed(drops: int)        # blood hits the eyes of whoever is looking
signal bloody_hands(amount: float)  # and what they hold

static var here: Gore

var _mute := false
var _idle: Array[Callable] = []
var _soon: Array[Callable] = []   # work that may wait a frame or two

var _decals: Array[Node3D] = []
var _walkers := {}
var _stepping := 0             # footsteps playing now
var _pieces: Array[RigidBody3D] = []
static var _soft: PhysicsMaterial


func _ready() -> void:
	here = self
	add_child(Blood.new())
	add_child(Drops.new())


## Heavy work for a hit, a little every frame, so that a shot never makes the picture stutter.
func soon(what: Callable) -> void:
	_soon.append(what)


## What can be worked out before anybody needs it, when there is nothing else to do.
func idle(what: Callable) -> void:
	_idle.append(what)


## Everything waiting for a quiet moment, done now, while the loading screen shows. `told` gets how much is left (0..1).
func drain(told: Callable) -> void:
	var all := maxi(_idle.size(), 1)
	var began := Time.get_ticks_msec()
	while _idle:
		var job: Callable = _idle.pop_front()
		if job.is_valid():
			job.call()
		if Time.get_ticks_msec() - began > 60:
			told.call(float(_idle.size()) / all)
			await get_tree().process_frame
			began = Time.get_ticks_msec()


func _process(_delta: float) -> void:
	if _soon.is_empty() and _idle and Engine.get_process_frames() % 12 == 0:
		var early: Callable = _idle.pop_front()
		if early.is_valid():
			early.call()
	var until := Time.get_ticks_usec() + 2500
	while _soon:
		var what: Callable = _soon.pop_front()
		if what.is_valid():
			what.call()
		if Time.get_ticks_usec() > until and _soon.size() < 120:
			return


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
	for kind: String in ["brain", "skull", "meat"]:
		chunks(kind, 2, at, Vector3.UP, 1.0)
	explosion(at, Vector3.UP)
	Flames.patch(at, Vector3.UP, 1)
	var fire := Flames.on(person.body)
	person.body.char_skin(1.0)
	for i in 3:
		load("res://sounds/glass_crack_%d.wav" % i)
	for file: String in ["gore_0.mp3", "gore_1.mp3", "sever.mp3", "crowd.mp3"]:
		sound("sounds/" + file, at)
	for file: String in ["head_m", "head_f"]:
		Body.parts(file)
	var ready: Array[Resource] = []
	for file: String in ["scream_m0", "scream_m1", "scream_m2", "scream_m3", "scream_f0", "scream_f1", "scream_f2", "scream_f3", "shock_m", "shock_f", "motor"]:
		ready.append(load("res://sounds/%s.wav" % file))
	for n in 12:              # each voice is one long file: loading it in the middle of a fight stalls the game
		if not Voice._streams.has(n):
			Voice._streams[n] = load("res://voices/%d.ogg" % n)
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
	_soon.clear()
	_pieces.clear()
	Blood.here.clear()
	Drops.here.clear()
	Flames.clear()


func sound(file: String, at: Vector3, volume := 0.0, pitch := 1.0, bus := &"Master", unit := 12.0) -> AudioStreamPlayer3D:
	var out := Acoustics.player(unit, bus)
	if _mute:
		volume = -80.0
	out.stream = load("res://" + file)
	out.volume_db = volume
	out.pitch_scale = pitch
	out.bus = bus
	add_child(out)
	out.global_position = at
	out.play()
	out.finished.connect(out.queue_free)
	return out


# -- blood -------------------------------------------------------------------------------------------

## Out of a wound, away from the shot: drops, threads and mist, and what they leave where they land.
func spray(at: Vector3, dir: Vector3, amount: float, reach := 3.5) -> void:
	if not Settings.blood:
		return
	dir = dir.normalized()
	var air := Drops.here
	var drops := int(20 * amount) + 5
	while drops > 0:
		var now := mini(drops, 6)
		drops -= now
		soon(func() -> void:
			for i in now:
				var way := (dir + Vector3(randfn(0, 0.30), randfn(0.08, 0.26), randfn(0, 0.30))).normalized()
				air.toss(at, way * (0.8 + absf(randfn(0, 2.2)) * sqrt(amount)), randf_range(0.0008, 0.0022) * (1.0 + 0.35 * randf() * amount)))
	for i in int(3.5 * amount) + 1:          # stringy: one end is faster than the other
		soon(func() -> void:
			var way := (dir + Vector3(randfn(0, 0.24), randfn(0.12, 0.2), randfn(0, 0.24))).normalized()
			var fast := randf_range(1.0, 3.0) * sqrt(amount)
			air.toss(at, way * fast, randf_range(0.0012, 0.0024), randf_range(0.02, 0.05), 1.0, -way * fast * randf_range(0.2, 0.5) + Vector3(randfn(0, 0.15), randfn(0, 0.15), randfn(0, 0.15))))
	soon(func() -> void:
		for i in int(34 * amount):               # too fine to follow
			var way := (dir + Vector3(randfn(0, 0.36), randfn(0.04, 0.36), randfn(0, 0.36))).normalized()
			air.fling(at, way * randf_range(0.8, 5.0), randf_range(0.0003, 0.0008), randf_range(0.10, 0.34)))
	var mist := _burst(at, dir, int(6 * amount) + 3, 0.45, 24.0)
	mist.initial_velocity_min = 0.5
	mist.initial_velocity_max = 2.6
	mist.gravity = Vector3(0, -1.2, 0)
	mist.damping_min = 2.0
	mist.damping_max = 4.0
	_puffs(mist, "smoke_04", 0.12 + 0.12 * amount, Color(0.20, 0.006, 0.005, 0.34), false)

	var eyes := get_viewport().get_camera_3d()
	if eyes and not _mute:                # in your face
		var to := eyes.global_position - at
		if to.length() < 2.6 and to.normalized().dot(dir) > -0.35 and to.normalized().dot(eyes.global_basis.z) > 0.2:
			splashed.emit(int((2.7 - to.length()) * 3.5 * amount))
			if to.length() < 1.9:
				bloody_hands.emit((2.0 - to.length()) * 0.16 * amount)
	# the mist that reaches a wall, and what settles on the ground on the way
	var ahead := _look_along(at, dir, reach)
	if ahead:
		var far: float = at.distance_to(ahead.position)
		Blood.here.mist(ahead.position, ahead.normal, dir, 0.07 + far * 0.16, clampf(0.75 * amount / (1.0 + far * far * 0.35), 0.0, 0.8))
		if absf(ahead.normal.y) < 0.4 and far < 2.4 and not _mute:         # enough of it to run down the wall
			_against(ahead, dir, amount, far)
	if not _mute:
		_on_glass(at, dir, amount, reach)
		Splat.around(at, dir, amount)
	for i in int(amount) + 1:
		var away := (dir + Vector3(randfn(0, 0.15), 0.0, randfn(0, 0.15))) * Vector3(1, 0, 1) * randf_range(0.5, 1.3)
		var below := _look_along(at + away, Vector3.DOWN, 3.0)
		if below:
			Blood.here.mist(below.position, below.normal, away.normalized() * 0.8 + Vector3.DOWN, randf_range(0.12, 0.26), 0.28 * minf(amount, 1.6))


## A wall right behind somebody: a star of long splashes, and streams that run down for a while.
func _against(wall: Dictionary, dir: Vector3, amount: float, far: float) -> void:
	var n: Vector3 = wall.normal
	var right := n.cross(Vector3.UP).normalized()
	var wide := 0.05 + 0.10 * far
	for i in int(7 * minf(amount, 2.0)) + 3:
		var a := randf() * TAU
		var away := right * cos(a) + Vector3.UP * sin(a)
		var out := wide * randf_range(0.6, 2.6)
		Blood.here.drop(wall.position + away * out, n, away * randf_range(3.0, 7.0) + dir * 2.0, randf_range(0.002, 0.0065), 0.4)
	for i in int(5.0 * amount / (0.6 + far)) + 2:
		var spot: Vector3 = wall.position + right * randfn(0, wide * 0.8) + Vector3.UP * randfn(0, wide * 0.7)
		Blood.here.pour(spot, n, randf_range(0.22, 0.8) * minf(amount, 1.6), randf_range(0.006, 0.011))


## Windows on the way: blood stays on them.
func _on_glass(at: Vector3, dir: Vector3, amount: float, reach: float) -> void:
	for room in Room.all:
		if room.global_position.distance_to(at) > 60.0:
			continue
		for pane in room.panes:
			if pane.whole and pane.global_position.distance_to(at) < 5.0 and pane.crossed(at, at + dir * minf(reach, 2.6)):
				var inv := pane.global_transform.affine_inverse()
				var a := inv * at
				var b := inv * (at + dir * 2.6)
				var t := a.z / (a.z - b.z)
				pane.stain(at + dir * 2.6 * t, (0.10 + t * 0.35) * minf(sqrt(amount), 1.4))
				return


func _look_along(from: Vector3, dir: Vector3, reach: float) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * reach, Ragdoll.WORLD))


func _stain_along(from: Vector3, dir: Vector3, reach: float, size: float) -> bool:
	var hit := _look_along(from, dir, reach)
	if hit:
		Blood.here.drop(hit.position, hit.normal, dir + Vector3(randfn(0, 0.3), 0, randfn(0, 0.3)), size * 0.12)
	return not hit.is_empty()


## Black from an explosion or a fire.
func scorch(at: Vector3, normal: Vector3, size: float) -> void:
	var d := Decal.new()
	d.texture_albedo = load("res://fx/scorch_01.png")
	d.modulate = Color(0.02, 0.018, 0.015)
	d.size = Vector3(size, 0.35, size)
	d.upper_fade = 0.05
	d.lower_fade = 0.05
	d.normal_fade = 0.3
	d.cull_mask = 1
	add_child(d)
	var z := Vector3.DOWN if absf(normal.y) < 0.5 else Vector3.BACK
	z = (z - normal * z.dot(normal)).normalized()
	d.global_transform = Transform3D(Basis(normal.cross(z), normal, z) * Basis(Vector3.UP, randf() * TAU), at)
	_decals.append(d)
	if _decals.size() > MAX_DECALS:
		_decals.pop_front().queue_free()


## Somebody walks: blood that they step in leaves about two dozen footprints, each lighter than the last.
func walk(who: Node3D, yaw: float) -> void:
	var at := who.global_position
	var steps: Dictionary = _walkers.get_or_add(who.get_instance_id(), {"last": at, "left": 0, "side": 1.0})
	if steps.last.distance_squared_to(at) < 0.42:
		return
	var far: float = steps.last.distance_to(at)
	steps.last = at
	if far < 3.0:
		_footstep(who, at, steps)
	if far > 3.0 or not Settings.blood:
		return
	steps.side = -steps.side
	var forward := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(-forward.z, 0, forward.x)
	var spot: Vector3 = at + right * 0.10 * steps.side
	if Blood.here.depth_at(spot) > 0.07:
		if steps.left < 9:
			sound("sounds/step_wet.wav", at, -8.0, randf_range(0.9, 1.15))
		steps.left = 24
		if "body" in who and who.body:
			who.body.red_shoes(0.35)
	if steps.left <= 0:
		return
	var ground := _look_along(spot + Vector3.UP * 0.3, Vector3.DOWN, 0.6)
	if ground and ground.normal.y > 0.9:
		Blood.here.shoe(ground.position, forward, steps.side, pow(steps.left / 24.0, 0.8))
	steps.left -= 1


## One step, by what is underfoot and what they wear: trainers are soft, boots heavy, heels click on hard floors.
func _footstep(who: Node3D, at: Vector3, steps: Dictionary) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _mute:
		return
	var me := who is Player
	if not me and (cam.global_position.distance_squared_to(at) > 26.0 * 26.0 or _stepping > 10):
		return
	if not steps.has("shoe"):
		var r := randf()
		steps.shoe = "boots" if me else ("trainers" if r < 0.55 else "boots" if r < 0.85 else "heels")
	var floor_ := "concrete"
	var ground := _look_along(at + Vector3.UP * 0.4, Vector3.DOWN, 1.0)
	var y: float = ground.position.y if ground else at.y
	if y > 1.0 or ("home" in who and who.home and who.inside()):
		floor_ = "carpet" if int(floor(y / 3.0)) % 2 == 1 or (who.has_method("inside") and who.inside() and absi(hash(who.home)) % 3 == 0) else "wood"
	elif Town.ground_at(at) == "grass":
		floor_ = "grass"
	var fast := 0.0
	if "velocity" in who:
		fast = clampf((who.velocity.length() - 1.4) / 3.5, 0.0, 1.0)
	var loud := (-17.0 if me else -13.0) + fast * 5.0
	var pitch := randf_range(0.92, 1.08)
	match steps.shoe:
		"boots":
			loud += 2.0
			pitch *= 0.88
		"trainers":
			loud -= 3.0
		"heels":
			if floor_ != "grass" and floor_ != "carpet":
				loud += 3.0
				pitch *= 1.35
	var s := sound("sounds/steps/%s_%03d.wav" % [floor_, randi_range(0, 4)], at + Vector3.UP * 0.05, loud, pitch, &"Steps", 3.0)
	_stepping += 1
	s.finished.connect(func() -> void: _stepping -= 1)
	if me and fast > 0.3:                    # running: your clothes and gear move with you
		sound("sounds/body/gear_%d.wav" % randi_range(0, 3), at + Vector3.UP * 1.1, -22.0 + fast * 6.0, randf_range(0.9, 1.1), &"Steps", 2.0)


## A puddle that slowly spreads under somebody.
func pool(at: Vector3, size: float) -> void:
	var hit := _look_along(at + Vector3.UP * 0.3, Vector3.DOWN, 3.3)
	if hit:
		Blood.here.puddle(hit.position, hit.normal, size)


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
	var place := piece.to_local(at)
	var flow := piece.create_tween()         # goes when the piece goes
	for i in 46:
		flow.tween_callback(func() -> void:
			var from := piece.to_global(place)
			var speed := piece.linear_velocity * 0.75 + Vector3(randfn(0, 0.35), randfn(0.2, 0.3), randfn(0, 0.35))
			Drops.here.toss(from, speed, randf_range(0.0012, 0.003), randf_range(0.006, 0.03), float(i % 3 == 0), -speed * 0.2))
		flow.tween_interval(0.015 + i * 0.0022)
	flow.tween_callback(func() -> void: pool(piece.global_position, randf_range(0.25, 0.45)))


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
	sound("sounds/explosion.mp3", at, 14.0, randf_range(0.92, 1.05), &"Master", 40.0)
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
		scorch(at, normal, 3.0)
	_scorch_below(at + normal * 0.6)


func _scorch_below(from: Vector3) -> void:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.5, Ragdoll.WORLD))
	if hit:
		scorch(hit.position, hit.normal, 3.4)
