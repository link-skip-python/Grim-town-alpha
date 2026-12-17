class_name Look
extends Node3D
## The sky, the light and everything the eye does with them. Follows the graphics settings while you play.

const SUN := Vector3(-0.374, 0.745, 0.552)    # where the sun is in textures/sky.hdr (tools/sun.gd prints it)

var env := Environment.new()
var sun := DirectionalLight3D.new()
var _flare := ColorRect.new()
var _glare := 0.0
var _seen := 0.0
var _check := 0.0


func _ready() -> void:
	var material := PanoramaSkyMaterial.new()
	material.panorama = load("res://textures/sky.hdr")
	var sky := Sky.new()
	sky.sky_material = material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.ssao_enabled = true
	env.ssao_intensity = 1.6
	env.ssr_enabled = true             # wet blood mirrors people and buildings
	env.ssr_max_steps = 32
	env.ssr_fade_in = 0.05
	env.ssr_fade_out = 2.0
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 3
	env.sdfgi_min_cell_size = 0.25
	env.sdfgi_energy = 0.9
	env.volumetric_fog_density = 0.0024
	env.volumetric_fog_albedo = Color(1.0, 0.97, 0.92)
	env.volumetric_fog_anisotropy = 0.72
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	# what the screen does not show: one for the square, and one for each street along the shop windows
	_probe(Vector3(0, 18, 0), Vector3(90, 40, 90), Vector3(0, -15, 8))
	for s: float in [-1.0, 1.0]:
		_probe(Vector3(0, 8, s * 28.5), Vector3(66, 17, 9), Vector3(0, -6, 0))
		_probe(Vector3(s * 28.5, 8, 0), Vector3(9, 17, 48), Vector3(0, -6, 0))

	add_child(sun)
	sun.look_at_from_position(SUN * 10, Vector3.ZERO)
	sun.light_color = Color(1.0, 0.95, 0.87)
	sun.light_energy = 1.7
	sun.light_angular_distance = 0.5
	sun.light_volumetric_fog_energy = 1.0
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.directional_shadow_max_distance = 70.0

	var layer := CanvasLayer.new()
	layer.layer = -1                    # under the counters and the menu
	add_child(layer)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://look/lens.gdshader")
	_flare.material = mat
	_flare.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flare.visible = false
	layer.add_child(_flare)
	_flare.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var street := AudioStreamPlayer.new()
	street.stream = load("res://sounds/city.mp3")
	street.stream.loop = true
	street.volume_db = -19.0
	add_child(street)
	street.play()

	Settings.changed.connect(adjust)
	adjust.call_deferred()


func _probe(at: Vector3, size: Vector3, origin: Vector3) -> void:
	var probe := ReflectionProbe.new()
	probe.size = size
	probe.origin_offset = origin
	probe.position = at
	probe.box_projection = true
	probe.max_distance = 120.0
	probe.blend_distance = 1.5
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.cull_mask = 1
	add_child(probe)


func adjust() -> void:
	env.sdfgi_enabled = Settings.bounce == 1
	env.ssil_enabled = Settings.bounce == 0 and Settings.mirrors
	env.ssao_enabled = Settings.mirrors
	env.ssr_enabled = Settings.mirrors
	sun.shadow_enabled = Settings.shadows > 0
	RenderingServer.directional_shadow_atlas_set_size([256, 1024, 2048, 4096][Settings.shadows], true)
	sun.directional_shadow_max_distance = [20.0, 35.0, 55.0, 70.0][Settings.shadows]
	env.volumetric_fog_enabled = Settings.beams
	var view := get_viewport()
	view.use_taa = false
	if Settings.upscaling == 0:
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		view.scaling_3d_scale = 1.0
		view.msaa_3d = Viewport.MSAA_4X
	else:
		view.msaa_3d = Viewport.MSAA_DISABLED
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		view.scaling_3d_scale = [1.0, 0.77, 0.67, 0.5][Settings.upscaling]
		view.fsr_sharpness = 0.5
	view.mesh_lod_threshold = 1.5 / Settings.detail
	RenderingServer.global_shader_parameter_set("grass_far", 18.0 * Settings.detail)
	for near: GeometryInstance3D in get_tree().get_nodes_in_group("near_only"):
		near.visibility_range_end = 20.0 * Settings.detail


## Is the sun in the picture, and does anything stand in front of it?
func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera or not Settings.lens:
		_flare.visible = false
		_glare = 0.0
		return
	var at := camera.global_position + SUN.normalized() * 1000.0
	var size := get_viewport().get_visible_rect().size
	var uv := Vector2(9, 9) if camera.is_position_behind(at) else camera.unproject_position(at) / size
	_check -= delta
	if _check < 0.0 and absf(uv.x - 0.5) < 0.9 and absf(uv.y - 0.5) < 0.9:
		_check = 0.06
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + SUN.normalized() * 150.0, Ragdoll.WORLD | Ragdoll.LAYER)
		_seen = 0.0 if get_world_3d().direct_space_state.intersect_ray(ray) else 1.0
	var edge := maxf(absf(uv.x - 0.5), absf(uv.y - 0.5))
	_glare = lerpf(_glare, _seen * (1.0 - smoothstep(0.45, 0.8, edge)), 1.0 - exp(-12.0 * delta))
	_flare.visible = _glare > 0.01
	if _flare.visible:
		var mat := _flare.material as ShaderMaterial
		mat.set_shader_parameter("sun", uv)
		mat.set_shader_parameter("strength", _glare)
		mat.set_shader_parameter("shape", size.x / size.y)
