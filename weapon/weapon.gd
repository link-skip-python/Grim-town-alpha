class_name Weapon
extends Node3D
## What the player holds in front of the camera: 1 pistol (X: silencer), 2 taser, 3 rocket launcher, 4 shotgun,
## 5 rifle, 6 flamethrower. Shooting, recoil, aiming, reloading and switching. Arms and pistol come from Easy3D
## (tools/export_arms.py), the long guns from tools/export_guns.gd, the taser from tools/make_gore.py.

signal fired(from: Vector3, loudness: float)

enum { PISTOL, TASER, RPG, SHOTGUN, RIFLE, FLAMER }

const COUNT := 6
const NAMES := ["Pistol", "Taser", "RPG", "Shotgun", "Rifle", "Flamethrower"]
const FILES := ["", "taser", "rpg", "shotgun", "ak", "flamer"]
const MAGAZINE := [12, 1, 1, 6, 30, 100]
const RELOAD_TIME := [1.4, 1.7, 2.4, 0.52, 2.3, 2.2]      # for the shotgun: each shell
const FIRE_INTERVAL := [0.16, 0.5, 0.6, 0.82, 0.1, 0.1]
const LOUDNESS := [45.0, 12.0, 80.0, 60.0, 60.0, 22.0]    # how far away people hear it
const SILENCED := 15.0
const KICK := [1.0, 0.4, 2.2, 2.1, 0.5, 0.06]             # how the gun jumps, and how fast it settles
const SETTLE := [7.0, 3.5, 3.5, 4.0, 11.0, 12.0]
const RANGE := 120.0
const TASER_RANGE := 8.5
const FLAME_RANGE := 6.3
const PELLETS := 9
const SWITCH_TIME := 0.45
const RPG_SCALE := 0.72
## All in the weapon's own space: barrel +X, up +Y (the launcher: barrel -X).
const GRIPS: Array[Vector3] = [Vector3(-0.022, -0.002, 0), Vector3(-0.024, 0, 0), Vector3(-0.46, -0.135, 0),
	Vector3(-0.50, -0.055, -0.1435), Vector3(-0.155, -0.02, 0), Vector3(-0.022, -0.022, 0)]
const MUZZLES: Array[Vector3] = [Vector3(0.18, 0.061, 0), Vector3(0.137, 0.046, 0), Vector3(-1.1, 0, 0),
	Vector3(0.335, -0.018, -0.1435), Vector3(0.46, 0.062, 0), Vector3(0.60, 0.05, 0)]
const SIGHTS: Array[Vector3] = [Vector3(-0.04, 0.084, 0), Vector3(-0.023, 0.079, 0), Vector3.ZERO,
	Vector3(-0.30, 0.052, -0.1435), Vector3(0.05, 0.102, 0), Vector3.ZERO]
const EYE_TO_SIGHT := [0.14, 0.14, 0.0, -0.05, 0.22, 0.0]  # how much closer it comes when aiming
const THICK := 1.28             # the silencer swallows the front sight
const SILENCER_AT := Vector3(0.202, 0.061 + 0.101 * THICK, 0)      # on the pistol, close to the slide
## Where the left hand goes, seen from where the models of the arms have it (in front of the camera).
const LEFT_AT := {PISTOL: Vector3(0.045, 0.01, -0.095), TASER: Vector3(0.045, 0.01, -0.095), SHOTGUN: Vector3(0.014, -0.072, -0.10), RIFLE: Vector3(0.014, -0.030, 0), FLAMER: Vector3(0.008, -0.045, 0)}

var player: Player
var current := PISTOL
var ammo := MAGAZINE.duplicate()
var reloading := 0.0
var silenced := false
var trigger := false            # the mouse button is down
var away := false               # put away: nobody is afraid of empty hands
var _gone := 0.0
var _at_once := false           # shoot as soon as it is out

