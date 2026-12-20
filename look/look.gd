class_name Look
extends Node3D
## The sky, the light and everything the eye does with them. Follows the graphics settings while you play.

const SUN := Vector3(-0.374, 0.745, 0.552)    # where the sun is in textures/sky.hdr (tools/sun.gd prints it)

## Maps without this sky: how bright the eye is, the light that is everywhere, the haze, and what you hear.
const MOODS := {
	"night": {"exposure": 1.35, "light": Color(0.30, 0.38, 0.62), "power": 0.34, "haze": 0.010, "sounds": [["crickets", -20.0], ["rain", -17.0]]},
	"hospital": {"exposure": 1.2, "light": Color(0.55, 0.72, 0.62), "power": 0.07, "haze": 0.016, "sounds": [["drone", -11.0]]},
	"subway": {"exposure": 1.15, "light": Color(0.70, 0.78, 0.85), "power": 0.10, "haze": 0.010, "sounds": [["drone", -15.0]]},
	"mall": {"exposure": 1.1, "light": Color(1.0, 0.93, 0.86), "power": 0.22, "haze": 0.002, "sounds": [["mall_music", -21.0], ["fountain", -30.0]]},
	"bathroom": {"exposure": 1.25, "light": Color(0.62, 0.75, 0.45), "power": 0.05, "haze": 0.018, "sounds": []},
	"factory": {"exposure": 1.2, "light": Color(0.85, 0.84, 0.80), "power": 0.16, "haze": 0.009, "sounds": [["drone", -17.0]]},
}

var mood: Dictionary = MOODS.get(Town.kind, {})
var env := Environment.new()
var sun := DirectionalLight3D.new()
var _flare := ColorRect.new()
var _panorama: PanoramaSkyMaterial
var _shown := ""
var _rain := 0.0
var _glare := 0.0
var _seen := 0.0
var _check := 0.0


## NVIDIA DLSS runs here: an RTX card, the add-on loaded and NVIDIA's files on this PC.
static func has_dlss() -> bool:
	return Engine.has_singleton("LatencyUpscaling") and Engine.get_singleton("LatencyUpscaling").is_dlss_supported()


func _ready() -> void:
	var material := PanoramaSkyMaterial.new()
	_panorama = material
	var sky := Sky.new()
	sky.sky_material = material
	if mood:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.004, 0.006, 0.014) if Town.kind == "night" else Color.BLACK
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = mood.light
		env.ambient_light_energy = mood.power
	else:
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = mood.get("exposure", 1.15)
	env.ssao_enabled = true
	env.ssao_intensity = 2.2
	env.ssao_radius = 0.8
	env.ssao_light_affect = 0.25       # corners and gaps stay darker in the sun too
	env.ssao_ao_channel_affect = 0.3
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
	env.volumetric_fog_density = mood.get("haze", 0.0024)
	env.volumetric_fog_albedo = Color(1.0, 0.97, 0.92)
	env.volumetric_fog_anisotropy = 0.3 if mood else 0.72
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	# what the screen does not show: one for the square, and one for each street along the shop windows
	if Town.kind in ["town", "night"]:
		_probes()
	if not mood:
		_daylight()
	_lens()
	for s: Array in mood.get("sounds", [["city", -19.0]]):
		var file := "res://sounds/%s.%s" % [s[0], "mp3" if s[0] == "city" else "wav"]
		if not ResourceLoader.exists(file):
			continue
		var all_around := AudioStreamPlayer.new()
		all_around.stream = load(file)
		all_around.volume_db = s[1]
		all_around.bus = &"Outside" if not mood or Town.kind == "night" else &"World"
		all_around.finished.connect(all_around.play)
		add_child(all_around)
		all_around.play()

	Settings.changed.connect(adjust)
	adjust.call_deferred()


