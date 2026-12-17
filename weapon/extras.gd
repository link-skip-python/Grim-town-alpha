class_name Extras
extends Node3D
## What you screw onto a gun: a red dot sight (V) and a laser (B).

const DOTS := {Weapon.RIFLE: Vector3(-0.02, 0.098, 0), Weapon.SMG: Vector3(0.03, 0.108, 0), Weapon.SHOTGUN: Vector3(-0.30, 0.040, -0.1435)}
const LASERS := {Weapon.PISTOL: Vector3(0.06, 0.005, 0), Weapon.RIFLE: Vector3(0.15, 0.030, 0.040), Weapon.SMG: Vector3(0.20, 0.040, 0.042), Weapon.SHOTGUN: Vector3(-0.02, -0.080, -0.1435),
	Weapon.SNIPER: Vector3(0.10, 0.060, 0.045), Weapon.MG: Vector3(0.18, 0.060, 0.050)}
const MIDDLE := 0.027            # of the tube, above its foot

var dots := {}                   # weapon -> on
var lasers := {}
var _weapon: Weapon
var _models := {}                # [weapon, is it the laser] -> node
var _spot := MeshInstance3D.new()


func setup(weapon: Weapon) -> void:
	_weapon = weapon
	for which: int in DOTS:
		_mount(which, false, "red_dot", DOTS[which])
		var dot := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.0016, 0.0016)
		dot.mesh = quad
		dot.material_override = _red(false)
		_models[[which, false]].add_child(dot)
		dot.position = Vector3(0.02, MIDDLE, 0)
		dot.basis = Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)
	for which: int in LASERS:
		_mount(which, true, "laser", LASERS[which])
	var glow := QuadMesh.new()
	glow.size = Vector2.ONE
	_spot.mesh = glow
	_spot.material_override = _red(true)
	_spot.top_level = true
	_spot.visible = false
	_spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spot)


static func _red(billboard: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(3.0, 0.10, 0.06)
	var round_ := GradientTexture2D.new()
	round_.fill = GradientTexture2D.FILL_RADIAL
	round_.fill_from = Vector2(0.5, 0.5)
	round_.fill_to = Vector2(1.0, 0.5)
	round_.gradient = Gradient.new()
	round_.gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	round_.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	mat.albedo_texture = round_
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
	else:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _mount(which: int, laser: bool, file: String, at: Vector3) -> void:
	var node: Node3D = load("res://weapon/%s.glb" % file).instantiate()
	_weapon._guns[which].add_child(node)
	node.position = at
	if laser and which == Weapon.PISTOL:
		node.scale = Vector3.ONE * 0.8
	node.visible = false
	_models[[which, laser]] = node


func change(laser: bool) -> void:
	var which := _weapon.current
	if _weapon.away or not which in (LASERS if laser else DOTS) or _weapon._switch > 0.0 or _weapon.reloading > 0.0 or _weapon._screwing > 0.0:
		return
	var list := lasers if laser else dots
	list[which] = not list.get(which, false)
	_models[[which, laser]].visible = list[which]
	_weapon._sounds.cock.play()


## Where you look when you aim with the red dot, in the space of the gun.
func sight(which: int) -> Vector3:
	return DOTS[which] + Vector3(0, MIDDLE, 0)


func run() -> void:
	var which := _weapon.current
	_spot.visible = lasers.get(which, false) and not _weapon.away and _weapon._switch <= 0.0 and _weapon.reloading <= 0.0
	if not _spot.visible:
		return
	var cam := _weapon.player.camera
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var wall := _weapon._wall(from, dir, 80.0)
	var far: float = from.distance_to(wall.position) if wall else 80.0
	var met: Array = _weapon._exactly_along(from, dir, far, 0.0)
	if met:
		far = minf(far, float(met[0][1][0].distance))
	elif wall.is_empty():
		_spot.visible = false
		return
	_spot.global_position = from + dir * (far - 0.02)
	_spot.scale = Vector3.ONE * (0.018 + far * 0.0035) * randf_range(0.92, 1.08)