var blood := 0.0               # on the hands and on what they hold
var _red: ShaderMaterial
var _rigs: Array[Node3D] = []   # what is in view for each weapon, in camera space
var _guns: Array[Node3D] = []
var _left: Array[Node3D] = []   # the left arms
var _right: Array[Node3D] = []  # the right arms, and where their hands are
var _hand: Array[Vector3] = []
var _parts := {}                # moving parts: name -> [node, its place at rest]
var _warhead: Array[Node3D] = []
var _hip: Array[Vector3] = [Vector3(-0.03, 0.03, 0.03), Vector3(-0.03, 0.03, 0.03), Vector3(0.0, 0.025, 0.05),
	Vector3(0.0, 0.0, 0.02), Vector3(0.0, 0.0, 0.02), Vector3(0.01, -0.02, 0.02)]
var _sights: Array[Vector3] = []
var _muzzles: Array[Vector3] = []
var _aim := 0.0                 # 0 at the hip, 1 down the sights
var _kick := 0.0
var _wait := 0.0
var _heat := 0.0                # how far a long burst has thrown the rifle off
var _since := 10.0              # since the last shot
var _pumped := true
var _bob := 0.0
var _switch := 0.0              # counts down while one weapon goes away and the next comes up
var _next := PISTOL
var _screwing := 0.0
var _spraying := 0.0
var _ticks := 0
var _told := 0.0
var _stream: CPUParticles3D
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


static func _make(which: int) -> Node3D:
	return _make_pistol() if which == PISTOL else load("res://weapon/%s.glb" % FILES[which]).instantiate()


## A weapon to put in somebody else's hands.
static func model_of(which: int) -> Node3D:
	var gun := Node3D.new()
	var model := _make(which)
	gun.add_child(model)
	if which == RPG:
		model.scale = Vector3.ONE * RPG_SCALE
	if which == PISTOL:
		var tube: Node3D = load("res://weapon/silencer.glb").instantiate()
		tube.name = "Silencer"
		tube.position = SILENCER_AT
		tube.scale = Vector3(1, THICK, THICK)
		tube.visible = false
		gun.add_child(tube)
	for m: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():        # the one in front of your eyes is drawn over everything
			var mat := m.mesh.surface_get_material(s).duplicate() as BaseMaterial3D
			mat.use_z_clip_scale = false
			m.set_surface_override_material(s, mat)
	return gun


static func muzzle_of(which: int) -> Vector3:
	return MUZZLES[which] * (RPG_SCALE if which == RPG else 1.0)


