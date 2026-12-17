class_name Interior
extends Fittings
## One big building that is a whole map. Places are [x, d] as in every room, from its left front corner.

var flickers: Array[Dictionary] = []
var ends := []                   # holes in the left and the right wall
var _time := 0.0


func hull(ground: Material, sides: Material, above: Material, warmth := Color(1.0, 0.93, 0.84), light := 0.12, flat := true) -> void:
	if flat:
		_slab(-0.05, 0.1, ground, Rect2())
		_slab(-0.5, 1.0, null, Rect2(), 8)
		walk(0, 0, wide, deep)
	_slab(tall + 0.06, 0.12, above, Rect2())
	_slab(tall + 0.075, 0.15, null, Rect2(), 8)
	var e := WALL / 2
	_outer = true
	wall(Vector2(e, 0), Vector2(e, deep), sides, ends)
	wall(Vector2(wide - e, 0), Vector2(wide - e, deep), sides, ends)
	wall(Vector2(0, e), Vector2(wide, e), sides)
	wall(Vector2(0, deep - e), Vector2(wide, deep - e), sides)
	_outer = false
	_probe = ReflectionProbe.new()
	_probe.size = Vector3(wide, tall + 0.1, deep)
	_probe.position = p(wide / 2, deep / 2, tall / 2)
	_probe.interior = true
	_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	_probe.ambient_color = warmth
	_probe.ambient_color_energy = light
	_probe.intensity = 0.4
	_probe.cull_mask = 1
	add_child(_probe)


func walk(x0: float, d0: float, x1: float, d1: float) -> void:
	var a := transform * p(x0, d0)
	var b := transform * p(x1, d1)
	town._walkable(a.x, a.z, b.x, b.z, 0.0)


## Lamps keep the light of the room as it is: there is no daylight to compare with.
func _show_lamp(one: Dictionary) -> void:
	var lit: bool = one.on and one.ok
	(one.light as Light3D).visible = lit
	(one.shine as StandardMaterial3D).emission_energy_multiplier = 2.6 if lit else 0.0


## A tube on the ceiling. `how`: "" steady, "flicker", or "dead".
func tube(x: float, d: float, power := 1.0, color := Color(0.86, 1.0, 0.90), how := "", shadow := false, group := 0, reach := 7.5) -> void:
	lamp("tube", x, d, group, power, color, shadow)
	_kind(how, reach)


func bulb(kind: String, x: float, d: float, power := 1.0, color := Color(1.0, 0.80, 0.52), how := "", shadow := false, group := 0, reach := 8.0) -> void:
	lamp(kind, x, d, group, power, color, shadow)
	_kind(how, reach)


func _kind(how: String, reach: float) -> void:
	var one: Dictionary = lamps[-1]
	(one.light as OmniLight3D).omni_range = reach
	(one.light as OmniLight3D).distance_fade_begin = 45.0
	(one.light as OmniLight3D).light_volumetric_fog_energy = 1.0
	if how == "dead":
		one.on = false
		_show_lamp(one)
	elif how == "flicker":
		flickers.append({"lamp": one, "power": (one.light as Light3D).light_energy, "seed": randf() * 100.0})


## A lamp without a body: the light that something else gives.
func shine(at: Vector3, color: Color, power: float, reach: float, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = power
	l.omni_range = reach
	l.shadow_enabled = shadow
	l.light_specular = 0.4
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	add_child(l)
	return l


func _process(delta: float) -> void:
	super(delta)
	_time += delta
	for f in flickers:
		var one: Dictionary = f.lamp
		if not one.ok or not one.on:
			continue
		var t: float = _time + f.seed
		var calm := sin(t * 0.43) + sin(t * 0.71 + 1.3) > -0.25        # for a while it burns, then it trembles
		var on := calm or sin(t * 31.0) * sin(t * 17.3) + sin(t * 7.1) * 0.5 > 0.1
		(one.light as Light3D).light_energy = f.power if on else f.power * 0.04
		(one.shine as StandardMaterial3D).emission_energy_multiplier = 2.6 if on else 0.12


## A pipe, a bar or a pole between two places of this node.
func rod(a: Vector3, b: Vector3, radius: float, mat: Material, solid_ := false) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = a.distance_to(b)
	c.radial_segments = 14 if radius > 0.06 else 8
	c.rings = 1
	m.mesh = c
	m.material_override = mat
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized()
	m.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) / 2)
	add_child(m)
	_boxes.append(m)
	if solid_:
		var r := radius * 2.0
		solid((a + b) / 2, (b - a).abs().max(Vector3(r, r, r)))
		if minf(a.y, b.y) < 1.5:
			var size := (b - a).abs().max(Vector3(r, r, r))
			block((a.x + b.x) / 2, -(a.z + b.z) / 2, size.x, size.z)


## Something solid that people walk around.
func lump(x: float, d: float, size: Vector3, mat: Material, y := 0.0) -> void:
	box(p(x, d, y + size.y / 2), size, mat)
	solid(p(x, d, y + size.y / 2), size)
	if y < 1.2:
		block(x, d, size.x, size.z)


