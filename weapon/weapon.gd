class_name Weapon
extends Node3D
## What the player holds in front of the camera: 1 pistol, 2 taser, 3 rocket launcher. Shooting,
## recoil, aiming, reloading and switching. Arms and pistol come from Easy3D (tools/export_arms.py),
## the taser from tools/make_gore.py.

signal fired(from: Vector3, loudness: float)

enum { PISTOL, TASER, RPG }

const NAMES := ["Pistol", "Taser", "RPG"]
const MAGAZINE := [12, 1, 1]
const RELOAD_TIME := [1.4, 1.7, 2.4]
const FIRE_INTERVAL := [0.16, 0.5, 0.6]
const LOUDNESS := [45.0, 12.0, 80.0]           # how far away people hear it
const RANGE := 120.0
const TASER_RANGE := 8.5
const SWITCH_TIME := 0.45
const GRIP := Vector3(-0.022, -0.002, 0)       # in the pistol's own space (barrel +X, up +Y)
const MUZZLE := Vector3(0.18, 0.061, 0)
const SIGHT := Vector3(-0.04, 0.084, 0)
const TASER_GRIP := Vector3(-0.024, 0.0, 0)
const TASER_MUZZLE := Vector3(0.137, 0.046, 0)
const TASER_SIGHT := Vector3(-0.023, 0.079, 0)
const RPG_GRIP := Vector3(-0.46, -0.135, 0)    # in the launcher's own space (barrel -X, up +Y)
const RPG_MUZZLE := Vector3(-1.1, 0, 0)
const RPG_SCALE := 0.72

var player: Player
var current := PISTOL
var ammo := [12, 1, 1]
var reloading := 0.0

var _rigs: Array[Node3D] = []   # what is in view for each weapon, in camera space
var _pistol: Node3D
var _slide: Node3D
var _slide_rest: Vector3
var _warhead: Array[Node3D] = []
var _hip: Array[Vector3] = [Vector3(-0.03, 0.03, 0.03), Vector3(-0.03, 0.03, 0.03), Vector3(0.0, 0.025, 0.05)]
var _sights: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3(-0.075, 0.04, 0.03)]
var _muzzles: Array[Vector3] = []
var _aim := 0.0                 # 0 at the hip, 1 down the sights
var _kick := 0.0
var _wait := 0.0
var _bob := 0.0
var _switch := 0.0              # counts down while one weapon goes away and the next comes up
var _next := PISTOL
var _flash: MeshInstance3D
var _light: OmniLight3D
var _sounds := {}
var _wires := wire_node()
var _holes: Array[Node3D] = []
var _wire_time := 0.0
var _wire_target: Npc
var _wire_end := Vector3.ZERO


## The pistol, on its own: barrel +X, up +Y.
static func _make_pistol() -> Node3D:
	var pistol := Node3D.new()
	var parts: Node3D = load("res://weapon/pistol.glb").instantiate()
	for part: String in ["pistol_a", "slide_a", "hammer_a", "trigger_a", "magazine_loaded"]:
		var node: Node3D = parts.find_child("service_pistol_" + part, true, false)
		node.owner = null
		node.get_parent().remove_child(node)
		pistol.add_child(node)
		if part == "magazine_loaded":
			node.position = Vector3.ZERO        # the file shows it beside the gun
	parts.free()
	return pistol


## A weapon to put in somebody else's hands.
static func model_of(which: int) -> Node3D:
	var gun := Node3D.new()
	var model: Node3D = _make_pistol() if which == PISTOL else load("res://weapon/%s.glb" % ("taser" if which == TASER else "rpg")).instantiate()
	gun.add_child(model)
	if which == RPG:
		model.scale = Vector3.ONE * RPG_SCALE
	for m: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():        # the one in front of your eyes is drawn over everything
			var mat := m.mesh.surface_get_material(s).duplicate() as BaseMaterial3D
			mat.use_z_clip_scale = false
			m.set_surface_override_material(s, mat)
	return gun