func setup(p_player: Player) -> void:
	player = p_player
	var short: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://weapon/gun.json"))
	var long: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://weapon/gun_long.json"))
	for i in COUNT:
		var rig := Node3D.new()
		rig.visible = i == PISTOL
		rig.position = _hip[i]
		add_child(rig)
		_rigs.append(rig)
		var arms: Node3D = load("res://weapon/arms.glb" if i < SHOTGUN else "res://weapon/arms_long.glb").instantiate()
		rig.add_child(arms)
		var left: Node3D = arms.find_child("ArmL", true, false)
		_left.append(left)
		_right.append(arms.find_child("ArmR", true, false))
		if LEFT_AT.has(i):
			left.position = LEFT_AT[i]
		if i == RPG:            # the other hand is on the rear grip, behind your face
			left.visible = false
		var place := short if i < SHOTGUN else long
		var barrel := _vector(place.barrel).normalized() * (-1.0 if i == RPG else 1.0)
		var up := _vector(place.up).normalized()
		var gun := _make(i)
		rig.add_child(gun)
		gun.basis = Basis(barrel, up, barrel.cross(up)).scaled(Vector3.ONE * (RPG_SCALE if i == RPG else 1.0))
		gun.position = _vector(place.grip) - gun.basis * GRIPS[i]
		_guns.append(gun)
		_hand.append(_vector(place.grip))
		_muzzles.append(gun.transform * MUZZLES[i])
		var sight := gun.transform * SIGHTS[i]
		if i == RPG:
			_sights.append(Vector3(-0.075, 0.04, 0.03))
		elif i == FLAMER:
			_sights.append(Vector3(-0.03, 0.0, 0.02))
		else:
			_sights.append(Vector3(0, 0, sight.z - 0.14 if i < SHOTGUN else minf(sight.z + EYE_TO_SIGHT[i], -0.17)) - sight)
	var tube: Node3D = load("res://weapon/silencer.glb").instantiate()
	_guns[PISTOL].add_child(tube)
	tube.position = SILENCER_AT
	tube.scale = Vector3(1, THICK, THICK)
	tube.visible = false
	_parts.silencer = [tube, tube.position]
	for pair: Array in [["slide", PISTOL, "service_pistol_slide_a"], ["pump", SHOTGUN, "pump"], ["breech", SHOTGUN, "bolt"], ["bolt", RIFLE, "bolt"], ["magazine", RIFLE, "magazine"]]:
		var node: Node3D = _guns[pair[1]].find_child(pair[2], true, false)
		_parts[pair[0]] = [node, node.position]
	for node: Node3D in _guns[RPG].find_children("Ojiva_high*", "Node3D", true, false):
		if node.name == "Ojiva_high":
			_warhead.append(node)

	for rig in _rigs:
		for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.layers = 4                        # too close for my own torch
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
	add_child(_light)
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
	_flash.visible = false
	add_child(_flash)
	_stream = Flames.stream()
	add_child(_stream)

	for sound: String in ["shot", "reload", "shotgun", "rifle", "silenced", "pump", "shell_in", "shell_drop", "casing", "rifle_reload", "screw", "taser", "rocket", "flames"]:
		var out := AudioStreamPlayer.new()
		out.stream = load("res://%s/%s.wav" % ["sounds" if sound in ["taser", "rocket", "flames"] else "weapon", sound])
		out.volume_db = {"shot": 4.0, "rocket": 4.0, "shotgun": 6.0, "rifle": 3.0, "silenced": -4.0, "shell_drop": -10.0, "casing": -14.0, "flames": -2.0}.get(sound, 0.0)
		out.max_polyphony = 12 if sound == "rifle" else 4
		add_child(out)
		_sounds[sound] = out


## Blood from close by, or from what they touch. Below zero: washed off.
func bloody(amount: float) -> void:
	if amount > 0.0 and not Settings.blood:
		return
	blood = clampf(blood + amount, 0.0, 1.0)
	if _red == null:
		_red = ShaderMaterial.new()
		_red.shader = preload("res://gore/held.gdshader")
	_red.set_shader_parameter("amount", blood)
	for rig in _rigs:
		for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
			m.material_overlay = _red if blood > 0.01 else null


