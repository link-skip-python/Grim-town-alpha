class_name Weather
extends Node3D
## Now and then a shower passes over the town. It thins the blood and washes it away.

const FIRST := [200.0, 420.0]       # seconds until the first one
const BETWEEN := [300.0, 640.0]
const LASTS := [60.0, 110.0]

var look: Look
var amount := 0.0                   # how hard it rains, 0 to 1
var _goal := 0.0
var _rain: GPUParticles3D
var _sound := AudioStreamPlayer.new()
var _next := randf_range(FIRST[0], FIRST[1])
var _wet := 0.0                     # the ground stays wet for a while
var _dry := {}                      # what the puddles are like without rain
var _told := -1.0


func _ready() -> void:
	_rain = rain(self)
	var streaks := (_rain.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	streaks.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streaks.albedo_color = Color(0.62, 0.67, 0.74, 0.30)
	_rain.amount_ratio = 0.0
	_rain.emitting = false
	_sound.stream = load("res://sounds/rain.wav")
	_sound.volume_db = -60.0
	_sound.bus = &"Outside"
	_sound.finished.connect(_sound.play)
	add_child(_sound)
	for mat in Town.wet:
		var puddles: Variant = mat.get_shader_parameter("puddles")
		if puddles != null:
			_dry[mat] = float(puddles)


## Start or stop it.
func turn(on: bool) -> void:
	_goal = 1.0 if on else 0.0
	_next = randf_range(LASTS[0], LASTS[1]) if on else randf_range(BETWEEN[0], BETWEEN[1])


func _process(delta: float) -> void:
	if not Net.joined:
		_next -= delta
		if _next < 0.0:
			turn(_goal == 0.0)
			if Net.hosting:
				Net.tell_weather(_goal > 0.0)
	if amount == _goal and amount == 0.0 and _wet == 0.0:
		return
	amount = move_toward(amount, _goal, delta / 14.0)
	_wet = move_toward(_wet, 1.0 if amount > 0.4 else 0.0, delta / (25.0 if amount > 0.4 else 200.0))
	var camera := get_viewport().get_camera_3d()
	if camera:
		_rain.global_position = camera.global_position + Vector3(0, 8.5, 0)
	_rain.emitting = amount > 0.02
	_rain.amount_ratio = maxf(amount, 0.01)
	if amount > 0.02 and not _sound.playing:
		_sound.play()
	elif amount <= 0.02 and _sound.playing:
		_sound.stop()
	_sound.volume_db = linear_to_db(maxf(amount * 0.16, 0.0001))
	Blood.here.raining = amount
	RenderingServer.global_shader_parameter_set("rain_now", amount)
	if look and absf(_told - amount) > 0.004:
		_told = amount
		look.cloudy(amount)
	if Engine.get_process_frames() % 20 == 0:
		for mat: ShaderMaterial in _dry:
			if _dry[mat] > 0.0:
				mat.set_shader_parameter("puddles", minf(_dry[mat] + 0.28 * _wet, maxf(0.7, _dry[mat])))


## Rain around the camera that stops at the roofs.
static func rain(parent: Node3D) -> GPUParticles3D:
	var out := GPUParticles3D.new()
	var fall := ParticleProcessMaterial.new()
	fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fall.emission_box_extents = Vector3(13, 0.5, 13)
	fall.direction = Vector3(0.06, -1, 0.03)
	fall.spread = 1.5
	fall.initial_velocity_min = 11.0
	fall.initial_velocity_max = 13.0
	fall.gravity = Vector3.ZERO
	fall.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	out.process_material = fall
	var streak := QuadMesh.new()
	streak.size = Vector2(0.008, 0.45)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.82, 1.0, 0.20)
	mat.roughness = 0.2
	mat.emission_enabled = true
	mat.emission = Color(0.10, 0.12, 0.16)
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA      # no thick bars right before your eyes
	mat.distance_fade_min_distance = 0.8
	mat.distance_fade_max_distance = 3.0
	streak.material = mat
	out.draw_pass_1 = streak
	out.amount = 5000
	out.lifetime = 0.9
	out.local_coords = false
	out.visibility_aabb = AABB(Vector3(-16, -13, -16), Vector3(32, 15, 32))
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(out)
	var roofs := GPUParticlesCollisionHeightField3D.new()     # it does not rain inside
	roofs.size = Vector3(96, 24, 96)
	roofs.position = Vector3(0, 11.0, 0)
	roofs.heightfield_mask = 1                                # without this blood and people count as a roof
	roofs.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_1024
	roofs.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	parent.add_child(roofs)
	return out