func setup(p_player: Player) -> void:
	player = p_player
	for i in 3:
		var rig := Node3D.new()
		rig.visible = i == PISTOL
		rig.position = _hip[i]
		add_child(rig)
		_rigs.append(rig)
		var arms: Node3D = load("res://weapon/arms.glb").instantiate()
		rig.add_child(arms)
		if i == RPG:            # the other hand is on the rear grip, behind your face
			arms.find_child("ArmL", true, false).queue_free()
	_pistol = _make_pistol()
	_rigs[PISTOL].add_child(_pistol)
	_slide = _pistol.find_child("service_pistol_slide_a", true, false)
	_slide_rest = _slide.position

	var place: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://weapon/gun.json"))
	var barrel := _vector(place.barrel).normalized()
	var up := _vector(place.up).normalized()
	var hand := _vector(place.grip)
	_pistol.basis = Basis(barrel, up, barrel.cross(up))
	_pistol.position = hand - _pistol.basis * GRIP
	var taser: Node3D = load("res://weapon/taser.glb").instantiate()
	_rigs[TASER].add_child(taser)
	taser.basis = _pistol.basis
	taser.position = hand - taser.basis * TASER_GRIP
	var rpg: Node3D = load("res://weapon/rpg.glb").instantiate()
	_rigs[RPG].add_child(rpg)
	rpg.basis = Basis(-barrel, up, (-barrel).cross(up)).scaled(Vector3.ONE * RPG_SCALE)
	rpg.position = hand - rpg.basis * RPG_GRIP
	for node: Node3D in rpg.find_children("Ojiva_high*", "Node3D", true, false):
		if node.name == "Ojiva_high":
			_warhead.append(node)
	for i in 2:
		var sight: Vector3 = _pistol.transform * SIGHT if i == PISTOL else taser.transform * TASER_SIGHT
		_sights[i] = Vector3(0, 0, sight.z - 0.14) - sight
	_muzzles = [_pistol.transform * MUZZLE, taser.transform * TASER_MUZZLE, rpg.transform * RPG_MUZZLE]

	for rig in _rigs:
		for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for s in m.mesh.get_surface_count():
				var mat := m.mesh.surface_get_material(s) as BaseMaterial3D
				mat.use_z_clip_scale = true         # never pokes into walls
				mat.z_clip_scale = 0.25

	add_child(_wires)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.75, 0.4)
	_light.light_energy = 1.6
	_light.omni_range = 7.0
	_light.visible = false
	_rigs[PISTOL].add_child(_light)
	_light.position = _muzzles[PISTOL]
	_flash = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.22)
	_flash.mesh = quad
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	glow.gradient.colors = PackedColorArray([Color(1, 0.95, 0.8), Color(1, 0.6, 0.2, 0.7), Color(1, 0.3, 0, 0)])
	var flash_mat := StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash_mat.albedo_texture = glow
	_flash.material_override = flash_mat
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.position = _light.position
	_flash.visible = false
	_rigs[PISTOL].add_child(_flash)

	for sound: String in ["shot", "reload", "taser", "rocket"]:
		var out := AudioStreamPlayer.new()
		out.stream = load("res://%s/%s.wav" % ["weapon" if sound in ["shot", "reload"] else "sounds", sound])
		out.volume_db = 4.0 if sound in ["shot", "rocket"] else 0.0
		out.max_polyphony = 4
		add_child(out)
		_sounds[sound] = out