func _vector(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func aim_amount() -> float:
	return _aim


func select(which: int) -> void:
	if not allowed(which):
		return
	if which == _next:
		put_away(not away)
		return
	if away:                        # comes up as the new one
		away = false
		_rigs[current].visible = false
		current = which
		_next = which
		reloading = 0.0
		_screwing = 0.0
		_drop_wires()
		return
	_next = which
	reloading = 0.0
	_screwing = 0.0
	_sounds.rifle_reload.stop()
	_switch = maxf(_switch, SWITCH_TIME if _switch <= 0.0 else SWITCH_TIME - _switch)
	_drop_wires()


## Out of sight, or back in the hands.
func put_away(yes: bool) -> void:
	if away == yes or yes and (reloading > 0.0 or _screwing > 0.0 or _switch > 0.0):
		return
	away = yes
	_at_once = false
	_drop_wires()


## The host of a game with others chooses the weapons.
func allowed(which: int) -> bool:
	return not Net.online or Net.rules.weapons[which]


func reload() -> void:
	if away:
		return
	if reloading <= 0 and _switch <= 0 and _screwing <= 0 and ammo[current] < MAGAZINE[current]:
		reloading = RELOAD_TIME[current]
		_sounds[{SHOTGUN: "shell_in", RIFLE: "rifle_reload"}.get(current, "reload")].play()
		_drop_wires()


## Screw the silencer on the pistol, or off.
func silencer() -> void:
	if away or current != PISTOL or _switch > 0 or reloading > 0 or _screwing > 0:
		return
	_screwing = 1.25
	_sounds.screw.play()


func shoot() -> void:
	if player.dragging or player.busy:
		return
	if away:
		put_away(false)
		_at_once = true
		return
	if _gone > 0.12:
		_at_once = true
		return
	if current == SHOTGUN and reloading > 0 and ammo[SHOTGUN] > 0:      # enough shells for now
		reloading = 0.0
	if _wait > 0 or reloading > 0 or _switch > 0 or _screwing > 0 or not allowed(current) or player.dragging:
		return
	if ammo[current] == 0:
		reload()
		return
	ammo[current] -= 1
	_wait = FIRE_INTERVAL[current]
	_kick = 1.0
	_since = 0.0
	var cam := player.camera
	var from := cam.global_position
	var ahead := -cam.global_basis.z
	var spread := lerpf(0.0025, 0.0005, _aim)
	if current == RIFLE:
		spread = lerpf(0.005, 0.001, _aim) + _heat * lerpf(0.016, 0.007, _aim)
		_heat = minf(_heat + 0.11, 1.0)
	match current:
		PISTOL, RIFLE: _shoot_bullet(from, _off(ahead, spread))
		SHOTGUN: _shoot_pellets(from, ahead)
		TASER: _shoot_taser(from, ahead)
		RPG: _shoot_rocket(from, ahead)
		FLAMER:
			_shoot_flames(from, ahead)
			_told -= FIRE_INTERVAL[FLAMER]
			if _told > 0.0:
				return
			_told = 0.6             # the roar, not every drop
	fired.emit(from, loudness())


## How far away people hear what is in your hands.
func loudness() -> float:
	return SILENCED if current == PISTOL and silenced else LOUDNESS[current]


func _off(dir: Vector3, spread: float) -> Vector3:
	var cam := player.camera
	return (dir + cam.global_basis.x * randfn(0, spread) + cam.global_basis.y * randfn(0, spread)).normalized()


func _bang(size: float) -> void:
	_flash.visible = true
	_flash.position = _hip[current] + _muzzles[current]
	_flash.rotation.z = randf() * TAU
	_flash.scale = Vector3.ONE * randf_range(0.8, 1.3) * size
	_light.position = _flash.position
	_light.visible = true


func _shoot_bullet(from: Vector3, dir: Vector3) -> void:
	var rifle := current == RIFLE
	if rifle or not silenced:
		_bang(1.5 if rifle else 1.0)
	var bang: AudioStreamPlayer = _sounds.rifle if rifle else _sounds.silenced if silenced else _sounds.shot
	bang.pitch_scale = randf_range(0.95, 1.05)
	bang.play()
	_throw_case()
	var wall := _wall(from, dir, RANGE)
	var reach: float = from.distance_to(wall.position) if wall else RANGE
	var hurt := _people_along(from, dir, reach)
	_birds(from, from + dir * reach)
	var stain := 0.0
	for pair: Array in hurt:                # goes right through, and on to whatever is behind
		for hit: Dictionary in pair[1]:
			if rifle:
				hit.power = 1.5
			if hit.group == 0:          # a bullet makes holes; only a rifle sometimes breaks more
				hit.burst = [0, 0, 0, 1, 2].pick_random() if rifle else 0
			pair[0].shot(hit, dir)
	if wall:
		_impact(wall.position, wall.normal)
		if hurt and reach - hurt[-1][1][-1].last < 6.0:
			stain = randf_range(0.3, 0.6)
			Blood.here.mist(wall.position, wall.normal, dir, stain * 0.5, 0.6)
	_tell(from, from + dir * reach, wall.normal if wall else Vector3.ZERO, stain)
	if rifle:             # climbs, and wanders off to the side
		player.recoil(lerpf(0.013, 0.008, _aim), lerpf(0.0075, 0.0055, _aim) * (1.0 - _heat * 0.35))
	else:
		player.recoil(lerpf(0.022, 0.014, _aim) * (0.8 if silenced else 1.0), 0.002)


## Nine pellets that fly apart. They stay in the first person they meet.
func _shoot_pellets(from: Vector3, dir: Vector3) -> void:
	_bang(2.0)
	_sounds.shotgun.pitch_scale = randf_range(0.95, 1.05)
	_sounds.shotgun.play()
	_pumped = false
	var found := {}                # person -> {part of the body -> hits}
	var holes := []
	var loud := true
	for i in PELLETS:
		var d := _off(dir, 0.021)
		var wall := _wall(from, d, 60.0)
		var reach: float = from.distance_to(wall.position) if wall else 60.0
		var hurt := _exactly_along(from, d, reach, 0.0)
		_birds(from, from + d * reach)
		if hurt:
			var hit: Dictionary = hurt[0][1][0]
			found.get_or_add(hurt[0][0], {}).get_or_add(hit.group, []).append(hit)
		elif wall:
			holes.append([wall.position, wall.normal])
			_impact(wall.position, wall.normal, loud)
			loud = false
	for person: Npc in found:
		for group: int in found[person]:
			var hits: Array = found[person][group]
			var hit: Dictionary = hits.pop_back()
			hit.pellets = hits.size() + 1
			hit.more = PackedVector3Array(hits.map(func(h: Dictionary) -> Vector3: return h.a))
			hit.bones = PackedInt32Array(hits.map(func(h: Dictionary) -> int: return h.bone_in))
			if group == 0:
				hit.burst = 0 if hit.pellets < 3 or hit.distance > 9.0 else 3 if hit.distance < 4.5 else [1, 2].pick_random()
			person.shot(hit, dir)
	_tell(from, from + dir * 30.0, Vector3.ZERO, 0.0, -1, holes)
	player.recoil(lerpf(0.075, 0.055, _aim), 0.012)
	player.shake(0.012)


## A burst of burning fuel: lights whoever is in it, and the ground or wall where it lands.
func _shoot_flames(from: Vector3, dir: Vector3) -> void:
	_spraying = 0.2
	if not _sounds.flames.playing:
		_sounds.flames.play()
	_ticks += 1
	var wall := _wall(from, dir, FLAME_RANGE)
	var reach: float = from.distance_to(wall.position) if wall else FLAME_RANGE
	_stream.lifetime = clampf(reach / 12.5, 0.12, 0.5)
	_birds(from + dir * 0.4, from + dir * reach, 0.2, true)
	var level := Vector2(dir.x, dir.z).length()
	for p: Npc in player.game.targets():
		var foot := p.global_position
		var top := foot.y + 1.75
		if p.body.doll:
			foot = p.middle_of()
			top = foot.y + 0.3
		var away := Vector2(foot.x - from.x, foot.z - from.z)
		var along := away.dot(Vector2(dir.x, dir.z)) / maxf(0.04, level * level)
		if level < 0.35:              # pointing at the ground or the sky
			along = (foot - from).dot(dir)
		if along < 0.1 or along > reach + 0.35:
			continue
		var at := from + dir * along
		if at.distance_to(Vector3(foot.x, clampf(at.y, foot.y - 0.1, top), foot.z)) < 0.3 + along * 0.06:
			p.ignite()
	if _ticks % 2:
		if not wall:            # what has not hit anything rains down
			wall = _wall(from + dir * reach * randf_range(0.7, 1.0), Vector3.DOWN, 3.0)
		if wall:
			Flames.patch(wall.position, wall.normal, Net.me)
		_tell(from, from + dir * reach, Vector3.ZERO, 0.0, -1, [[wall.position, wall.normal]] if wall else [])
	player.recoil(0.0015)


## An empty case, out of the right side.
func _throw_case() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 1
	p.lifetime = 0.7
	p.explosiveness = 1.0
	p.local_coords = false
	p.direction = Vector3(1, 0.7, 0.15)
	p.spread = 10.0
	p.initial_velocity_min = 1.8
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, -9.8, 0)
	p.particle_flag_rotate_y = true
	p.angle_max = 360.0
	var big := current == SHOTGUN
	var tube := CylinderMesh.new()
	tube.top_radius = 0.0095 if big else 0.0045
	tube.bottom_radius = tube.top_radius
	tube.height = 0.062 if big else 0.032 if current == RIFLE else 0.018
	tube.radial_segments = 10
	tube.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.03, 0.02) if big else Color(0.72, 0.52, 0.22)
	mat.metallic = 0.0 if big else 0.9
	mat.roughness = 0.4
	tube.material = mat
	p.mesh = tube
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.position = _hip[current] + _guns[current].transform * {PISTOL: Vector3(0.03, 0.075, 0), RIFLE: Vector3(-0.02, 0.06, 0.01), SHOTGUN: Vector3(-0.28, -0.01, -0.13)}[current]
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)
	var ring: AudioStreamPlayer = _sounds.shell_drop if big else _sounds.casing
	if big or not ring.playing:
		get_tree().create_timer(0.5).timeout.connect(ring.play)


