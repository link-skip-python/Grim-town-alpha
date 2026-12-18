class_name Car
extends Node3D
## A car: it looks along -Z and stands on y = 0. Glass breaks, tires go flat, the alarm goes off, and an explosion
## tears off the doors. Every PC works that out for itself, from the same shots.

const COLOURS := [Color(0.30, 0.02, 0.02), Color(0.02, 0.05, 0.14), Color(0.02, 0.02, 0.022), Color(0.45, 0.45, 0.43), Color(0.04, 0.11, 0.07), Color(0.20, 0.17, 0.12), Color(0.12, 0.13, 0.14)]

static var all: Array[Car] = []
static var _about := {}
static var _looks := {}

var kind := "sedan"
var parts := {}                     # name -> MeshInstance3D
var wreck := false
var health := 100.0
var driving := false
var siren := false
var speed := 0.0
var _colour := 0
var _body: AnimatableBody3D
var _alarm := 0.0
var _flat := {}                     # the tires without air
var _tilt := Vector2.ZERO
var _cracks := {}
var _sound := AudioStreamPlayer3D.new()
var _wail: AudioStreamPlayer3D
var _beam: SpotLight3D
var _blue: OmniLight3D
var _red: OmniLight3D
var _hum: AudioStreamPlayer3D
var _smoke: GPUParticles3D
var _fuse := -1.0
var _open := {}                     # doors: name -> how far they should stand open


static func about() -> Dictionary:
	if _about.is_empty():
		_about = JSON.parse_string(FileAccess.get_file_as_string("res://cars/cars.json"))
	return _about


static func make(p_kind: String, colour := 0) -> Car:
	var car := Car.new()
	car.kind = p_kind
	car._colour = colour
	return car


## What the pictures of the models look like on a material.
static func _look(name_: String, colour: int) -> Material:
	var key := [name_, colour if name_.begins_with("paint") else 0]
	if _looks.has(key):
		return _looks[key]
	var what: Dictionary = about().materials[name_]
	var m := StandardMaterial3D.new()
	var tint := Color(what.tint[0], what.tint[1], what.tint[2])
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if what.what == "glass":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.07, 0.09, 0.09, 0.42)
		m.roughness = 0.03
		m.metallic_specular = 0.8
		_looks[key] = m
		return m
	if what.what == "paint":
		var p := ShaderMaterial.new()
		p.shader = preload("res://cars/paint.gdshader")
		p.set_shader_parameter("wear", preload("res://textures/worn_c.png"))
		p.set_shader_parameter("dirt", [0.35, 0.75, 0.5, 0.95][colour % 4])
		p.set_shader_parameter("own", colour * 0.37)
		if what.has("colour"):
			p.set_shader_parameter("colour", load("res://cars/tex/%s.jpg" % what.colour))
		p.set_shader_parameter("tint", COLOURS[colour % COLOURS.size()] if not what.has("colour") else tint if name_ == "paint_taxi" else Color.WHITE)
		if what.has("normal"):
			p.set_shader_parameter("bumps", load("res://cars/tex/%s.jpg" % what.normal))
			p.set_shader_parameter("bumpy", true)
		_looks[key] = p
		return p
	if what.has("colour"):
		m.albedo_texture = load("res://cars/tex/%s.jpg" % what.colour)
	if what.has("normal"):
		m.normal_enabled = true
		m.normal_texture = load("res://cars/tex/%s.jpg" % what.normal)
	if what.has("orm"):
		var orm: Texture2D = load("res://cars/tex/%s.jpg" % what.orm)
		m.roughness_texture = orm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic_texture = orm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.metallic = 1.0
		m.roughness = 1.0
	else:
		m.metallic = minf(what.metal, 0.3)
		m.roughness = clampf(what.rough, 0.1, 0.9)
	m.albedo_color = tint
	match what.what:
		"trim", "interior", "wheel":
			m.albedo_color = Color(1.7, 1.7, 1.7)      # the pictures are very dark
		"lights":
			m.metallic = 0.0
			m.roughness = 0.12
			m.albedo_color = Color(1.5, 1.5, 1.5)
	_looks[key] = m
	return m


