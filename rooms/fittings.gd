class_name Fittings
extends Room
## Everything that goes into a room: shelves full of goods, counters, taps, televisions, bathrooms.


func sound_of(file: String, at: Vector3, volume := 0.0, near := 3.0) -> AudioStreamPlayer3D:
	var s := AudioStreamPlayer3D.new()
	s.stream = load("res://sounds/%s.wav" % file)
	s.volume_db = volume
	s.unit_size = near
	s.max_distance = 22.0
	s.position = at
	s.finished.connect(s.play)
	add_child(s)
	return s


static func _was_on(s: AudioStreamPlayer3D) -> bool:
	return s.get_meta("was", false)          # before it was last switched (a shot switches it off first)


static func _run(s: AudioStreamPlayer3D, on: bool) -> void:
	s.set_meta("was", s.get_meta("on", false))
	s.set_meta("on", on)
	if on:
		s.play()
	else:
		s.stop()


func television(x: float, d: float, yaw: float, y: float, on := true) -> void:
	put("television_02", x, d, yaw, y, 1.25)
	var turn := Basis(Vector3.UP, yaw)
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.385, 0.30)
	screen.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://rooms/screen.gdshader")
	mat.set_shader_parameter("seed", x + d)
	screen.material_override = mat
	var front := p(x, d, y + 0.285) + turn * Vector3(0, 0, 0.152)
	screen.position = front
	screen.rotation.y = yaw
	add_child(screen)
	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 0.75, 1.0)
	light.light_energy = 0.35
	light.omni_range = 3.2
	light.light_volumetric_fog_energy = 0.0
	light.position = front + turn * Vector3(0, 0, 0.35)
	add_child(light)
	var talk := sound_of("television", front, -6.0, 2.2)
	var t := Thing.new(["Turn the TV on", "Turn the TV off"], func(is_on: bool) -> void:
		mat.set_shader_parameter("on", float(is_on))
		light.visible = is_on
		_run(talk, is_on))
	t.breaks = 0.24
	t.breaking = func() -> void:
		Gore.here.sound("sounds/glass.wav", global_transform * front, -4.0, 1.4)
		Gore.here.sound("sounds/radio_dies_%d.wav" % randi_range(0, 1), global_transform * front, -6.0, randf_range(0.9, 1.1))
		sparks(front)
	t.position = front
	add_child(t)
	t.turn.call_deferred(on)


func radio(x: float, d: float, yaw: float, y: float, on := false) -> void:
	put("boombox", x, d, yaw, y, 0.75)
	var at := p(x, d, y + 0.12)
	var tune := sound_of("radio", at, -5.0, 3.0)
	var t := Thing.new(["Turn the radio on", "Turn the radio off"], func(is_on: bool) -> void: _run(tune, is_on))
	t.breaks = 0.18
	t.breaking = func() -> void:
		sparks(at)
		Gore.here.sound("sounds/radio_dies_%d.wav" % randi_range(0, 1), global_transform * at, -7.0, randf_range(0.9, 1.1))
		if _was_on(tune):                # the song slurs down and dies
			tune.play(randf() * 20.0)
			var slur := tune.create_tween()
			slur.tween_property(tune, "pitch_scale", 0.25, 0.7).set_ease(Tween.EASE_IN)
			slur.tween_callback(tune.stop)
	t.position = at
	add_child(t)
	t.turn.call_deferred(on)


## The foot of a tap at height y; the water falls to `down`.
func tap(x: float, d: float, yaw: float, y: float, down: float) -> void:
	var chrome := plain(Color(0.75, 0.77, 0.78), 0.12, 1.0)
	var n := Node3D.new()
	n.position = p(x, d, y)
	n.rotation.y = yaw
	add_child(n)
	box(Vector3(0, 0.07, 0), Vector3(0.03, 0.16, 0.03), chrome, n)
	box(Vector3(0, 0.15, 0.07), Vector3(0.025, 0.025, 0.16), chrome, n)
	box(Vector3(0, 0.185, 0), Vector3(0.018, 0.02, 0.075), chrome, n)
	var water := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.007
	tube.bottom_radius = 0.0045
	tube.height = y + 0.14 - down
	tube.radial_segments = 8
	water.mesh = tube
	var look := StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(0.8, 0.9, 0.95, 0.4)
	look.roughness = 0.05
	water.material_override = look
	water.position = Vector3(0, 0.14 - tube.height / 2, 0.14)
	water.visible = false
	n.add_child(water)
	var run := sound_of("tap", p(x, d, y), -9.0, 2.0)
	var t := Thing.new(["Turn the tap on", "Turn the tap off"], func(is_on: bool) -> void:
		water.visible = is_on
		if is_on and game:
			game.wash(n.global_position, look)
		_run(run, is_on))
	t.position = Vector3(0, 0.12, 0.05)
	n.add_child(t)