## Let the other PCs see and hear it.
func _tell(from: Vector3, end: Vector3, normal := Vector3.ZERO, stain := 0.0, target := -1, holes := []) -> void:
	if Net.online:
		Net.tell_fired({"weapon": current, "from": from, "end": end, "normal": normal, "stain": stain, "target": target, "holes": holes, "silenced": silenced})


func _birds(from: Vector3, to: Vector3, wide := 0.0, burnt := false) -> void:
	if not burnt:
		Room.shot_along(from, to)
		Car.shot_along(from, to)
		player.game.town.shot_along(from, to)
	if player.game.get("birds"):
		player.game.birds.shot_along(from, to, wide, burnt)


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
func _impact(at: Vector3, normal: Vector3, loud := true) -> void:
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
	if loud:
		out.play()
	_holes.append(spot)
	if _holes.size() > 110:
		var oldest: Node3D = _holes.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()


func _process(delta: float) -> void:
	_wait -= delta
	_since += delta
	if player.aiming and away and not player.dragging:
		put_away(false)
	_gone = move_toward(_gone, 1.0 if away else 0.0, delta * (3.0 if away else 5.0))
	_rigs[current].visible = _gone < 1.0
	if _at_once and _gone <= 0.12:
		_at_once = false
		shoot()
	if trigger:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or player.is_down() or player.busy:
			trigger = false
		elif current in [RIFLE, FLAMER]:
			shoot()
	if _since > 0.15:
		_heat = move_toward(_heat, 0.0, delta * 1.6)
	if reloading > 0:
		reloading -= delta
		if reloading < RELOAD_TIME[current] * 0.45:
			_warhead[0].visible = true
		if reloading <= 0:
			ammo[current] = ammo[current] + 1 if current == SHOTGUN else MAGAZINE[current]
			if current == SHOTGUN:
				reload()            # the next shell, until it is full
	if _screwing > 0:
		var before := _screwing
		_screwing -= delta
		if before > 0.8 and _screwing <= 0.8 and not silenced:
			_parts.silencer[0].visible = true
		if _screwing <= 0:
			silenced = not silenced
			_parts.silencer[0].visible = silenced
	else:
		_parts.silencer[0].visible = silenced
	if _switch > 0:
		_switch -= delta
		if _switch < SWITCH_TIME / 2 and current != _next:
			_rigs[current].visible = false
			current = _next
			_rigs[current].visible = true
			_aim = 0.0
			_kick = 0.0
	elif ammo[current] == 0 and current != PISTOL and _wait < -0.6 and reloading <= 0 and _wire_time <= 0:
		reload()                # the next one goes in by itself
	var aiming := player.aiming and (reloading <= 0 or current == SHOTGUN) and _switch <= 0 and _screwing <= 0
	_aim = move_toward(_aim, 1.0 if aiming else 0.0, delta * 6.0)
	_kick = maxf(0.0, _kick - delta * SETTLE[current])
	if _since > 0.05:
		_flash.visible = false
		_light.visible = false

	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	_bob += delta * (4.0 + speed * 2.2)
	var sway := Vector3(sin(_bob) * 0.006, absf(cos(_bob)) * 0.007, 0) * minf(speed / 2.0, 1.5) * (1.0 - _aim * 0.85)
	var eased := smoothstep(0.0, 1.0, _aim)
	var kick: float = _kick * _kick * KICK[current]
	position = (_sights[current] - _hip[current]) * eased + sway + Vector3(0, 0.012, 0.045) * kick
	rotation = Vector3(0.10 * kick, 0, 0)
	var dip := 0.0
	if reloading > 0 and current not in [SHOTGUN, RIFLE]:           # dip out of view and come back
		dip = sin(clampf(reloading / RELOAD_TIME[current], 0, 1) * PI)
	if _switch > 0:
		dip = maxf(dip, 1.0 - absf(_switch / SWITCH_TIME * 2.0 - 1.0))
	dip = maxf(dip, maxf(player._down, smoothstep(0.0, 1.0, _gone)))          # both hands on somebody, or put away
	position += Vector3(0.02, -0.28, 0.05) * dip * (1.5 if current >= RPG else 1.0)
	rotation.x -= 0.7 * dip
	if current >= SHOTGUN:           # the elbow goes down, out of the line of sight
		var lower := Basis(Vector3.RIGHT, 0.42 * eased) if current == SHOTGUN else Basis(Vector3.RIGHT, 0.2 * eased)
		_right[current].transform = Transform3D(lower, _hand[current] - lower * _hand[current])
	match current:
		PISTOL: _work_pistol()
		SHOTGUN: _work_shotgun()
		RIFLE: _work_rifle()
	_spraying -= delta
	_stream.emitting = _spraying > 0.0 and current == FLAMER
	if _stream.emitting:
		_stream.global_transform = Transform3D(player.camera.global_basis, _rigs[FLAMER].global_transform * _muzzles[FLAMER])
		_light.position = _hip[FLAMER] + _muzzles[FLAMER] + Vector3(0, 0, -1.2)
		_light.visible = true
	elif _sounds.flames.playing:
		_sounds.flames.stop()
	if _wire_time > 0:
		_wire_time -= delta
		if _wire_time > 0:
			_draw_wires()
		else:
			_drop_wires()