func _ready() -> void:
	all.append(self)
	var model: Node3D = load("res://cars/%s.glb" % kind).instantiate()
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var at := m.transform
		m.owner = null
		m.get_parent().remove_child(m)
		add_child(m)
		m.transform = at
		parts[String(m.name)] = m
		for s in m.mesh.get_surface_count():
			m.set_surface_override_material(s, _look(m.mesh.surface_get_material(s).resource_name, _colour))
		if String(m.name).to_lower().contains("glass"):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 120.0
	model.free()
	var size: Array = about().cars[kind].size
	var waist: float = about().cars[kind].waist
	var roof: float = about().cars[kind].roof
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	var cabin: Array = about().cars[kind].cabin
	_shape(Vector3(minf(size[0], 1.9), waist - 0.28, size[2] - 0.1), Vector3(0, (waist + 0.28) / 2, 0))
	if kind in ["van", "ambulance"]:
		_shape(Vector3(1.8, roof - waist, size[2] / 2 - 0.9), Vector3(0, (roof + waist) / 2, size[2] / 4 + 0.35))
		_shape(Vector3(1.7, 0.08, 1.8), Vector3(0, roof - 0.08, -0.6))
	else:
		_shape(Vector3(1.35, 0.06, 1.1), Vector3(0, roof - 0.06, (float(cabin[0]) + float(cabin[1])) / 2))
	var under := Decal.new()                      # the dark under a car
	under.texture_albedo = _soft()
	under.size = Vector3(size[0] + 0.75, 0.3, size[2] + 0.75)
	under.cull_mask = 1
	under.albedo_mix = 0.85
	under.upper_fade = 0.01
	under.lower_fade = 0.01
	under.distance_fade_enabled = true
	under.distance_fade_begin = 55.0
	add_child(under)
	_sound.unit_size = 9.0
	_sound.position.y = 1.0
	add_child(_sound)


static var _dark: ImageTexture