func stove(x: float, d: float, yaw: float) -> void:
	put("electric_stove", x, d, yaw, 0.0, 1.0, Vector3(0.52, 0.86, 0.62))
	var turn := Basis(Vector3.UP, yaw)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.03
	torus.outer_radius = 0.085
	torus.rings = 24
	torus.ring_segments = 6
	ring.mesh = torus
	ring.scale.y = 0.12
	var hot := glow(Color(1.0, 0.16, 0.03), 0.0)
	hot.albedo_color = Color(0.03, 0.03, 0.03)
	ring.material_override = hot
	ring.position = p(x, d, 0.872) + turn * Vector3(-0.11, 0, 0.10)
	add_child(ring)
	var other := p(x, d, 0) + turn * Vector3(0.11, 0, -0.08)
	put("pot_enamel_01", other.x, -other.z, yaw, 0.865)
	var fry := sound_of("sizzle", ring.position, -14.0, 1.6)
	var t := Thing.new(["Turn the cooker on", "Turn the cooker off"], func(is_on: bool) -> void:
		create_tween().tween_property(hot, "emission_energy_multiplier", 3.0 if is_on else 0.0, 1.6)
		_run(fry, is_on))
	t.position = p(x, d, 0.82) + turn * Vector3(0, 0, 0.28)
	add_child(t)


## A worktop of `long` metres with cupboards under it, middle at x, d. Faces +Z turned by yaw.
func counter(x: float, d: float, long: float, yaw: float, front: Material, top: Material, high := 0.92, thick := 0.62) -> void:
	var n := Node3D.new()
	n.position = p(x, d)
	n.rotation.y = yaw
	add_child(n)
	box(Vector3(0, 0.05, -0.03), Vector3(long - 0.04, 0.1, thick - 0.1), plain(Color(0.03, 0.03, 0.03), 0.8), n)
	box(Vector3(0, high / 2 + 0.03, 0), Vector3(long, high - 0.14, thick - 0.04), front, n)
	box(Vector3(0, high - 0.02, 0), Vector3(long + 0.04, 0.04, thick + 0.02), top, n)
	var count := maxi(1, roundi(long / 0.6))
	for i in count:
		var at := (i + 0.5) / count * long - long / 2
		box(Vector3(at, high / 2 + 0.01, thick / 2 - 0.015), Vector3(long / count - 0.02, high - 0.22, 0.02), front, n)
		box(Vector3(at, high - 0.18, thick / 2 + 0.005), Vector3(0.14, 0.014, 0.018), plain(Color(0.7, 0.7, 0.68), 0.25, 1.0), n)
	_stand(x, d, yaw, Vector3(long, high, thick))


## `open`: people walk around it, but bullets go into it.
func _stand(x: float, d: float, yaw: float, size: Vector3, open := false) -> void:
	if absf(sin(yaw)) > 0.7:
		size = Vector3(size.z, size.y, size.x)
	solid(p(x, d, size.y / 2), size, Pane.LAYER if open else 1)
	block(x, d, size.x, size.z)


## The part of a shelf that does stop bullets, `behind` the middle.
func _back(x: float, d: float, yaw: float, size: Vector3, behind: float) -> void:
	var at := p(x, d, size.y / 2) + Basis(Vector3.UP, yaw) * Vector3(0, 0, behind)
	if absf(sin(yaw)) > 0.7:
		size = Vector3(size.z, size.y, size.x)
	solid(at, size)