func _shift(part: String, by: Vector3) -> void:
	var pair: Array = _parts[part]
	pair[0].position = pair[1] + by


## The place at moment `t` along [[moment, place], ...].
static func _along(t: float, way: Array) -> Vector3:
	for i in range(1, way.size()):
		if t < way[i][0]:
			return way[i - 1][1].lerp(way[i][1], smoothstep(way[i - 1][0], way[i][0], t))
	return way[-1][1]


func _work_pistol() -> void:
	_shift("slide", -Vector3(0.03 * clampf(_kick * 1.6 - 0.4, 0, 1) if ammo[PISTOL] > 0 else 0.03, 0, 0))
	var rest: Vector3 = LEFT_AT[PISTOL]
	var left := rest
	var bit: Node3D = _parts.silencer[0]
	if _screwing <= 0:                   # also when another weapon came in between
		bit.transform = Transform3D(Basis.from_scale(Vector3(1, THICK, THICK)), SILENCER_AT)
	else:
		var t := 1.0 - _screwing / 1.25                 # on: it turns while the hand is there; off: the other way round
		var tip := sin(clampf(t, 0, 1) * PI)
		if silenced:
			t = 1.0 - t
		var screwed := smoothstep(0.45, 0.85, t)
		position += Vector3(-0.02, -0.03, 0.06) * tip
		rotation += Vector3(0.1, 0.45, 0.25) * tip
		var held := _along(t, [[0.0, rest], [0.22, Vector3(-0.12, -0.25, 0.05)], [0.42, Vector3(0.035, 0.055, -0.30)], [0.85, Vector3(0.035, 0.055, -0.25)], [1.0, rest]])
		left = held
		bit.basis = Basis(Vector3.RIGHT, screwed * TAU * 2.0).scaled_local(Vector3(1, THICK, THICK))
		var axis := Vector3(0, -0.101, 0)                # it turns about its own middle
		var apart := _guns[PISTOL].basis.inverse() * (held - Vector3(0.035, 0.055, -0.30)) if t < 0.42 else Vector3.ZERO
		bit.position = SILENCER_AT + axis * THICK - bit.basis * axis + Vector3(0.05 * (1.0 - screwed), 0, 0) + apart
	_left[PISTOL].position = left