static func _soft() -> ImageTexture:
	if _dark == null:
		var image := Image.create_empty(64, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 64:
				var a := clampf(minf(minf(x, 63 - x) / 13.0, minf(y, 127 - y) / 13.0), 0.0, 1.0)
				image.set_pixel(x, y, Color(0, 0, 0, smoothstep(0.0, 1.0, a) * 0.9))
		_dark = ImageTexture.create_from_image(image)
	return _dark


func _shape(size: Vector3, at: Vector3) -> void:
	var s := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	s.shape = b
	s.position = at
	_body.add_child(s)


func _exit_tree() -> void:
	all.erase(self)


func long_() -> float:
	return about().cars[kind].size[2]


# -- driving ------------------------------------------------------------------------------------------------------

## On its way, with lights and siren if it has them.
func drive(yes: bool, loud := true) -> void:
	driving = yes
	if yes and _hum == null:
		_hum = _loop("engine", 5.0, -6.0)
	if _hum:
		_hum.playing = yes
	siren = yes and loud and parts.has("Siren") or siren and parts.has("Siren")
	if _beam == null and Town.kind == "night":
		_beam = SpotLight3D.new()
		_beam.light_color = Color(1.0, 0.93, 0.78)
		_beam.light_energy = 9.0
		_beam.spot_range = 26.0
		_beam.spot_angle = 34.0
		_beam.light_volumetric_fog_energy = 1.5
		_beam.position = Vector3(0, 0.75, -long_() / 2 - 0.1)
		_beam.rotation.x = -0.06
		add_child(_beam)
	if _beam:
		_beam.visible = true
	if siren and _wail == null:
		_wail = _loop("siren", 14.0, -3.0)
	if _wail:
		_wail.playing = yes and loud
	if siren and _blue == null:
		_blue = _flash(Color(0.08, 0.2, 1.0), -0.5)
		_red = _flash(Color(1.0, 0.04, 0.02), 0.5)


func _flash(color: Color, x: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.omni_range = 11.0
	l.position = Vector3(x * 1.6, about().cars[kind].roof + 1.0, 0.2)
	l.light_volumetric_fog_energy = 2.0
	add_child(l)
	var lens := MeshInstance3D.new()
	var b := BoxMesh.new()
	var bar: AABB = parts.Siren.transform * (parts.Siren as MeshInstance3D).mesh.get_aabb()
	b.size = Vector3(bar.size.x * 0.40, bar.size.y * 0.55, minf(bar.size.z, 0.4) * 1.02)
	lens.mesh = b
	lens.material_override = Room.glow(color, 5.0).duplicate()
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lens)
	lens.position = bar.get_center() + Vector3(signf(x) * bar.size.x * 0.27, bar.size.y * 0.1, 0)
	l.set_meta("lens", lens)
	return l


func _loop(file: String, size: float, volume: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	var s: AudioStreamWAV = load("res://sounds/%s.wav" % file).duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	p.stream = s
	p.unit_size = size
	p.volume_db = volume
	p.max_distance = 200.0
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP     # a siren drops as it passes
	p.position.y = 1.0
	add_child(p)
	return p


## Where a door is, seen from outside: for whoever gets in or out.
func beside(door: String) -> Vector3:
	var side := -1.0 if door[5] == "L" else 1.0
	var at: Vector3 = (parts[door] as Node3D).position if parts.has(door) else Vector3(side * 0.9, 0, 0)
	return global_transform * Vector3(side * 1.5, 0, at.z + 0.6)


func open(door: String, yes: bool) -> void:
	if parts.has(door):
		_open[door] = 1.0 if yes else 0.0
		_play("car_door", -2.0)


func _process(delta: float) -> void:
	for side: String in ["FL", "FR", "RL", "RR"]:
		var wheel: Node3D = parts.get("Wheel" + side)
		if wheel and absf(speed) > 0.02:
			wheel.rotate_x(-speed * delta / 0.34)
	for door: String in _open:
		if not parts.has(door):
			continue
		var d: Node3D = parts[door]
		var goal: float = _open[door] * 1.05 * (-1.0 if door[5] == "L" else 1.0)
		d.rotation.y = lerpf(d.rotation.y, goal, 1.0 - exp(-7.0 * delta))
		if parts.has(door + "_glass"):
			parts[door + "_glass"].rotation.y = d.rotation.y
	if _hum and _hum.playing:
		_hum.pitch_scale = 0.75 + minf(absf(speed), 16.0) * 0.075
	var t := Time.get_ticks_msec() / 1000.0
	if _blue:
		var on := fmod(t, 0.66) < 0.33
		_blue.light_energy = (3.2 if fmod(t, 0.165) < 0.1 else 0.3) if siren and on else 0.0
		_red.light_energy = (3.2 if fmod(t, 0.165) < 0.1 else 0.3) if siren and not on else 0.0
		_blue.get_meta("lens").visible = _blue.light_energy > 1.0
		_red.get_meta("lens").visible = _red.light_energy > 1.0
	if _alarm > 0.0:
		_alarm -= delta
		var lit := fmod(t, 0.9) < 0.48 and _alarm > 0.0
		for lamps: String in ["LampsF", "LampsR"]:
			if parts.has(lamps):
				parts[lamps].material_overlay = Room.glow(Color(1.0, 0.45, 0.08), 1.2) if lit else null
		if _alarm <= 0.0:
			_sound.stop()
	if _fuse > 0.0:
		_fuse -= delta
		if _fuse <= 0.0 and not wreck and not Net.joined and Gore.here:
			Room.game.explode(global_position + Vector3(0, 0.7, 0), Vector3.UP)


func _play(file: String, volume := 0.0, pitch := 1.0) -> void:
	if Gore.here and is_inside_tree():
		Gore.here.sound("sounds/%s.wav" % file, global_position + Vector3(0, 0.8, 0), volume, pitch)


# -- damage -------------------------------------------------------------------------------------------------------

## A shot goes from here to there.
static func shot_along(from: Vector3, to: Vector3) -> void:
	for car in all:
		var mid := car.global_position + Vector3(0, 0.8, 0)
		if Geometry3D.get_closest_point_to_segment(mid, from, to).distance_to(mid) < 3.3:
			car._shot(from, to)


static func blast_all(at: Vector3) -> void:
	for car in all.duplicate():
		if is_instance_valid(car) and car.global_position.distance_to(at) < 16.0:
			car.blast(at)


func _shot(from: Vector3, to: Vector3) -> void:
	var inv := global_transform.affine_inverse()
	var a := inv * from
	var b := inv * to
	var harmed := false
	for glass: String in parts.keys():
		if not glass.to_lower().contains("glass"):
			continue
		var m: MeshInstance3D = parts[glass]
		var back := m.transform.affine_inverse()
		if m.mesh.get_aabb().grow(0.02).intersects_segment(back * a, back * b) == null:
			continue
		var place: Variant = _through(m.mesh, back * a, back * b)
		if place == null:
			continue
		harmed = true
		_glass(glass, m.global_transform * (place as Vector3), (to - from).normalized())
	for wheel: String in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		if parts.has(wheel) and not _flat.has(wheel) and Geometry3D.get_closest_point_to_segment(parts[wheel].position, a, b).distance_to(parts[wheel].position) < 0.30:
			harmed = true
			_lose_air(wheel)
	var waist: float = about().cars[kind].waist
	var box := AABB(Vector3(-0.97, 0.2, -long_() / 2), Vector3(1.94, waist, long_()))
	var hit: Variant = box.intersects_segment(a, b)
	if hit != null:
		harmed = true
		_play("metal_%d" % (randi() % 3), -4.0, randf_range(0.9, 1.3))
		if (hit as Vector3).z < -long_() / 2 + 1.5:         # the engine
			health -= 9.0
			if health < 55.0 and _smoke == null and not wreck:
				_smoke = _burning(false)
			if health <= 0.0 and _fuse < 0.0 and not wreck:
				_fuse = 4.0
				_smoke.queue_free()
				_smoke = _burning(true)
	if harmed:
		alarm()


## Where this line goes through a pane.
static func _through(mesh: Mesh, a: Vector3, b: Vector3) -> Variant:
	var faces := mesh.get_faces()
	var best: Variant = null
	for i in range(0, faces.size(), 3):
		var p: Variant = Geometry3D.segment_intersects_triangle(a, b, faces[i], faces[i + 1], faces[i + 2])
		if p != null and (best == null or a.distance_squared_to(p) < a.distance_squared_to(best)):
			best = p
	return best


## Horn and lights, for a while.
func alarm() -> void:
	if wreck or driving or siren or kind in ["cop", "ambulance"]:
		return
	if _alarm <= 0.0:
		var s: AudioStreamWAV = load("res://sounds/alarm.wav").duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		_sound.stream = s
		_sound.play()
		if Room.game and Room.game.has_method("noticed"):
			Room.game.noticed(global_position, 25.0, 0.15)
	_alarm = 14.0


## The windscreen is two layers that stick together: it cracks, turns white and stays. The others crumble at once.
func _glass(which: String, at: Vector3, dir: Vector3, hard := 1.6, many := 380) -> void:
	var m: MeshInstance3D = parts[which]
	_cracks[which] = _cracks.get(which, 0) + 1
	var hole := m.global_transform.affine_inverse() * at
	var look: ShaderMaterial = m.material_override
	if look == null:
		look = ShaderMaterial.new()
		look.shader = preload("res://look/car_glass.gdshader")
		look.set_shader_parameter("flat_to", _faces(m))
		look.set_meta("hits", PackedVector4Array())
		m.material_override = look
	var hits: PackedVector4Array = look.get_meta("hits")
	if hits.size() >= 8:
		hits.remove_at(0)
	hits.append(Vector4(hole.x, hole.y, hole.z, randf()))
	look.set_meta("hits", hits)
	look.set_shader_parameter("hits", hits)
	look.set_shader_parameter("hit_count", hits.size())
	if which == "GlassF":
		look.set_shader_parameter("crazed", smoothstep(3.0, 14.0, float(_cracks[which])) * 0.9)
		_play("glass_crack_%d" % (randi() % 3))
		return
	look.set_shader_parameter("crazed", 1.0)
	_play("glass", 0.0, randf_range(0.9, 1.15))
	parts.erase(which)
	var far := 0.0
	var box := m.mesh.get_aabb()
	for i in 8:
		far = maxf(far, box.get_endpoint(i).distance_to(hole))
	var pace := 2.6 if hard < 3.0 else 9.0
	Crumbs.fall(self, m, at, dir, hard, many, pace)
	var go := m.create_tween()
	go.tween_method(func(r: float) -> void: look.set_shader_parameter("front", r), 0.0, far + 0.06, (far + 0.06) / pace)
	go.tween_callback(m.queue_free)


## Which way a pane looks: the middle of all its triangles.
static func _faces(m: MeshInstance3D) -> Vector3:
	var faces := m.mesh.get_faces()
	var sum := Vector3.ZERO
	for i in range(0, faces.size(), 3):
		var n := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i])
		sum += n if n.dot(sum) >= 0.0 else -n
	return sum.normalized() if sum.length() > 0.0 else Vector3.RIGHT


