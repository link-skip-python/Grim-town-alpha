class_name GunSmoke
extends CPUParticles3D
## Smoke that curls out of the barrel after firing. The more you shot, the more there is.

const SOOT := {Weapon.PISTOL: 0.17, Weapon.SMG: 0.06, Weapon.RIFLE: 0.085, Weapon.MG: 0.05, Weapon.REVOLVER: 0.30, Weapon.SNIPER: 0.45, Weapon.SHOTGUN: 0.45, Weapon.RPG: 1.0}

var _soot := 0.0


func _init() -> void:
	amount = 44
	lifetime = 1.9
	local_coords = false
	emitting = false
	direction = Vector3.UP
	spread = 22.0
	initial_velocity_min = 0.03
	initial_velocity_max = 0.14
	gravity = Vector3(0, 0.20, 0)
	damping_min = 0.02
	damping_max = 0.08
	angle_max = 360.0
	angular_velocity_min = -35.0
	angular_velocity_max = 35.0
	emission_shape = EMISSION_SHAPE_SPHERE
	emission_sphere_radius = 0.006
	scale_amount_min = 0.7
	scale_amount_max = 1.3
	var grows := Curve.new()
	grows.add_point(Vector2(0, 0.10))
	grows.add_point(Vector2(1, 1.0))
	scale_amount_curve = grows
	var fades := Gradient.new()
	fades.offsets = PackedFloat32Array([0.0, 0.08, 0.45, 1.0])
	fades.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0)])
	color_ramp = fades
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(0.17, 0.17)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.80, 0.80, 0.82)
	mat.albedo_texture = _puff()
	mat.disable_receive_shadows = true
	quad.material = mat
	mesh = quad


## A soft, uneven blob.
static func _puff() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.045
	noise.fractal_octaves = 3
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var far := Vector2(x - 31.5, y - 31.5).length() / 32.0
			var a := smoothstep(1.0, 0.1, far + 0.45 * noise.get_noise_2d(x, y))
			image.set_pixel(x, y, Color(1, 1, 1, a * smoothstep(1.0, 0.75, far)))
	return ImageTexture.create_from_image(image)


func shot(which: int) -> void:
	_soot = minf(1.0, _soot + float(SOOT.get(which, 0.0)))


func clear() -> void:
	_soot = 0.0


func run(delta: float, at: Vector3) -> void:
	position = at
	_soot = maxf(0.0, _soot - delta * lerpf(0.10, 0.22, _soot))
	emitting = _soot > 0.02
	color = Color(1, 1, 1, 0.05 + 0.30 * _soot)