func _work_shotgun() -> void:
	var left: Vector3 = LEFT_AT[SHOTGUN]
	var t := clampf((_since - 0.2) / 0.42, 0.0, 1.0)
	if not _pumped and _since > 0.2:
		_pumped = true
		_sounds.pump.play()
		_throw_case()
	var back := sin(t * PI) * 0.085
	_shift("pump", Vector3(-back, 0, 0))
	_shift("breech", Vector3(-back, 0, 0))
	rotation.z += sin(t * PI) * 0.03
	rotation.x += sin(t * PI) * 0.025
	left += Vector3(0, 0, back)
	if reloading > 0:                # shell after shell, from below
		var r := 1.0 - reloading / RELOAD_TIME[SHOTGUN]
		rotation += Vector3(0.10, 0.05, -0.30)
		position += Vector3(-0.02, -0.02, 0.02)
		left += _along(r, [[0.0, Vector3(0.0, -0.22, 0.28)], [0.45, Vector3(0.01, -0.05, 0.22)], [0.7, Vector3(0.01, -0.035, 0.17)], [1.0, Vector3(0.0, -0.22, 0.28)]])
	_left[SHOTGUN].position = left


func _work_rifle() -> void:
	var bolt := 0.07 * clampf(_kick * 1.8 - 0.8, 0.0, 1.0)
	var left := Vector3.ZERO
	var rest: Vector3 = LEFT_AT[RIFLE]
	var drop := Vector3.ZERO
	if reloading > 0:
		var r := 1.0 - reloading / RELOAD_TIME[RIFLE]
		var turned := smoothstep(0.0, 0.15, r) - smoothstep(0.85, 1.0, r)
		rotation += Vector3(0.16, 0.12, -0.38) * turned
		position += Vector3(-0.03, 0.0, 0.03) * turned
		var at := Vector3(0.01, -0.10, 0.13)        # from the hand guard to the magazine
		var away := Vector3(-0.08, -0.42, 0.16)
		left = _along(r, [[0.0, Vector3.ZERO], [0.15, at], [0.22, at], [0.36, at + away], [0.46, at + away], [0.62, at], [0.70, at], [0.85, Vector3.ZERO]])
		if r > 0.22 and r < 0.62:
			drop = left - at
		bolt = 0.08 * sin(clampf((r - 0.78) / 0.14, 0.0, 1.0) * PI)
	_left[RIFLE].position = left + rest
	_shift("bolt", Vector3(-bolt, 0, 0))
	_shift("magazine", _guns[RIFLE].basis.inverse() * drop)