func _lose_air(wheel: String) -> void:
	_flat[wheel] = true
	_play("tire", 2.0)
	var m: Node3D = parts[wheel]
	var side := 1.0 if m.position.x > 0.0 else -1.0
	var end := 1.0 if m.position.z > 0.0 else -1.0
	_tilt += Vector2(end * 0.012, -side * 0.022)
	var sink := create_tween().set_parallel()
	sink.tween_property(m, "scale", Vector3(1.12, 0.82, 1.04), 1.6)
	for name_: String in parts:
		if not name_.begins_with("Wheel"):
			sink.tween_property(parts[name_], "rotation:x", _tilt.x, 1.6)
			sink.tween_property(parts[name_], "rotation:z", _tilt.y, 1.6)
	sink.tween_property(m, "position:y", m.position.y - 0.05, 1.6)


func blast(at: Vector3) -> void:
	var far := (global_position + Vector3(0, 0.6, 0)).distance_to(at)
	if far < 11.0:
		for glass: String in parts.keys():
			if glass.to_lower().contains("glass"):
				var pane: MeshInstance3D = parts[glass]
				var middle := pane.global_transform * pane.mesh.get_aabb().get_center()
				_cracks[glass] = 12
				_glass(glass, middle, (middle - at).normalized(), 5.0, 130)
	alarm()
	if far < 5.0 and not wreck:
		fall_apart(at)


