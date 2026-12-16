class_name Birds
extends MultiMeshInstance3D
## Pigeons that walk about on the square and fly up when something scares them, and a flock over the roofs.

const PIGEONS := 16
const FLOCK := 14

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

var game: Node3D
var birds: Array[Bird] = []
var _wings: AudioStreamPlayer3D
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
			b.lane = Vector3(randfn(0, 2.5), randfn(0, 1.2), randfn(0, 2.5))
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
	for b in birds:
		if not b.flock and not b.flying and b.scare < 0.0 and b.at.distance_to(from) < loudness:
			b.scare = 0.06 + b.at.distance_to(from) / 343.0 + randf() * 0.25


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var took_off := Vector3.INF
	for i in birds.size():
		var b := birds[i]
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


func _circle(b: Bird, now: float, delta: float) -> void:
	var a := now * 0.11
	var middle := Vector3(sin(a) * 34.0 + sin(a * 2.3) * 8.0, 23.0 + sin(a * 1.7) * 3.0, cos(a * 0.9) * 30.0)
	var goal := middle + b.lane.rotated(Vector3.UP, a) + Vector3(0, sin(now * 0.9 + b.lane.x) * 0.5, 0)
	var go := goal - b.at
	b.at = goal
	if go.length() > 0.001 and go.length() < 5.0:
		b.yaw = lerp_angle(b.yaw, atan2(go.x, go.z), 1.0 - exp(-5.0 * delta))
	b.flap = lerpf(b.flap, 1.0 if sin(now * 0.7 + b.lane.z) > -0.2 else 0.05, 1.0 - exp(-4.0 * delta))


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
	for i in 5:            # somewhere else on the square, far from whoever is there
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