## Shop shelves, `long` metres, with goods on one side or on both. `kinds`: numbers of the labels.
func shelves(x: float, d: float, long: float, yaw: float, kinds: Array, both := true, levels := 4, high := 1.72) -> void:
	var white := plain(Color(0.78, 0.78, 0.76), 0.4)
	var n := Goods.new()
	n.position = p(x, d)
	n.rotation.y = yaw
	add_child(n)
	goods.append(n)
	var thick := 0.84 if both else 0.44
	var back := 0.0 if both else -thick / 2 + 0.02
	box(Vector3(0, high / 2, back), Vector3(long, high, 0.03), white, n)
	box(Vector3(0, 0.07, 0), Vector3(long, 0.14, thick), plain(Color(0.35, 0.36, 0.38), 0.5), n)
	for e: float in [-1.0, 1.0]:
		box(Vector3(e * (long / 2 + 0.015), high / 2, 0), Vector3(0.03, high, thick), white, n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x * 100 + d * 7)
	for s: float in ([1.0, -1.0] if both else [1.0]):
		for level in levels:
			var y := 0.15 + level * (high - 0.18) / levels
			if level > 0:
				box(Vector3(0, y - 0.012, back + s * 0.21), Vector3(long, 0.022, 0.38), white, n)
				box(Vector3(0, y - 0.012, back + s * 0.402), Vector3(long, 0.04, 0.006), plain(Color(0.75, 0.10, 0.08), 0.5), n)
			_row(n, rng, kinds, long, y, back, s, level < levels - 1)
	n.finish()
	_stand(x, d, yaw, Vector3(long + 0.06, high, thick), true)
	_back(x, d, yaw, Vector3(long, high, 0.04), back)
	_back(x, d, yaw, Vector3(long, 0.14, thick), 0.0)


func _row(n: Goods, rng: RandomNumberGenerator, kinds: Array, long: float, y: float, back: float, s: float, stacked: bool) -> void:
	var along := -long / 2 + 0.07
	while along < long / 2 - 0.07:
		var kind: int = kinds[rng.randi() % kinds.size()]
		var w := 0.15 if kind < 4 else 0.12 if kind < 8 else 0.088
		var tall := 0.25 if kind in [0, 3, 5, 7] else 0.18
		for k in rng.randi_range(2, 5):
			if along > long / 2 - w * 0.6:
				break
			for row in 2:
				if rng.randf() < 0.07:        # somebody bought that one
					continue
				var at := Vector3(along + w / 2 + rng.randf_range(-0.004, 0.004), y, back + s * (0.30 - row * 0.13 + rng.randf_range(-0.01, 0.01)))
				var b := Basis(Vector3.UP, (0.0 if s > 0.0 else PI) + rng.randfn(0, 0.05))
				if kind < 8:
					n.put(Goods.carton(), Transform3D(b.scaled_local(Vector3(w - 0.01, tall, 0.07)), at), kind)
				elif kind < 12:
					n.put(Goods.tin(), Transform3D(b, at), kind)
					if stacked and rng.randf() < 0.6:
						n.put(Goods.tin(), Transform3D(b.rotated(Vector3.UP, rng.randf() * 0.5), at + Vector3(0, 0.108, 0)), kind)
				else:
					n.put(Goods.bottle(), Transform3D(b, at), kind)
			along += w
		along += 0.015


## Fruit heaped up on w by l metres.
func pile(file: String, x: float, d: float, y: float, w: float, l: float, size: float, layers := 2) -> void:
	var n := Goods.new()
	n.position = p(x, d, y)
	add_child(n)
	goods.append(n)
	var mesh := Goods.light(file)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x * 31 + d * 17)
	for layer in layers:
		var inset := layer * size * 0.5
		var a := -w / 2 + size / 2 + inset
		while a <= w / 2 - size / 2 - inset + 0.001:
			var b := -l / 2 + size / 2 + inset
			while b <= l / 2 - size / 2 - inset + 0.001:
				n.put(mesh, Transform3D(Basis.from_euler(Vector3(rng.randfn(0, 0.4), rng.randf() * TAU, rng.randfn(0, 0.4))), Vector3(a + rng.randfn(0, 0.004), layer * size * 0.72, b + rng.randfn(0, 0.004))))
				b += size
			a += size
	n.finish()


