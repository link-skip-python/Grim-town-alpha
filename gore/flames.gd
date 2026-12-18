class_name Flames
extends Node3D
## Something that burns: a person (from head to foot, and they go black), or a patch of ground or wall.

const MOST := 45                   # patches at once
const LIGHTS := 5
const SOUNDS := 5

static var _patches: Array[Flames] = []
static var _lit := 0
static var _heard := 0
static var _material: ShaderMaterial

var body: Body                     # whoever burns
var by := 1                        # which player lit it
var lasts := 6.0

var _age := 0.0
var _next := 0.0
var _out := false
var _all: Array[CPUParticles3D] = []
var _light: OmniLight3D
var _voice: AudioStreamPlayer3D


static func _fire() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://gore/flame.gdshader")
		_material.set_shader_parameter("tall", 1.5)
	return _material


## Tongues of fire that keep rising from a spot.
static func tongues(amount: int, life: float, size: float, room: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = room
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0.1, 1.9, 0)
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.45))
	grow.add_point(Vector2(0.3, 1.0))
	grow.add_point(Vector2(1, 0.45))
	p.scale_amount_curve = grow
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = _fire()
	p.mesh = quad
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	p.color_ramp = fade
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return p


## What comes out of the flamethrower, along -Z.
static func stream() -> CPUParticles3D:
	var p := tongues(110, 0.5, 1.25, Vector3.ONE * 0.01)
	p.direction = Vector3.FORWARD
	p.spread = 3.2
	p.initial_velocity_min = 11.5
	p.initial_velocity_max = 14.0
	p.gravity = Vector3(0, -3.0, 0)
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.05))
	grow.add_point(Vector2(0.35, 0.38))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	p.emitting = false
	p.top_level = true
	return p


static func smoke(amount: int, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 2.6
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 14.0
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.5
	p.gravity = Vector3(0.25, 0.5, 0)
	Gore.here._puffs(p, "smoke_07", size, Color(0.05, 0.045, 0.04, 0.5), false)
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return p


## Somebody burns.
static func on(p_body: Body) -> Flames:
	var f := Flames.new()
	f.body = p_body
	f.lasts = INF
	Gore.here.add_child(f)
	var spots := {"head": [9, 0.30, Vector3(0.06, 0.08, 0.06)], "chest": [16, 0.50, Vector3(0.15, 0.16, 0.09)], "pelvis": [11, 0.46, Vector3(0.14, 0.12, 0.09)],
		"forearm_L": [6, 0.26, Vector3(0.05, 0.1, 0.05)], "forearm_R": [6, 0.26, Vector3(0.05, 0.1, 0.05)],
		"shin_L": [7, 0.32, Vector3(0.06, 0.15, 0.06)], "shin_R": [7, 0.32, Vector3(0.06, 0.15, 0.06)]}
	for bone: String in spots:
		var limb: int = Body.GROUPS[bone]
		if p_body.cut.has(limb) or (p_body.waist != Vector4.ZERO and (limb > 2 or bone == "pelvis")):
			continue
		var p := tongues(spots[bone][0], 0.62, spots[bone][1], spots[bone][2])
		p_body._attach(bone).add_child(p)
		p.position = p_body.rest_of(bone) + Vector3(0, 0.1 if bone in ["head", "chest"] else 0.0 if bone == "pelvis" else -0.12, 0.02)
		f._all.append(p)
	f._all.append(smoke(16, 1.0))
	f.add_child(f._all[-1])
	f._begin(1.5, 4.5)
	return f


## A puddle of burning fuel. Where it burns already, it only burns for longer.
static func patch(at: Vector3, normal: Vector3, p_by: int) -> void:
	for old in _patches:
		if old.global_position.distance_to(at) < 0.65:
			old.lasts = minf(old.lasts + 1.2, old._age + 8.0)
			return
	if _patches.size() >= MOST:
		_patches[0]._stop()
	var f := Flames.new()
	f.by = p_by
	f.lasts = randf_range(5.0, 8.0)
	Gore.here.add_child(f)
	f.global_position = at
	_patches.append(f)
	var flat := normal.y > 0.6
	var p := tongues(12, 0.7, 0.62, Vector3(0.36, 0.02, 0.36) if flat else Vector3(0.28, 0.3, 0.28))
	f._all.append(p)
	f.add_child(p)
	p.position = normal * 0.06 + Vector3.UP * (0.2 if flat else 0.0)
	if randf() < 0.35:
		f._all.append(smoke(6, 1.1))
		f.add_child(f._all[-1])
	Gore.here.scorch(at, normal, randf_range(0.9, 1.4))
	f._begin(1.2, 4.0)


static func clear() -> void:
	for f in _patches.duplicate():
		f._stop()


func _begin(energy: float, reach: float) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _lit < LIGHTS:
		_lit += 1
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.52, 0.18)
		_light.light_energy = energy
		_light.omni_range = reach
		_light.set_meta("energy", energy)
		add_child(_light)
		_light.position.y = 0.6
		_all.append(_embers())
		add_child(_all[-1])
		var heat := MeshInstance3D.new()         # hot air wavering above it
		var quad := QuadMesh.new()
		quad.size = Vector2(1.1, 1.8)
		heat.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://gore/heat.gdshader")
		heat.material_override = mat
		heat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		heat.position.y = 1.4
		add_child(heat)
	if _heard < SOUNDS:
		_heard += 1
		_voice = AudioStreamPlayer3D.new()
		_voice.stream = load("res://sounds/burning.wav")
		_voice.unit_size = 5.0
		_voice.volume_db = 2.0 if body else -4.0
		_voice.finished.connect(_voice.play)
		add_child(_voice)
		_voice.play(randf() * 6.0)