func _probes() -> void:
	_probe(Vector3(0, 18, 0), Vector3(90, 40, 90), Vector3(0, -15, 8))
	for s: float in [-1.0, 1.0]:
		_probe(Vector3(0, 8, s * 28.5), Vector3(66, 17, 9), Vector3(0, -6, 0))
		_probe(Vector3(s * 28.5, 8, 0), Vector3(9, 17, 48), Vector3(0, -6, 0))


func _daylight() -> void:
	add_child(sun)
	sun.look_at_from_position(SUN * 10, Vector3.ZERO)
	sun.light_color = Color(1.0, 0.95, 0.87)
	sun.light_energy = 1.7
	sun.light_angular_distance = 0.5
	sun.light_volumetric_fog_energy = 1.0
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.directional_shadow_max_distance = 70.0


func _lens() -> void:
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
	env.sdfgi_enabled = Settings.bounce == 1 and not mood       # from inside it is all walls to it
	env.ssil_enabled = (Settings.bounce == 0 or not mood.is_empty() and Settings.bounce > 0) and Settings.mirrors
	env.ssao_enabled = Settings.mirrors
	env.ssr_enabled = Settings.mirrors
	sun.shadow_enabled = Settings.shadows > 0
	RenderingServer.directional_shadow_atlas_set_size([256, 1024, 2048, 4096][Settings.shadows], true)
	sun.directional_shadow_max_distance = [20.0, 35.0, 55.0, 70.0][Settings.shadows] * (0.7 if Settings.gray else 1.0)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if Settings.gray or Settings.shadows < 3 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.22 if Settings.gray or Settings.shadows < 3 else 0.1
	env.volumetric_fog_enabled = Settings.beams
	_sky()
	var view := get_viewport()
	view.use_taa = false
	var dlss := Settings.upscaling >= 4 and Look.has_dlss()
	if Engine.has_singleton("LatencyUpscaling"):      # NVIDIA's add-on takes Godot's FSR 2 slot over and picks the size itself
		var nv := Engine.get_singleton("LatencyUpscaling")
		nv.set("dlss_enabled", dlss)
		if dlss:
			nv.set("dlss_quality", [1, 2, 3, 4][Settings.upscaling - 4])
	if dlss:
		view.msaa_3d = Viewport.MSAA_DISABLED
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		view.scaling_3d_scale = 1.0
		view.fsr_sharpness = 0.5
	elif Settings.upscaling == 0:
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		view.scaling_3d_scale = 1.0
		view.msaa_3d = Viewport.MSAA_4X
	else:
		view.msaa_3d = Viewport.MSAA_DISABLED
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		view.scaling_3d_scale = [1.0, 0.77, 0.67, 0.5, 0.67, 0.67, 0.67, 0.67][Settings.upscaling]     # DLSS missing: FSR 2 balanced
		view.fsr_sharpness = 0.5
	view.mesh_lod_threshold = 1.5 / Settings.detail
	if mood:
		env.adjustment_enabled = false
		_real()
	RenderingServer.global_shader_parameter_set("grass_far", 18.0 * Settings.detail)
	for near: GeometryInstance3D in get_tree().get_nodes_in_group("near_only"):
		near.visibility_range_end = 20.0 * Settings.detail


## The sky is sunny or cloudy; the sun still comes through the clouds, or everything would look flat.
func _sky() -> void:
	var file := "sky_grey" if Settings.gray else "sky"
	if _shown != file:
		_shown = file
		_panorama.panorama = load("res://textures/%s.hdr" % file)
	if not mood:
		cloudy(_rain)


