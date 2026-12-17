class_name Birds
extends MultiMeshInstance3D
## Pigeons that walk about on the square and fly up when something scares them, and a flock over the roofs.

const PIGEONS := 16
const FLOCK := 26

class Bird:
	var at := Vector3.ZERO
	var yaw := 0.0
	var pitch := 0.0
	var open := 0.0
	var beat := randf() * TAU
	var flap := 0.0
	var flying := false
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var t := 0.0
	var long := 1.0
	var high := 5.0
	var wait := 0.0               # on the ground: until the next few steps
	var steps := 0.0
	var scare := -1.0
	var flock := false
	var lane := Vector3.ZERO
	var dead := false
	var speed := Vector3.ZERO
	var turn := Basis.IDENTITY
	var spin := Vector3.ZERO
	var lies := 0.0               # how long it has been on the ground, 0: still falling

var game: Node3D
var birds: Array[Bird] = []
var _wings: AudioStreamPlayer3D
var _away_to := Vector3.INF
static var _feather: ArrayMesh
var _groups: Array[Vector3] = [Vector3(7.0, 0, 1.0), Vector3(-5.5, 0, -14.0)]


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	extra_cull_margin = 80.0
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _pigeon()
	many.instance_count = PIGEONS + FLOCK
	multimesh = many
	for i in PIGEONS + FLOCK:
		var b := Bird.new()
		b.flock = i >= PIGEONS
		if b.flock:
			b.open = 1.0
			b.flap = 1.0
			b.at = Vector3(randfn(0, 3), 22.0 + randfn(0, 1.5), 25.0 + randfn(0, 3))
			b.speed = Vector3(8, 0, 0)
			b.scare = 0.0
			b.high = randf() * 2.6
		else:
			b.at = _spot(_groups[i % 2])
			b.yaw = randf() * TAU
			b.wait = randf() * 3.0
		birds.append(b)
	_wings = AudioStreamPlayer3D.new()
	_wings.stream = load("res://sounds/wings.wav")
	_wings.unit_size = 6.0
	add_child(_wings)


func _spot(around: Vector3) -> Vector3:
	for i in 12:
		var p := around + Vector3(randfn(0, 1.3), 0, randfn(0, 1.3))
		if Town.ground_at(p) == "stone" and Vector2(p.x, p.z).length() > 3.0:
			p.y = Town.height_at(p)
			return p
	return Vector3(around.x, Town.height_at(around), around.z)


## A shot, an explosion or somebody running.
func scare(from: Vector3, loudness: float) -> void:
	var together := _spot(Vector3(randf_range(-13, 13), 0, randf_range(-13, 13)))       # they land next to each other again
	for i in 6:
		var other := _spot(Vector3(randf_range(-13, 13), 0, randf_range(-13, 13)))
		if other.distance_to(from) > together.distance_to(from):
			together = other
	_away_to = together
	for b in birds:
		if b.flock and not b.dead and loudness > 30.0 and b.at.distance_to(from) < 45.0:       # the flock bursts apart
			b.speed += (b.at - from).normalized() * 5.0 + Vector3(randfn(0, 3), randfn(1, 1), randfn(0, 3))
			b.scare = 1.0
		if not b.dead and not b.flock and not b.flying and b.scare < 0.0 and b.at.distance_to(from) < loudness:
			b.scare = 0.06 + b.at.distance_to(from) / 343.0 + randf() * 0.25


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var took_off := Vector3.INF
	for i in birds.size():
		var b := birds[i]
		if b.dead:
			_fall(b, delta)
			multimesh.set_instance_transform(i, Transform3D(b.turn, b.at - b.turn * Vector3(0, 0.1, 0)))
			multimesh.set_instance_custom_data(i, Color(b.open, 0.0, 0.0))
			continue
		if b.flock:
			_circle(b, now, delta)
		elif b.flying:
			_fly(b, delta)
		else:
			_potter(b, delta)
			if b.flying:
				took_off = b.at
		b.beat += delta * (34.0 if b.flying else 26.0)
		var turn := Basis(Vector3.UP, b.yaw) * Basis(Vector3.RIGHT, b.pitch)
		multimesh.set_instance_transform(i, Transform3D(turn, b.at))
		multimesh.set_instance_custom_data(i, Color(b.open, fmod(b.beat, TAU), b.flap))
	if took_off != Vector3.INF and not _wings.playing:
		_wings.global_position = took_off
		_wings.pitch_scale = randf_range(0.9, 1.1)
		_wings.play()