## A hanging cloth along x or along d, with folds.
func cloth(a: Vector2, b: Vector2, high: float, low: float, color: Color) -> void:
	var mat := plain(color, 0.95)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var along := (b - a).normalized()
	var side := along.orthogonal()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var count := int(a.distance_to(b) * 24.0)
	for k in count + 1:
		var at := a.lerp(b, float(k) / count)
		var fold := sin(k * 0.9) * 0.045
		var n := along * -cos(k * 0.9) * 0.8 + side
		tool.set_normal(p(n.x, n.y).normalized())
		tool.add_vertex(p(at.x + side.x * fold, at.y + side.y * fold, high))
		tool.add_vertex(p(at.x + side.x * fold * 1.4, at.y + side.y * fold * 1.4, low))
	var m := MeshInstance3D.new()
	m.mesh = tool.commit()
	m.material_override = mat
	m.visibility_range_end = 45.0
	add_child(m)
	box(p((a.x + b.x) / 2, (a.y + b.y) / 2, high + 0.01), Vector3(absf(b.x - a.x) + 0.02, 0.02, absf(b.y - a.y) + 0.02), plain(Color(0.5, 0.5, 0.5), 0.3, 0.9))


## Writing that glows, with its light.
func neon(text: String, x: float, d: float, y: float, yaw: float, color: Color, size := 120, light := 1.0) -> void:
	board(text, x, d, y, yaw, size, color)
	var t := get_child(-1) as Label3D
	t.shaded = false
	t.modulate = Color(color.r * 1.6 + 0.25, color.g * 1.6 + 0.25, color.b * 1.6 + 0.25)
	t.outline_size = 14
	t.outline_modulate = Color(color, 0.55)
	t.visibility_range_end = 60.0
	if light > 0.0:
		shine(p(x, d, y) + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.6), color, light, 5.0)


## A sound that goes on and on.
func hum(file: String, at: Vector3, volume := -10.0, near := 6.0, far := 40.0) -> void:
	var s := sound_of(file, at, volume, near)
	s.max_distance = far
	s.autoplay = true


## Goes off when it is shot.
func barrel(x: float, d: float, file := "Barrel_01", yaw := 0.0, y := 0.0) -> void:
	var n := put(file, x, d, yaw, y)
	var t := Thing.new(["", ""], func(_on: bool) -> void: pass)
	t.breaks = 0.34
	t.position = p(x, d, y + 0.45)
	t.breaking = func() -> void:
		await get_tree().create_timer(randf_range(0.08, 0.3)).timeout
		n.visible = false
		Gore.here.sound("sounds/explosion.mp3", t.global_position, 2.0)
		if not Net.joined:
			game.explode(t.global_position, Vector3.UP)
	add_child(t)


func late_stain(x: float, d: float, size: float) -> void:
	Gore.here.pool(global_transform * p(x, d, 0.05), size)


## A floor of its own from [x0, d0] to [x1, d1], its top at height y.
func ground_piece(x0: float, d0: float, x1: float, d1: float, y: float, mat: Material, thick := 0.1) -> void:
	var at := p((x0 + x1) / 2, (d0 + d1) / 2, y)
	var size := Vector3(x1 - x0, thick, d1 - d0)
	if mat:
		box(at - Vector3(0, thick / 2, 0), size, mat)
	solid(at - Vector3(0, 0.4, 0), Vector3(size.x, 0.8, size.z), 8)


## Steam, smoke or dust that comes out of something. `up`: which way.
func steam(at: Vector3, up: Vector3, strength := 1.0, color := Color(0.75, 0.78, 0.8)) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	var how := ParticleProcessMaterial.new()
	how.direction = up
	how.spread = 12.0
	how.initial_velocity_min = 1.0 * strength
	how.initial_velocity_max = 1.8 * strength
	how.gravity = Vector3(0, 0.35, 0)
	how.damping_min = 0.6
	how.damping_max = 1.0
	how.scale_min = 0.5
	how.scale_max = 1.1
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.2))
	grow.add_point(Vector2(1, 1.0))
	var wide_ := CurveTexture.new()
	wide_.curve = grow
	how.scale_curve = wide_
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.15, Color(1, 1, 1, 0.16))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	how.color_ramp = ramp
	g.process_material = how
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 1.1 * strength
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = color
	mat.albedo_texture = _puff()
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 0.5
	mat.roughness = 1.0
	q.material = mat
	g.draw_pass_1 = q
	g.amount = 18
	g.lifetime = 2.6
	g.preprocess = 2.0
	g.visibility_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 7, 6))
	g.position = at
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	return g


static var _puff_look: GradientTexture2D

static func _puff() -> GradientTexture2D:
	if not _puff_look:
		_puff_look = GradientTexture2D.new()
		_puff_look.fill = GradientTexture2D.FILL_RADIAL
		_puff_look.fill_from = Vector2(0.5, 0.5)
		_puff_look.fill_to = Vector2(0.5, 0.0)
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		_puff_look.gradient = g
	return _puff_look


## A lit poster or sign in a frame, facing +Z turned by yaw.
func poster(text: String, x: float, d: float, y: float, yaw: float, w: float, h: float, back: Color, ink := Color.WHITE, lit := 0.8, size := 90) -> void:
	var n := Node3D.new()
	n.position = p(x, d, y)
	n.rotation.y = yaw
	add_child(n)
	box(Vector3(0, 0, 0.02), Vector3(w + 0.10, h + 0.10, 0.05), plain(Color(0.12, 0.12, 0.13), 0.35, 0.8), n)
	box(Vector3(0, 0, 0.05), Vector3(w, h, 0.012), glow(back, lit), n)
	var t := Label3D.new()
	t.text = text
	t.font_size = size
	t.pixel_size = 0.0022
	t.modulate = ink
	t.outline_size = 0
	t.shaded = false
	t.width = w / 0.0022 * 0.92
	t.autowrap_mode = TextServer.AUTOWRAP_WORD
	t.position.z = 0.062
	t.visibility_range_end = 40.0
	n.add_child(t)