func rug(x: float, d: float, w: float, l: float, mat: Material) -> void:
	box(p(x, d, 0.006), Vector3(w, 0.012, l), mat)


func board(text: String, x: float, d: float, y: float, yaw: float, size := 40, color := Color(0.92, 0.90, 0.84)) -> void:
	var t := Label3D.new()
	t.text = text
	t.font_size = size
	t.pixel_size = 0.0022
	t.modulate = color
	t.outline_size = 0
	t.shaded = true
	t.position = p(x, d, y)
	t.rotation.y = yaw
	t.visibility_range_end = 30.0
	add_child(t)


## A glass door fridge, lit inside.
func fridge(x: float, d: float, yaw: float, kinds: Array, wide_ := 1.4) -> void:
	var n := Goods.new()
	n.position = p(x, d)
	n.rotation.y = yaw
	add_child(n)
	goods.append(n)
	var shell_ := plain(Color(0.10, 0.11, 0.12), 0.4)
	var inside := plain(Color(0.80, 0.83, 0.85), 0.4)
	box(Vector3(0, 1.0, -0.33), Vector3(wide_, 2.0, 0.04), inside, n)
	for e: float in [-1.0, 1.0]:
		box(Vector3(e * (wide_ / 2 - 0.02), 1.0, 0), Vector3(0.04, 2.0, 0.7), shell_, n)
	box(Vector3(0, 0.13, 0), Vector3(wide_ - 0.08, 0.26, 0.7), shell_, n)
	box(Vector3(0, 1.92, 0), Vector3(wide_ - 0.08, 0.16, 0.7), shell_, n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x * 13 + d * 5)
	for level in 4:
		var y := 0.27 + level * 0.39
		box(Vector3(0, y - 0.008, -0.04), Vector3(wide_ - 0.08, 0.012, 0.5), plain(Color(0.7, 0.72, 0.74), 0.3, 0.8), n)
		_row(n, rng, kinds, wide_ - 0.06, y, -0.22, 1.0, false)
	n.finish()
	var strip := box(Vector3(0, 1.82, 0.22), Vector3(wide_ - 0.2, 0.02, 0.05), glow(Color(0.85, 0.94, 1.0), 4.0), n)
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.light_color = Color(0.82, 0.92, 1.0)
	light.light_energy = 0.7
	light.omni_range = 1.9
	light.light_volumetric_fog_energy = 0.0
	light.position = Vector3(0, 1.5, 0.25)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 18.0
	n.add_child(light)
	_pane(Vector2(wide_ - 0.1, 1.56), Vector3(0, 1.06, 0.34), n)
	box(Vector3(wide_ / 2 - 0.1, 1.1, 0.37), Vector3(0.025, 0.5, 0.03), plain(Color(0.7, 0.72, 0.74), 0.25, 1.0), n)
	var hum := sound_of("fridge", p(x, d, 1.0), -22.0, 1.5)
	hum.play.call_deferred()
	_stand(x, d, yaw, Vector3(wide_, 2.0, 0.7), true)
	_back(x, d, yaw, Vector3(wide_, 2.0, 0.04), -0.33)
	_back(x, d, yaw, Vector3(wide_, 0.26, 0.7), 0.0)


# -- bathroom things --------------------------------------------------------------------------------------

## Round things, from [radius, height] rings, squeezed to an oval.
func turned(rings: Array, at: Vector3, parent: Node3D, squeeze := Vector3.ONE, mat: Material = null) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	const SIDES := 28
	for r in rings.size() - 1:
		for k in SIDES:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var a := TAU * ((k + c.y) % SIDES) / SIDES
				var ring: Array = rings[r + c.x]
				tool.add_vertex(Vector3(sin(a) * ring[0], ring[1], cos(a) * ring[0]) * squeeze)
	tool.index()
	tool.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = tool.commit()
	m.material_override = mat if mat else _china()
	m.position = at
	m.visibility_range_end = 30.0
	parent.add_child(m)


static func _china() -> StandardMaterial3D:
	return plain(Color(0.86, 0.86, 0.84), 0.12)