## The flock: everybody keeps close, flies the way the others fly, and does not bump into anybody.
func _circle(b: Bird, now: float, delta: float) -> void:
	var a := now * 0.13
	var goal := Vector3(sin(a) * 30.0 + sin(a * 2.3) * 10.0, 22.0 + sin(a * 1.7) * 5.0, cos(a * 0.9) * 27.0)
	b.wait -= delta
	if b.wait < 0.0:                      # look around a few times a second
		b.wait = randf_range(0.10, 0.18)
		var middle := Vector3.ZERO
		var way := Vector3.ZERO
		var apart := Vector3.ZERO
		var near := 0
		for other in birds:
			if other == b or not other.flock or other.dead:
				continue
			var to := other.at - b.at
			var far := to.length()
			if far > 9.0:
				continue
			near += 1
			middle += to
			way += other.speed
			if far < 1.5:
				apart -= to / maxf(far * far, 0.05)
		b.lane = (goal - b.at).limit_length(14.0) * 0.20
		if near > 0:
			b.lane += middle / near * 0.55 + (way / near - b.speed) * 0.9 + apart * 1.6
		b.lane += Vector3(randfn(0, 1.2), randfn(0, 0.5), randfn(0, 1.2))
	if b.at.y < 15.0:
		b.lane.y += 6.0 * delta * 10.0
	b.speed += b.lane.limit_length(9.0) * delta
	var fast := b.speed.length()
	b.speed = b.speed / maxf(fast, 0.01) * clampf(fast, 7.0, 12.0 + b.scare * 5.0)
	b.scare = move_toward(b.scare, 0.0, delta * 0.4)
	b.speed.y = clampf(b.speed.y, -4.0, 3.5)
	b.at += b.speed * delta
	b.yaw = lerp_angle(b.yaw, atan2(b.speed.x, b.speed.z), 1.0 - exp(-7.0 * delta))
	b.pitch = lerpf(b.pitch, clampf(-b.speed.y * 0.07, -0.5, 0.4), 1.0 - exp(-5.0 * delta))
	var climbs := b.speed.y > -0.6 or b.scare > 0.2
	b.flap = lerpf(b.flap, 1.0 if climbs and fmod(now * 0.8 + b.high, 2.6) < 1.9 else 0.06, 1.0 - exp(-5.0 * delta))


func _potter(b: Bird, delta: float) -> void:
	b.open = move_toward(b.open, 0.0, delta * 4.0)
	b.flap = 0.0
	if b.scare >= 0.0:
		b.scare -= delta
		if b.scare < 0.0:
			_take_off(b)
			return
	for p: Npc in game.people:
		if absf(p.global_position.x - b.at.x) < 1.1 and absf(p.global_position.z - b.at.z) < 1.1:
			b.yaw = atan2(b.at.x - p.global_position.x, b.at.z - p.global_position.z)        # trot out of the way
			b.steps = 0.4
			if p.velocity.length() > 2.5:
				_take_off(b)
				return
	var mine: Vector3 = game.player.global_position
	var gap := Vector2(mine.x - b.at.x, mine.z - b.at.z).length()
	if gap < (3.2 if game.player.velocity.length() > 3.5 else 1.3):
		_take_off(b)
		return
	b.wait -= delta
	if b.wait < 0.0:
		b.wait = randf_range(0.6, 3.5)
		if randf() < 0.6:
			b.steps = randf_range(0.4, 1.4)
			b.yaw += randfn(0, 0.8)
	if b.steps > 0.0:
		b.steps -= delta
		var next := b.at + Vector3(sin(b.yaw), 0, cos(b.yaw)) * delta * 0.45
		if Town.ground_at(next) == "stone" and Vector2(next.x, next.z).length() > 2.9:
			b.at = next
		else:
			b.yaw += PI * 0.7
		b.pitch = absf(sin(b.steps * 14.0)) * 0.10
	else:
		b.pitch = lerpf(b.pitch, 0.75 if fmod(b.wait, 0.7) < 0.3 and b.wait > 0.8 else 0.0, 1.0 - exp(-18.0 * delta))      # pecking