func _vector(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func aim_amount() -> float:
	return _aim


func select(which: int) -> void:
	if which == _next or not allowed(which):
		return
	_next = which
	reloading = 0.0
	_switch = maxf(_switch, SWITCH_TIME if _switch <= 0.0 else SWITCH_TIME - _switch)
	_drop_wires()


## The host of a game with others chooses the weapons.
func allowed(which: int) -> bool:
	return not Net.online or Net.rules.weapons[which]


func reload() -> void:
	if reloading <= 0 and _switch <= 0 and ammo[current] < MAGAZINE[current]:
		reloading = RELOAD_TIME[current]
		_sounds.reload.play()
		_drop_wires()


func shoot() -> void:
	if _wait > 0 or reloading > 0 or _switch > 0 or not allowed(current):
		return
	if ammo[current] == 0:
		reload()
		return
	ammo[current] -= 1
	_wait = FIRE_INTERVAL[current]
	_kick = 1.0
	var cam := player.camera
	var spread := lerpf(0.0025, 0.0005, _aim)
	var dir := (-cam.global_basis.z + cam.global_basis.x * randfn(0, spread) + cam.global_basis.y * randfn(0, spread)).normalized()
	match current:
		PISTOL: _shoot_pistol(cam.global_position, dir)
		TASER: _shoot_taser(cam.global_position, -cam.global_basis.z)
		RPG: _shoot_rocket(cam.global_position, -cam.global_basis.z)
	fired.emit(cam.global_position, LOUDNESS[current])


func _shoot_pistol(from: Vector3, dir: Vector3) -> void:
	_flash.visible = true
	_flash.rotation.z = randf() * TAU
	_flash.scale = Vector3.ONE * randf_range(0.8, 1.3)
	_light.visible = true
	_sounds.shot.pitch_scale = randf_range(0.95, 1.05)
	_sounds.shot.play()
	var wall := _wall(from, dir, RANGE)
	var reach: float = from.distance_to(wall.position) if wall else RANGE
	var hurt := _people_along(from, dir, reach)
	var stain := 0.0
	for pair: Array in hurt:                # goes right through, and on to whatever is behind
		for hit: Dictionary in pair[1]:
			if hit.group == 0:          # no two heads break the same way
				hit.burst = [0, 0, 1, 2, 2, 3].pick_random()
			pair[0].shot(hit, dir)
	if wall:
		_impact(wall.position, wall.normal)
		if hurt and reach - hurt[-1][1][-1].last < 6.0:
			stain = randf_range(0.3, 0.6)
			Gore.here.stain(wall.position, wall.normal, stain)
	_tell(from, from + dir * reach, wall.normal if wall else Vector3.ZERO, stain)
	player.recoil(lerpf(0.022, 0.014, _aim))


## Let the other PCs see and hear it.
func _tell(from: Vector3, end: Vector3, normal := Vector3.ZERO, stain := 0.0, target := -1) -> void:
	if Net.online:
		Net.tell_fired({"weapon": current, "from": from, "end": end, "normal": normal, "stain": stain, "target": target})


func _wall(from: Vector3, dir: Vector3, reach: float) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * reach, Ragdoll.WORLD))


## [[person, the parts of them that were hit], ...], nearest first.
func _people_along(from: Vector3, dir: Vector3, reach: float) -> Array:
	var out := _exactly_along(from, dir, reach, 0.0)
	for width: float in [0.02, 0.045]:         # a near miss past an arm or an ear still counts
		if out.is_empty():
			out = _exactly_along(from, dir, reach, width * (2.0 if current == TASER else 1.0))
	return out


func _exactly_along(from: Vector3, dir: Vector3, reach: float, off: float) -> Array:
	var out := []
	var side := dir.cross(Vector3.UP).normalized()
	for p: Npc in player.game.targets():
		var to := p.middle_of() - from
		var along := to.dot(dir)
		if along < -1.0 or along > reach + 1.5 or (to - dir * along).length() > 1.4:
			continue
		var hits := []
		for i in (1 if off == 0.0 else 8):
			if hits.is_empty():
				hits = p.body.trace(from + side.rotated(dir, TAU * i / 8) * off, dir, reach)
		if hits:
			out.append([p, hits])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1][0].distance < b[1][0].distance)
	return out


func _shoot_taser(from: Vector3, dir: Vector3) -> void:
	_sounds.taser.play()
	var wall := _wall(from, dir, TASER_RANGE)
	var reach: float = from.distance_to(wall.position) if wall else TASER_RANGE
	var hurt := _people_along(from, dir, reach)
	_wire_target = null
	_wire_end = from + dir * reach
	_wire_time = 0.5
	if hurt:
		_wire_target = hurt[0][0]
		_wire_end = hurt[0][1][0].from
		_wire_time = 3.6
		_wire_target.tase(_wire_end, dir)
	else:
		get_tree().create_timer(0.35).timeout.connect(_sounds.taser.stop)
	_tell(from, _wire_end, Vector3.ZERO, 0.0, _wire_target.net_id if _wire_target else -1)
	player.recoil(0.006)