func toilet(x: float, d: float, yaw: float) -> void:
	var n := Node3D.new()
	n.position = p(x, d)
	n.rotation.y = yaw
	add_child(n)
	turned([[0.13, 0.0], [0.11, 0.08], [0.115, 0.2], [0.19, 0.36], [0.20, 0.40], [0.185, 0.41], [0.15, 0.38], [0.10, 0.25], [0.0, 0.22]], Vector3(0, 0, 0.08), n, Vector3(0.92, 1, 1.25))
	turned([[0.205, 0.41], [0.205, 0.43], [0.14, 0.43], [0.135, 0.41]], Vector3(0, 0, 0.08), n, Vector3(0.92, 1, 1.25), plain(Color(0.80, 0.80, 0.78), 0.3))
	box(Vector3(0, 0.58, -0.22), Vector3(0.40, 0.36, 0.17), _china(), n)
	box(Vector3(0, 0.775, -0.22), Vector3(0.42, 0.03, 0.19), _china(), n)
	var t := Thing.new(["Flush", "Flush"], func(_on: bool) -> void: Gore.here.sound("sounds/flush.wav", n.global_position, -4.0))
	t.position = Vector3(0, 0.7, -0.1)
	n.add_child(t)
	_stand(x, d, yaw, Vector3(0.45, 0.6, 0.7))


func basin(x: float, d: float, yaw: float, mirror := true) -> void:
	var n := Node3D.new()
	n.position = p(x, d)
	n.rotation.y = yaw
	add_child(n)
	turned([[0.07, 0.0], [0.05, 0.1], [0.05, 0.65], [0.10, 0.72], [0.22, 0.80], [0.27, 0.86], [0.26, 0.87], [0.20, 0.80], [0.06, 0.74], [0.0, 0.74]], Vector3.ZERO, n, Vector3(1.05, 1, 0.8))
	var back := Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.17)
	tap(x + back.x, d - back.z, yaw, 0.85, 0.75)
	if mirror:
		put("ornate_mirror_01", x + back.x * 1.38, d - back.z * 1.38, yaw, 1.55)
	_stand(x, d, yaw, Vector3(0.5, 0.86, 0.45))


func bath(x: float, d: float, yaw: float) -> void:
	var n := Node3D.new()
	n.position = p(x, d)
	n.rotation.y = yaw
	add_child(n)
	turned([[0.62, 0.0], [0.70, 0.30], [0.76, 0.56], [0.80, 0.58], [0.79, 0.60], [0.72, 0.57], [0.64, 0.25], [0.52, 0.15], [0.0, 0.13]], Vector3.ZERO, n, Vector3(1.0, 1, 0.50))
	var end := Basis(Vector3.UP, yaw) * Vector3(0.70, 0, 0)
	tap(x + end.x, d - end.z, yaw - PI / 2, 0.60, 0.16)
	_stand(x, d, yaw, Vector3(1.6, 0.6, 0.8))


## Curtains on the inside of shop window number i.
func curtains(i: int, color: Color) -> void:
	drape(i * 3.0 + 0.15, i * 3.0 + 2.85, 0.36, 2.62, 0.14, color)


## Two curtains, drawn open, from x0 to x1 on a rod at height `high`, down to `low`.
func drape(x0: float, x1: float, d: float, high: float, low: float, color: Color) -> void:
	var cloth := plain(color, 0.95)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mid := (x0 + x1) / 2
	var half := (x1 - x0) / 2
	box(p(mid, d, high), Vector3(half * 2.0, 0.025, 0.025), plain(Color(0.5, 0.42, 0.28), 0.4, 0.8))
	for s: float in [-1.0, 1.0]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for k in 41:
			var x := mid + s * half * (0.98 - 0.46 * k / 40.0)
			var fold := sin(k * 0.95) * 0.035
			tool.set_normal(Vector3(-cos(k * 0.95) * 0.9 * s, 0, 1).normalized())
			tool.add_vertex(p(x, d - fold, high))
			tool.add_vertex(p(x, d - fold * 1.3, low))
		var m := MeshInstance3D.new()
		m.mesh = tool.commit()
		m.material_override = cloth
		add_child(m)