func _take_off(b: Bird) -> void:
	b.flying = true
	b.scare = -1.0
	b.from = b.at
	b.t = 0.0
	b.high = randf_range(7.0, 13.0)
	var best := b.at
	if _away_to != Vector3.INF and _away_to.distance_to(game.player.global_position) > 7.0:
		best = _spot(_away_to)
	for i in (0 if best != b.at else 5):            # somewhere else on the square, far from whoever is there
		var to := _spot(Vector3(randf_range(-15, 15), 0, randf_range(-15, 15)))
		if to.distance_to(game.player.global_position) > best.distance_to(game.player.global_position):
			best = to
	b.to = best
	b.long = b.from.distance_to(b.to) / 7.0 + b.high * 0.35


func _fly(b: Bird, delta: float) -> void:
	b.t = minf(b.t + delta / b.long, 1.0)
	var t := b.t
	var up := sin(PI * pow(t, 0.75)) * b.high
	var side := (b.to - b.from).cross(Vector3.UP).normalized() * sin(PI * t) * 5.0
	var next := b.from.lerp(b.to, smoothstep(0.0, 1.0, t)) + side + Vector3(0, up, 0)
	var go := next - b.at
	b.at = next
	if go.length() > 0.0001:
		b.yaw = lerp_angle(b.yaw, atan2(go.x, go.z), 1.0 - exp(-9.0 * delta))
		b.pitch = lerpf(b.pitch, clampf(-go.normalized().y, -0.7, 0.4) * 0.6, 1.0 - exp(-6.0 * delta))
	b.open = move_toward(b.open, 1.0, delta * 8.0)
	b.flap = 1.0 if t < 0.55 or t > 0.9 else 0.35
	if t >= 1.0:
		b.flying = false
		b.pitch = 0.0
		b.wait = randf_range(1.0, 3.0)
		b.at.y = Town.height_at(b.at)


# -- shot ------------------------------------------------------------------------------------------

## Whatever bird is in the way of a shot falls down dead. Each PC has its own birds.
func shot_along(from: Vector3, to: Vector3, wide := 0.0, burnt := false) -> int:
	var count := 0
	for b in birds:
		if b.dead:
			continue
		var middle := b.at + Vector3(0, 0.1, 0)
		var near := Geometry3D.get_closest_point_to_segment(middle, from, to)
		if near.distance_to(middle) < wide + (0.15 if b.flying or b.flock else 0.085):
			_kill(b, (to - from).normalized() * 2.2, burnt)
			count += 1
	return count


func blast(at: Vector3) -> void:
	for b in birds:
		var away := b.at - at
		if not b.dead and away.length() < 4.5:
			_kill(b, away.normalized() * (9.0 - away.length()) + Vector3.UP * 3.0, true)