## Doors, bonnet and boot fly off, and what is left burns out.
func fall_apart(at: Vector3) -> void:
	wreck = true
	_fuse = -1.0
	_alarm = 0.0
	_sound.stop()
	driving = false
	siren = false
	speed = 0.0
	if _wail:
		_wail.stop()
	if _hum:
		_hum.stop()
	var middle := global_position + Vector3(0, 0.7, 0)
	var off := 0
	for name_: String in parts.keys():
		if not (name_.begins_with("Door") or name_ in ["Hood", "Trunk", "TrunkL", "TrunkR"] or name_ == "WheelFL" and randf() < 0.5):
			continue
		if not name_.begins_with("Door") or randf() < 0.75:
			_fly(name_, at, middle)
			off += 1
	for name_: String in parts:
		var m: MeshInstance3D = parts[name_]
		for s in m.mesh.get_surface_count():
			m.set_surface_override_material(s, _burnt(m.get_surface_override_material(s)))
	_play("metal_0", 6.0, 0.6)
	_play("metal_1", 4.0, 0.5)
	if _smoke:
		_smoke.queue_free()
	_smoke = _burning(true)
	get_tree().create_timer(45.0).timeout.connect(func() -> void:
		if is_instance_valid(_smoke):
			_smoke.emitting = false)
	var hop := create_tween()
	hop.tween_property(self, "position:y", position.y + 0.55, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	hop.tween_property(self, "position:y", position.y - 0.07, 0.24).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	for wheel: String in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		if parts.has(wheel) and not _flat.has(wheel):
			_flat[wheel] = true
			parts[wheel].scale = Vector3(1.1, 0.84, 1.03)


static var _black := {}

static func _burnt(m: Material) -> Material:
	if m is ShaderMaterial and (m as ShaderMaterial).shader == preload("res://cars/paint.gdshader"):
		if not _black.has(m):
			_black[m] = m.duplicate()
			_black[m].set_shader_parameter("burnt", true)
		return _black[m]
	if not m is StandardMaterial3D:
		return m
	if not _black.has(m):
		var b: StandardMaterial3D = m.duplicate()
		b.albedo_color = Color(b.albedo_color.r * 0.07 + 0.012, b.albedo_color.g * 0.06 + 0.010, b.albedo_color.b * 0.055 + 0.009)
		b.roughness = 0.95
		b.roughness_texture = null
		b.metallic_specular = 0.2
		b.clearcoat_enabled = false
		_black[m] = b
	return _black[m]


func _fly(name_: String, at: Vector3, middle: Vector3) -> void:
	var m: MeshInstance3D = parts[name_]
	var place := m.global_transform
	parts.erase(name_)
	remove_child(m)
	var piece := RigidBody3D.new()
	piece.collision_layer = Gore.LAYER
	piece.collision_mask = Ragdoll.WORLD
	piece.mass = 22.0
	piece.continuous_cd = true
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	var box := m.mesh.get_aabb()
	b.size = box.size.max(Vector3.ONE * 0.06)
	shape.shape = b
	shape.position = box.get_center()
	piece.add_child(shape)
	m.transform = Transform3D.IDENTITY
	piece.add_child(m)
	for s in m.mesh.get_surface_count():
		m.set_surface_override_material(s, _burnt(m.get_surface_override_material(s)))
	get_parent().add_child(piece)
	piece.global_transform = place
	piece.add_collision_exception_with(_body)
	var away := (place * box.get_center() - middle)
	away = (away * Vector3(1, 0.4, 1)).normalized()
	if name_ in ["Hood", "Trunk"]:
		away = Vector3(randfn(0, 0.2), 1.6, randfn(0, 0.2))
	piece.linear_velocity = (away + (place.origin - at).normalized() * 0.4 + Vector3(0, 0.7, 0)) * randf_range(4.0, 7.5)
	piece.angular_velocity = Vector3(randfn(0, 5), randfn(0, 5), randfn(0, 5))


func _burning(fire: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	move.emission_box_extents = Vector3(0.6, 0.1, 1.3 if fire else 0.4)
	move.direction = Vector3.UP
	move.spread = 12.0
	move.gravity = Vector3(0.25, 1.1, 0.1)
	move.initial_velocity_min = 0.5
	move.initial_velocity_max = 1.2
	move.scale_min = 0.9
	move.scale_max = 1.7
	move.angle_max = 360.0
	var grow := Curve.new()
	grow.max_value = 3.0
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 2.6))
	var tex := CurveTexture.new()
	tex.curve = grow
	move.scale_curve = tex
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.12, 0.5, 1.0])
	ramp.colors = PackedColorArray([Color(0.05, 0.045, 0.04, 0.0), Color(0.04, 0.036, 0.034, 0.62), Color(0.07, 0.066, 0.063, 0.35), Color(0.12, 0.12, 0.12, 0.0)]) if fire else PackedColorArray([Color(0.6, 0.6, 0.6, 0.0), Color(0.5, 0.5, 0.5, 0.3), Color(0.5, 0.5, 0.5, 0.15), Color(0.6, 0.6, 0.6, 0.0)])
	var colours := GradientTexture1D.new()
	colours.gradient = ramp
	move.color_ramp = colours
	p.process_material = move
	p.amount = 34
	p.lifetime = 3.2
	p.local_coords = false
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	var look := StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_texture = Interior._puff()
	look.roughness = 1.0
	look.proximity_fade_enabled = true
	quad.material = look
	p.draw_pass_1 = quad
	p.position = Vector3(0, 0.9, 0.0 if fire else -long_() / 2 + 0.7)
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 10, 8))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	if fire and Gore.here:
		for k in 5:
			Flames.patch(global_transform * Vector3(randf_range(-0.8, 0.8), 0.02, randf_range(-2.0, 2.0)), Vector3.UP, 0)
	return p