func _drop_wires() -> void:
	_wire_time = 0.0
	_wires.mesh = null
	_sounds.taser.stop()


func _draw_wires() -> void:
	var cam := player.camera
	if is_instance_valid(_wire_target) and _wire_target.body.doll:
		var chest: Node3D = _wire_target.body.doll.get_node("chest")
		_wire_end = _wire_end.lerp(chest.get_global_transform_interpolated().origin, 0.25)
	var start: Vector3 = _rigs[TASER].global_transform * _muzzles[TASER]
	_wires.mesh = wires(start, _wire_end, cam)
	_wires.global_transform = Transform3D.IDENTITY


static func wire_node() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.top_level = true
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var copper := StandardMaterial3D.new()
	copper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	copper.vertex_color_use_as_albedo = true
	copper.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = copper
	return node


## The two wires of a taser, as seen by `cam`.
static func wires(start: Vector3, to: Vector3, cam: Camera3D) -> ImmediateMesh:
	var draw := ImmediateMesh.new()
	for side: float in [-1.0, 1.0]:
		draw.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var end := to + cam.global_basis.x * 0.05 * side + Vector3.UP * 0.04 * side
		for i in 25:
			var t := i / 24.0
			var at := (start + cam.global_basis.y * 0.006 * side).lerp(end, t)
			at += Vector3.DOWN * sin(t * PI) * 0.06 * start.distance_to(end) / 4.0
			at += Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 0.004 * sin(t * PI)
			var wide := 0.0011 + 0.0006 * cam.global_position.distance_to(at)
			draw.surface_set_color(Color(0.55, 0.8, 1.0) if randf() < 0.14 else Color(0.35, 0.2, 0.1))
			draw.surface_add_vertex(at + cam.global_basis.y * wide)
			draw.surface_set_color(Color(0.35, 0.2, 0.1))
			draw.surface_add_vertex(at - cam.global_basis.y * wide)
		draw.surface_end()
	return draw


func _shoot_rocket(from: Vector3, dir: Vector3) -> void:
	_sounds.rocket.play()
	var model := warhead()
	_warhead[0].visible = false
	var muzzle: Vector3 = _rigs[RPG].global_transform * _muzzles[RPG]
	var wall := _wall(from, dir, RANGE)
	var target: Vector3 = wall.position if wall else from + dir * RANGE
	if from.distance_to(target) < 2.5:      # too close for the rocket to line up with the crosshair
		muzzle = from + dir * 0.2
		target = from + dir * 10.0
	Rocket.new().launch(player.game, model, muzzle, (target - muzzle).normalized(), player.friend)
	_tell(muzzle, target)
	player.recoil(0.05)


## What flies out of the launcher.
func warhead() -> Node3D:
	var model := Node3D.new()
	var shape: MeshInstance3D = _warhead[0].find_children("*", "MeshInstance3D", true, false)[0]
	var copy := MeshInstance3D.new()
	copy.mesh = shape.mesh
	# as it sits in the launcher, but centred on its own path
	var rpg: Node3D = _warhead[0]
	while not rpg.scene_file_path:
		rpg = rpg.get_parent()
	var turn := Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT).scaled(Vector3.ONE * RPG_SCALE), Vector3(0, 0, 0.65))
	copy.transform = turn * rpg.global_transform.affine_inverse() * shape.global_transform
	model.add_child(copy)
	return model