func _kill(b: Bird, push: Vector3, burnt: bool) -> void:
	b.dead = true
	b.lies = 0.0
	b.turn = Basis(Vector3.UP, b.yaw) * Basis(Vector3.RIGHT, b.pitch)
	b.speed = push + (Vector3(sin(b.yaw), 0, cos(b.yaw)) * 5.0 if b.flying or b.flock else Vector3.UP * 0.9)
	b.spin = Vector3(randfn(0, 7), randfn(0, 4), randfn(0, 7))
	b.at.y += 0.1
	_feathers(b.at, push)
	if Settings.blood and not burnt:
		for i in 7:
			Drops.here.toss(b.at, push * randf_range(0.2, 0.9) + Vector3(randfn(0, 0.5), randfn(0.4, 0.5), randfn(0, 0.5)), randf_range(0.0008, 0.0016))


func _fall(b: Bird, delta: float) -> void:
	if b.lies > 0.0:
		b.lies += delta
		b.open = move_toward(b.open, 0.35, delta * 2.0)
		var camera := get_viewport().get_camera_3d()
		if b.lies > 60.0 and (b.lies > 180.0 or camera.global_position.distance_to(b.at) > 15.0 and not camera.is_position_in_frustum(b.at)):
			_again(b)
		return
	b.speed.y -= 9.8 * delta
	b.speed *= 1.0 - 0.9 * delta                  # feathers catch the air
	b.open = move_toward(b.open, 0.6, delta * 2.0)
	b.turn = (Basis.from_euler(b.spin * delta) * b.turn).orthonormalized()
	var next := b.at + b.speed * delta
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(b.at, next + b.speed.normalized() * 0.05, Ragdoll.WORLD))
	if hit and hit.normal.y < 0.5:
		b.speed = b.speed.slide(hit.normal) * 0.4
		return
	if not hit and next.y > -5.0:
		b.at = next
		return
	b.at = (hit.position if hit else next) + Vector3(0, 0.045, 0)
	b.lies = 0.01
	var flat := b.turn.z * Vector3(1, 0, 1)
	b.turn = Basis(Vector3.UP, atan2(flat.x, flat.z)) * Basis(Vector3.BACK, [-1.0, 1.0].pick_random() * randf_range(1.5, 2.9))
	if hit and Settings.blood:
		Blood.here.drop(hit.position, hit.normal, b.speed, 0.012, 0.3)
		for i in 3:
			Blood.here.drop(hit.position + Vector3(randfn(0, 0.05), 0, randfn(0, 0.05)), hit.normal, b.speed, randf_range(0.002, 0.005), 0.2)
	Gore.here.sound("sounds/fall_grass.wav", b.at, -14.0, randf_range(1.6, 1.9))


## Another one comes flying in.
func _again(b: Bird) -> void:
	b.dead = false
	b.open = 1.0
	if b.flock:
		b.at = Vector3(randf_range(-60, 60), 24.0, -60.0)
		b.speed = Vector3(0, 0, 9)
		b.scare = 0.0
		return
	var from := randf() * TAU
	b.at = Vector3(sin(from) * 40.0, 16.0, cos(from) * 40.0)
	b.yaw = from + PI
	_take_off(b)
	b.from = b.at
	b.high = 1.0
	b.long = b.from.distance_to(b.to) / 8.0


func _feathers(at: Vector3, push: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 12
	p.lifetime = 3.2
	p.explosiveness = 0.97
	p.direction = push
	p.spread = 70.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 2.6
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.gravity = Vector3(0.1, -0.75, 0)
	p.particle_flag_rotate_y = true
	p.angle_max = 360.0
	p.angular_velocity_min = -200.0
	p.angular_velocity_max = 200.0
	p.scale_amount_min = 0.5
	p.color_initial_ramp = Gradient.new()
	p.color_initial_ramp.colors = PackedColorArray([Color(0.02, 0.022, 0.03), Color(0.13, 0.14, 0.16)])
	if _feather == null:
		_feather = _make_feather()
	p.mesh = _feather
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(3.6).timeout.connect(p.queue_free)


static func _make_feather() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := [0.001, 0.007, 0.008, 0.006, 0.0]
	for i in 4:
		for corner: Vector2 in [Vector2(i, -1), Vector2(i, 1), Vector2(i + 1, -1), Vector2(i + 1, -1), Vector2(i, 1), Vector2(i + 1, 1)]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(corner.y * wide[int(corner.x)], 0.010 * sin(corner.x * 0.8), corner.x * 0.013 - 0.026))
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.8
	tool.set_material(m)
	return tool.commit()


