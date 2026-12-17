extends Town
## The town after dark: rain, street lamps, neon, and light behind some of the windows.

const GLOWS := [Color(1.0, 0.16, 0.30), Color(0.10, 0.75, 1.0), Color(1.0, 0.62, 0.10), Color(0.35, 1.0, 0.45), Color(0.80, 0.25, 1.0), Color(1.0, 0.85, 0.55)]

var _dice := RandomNumberGenerator.new()      # not the one that decides what the houses look like
var _rain: GPUParticles3D
var _glows := 0


func build() -> void:
	_dice.seed = 31
	await super()
	for mat in wet:                           # it has been raining for hours
		var dry: Variant = mat.get_shader_parameter("puddles")
		if dry != null:
			mat.set_shader_parameter("puddles", clampf(dry + 0.30, 0.0, 0.62))
	var moon := DirectionalLight3D.new()
	moon.rotation = Vector3(-0.95, 0.7, 0)
	moon.light_color = Color(0.45, 0.58, 1.0)
	moon.light_energy = 0.22
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 45.0
	moon.light_volumetric_fog_energy = 0.4
	add_child(moon)
	_weather()


func _lamp(at: Vector3) -> void:
	super(at)
	var light := SpotLight3D.new()
	light.position = at + Vector3(0, 3.5, 0)
	light.rotation.x = -PI / 2
	light.spot_angle = 68.0
	light.spot_angle_attenuation = 0.7
	light.spot_range = 10.0
	light.light_energy = 6.0
	light.light_color = Color(1.0, 0.70, 0.36)
	light.light_volumetric_fog_energy = 2.2
	light.distance_fade_enabled = true
	light.distance_fade_begin = 55.0
	var around := OmniLight3D.new()            # what the lamp throws on walls, trees and faces
	around.position = at + Vector3(0, 3.1, 0)
	around.omni_range = 13.0
	around.light_energy = 1.7
	around.light_color = Color(1.0, 0.72, 0.40)
	around.light_volumetric_fog_energy = 0.3
	around.shadow_enabled = false
	around.distance_fade_enabled = true
	around.distance_fade_begin = 50.0
	add_child(around)
	add_child(light)
	var ball := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.12
	s.height = 0.24
	ball.mesh = s
	ball.material_override = Room.glow(Color(1.0, 0.74, 0.40), 7.0)
	ball.position = at + Vector3(0, 3.72, 0)
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	weak[-1].lights = [light, around, ball]


func _building(row: Node3D, x0: float, width: int, floors: int, tint: Color, shop: String, awning: Color, dark: Material, inside: GDScript, number: int) -> void:
	super(row, x0, width, floors, tint, shop, awning, dark, inside, number)
	var sign_ := row.get_child(-1) as Label3D
	var color: Color = GLOWS[number % GLOWS.size()]
	sign_.shaded = false
	sign_.modulate = Color(color.r * 1.7 + 0.3, color.g * 1.7 + 0.3, color.b * 1.7 + 0.3)
	sign_.outline_size = 12
	sign_.outline_modulate = Color(color, 0.5)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 2.2
	light.omni_range = 6.5
	light.light_volumetric_fog_energy = 1.6
	light.position = sign_.position + Vector3(0, -0.3, 1.2)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 50.0
	row.add_child(light)
	if inside == Apartments:
		return
	for f in floors:                          # somebody is still awake
		for i in width:
			if _dice.randf() > 0.42:
				continue
			var warm := _dice.randf() < 0.75
			_box(Vector3(x0 + i * 3 + 1.5, CURB + 3.2 + f * 3.2 + 1.5, -0.39), Vector3(2.5, 2.2, 0.02),
				Room.glow(Color(1.0, 0.66, 0.30) if warm else Color(0.45, 0.65, 1.0), _dice.randf_range(0.5, 1.5)), row)


func _weather() -> void:
	_rain = Weather.rain(self)


func stains() -> void:
	Blood.here.raining = 0.7


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and _rain:
		_rain.global_position = camera.global_position + Vector3(0, 8.5, 0)