## A puff of dust, a sound, and a hole where a wall or the ground was hit.
func _impact(at: Vector3, normal: Vector3) -> void:
	var spot := Node3D.new()
	player.game.add_child(spot)
	var up := Vector3.RIGHT if absf(normal.y) > 0.9 else Vector3.UP
	spot.look_at_from_position(at + normal * 0.004, at - normal, up)
	spot.rotate_object_local(Vector3.BACK, randf() * TAU)
	var dust := CPUParticles3D.new()
	dust.one_shot = true
	dust.emitting = true
	dust.amount = 24
	dust.lifetime = 0.55
	dust.explosiveness = 1.0
	dust.direction = Vector3.BACK
	dust.spread = 40.0
	dust.initial_velocity_min = 0.6
	dust.initial_velocity_max = 2.2
	dust.gravity = Vector3(0, -3, 0)
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.2
	var puff := SphereMesh.new()
	puff.radius = 0.006
	puff.height = 0.012
	puff.radial_segments = 8
	puff.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.58, 0.54)
	puff.material = mat
	dust.mesh = puff
	spot.add_child(dust)
	var mark := MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2(0.14, 0.14)
	mark.mesh = disc
	var hole := ShaderMaterial.new()
	hole.shader = preload("res://look/hole.gdshader")
	hole.set_shader_parameter("seed", randf() * 50.0)
	var ground := Town.ground_at(at) if normal.y > 0.9 else "wall"
	hole.set_shader_parameter("stone", {"road": Vector3(0.07, 0.07, 0.07), "grass": Vector3(0.05, 0.035, 0.02), "stone": Vector3(0.15, 0.13, 0.11), "wall": Vector3(0.24, 0.20, 0.17)}[ground])
	mark.material_override = hole
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.visibility_range_end = 45.0
	spot.add_child(mark)
	var out := AudioStreamPlayer3D.new()
	out.stream = load("res://weapon/hit_wall.wav")
	out.volume_db = 4.0
	spot.add_child(out)
	out.play()
	_holes.append(spot)
	if _holes.size() > 80:
		var oldest: Node3D = _holes.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()


func _process(delta: float) -> void:
	_wait -= delta
	if reloading > 0:
		reloading -= delta
		if reloading < RELOAD_TIME[current] * 0.45:
			_warhead[0].visible = true
		if reloading <= 0:
			ammo[current] = MAGAZINE[current]
	if _switch > 0:
		_switch -= delta
		if _switch < SWITCH_TIME / 2 and current != _next:
			_rigs[current].visible = false
			current = _next
			_rigs[current].visible = true
			_aim = 0.0
			_kick = 0.0
	elif ammo[current] == 0 and current != PISTOL and _wait < -0.6 and reloading <= 0 and _wire_time <= 0:
		reload()                # single shots: the next one goes in by itself
	var aiming := player.aiming and reloading <= 0 and _switch <= 0
	_aim = move_toward(_aim, 1.0 if aiming else 0.0, delta * 6.0)
	_kick = maxf(0.0, _kick - delta * (7.0 if current == PISTOL else 3.5))
	if _kick < 0.65:
		_flash.visible = false
		_light.visible = false

	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	_bob += delta * (4.0 + speed * 2.2)
	var sway := Vector3(sin(_bob) * 0.006, absf(cos(_bob)) * 0.007, 0) * minf(speed / 2.0, 1.5) * (1.0 - _aim * 0.85)
	var eased := smoothstep(0.0, 1.0, _aim)
	var kick: float = _kick * _kick * [1.0, 0.4, 2.2][current]
	position = (_sights[current] - _hip[current]) * eased + sway + Vector3(0, 0.012, 0.045) * kick
	rotation = Vector3(0.10 * kick, 0, 0)
	var dip := 0.0
	if reloading > 0:           # dip out of view and come back
		dip = sin(clampf(reloading / RELOAD_TIME[current], 0, 1) * PI)
	if _switch > 0:
		dip = maxf(dip, 1.0 - absf(_switch / SWITCH_TIME * 2.0 - 1.0))
	position += Vector3(0.02, -0.28, 0.05) * dip * (1.5 if current == RPG else 1.0)
	rotation.x -= 0.7 * dip
	_slide.position = _slide_rest - Vector3(0.03 * clampf(_kick * 1.6 - 0.4, 0, 1) if ammo[PISTOL] > 0 else 0.03, 0, 0)
	if _wire_time > 0:
		_wire_time -= delta
		if _wire_time > 0:
			_draw_wires()
		else:
			_drop_wires()