## Looks along +Z, stands on y = 0, 32 cm long.
func _pigeon() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# z, middle height, half width, half height, colour
	var rings := [[-0.17, 0.085, 0.030, 0.004, Color(0.10, 0.11, 0.13)], [-0.10, 0.09, 0.026, 0.010, Color(0.22, 0.24, 0.28)], [-0.06, 0.098, 0.036, 0.030, Color(0.30, 0.33, 0.38)],
		[0.0, 0.103, 0.052, 0.048, Color(0.28, 0.31, 0.36)], [0.045, 0.120, 0.046, 0.050, Color(0.16, 0.18, 0.24)], [0.066, 0.150, 0.030, 0.030, Color(0.06, 0.17, 0.12)],
		[0.070, 0.178, 0.020, 0.016, Color(0.10, 0.10, 0.18)], [0.086, 0.192, 0.019, 0.018, Color(0.17, 0.19, 0.24)], [0.104, 0.190, 0.010, 0.010, Color(0.17, 0.18, 0.22)], [0.108, 0.188, 0.004, 0.004, Color(0.45, 0.43, 0.42)], [0.124, 0.183, 0.0015, 0.002, Color(0.06, 0.05, 0.05)]]
	var sides := 8
	for r in rings.size() - 1:
		for k in sides:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)]:
				var ring: Array = rings[r + corner.x]
				var a := TAU * (k + corner.y) / sides
				tool.set_color((ring[4] as Color).srgb_to_linear())
				tool.set_uv(Vector2.ZERO)
				tool.set_normal(Vector3(cos(a), sin(a), 0.0))
				tool.add_vertex(Vector3(cos(a) * ring[2], ring[1] + sin(a) * ring[3], ring[0]))
	for side: float in [-1.0, 1.0]:
		var outline := [[Vector3(0.035, 0.125, 0.06), Vector3(0.035, 0.125, -0.07)], [Vector3(0.14, 0.125, 0.075), Vector3(0.14, 0.125, -0.06)], [Vector3(0.23, 0.125, 0.035), Vector3(0.22, 0.125, -0.055)], [Vector3(0.32, 0.125, -0.05), Vector3(0.31, 0.125, -0.07)]]
		for s in 3:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)]:
				var p: Vector3 = outline[s + corner.x][corner.y]
				tool.set_color((Color(0.34, 0.37, 0.42) if corner.y == 0 else Color(0.08, 0.08, 0.10)).srgb_to_linear())
				tool.set_uv(Vector2((p.x - 0.03) / 0.29, 0))
				tool.set_normal(Vector3.UP)
				tool.add_vertex(Vector3(p.x * side, p.y, p.z))
		for leg: Array in [[Vector3(0.016, 0.07, 0.0), Vector3(0.018, 0.0, 0.01)]]:
			for corner: Vector3 in [leg[0], leg[1] + Vector3(0.004, 0, 0.0), leg[1] - Vector3(0.004, 0, 0.0), leg[1], leg[1] + Vector3(0.008, 0.002, 0.025), leg[1] + Vector3(-0.008, 0.002, 0.025)]:
				tool.set_color(Color(0.5, 0.12, 0.10))
				tool.set_uv(Vector2.ZERO)
				tool.set_normal(Vector3.UP)
				tool.add_vertex(corner * Vector3(side, 1, 1))
	var mesh := tool.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://look/bird.gdshader")
	mesh.surface_set_material(0, mat)
	return mesh