## Clouds in front of the sun: 0 none, 1 it pours.
func cloudy(amount: float) -> void:
	_rain = amount
	var gray: bool = Settings.gray
	sun.light_energy = lerpf(1.25 if gray else 1.7, 0.22, amount)
	sun.light_color = (Color(1.0, 0.97, 0.93) if gray else Color(1.0, 0.95, 0.87)).lerp(Color(0.80, 0.87, 1.0), amount)
	sun.light_angular_distance = 2.5 if gray else 0.5
	sun.shadow_blur = 2.6 if gray else 1.2
	sun.light_specular = lerpf(0.0 if gray else 0.5, 0.0, amount)       # behind clouds there is no sun to see in a puddle
	env.background_energy_multiplier = lerpf(0.62 if gray else 1.0, 0.45 if gray else 0.8, amount)
	env.ambient_light_energy = lerpf(1.5 if gray else 1.0, 1.9 if gray else 1.7, amount)
	env.volumetric_fog_density = lerpf(0.0024, 0.0085, amount)
	env.fog_enabled = amount > 0.0             # the blue sky goes behind the clouds
	env.fog_light_color = Color(0.46, 0.49, 0.53)
	env.fog_density = 0.004 * amount
	env.fog_sky_affect = 0.9 * amount
	env.fog_sun_scatter = 0.0
	env.adjustment_enabled = amount > 0.0 or gray
	env.adjustment_saturation = lerpf(0.88 if gray else 1.0, 0.68, amount)
	env.adjustment_contrast = 1.03 if gray else 1.0
	env.tonemap_exposure = lerpf(1.42 if gray else 1.15, 1.42 if gray else 1.22, amount)
	_real()


## How bright the light is that was worked out ahead for the new street (lane/light.gd).
func _tell_lane() -> void:
	const BLUE := Vector3(0.38, 0.45, 0.66)         # what both skies give on average, from above
	const GREY := Vector3(1.49, 1.49, 1.49)
	var sky := (GREY / BLUE if Settings.gray else Vector3.ONE) * env.ambient_light_energy * env.background_energy_multiplier
	var light := Vector3(sun.light_color.r, sun.light_color.g, sun.light_color.b) * sun.light_energy
	if mood:
		sky = Vector3(mood.light.r, mood.light.g, mood.light.b) * float(mood.power) / BLUE
		light = Vector3.ZERO
	RenderingServer.global_shader_parameter_set("sky_now", sky)
	RenderingServer.global_shader_parameter_set("sun_now", light)


## Through a real body camera: less light from all around, more glow, harder contrast, washed colours.
func _real() -> void:
	var real: bool = Settings.gray or not mood.is_empty()     # a grey, dark day, with or without the body camera
	env.glow_intensity = 0.35 if real else 0.25
	env.glow_bloom = 0.06 if real else 0.0
	env.glow_hdr_threshold = 0.85 if real else 1.0
	if real:
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.12
		env.adjustment_saturation = minf(env.adjustment_saturation if env.adjustment_saturation > 0.0 else 1.0, 0.8)
		if not mood:
			env.ambient_light_energy *= 1.05
			sun.light_energy *= 0.6                 # no sunshine: a low grey sky
			env.background_energy_multiplier *= 0.5
			env.tonemap_exposure *= 1.05
	_tell_lane()


## Tells the plants who is near: you, and the people closest to you.
func _walkers(camera: Camera3D) -> void:
	if not camera or not is_instance_valid(Room.game) or not Room.game.get("player"):
		return
	var me: CharacterBody3D = Room.game.player
	var eye := camera.global_position
	var near := []
	for p: Npc in Room.game.people:
		var far := p.global_position.distance_squared_to(eye)
		if far < 400.0 and p.visible:
			near.append([far, p])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in 4:
		var one: CharacterBody3D = me if i == 0 else near[i - 1][1] if near.size() >= i else null
		var v := Vector4(0, -1000, 0, 0)
		if one:
			var at := one.get_global_transform_interpolated().origin
			v = Vector4(at.x, at.y, at.z, one.velocity.length())
		RenderingServer.global_shader_parameter_set(WALKERS[i], v)


const WALKERS := [&"walker_0", &"walker_1", &"walker_2", &"walker_3"]


## Is the sun in the picture, and does anything stand in front of it?
func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	_walkers(camera)
	if not camera or not Settings.lens or mood or sun.light_energy < 1.0:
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