func _process(delta: float) -> void:
	if Gore.here._mute:              # only shown to the graphics card
		return
	_age += delta
	if body:
		if not is_instance_valid(body) or not body.is_inside_tree():
			_stop()
			return
		var npc := body.get_parent() as Npc
		global_position = npc.middle_of() if npc else global_position
	if _light:
		var flicker := 0.8 + 0.25 * sin(_age * 17.0 + get_instance_id()) * sin(_age * 7.3) + randf() * 0.1
		_light.light_energy = _light.get_meta("energy") * (0.0 if _out else flicker * minf(_age * 3.0, 1.0))
	if _out:
		return
	_next -= delta
	if _next > 0.0:
		return
	_next = 0.25
	if body:
		body.char_skin(0.027)
	elif _age > lasts:
		_stop()
	elif not Net.joined and Gore.here.get_parent().has_method("everyone"):
		for p: Npc in Gore.here.get_parent().everyone():
			if p.alight or (p is Friend and Net.online and not Net.rules.friendly_fire and (p as Friend).number != by):
				continue
			var off := (p.middle_of() if p.body.doll else p.global_position) - global_position
			if Vector2(off.x, off.z).length() < 0.6 and absf(off.y) < 1.0:
				p.ignite(by)


## Sparks of glowing ash rising and drifting.
static func _embers() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 2.2
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.3
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0.15, 0.25, 0.0)
	p.damping_min = 0.2
	p.damping_max = 0.6
	var dot := SphereMesh.new()
	dot.radius = 0.006
	dot.height = 0.012
	dot.radial_segments = 6
	dot.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.55, 0.15)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.1)
	mat.emission_energy_multiplier = 5.0
	dot.material = mat
	p.mesh = dot
	p.scale_amount_curve = Curve.new()
	p.scale_amount_curve.add_point(Vector2(0, 1))
	p.scale_amount_curve.add_point(Vector2(0.8, 0.6))
	p.scale_amount_curve.add_point(Vector2(1, 0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Goes out; the last flames and the smoke may rise first.
func _stop() -> void:
	if _out:
		return
	_out = true
	_patches.erase(self)
	for p in _all:
		if is_instance_valid(p):
			p.emitting = false
	if _light:
		_lit -= 1
	if _voice:
		_heard -= 1
		_voice.finished.disconnect(_voice.play)
		_voice.create_tween().tween_property(_voice, "volume_db", -50.0, 0.8)
	var all := _all.duplicate()
	get_tree().create_timer(2.7).timeout.connect(func() -> void:
		for p: Variant in all:
			if is_instance_valid(p):
				p.queue_free()
		if is_instance_valid(self):
			queue_free())


func _exit_tree() -> void:
	if not _out:
		_out = true
		_patches.erase(self)
		if _light:
			_lit -= 1
		if _voice:
			_heard -= 1
