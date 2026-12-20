class_name Weapon
extends Node3D
## What the player holds in front of the camera. Shooting, recoil, aiming, reloading and switching; what you hit
## or throw with is in weapon/melee.gd. Arms and pistol come from Easy3D (tools/export_arms.py), the other
## weapons from tools/export_guns.gd and export_guns2.gd, the taser from tools/make_gore.py.

signal fired(from: Vector3, loudness: float)

enum { PISTOL, TASER, RPG, SHOTGUN, RIFLE, FLAMER, KNIFE, SMG, REVOLVER, SNIPER, MG, GRENADE, BAT, SPIKED, AXE, SAW }

const COUNT := 16
const FIST := 16                # not one of them: the bare hands
const NAMES := ["Pistol", "Taser", "RPG", "Shotgun", "Rifle", "Flamethrower", "Switchblade", "Submachine gun", "Revolver", "Sniper rifle", "Machine gun", "Grenade", "Baseball bat", "Spiked bat", "Axe", "Chainsaw"]
const FILES := ["", "taser", "rpg", "shotgun", "ak", "flamer", "switchblade", "smg", "revolver", "sniper", "mg", "grenade", "bat", "spiked_bat", "axe", "chainsaw"]
const MAGAZINE := [12, 1, 1, 6, 30, 100, 1, 30, 6, 5, 100, 1, 1, 1, 1, 1]
const RELOAD_TIME := [1.4, 1.7, 2.4, 0.52, 2.3, 2.2, 0.0, 2.3, 2.9, 2.5, 4.6, 0.9, 0.0, 0.0, 0.0, 0.0]      # for the shotgun: each shell
const FIRE_INTERVAL := [0.16, 0.5, 0.6, 0.82, 0.1, 0.1, 0.5, 0.075, 0.42, 1.7, 0.085, 1.0, 0.8, 0.85, 1.0, 0.09]
const LOUDNESS := [45.0, 12.0, 80.0, 60.0, 60.0, 22.0, 2.0, 50.0, 60.0, 80.0, 70.0, 3.0, 5.0, 5.0, 5.0, 35.0]    # how far away people hear it
const SILENCED := 15.0
const KICK := [1.0, 0.4, 2.2, 2.1, 0.5, 0.06, 0.0, 0.35, 2.0, 2.4, 0.6, 0.0, 0.0, 0.0, 0.0, 0.05]             # how the gun jumps, and how fast it settles
const SETTLE := [7.0, 3.5, 3.5, 4.0, 11.0, 12.0, 9.0, 13.0, 4.0, 3.0, 11.0, 9.0, 9.0, 9.0, 9.0, 12.0]
const LONG := [SHOTGUN, RIFLE, FLAMER, SMG, SNIPER, MG, SAW]        # held with the arms for a long gun
const BLADES := [KNIFE, BAT, SPIKED, AXE, SAW]                      # no bullets
const FULL_AUTO := [RIFLE, SMG, MG, FLAMER, SAW]
## Those that fire one bullet: how hard it hits, how far off it goes (hip, aimed), how much a burst adds, how far
## the view jumps (hip, aimed) and stays there, how much of a limb it tears off, the size of the flash.
const BULLET := {
	PISTOL: {"power": 1.0, "spread": [0.0025, 0.0005], "burst": 0.0, "jump": [0.022, 0.014], "stay": 0.002, "tears": 0.0, "flash": 1.0, "sound": "shot"},
	RIFLE: {"power": 1.5, "spread": [0.005, 0.001], "burst": 0.11, "jump": [0.013, 0.008], "stay": 0.0075, "tears": 0.0, "flash": 1.5, "sound": "rifle"},
	SMG: {"power": 0.8, "spread": [0.006, 0.0015], "burst": 0.07, "jump": [0.008, 0.005], "stay": 0.0042, "tears": 0.0, "flash": 1.0, "sound": "smg"},
	REVOLVER: {"power": 1.9, "spread": [0.004, 0.0006], "burst": 0.0, "jump": [0.075, 0.055], "stay": 0.012, "tears": 0.15, "flash": 1.7, "sound": "revolver"},
	SNIPER: {"power": 2.4, "spread": [0.02, 0.0], "burst": 0.0, "jump": [0.085, 0.05], "stay": 0.014, "tears": 0.6, "flash": 2.0, "sound": "sniper"},
	MG: {"power": 1.6, "spread": [0.011, 0.003], "burst": 0.05, "jump": [0.015, 0.009], "stay": 0.0065, "tears": 0.36, "flash": 1.8, "sound": "mg"},
}
## Silencers: [where, how thick]. What a bullet still goes through, in metres of wall.
const TUBES := {PISTOL: [SILENCER_AT, THICK], SMG: [Vector3(0.472, 0.066 + 0.101 * 1.2, 0), 1.2], RIFLE: [Vector3(0.482, 0.062 + 0.101 * 1.25, 0), 1.25], SNIPER: [Vector3(0.572, 0.083 + 0.101 * 1.5, 0), 1.5]}
const THROUGH := {PISTOL: 0.14, SMG: 0.11, RIFLE: 0.30, REVOLVER: 0.24, SNIPER: 0.55, MG: 0.34}
const BIGGER := {PISTOL: 20, SHOTGUN: 8, RIFLE: 45, SMG: 50, SNIPER: 10, MG: 200}
const RANGE := 120.0
const TASER_RANGE := 8.5
const FLAME_RANGE := 6.3
const PELLETS := 9
const SWITCH_TIME := 0.45
const RPG_SCALE := 0.72
## All in the weapon's own space: barrel +X, up +Y (the launcher: barrel -X).
const GRIPS: Array[Vector3] = [Vector3(-0.022, -0.002, 0), Vector3(-0.024, 0, 0), Vector3(-0.46, -0.135, 0),
	Vector3(-0.50, -0.055, -0.1435), Vector3(-0.155, -0.02, 0), Vector3(-0.022, -0.022, 0),
	Vector3(-0.004, 0, 0), Vector3(-0.062, -0.045, 0), Vector3(-0.092, -0.055, 0), Vector3(-0.245, -0.012, 0), Vector3(-0.158, -0.005, 0),
	Vector3(-0.03, 0, 0), Vector3(-0.10, 0, 0), Vector3(-0.10, 0, 0), Vector3(-0.10, -0.012, 0), Vector3(-0.15, 0.02, -0.02)]
const MUZZLES: Array[Vector3] = [Vector3(0.18, 0.061, 0), Vector3(0.137, 0.046, 0), Vector3(-1.1, 0, 0),
	Vector3(0.335, -0.018, -0.1435), Vector3(0.46, 0.062, 0), Vector3(0.60, 0.05, 0),
	Vector3(0.16, 0, 0), Vector3(0.45, 0.066, 0), Vector3(0.18, 0.008, 0), Vector3(0.55, 0.083, 0), Vector3(0.485, 0.085, 0),
	Vector3(0.2, 0, 0), Vector3(0.6, 0, 0), Vector3(0.6, 0, 0), Vector3(0.38, 0.08, 0), Vector3(0.46, -0.052, -0.02)]
const SIGHTS: Array[Vector3] = [Vector3(-0.04, 0.084, 0), Vector3(-0.023, 0.079, 0), Vector3.ZERO,
	Vector3(-0.30, 0.052, -0.1435), Vector3(0.05, 0.102, 0), Vector3.ZERO,
	Vector3.ZERO, Vector3(-0.06, 0.140, 0), Vector3(-0.015, 0.0315, 0), Vector3(-0.268, 0.1515, 0), Vector3(-0.065, 0.157, 0),
	Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
const EYE_TO_SIGHT := [0.14, 0.14, 0.0, -0.05, 0.22, 0.0, 0.0, 0.1, 0.14, 0.12, 0.08, 0.0, 0.0, 0.0, 0.0, 0.0]  # how much closer it comes when aiming
const THICK := 1.28             # the silencer swallows the front sight
const SILENCER_AT := Vector3(0.202, 0.061 + 0.101 * THICK, 0)      # on the pistol, close to the slide
## Where the left hand goes, seen from where the models of the arms have it (in front of the camera).
const LEFT_AT := {PISTOL: Vector3(0.045, 0.01, -0.095), TASER: Vector3(0.045, 0.01, -0.095), SHOTGUN: Vector3(0.014, -0.072, -0.10), RIFLE: Vector3(0.014, -0.030, 0), FLAMER: Vector3(0.008, -0.045, 0),
	SMG: Vector3(0.014, -0.028, 0.02), REVOLVER: Vector3(0.045, 0.01, -0.095), SNIPER: Vector3(0.014, -0.035, -0.06), MG: Vector3(0.014, -0.075, 0.02),
	BAT: Vector3(0.03, -0.075, -0.06), SPIKED: Vector3(0.03, -0.075, -0.06), AXE: Vector3(0.03, -0.085, -0.06), SAW: Vector3(0.05, 0.03, -0.125)}

var player: Player
var current := PISTOL
var ammo := MAGAZINE.duplicate()
var reloading := 0.0
var silenced: bool:             # the one in the hands
	get: return _tubes.get(current, false)
	set(yes): _tubes[current] = yes
var _tubes := {}
var _tube_nodes := {}
var spare := []                 # bullets in the pockets, when they are not endless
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
	Vector3(0.0, 0.0, 0.02), Vector3(0.0, 0.0, 0.02), Vector3(0.01, -0.02, 0.02),
	Vector3(-0.02, 0.0, 0.08), Vector3(0.0, 0.0, 0.02), Vector3(-0.03, 0.03, 0.03), Vector3(0.0, -0.02, 0.02), Vector3(0.0, -0.03, 0.02),
	Vector3(0.0, 0.0, 0.06), Vector3(0.0, 0.0, 0.05), Vector3(0.0, 0.0, 0.05), Vector3(0.0, 0.0, 0.05), Vector3(0.09, -0.10, 0.04)]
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
var melee := Melee.new()
var _glass: Scope               # what the sniper rifle's scope shows
var _extras := Extras.new()
var _smoke := GunSmoke.new()
var _ears := Ears.new()
var _hot := 0.0                 # the barrel of the machine gun
var _glow: StandardMaterial3D
var _view := Vector2.ZERO
var _ahead := Vector2.ZERO
var _drum := 0.0                # how far the revolver has turned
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


static func _make_tube(which: int) -> Node3D:
	var tube: Node3D = load("res://weapon/silencer.glb").instantiate()
	tube.name = "Silencer"
	tube.position = TUBES[which][0]
	tube.scale = Vector3(1, TUBES[which][1], TUBES[which][1])
	tube.visible = false
	return tube


static func _make(which: int) -> Node3D:
	return _sharpened(_make_pistol() if which == PISTOL else load("res://weapon/%s.glb" % FILES[which]).instantiate())


## The models hold pictures of 1024 pixels. Sharper ones with grain, scratches and worn edges lie in weapon/fine
## (tools/make_guns.py), by the name of the material.
static func _sharpened(gun: Node3D) -> Node3D:
	for m: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s) as BaseMaterial3D
			if mat == null or mat.has_meta("fine"):
				continue
			mat.set_meta("fine", true)
			var file := "res://weapon/fine/%s_" % mat.resource_name
			if not ResourceLoader.exists(file + "0.jpg"):
				continue
			mat.albedo_texture = load(file + "0.jpg")
			var orm: Texture2D = load(file + "orm.jpg")
			mat.roughness_texture = orm
			mat.metallic_texture = orm
			if mat.ao_texture:
				mat.ao_texture = orm
			mat.normal_texture = load(file + "n.jpg")
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return gun


## A weapon to put in somebody else's hands.
static func model_of(which: int) -> Node3D:
	var gun := Node3D.new()
	var model := _make(which)
	gun.add_child(model)
	if which == RPG:
		model.scale = Vector3.ONE * RPG_SCALE
	if which in TUBES:
		gun.add_child(_make_tube(which))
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
		var arms: Node3D = load("res://weapon/arms_long.glb" if i in LONG else "res://weapon/arms.glb").instantiate()
		rig.add_child(arms)
		var left: Node3D = arms.find_child("ArmL", true, false)
		_left.append(left)
		_right.append(arms.find_child("ArmR", true, false))
		if LEFT_AT.has(i):
			left.position = LEFT_AT[i]
		if i in [RPG, KNIFE, GRENADE]:            # the other hand is on the rear grip, behind your face, or down
			left.visible = false
		var place := long if i in LONG else short
		var barrel := _vector(place.barrel).normalized() * (-1.0 if i == RPG else 1.0)
		var up := _vector(place.up).normalized()
		var gun := _make(i)
		rig.add_child(gun)
		gun.basis = Basis(barrel, up, barrel.cross(up)).scaled(Vector3.ONE * (RPG_SCALE if i == RPG else 1.0))
		if i in BLADES and i != SAW or i == GRENADE:
			gun.basis = Melee.in_the_fist(i)
		gun.position = _vector(place.grip) - gun.basis * GRIPS[i]
		_guns.append(gun)
		_hand.append(_vector(place.grip))
		_muzzles.append(gun.transform * MUZZLES[i])
		if i == RPG:
			_sights.append(Vector3(-0.075, 0.04, 0.03))
		elif i == FLAMER:
			_sights.append(Vector3(-0.03, 0.0, 0.02))
		elif i in BLADES or i == GRENADE:
			_sights.append(_hip[i])
		else:
			_sights.append(_eye_at(i, SIGHTS[i]))
	for which: int in TUBES:
		_tube_nodes[which] = _make_tube(which)
		_guns[which].add_child(_tube_nodes[which])
	_parts.silencer = [_tube_nodes[PISTOL], SILENCER_AT]
	restock()
	ammo = range(COUNT).map(magazine)
	add_child(_smoke)
	add_child(_ears)
	for pair: Array in [["slide", PISTOL, "service_pistol_slide_a"], ["pump", SHOTGUN, "pump"], ["breech", SHOTGUN, "bolt"], ["bolt", RIFLE, "bolt"], ["magazine", RIFLE, "magazine"],
			["smg_magazine", SMG, "magazine"], ["sniper_bolt", SNIPER, "bolt"], ["sniper_magazine", SNIPER, "magazine"], ["drum", REVOLVER, "drum"], ["hammer", REVOLVER, "hammer"], ["blade", KNIFE, "blade"]]:
		var node: Node3D = _guns[pair[1]].find_child(pair[2], true, false)
		_parts[pair[0]] = [node, node.position]
	for node: Node3D in _guns[RPG].find_children("Ojiva_high*", "Node3D", true, false):
		if node.name == "Ojiva_high":
			_warhead.append(node)

	var nothing := StandardMaterial3D.new()          # the stock of the submachine gun would fill half the view
	nothing.albedo_color = Color(0, 0, 0, 0)
	nothing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	for m: MeshInstance3D in _guns[SMG].find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			if "Buttstock" in m.mesh.surface_get_material(s).resource_name:
				m.set_surface_override_material(s, nothing)
	add_child(_extras)
	_extras.setup(self)
	for rig in _rigs:
		for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.layers = 4                        # too close for my own torch
			for s in m.mesh.get_surface_count():
				var mat := m.get_active_material(s) as BaseMaterial3D
				if mat:
					if mat.resource_name.ends_with("m009_body"):      # folds and knuckles
						mat.normal_enabled = true
						mat.normal_texture = preload("res://weapon/sleeve_n.png")
					mat.use_z_clip_scale = true         # never pokes into walls
					mat.z_clip_scale = 0.25

	add_child(_wires)
	melee.setup(self)
	_glass = Scope.new()
	_guns[SNIPER].add_child(_glass)
	_glass.setup(self)
	_glow = StandardMaterial3D.new()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow.use_z_clip_scale = true
	_glow.z_clip_scale = 0.25
	_glow.albedo_color = Color.BLACK
	var hot := MeshInstance3D.new()
	var tube_ := CylinderMesh.new()
	tube_.top_radius = 0.0128
	tube_.bottom_radius = 0.0128
	tube_.height = 0.15
	tube_.cap_top = false
	tube_.cap_bottom = false
	hot.mesh = tube_
	hot.material_override = _glow
	hot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hot.layers = 4
	hot.basis = Basis(Vector3.BACK, PI / 2)
	hot.position = Vector3(0.41, 0.085, 0)
	_guns[MG].add_child(hot)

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

	for sound: String in ["shot", "reload", "shotgun", "rifle", "silenced", "pump", "shell_in", "shell_drop", "casing", "rifle_reload", "screw", "taser", "rocket", "flames", "smg", "revolver", "sniper", "mg", "bolt", "smg_reload", "mg_reload", "revolver_reload", "cock", "flick", "whoosh", "saw", "saw_idle", "saw_start", "pin"]:
		var out := AudioStreamPlayer.new()
		out.stream = load("res://%s/%s.wav" % ["sounds" if sound in ["taser", "rocket", "flames"] else "weapon", sound])
		out.volume_db = {"shot": 4.0, "rocket": 4.0, "shotgun": 6.0, "rifle": 3.0, "silenced": -4.0, "shell_drop": -10.0, "casing": -14.0, "flames": -2.0, "smg": 1.0, "revolver": 6.0, "sniper": 7.0, "mg": 4.0, "whoosh": -8.0, "flick": -6.0, "saw_idle": -12.0, "saw": -3.0, "saw_start": -4.0, "pin": -8.0, "cock": -10.0, "bolt": -3.0}.get(sound, 0.0)
		if sound in ["shot", "shotgun", "rifle", "silenced", "rocket", "smg", "revolver", "sniper", "mg"]:
			out.bus = &"Guns"
		out.max_polyphony = 3 if sound in ["rifle", "smg", "mg"] else 2      # the newest shot cuts off the oldest tail
		add_child(out)
		_sounds[sound] = out


## How far it moves for the eye to be right behind this sight.
func _eye_at(which: int, on_gun: Vector3) -> Vector3:
	var sight: Vector3 = _guns[which].transform * on_gun
	return Vector3(0, 0, sight.z - 0.14 if not which in LONG else minf(sight.z + float(EYE_TO_SIGHT[which]), -0.17)) - sight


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
		melee.taken(current)
		return
	_next = which
	reloading = 0.0
	_screwing = 0.0
	for sound: String in ["rifle_reload", "smg_reload", "mg_reload", "revolver_reload"]:
		_sounds[sound].stop()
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


func magazine(which: int) -> int:
	return BIGGER.get(which, MAGAZINE[which]) if Settings.big_magazines else MAGAZINE[which]


## Full pockets again.
func restock() -> void:
	spare = range(COUNT).map(func(i: int) -> int: return magazine(i) * (8 if i not in [RPG, GRENADE, FLAMER] else 4))


func reload() -> void:
	if away or current in BLADES or not Settings.endless and spare[current] <= 0:
		return
	if reloading <= 0 and _switch <= 0 and _screwing <= 0 and ammo[current] < magazine(current):
		reloading = RELOAD_TIME[current]
		if current != GRENADE:
			_sounds[{SHOTGUN: "shell_in", RIFLE: "rifle_reload", SMG: "smg_reload", SNIPER: "rifle_reload", MG: "mg_reload", REVOLVER: "revolver_reload"}.get(current, "reload")].play()
		_drop_wires()


## Screw the silencer on, or off.
func silencer() -> void:
	if away or not current in TUBES or _switch > 0 or reloading > 0 or _screwing > 0:
		return
	_screwing = 1.25
	_sounds.screw.play()


func shoot() -> void:
	if player.dragging or player.busy:
		return
	if away:
		trigger = false
		melee.punch()
		return
	if _gone > 0.12:
		_at_once = true
		return
	if current == SHOTGUN and reloading > 0 and ammo[SHOTGUN] > 0:      # enough shells for now
		reloading = 0.0
	if _wait > 0 or reloading > 0 or _switch > 0 or _screwing > 0 or not allowed(current) or player.dragging:
		return
	if current in BLADES or current == GRENADE and ammo[GRENADE] > 0:
		_wait = FIRE_INTERVAL[current]
		melee.strike(current)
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
	match current:
		PISTOL, RIFLE, SMG, REVOLVER, SNIPER, MG:
			var kind: Dictionary = BULLET[current]
			var spread := lerpf(kind.spread[0], kind.spread[1], _aim) + _heat * lerpf(0.016, 0.007, _aim)
			_heat = minf(_heat + float(kind.burst), 1.0)
			if current == SNIPER and _aim > 0.9:
				ahead = _glass.ahead()
			var way := _barrel(from, ahead)
			_shoot_bullet(way[0], _off(way[1], spread))
		SHOTGUN:
			var way := _barrel(from, ahead)
			_shoot_pellets(way[0], way[1])
		TASER:
			var way := _barrel(from, ahead)
			_shoot_taser(way[0], way[1])
		RPG: _shoot_rocket(from, ahead)
		FLAMER:
			var way := _barrel(from, ahead)
			_shoot_flames(way[0], way[1])
			_told -= FIRE_INTERVAL[FLAMER]
			if _told > 0.0:
				return
			_told = 0.6             # the roar, not every drop
	fired.emit(from, loudness())


## A shot leaves the barrel, not the eye, and goes to what the eye aims at: [from, direction].
func _barrel(eye: Vector3, ahead: Vector3) -> Array[Vector3]:
	var mouth: Vector3 = _rigs[current].global_transform * (_muzzles[current] + Vector3(0, 0, -0.17 if silenced else 0.0))
	if _wall(eye, (mouth - eye).normalized(), eye.distance_to(mouth)):        # the barrel sticks into something
		return [eye, ahead]
	var wall := _wall(eye, ahead, RANGE)
	var reach: float = eye.distance_to(wall.position) if wall else RANGE
	var hurt := _exactly_along(eye, ahead, reach, 0.0)
	if hurt:
		reach = minf(reach, hurt[0][1][0].distance)
	var target := eye + ahead * reach
	if (target - mouth).dot(ahead) < 0.25:                # right in front of the gun
		return [eye, ahead]
	return [mouth, (target - mouth).normalized()]


## How far away people hear what is in your hands.
func loudness() -> float:
	return (SILENCED if current != SNIPER else 28.0) if silenced else LOUDNESS[current]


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
	var kind: Dictionary = BULLET[current]
	var quiet := silenced
	if not quiet:
		_bang(kind.flash)
		_ears.shot(LOUDNESS[current])
	_smoke.shot(current)
	var bang: AudioStreamPlayer = _sounds.silenced if quiet else _sounds[kind.sound]
	bang.pitch_scale = randf_range(0.95, 1.05)
	bang.play()
	if not quiet:
		_ears.tail(bang.stream, LOUDNESS[current], from)
	if current == MG:
		_hot = minf(_hot + 0.022, 1.0)
	if not current in [REVOLVER, SNIPER]:
		_throw_case()
	var wall := _wall(from, dir, RANGE)
	var reach: float = from.distance_to(wall.position) if wall else RANGE
	var hurt := _people_along(from, dir, reach)
	_birds(from, from + dir * reach)
	var stain := 0.0
	_bore(from, dir, wall, kind)
	_meets(hurt, dir, kind, 0.0)
	if wall:
		_impact(wall.position, wall.normal, true, wall.collider)
		if hurt and reach - hurt[-1][1][-1].last < 6.0:
			stain = randf_range(0.3, 0.6)
			Blood.here.mist(wall.position, wall.normal, dir, stain * 0.5, 0.6)
	_tell(from, from + dir * reach, wall.normal if wall else Vector3.ZERO, stain)
	var jump := lerpf(kind.jump[0], kind.jump[1], _aim)             # climbs, and wanders off to the side
	player.recoil(jump * (0.8 if quiet else 1.0), float(kind.stay) * lerpf(1.0, 0.73, _aim) * (1.0 - _heat * 0.35))
	if current in [REVOLVER, SNIPER, MG]:
		player.shake(0.010 if current != MG else 0.005)


## A bullet goes right through people, and on to whatever is behind.
func _meets(hurt: Array, dir: Vector3, kind: Dictionary, weaker: float) -> void:
	for pair: Array in hurt:
		for hit: Dictionary in pair[1]:
			hit.power = maxf(0.4, float(kind.power) * (1.0 - weaker))
			if hit.group > 0 and kind.tears > 0.0:
				hit.tears = minf(1.0, float(kind.tears) * (1.0 - weaker) * (1.8 if hit.distance < 9.0 else 1.0))
			if hit.group == 0:          # a bullet makes holes; only the strong ones sometimes break more
				hit.burst = 0 if hit.power < 1.4 else [1, 2, 3].pick_random() if current == SNIPER else [0, 0, 1, 2].pick_random() if current == REVOLVER else [0, 0, 0, 1, 2].pick_random()
			pair[0].shot(hit, dir)


## Thin walls do not stop it: out at the other side, weaker, and on.
func _bore(from: Vector3, dir: Vector3, wall: Dictionary, kind: Dictionary) -> void:
	var left: float = THROUGH[current]
	var gone := 0.0
	var full := left
	for i in 3:
		if wall.is_empty() or left < 0.02:
			return
		gone += from.distance_to(wall.position)
		if gone > RANGE * 0.6:
			return
		var back := _wall(wall.position + dir * left, -dir, left - 0.003)
		if back.is_empty() or (back.normal as Vector3).dot(dir) < 0.05:
			return                  # too thick
		var out: Vector3 = back.position
		left -= out.distance_to(wall.position) + 0.02
		_impact(out, back.normal, false)
		from = out + dir * 0.01
		wall = _wall(from, dir, RANGE)
		var reach: float = from.distance_to(wall.position) if wall else RANGE
		_meets(_people_along(from, dir, reach), dir, kind, clampf(1.0 - left / full, 0.25, 0.7))
		_birds(from, from + dir * reach)
		if wall:
			_impact(wall.position, wall.normal, false, wall.collider)


## Nine pellets that fly apart. They stay in the first person they meet.
func _shoot_pellets(from: Vector3, dir: Vector3) -> void:
	_bang(2.0)
	_smoke.shot(SHOTGUN)
	_ears.shot(LOUDNESS[SHOTGUN])
	_sounds.shotgun.pitch_scale = randf_range(0.95, 1.05)
	_sounds.shotgun.play()
	_ears.tail(_sounds.shotgun.stream, LOUDNESS[SHOTGUN], from)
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
			_impact(wall.position, wall.normal, loud, wall.collider)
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
	if Casings.here == null:
		return
	var big := current == SHOTGUN
	var long := 0.062 if big else 0.032 if current in [RIFLE, MG, SNIPER] else 0.018
	var port: Vector3 = {PISTOL: Vector3(0.03, 0.075, 0), RIFLE: Vector3(-0.02, 0.06, 0.01), SHOTGUN: Vector3(-0.28, -0.01, -0.13), SMG: Vector3(0.08, 0.07, 0.02), MG: Vector3(-0.05, 0.05, 0.03), SNIPER: Vector3(-0.12, 0.09, 0.02)}.get(current, Vector3(0.03, 0.075, 0))
	var at: Vector3 = global_transform * (_hip[current] + _guns[current].transform * port)
	Casings.here.throw(at, (global_basis * Vector3(1, 0.25, 0.15)).normalized(), big, long)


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
## What a bullet hit is made of, for how it sounds: "metal" (cars), "wood" (things that move: furniture, crates) or "stone".
static func stuff_of(what: Object) -> String:
	var n := what as Node
	for i in 5:
		if n == null:
			break
		if n is Car:
			return "metal"
		n = n.get_parent()
	if what is RigidBody3D:
		return "wood"
	return "stone"


func _impact(at: Vector3, normal: Vector3, loud := true, what: Object = null) -> void:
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
	var stuff := stuff_of(what)
	if stuff == "metal":                        # sparks: small, hot and fast, falling
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.72, 0.3)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.55, 0.15)
		mat.emission_energy_multiplier = 6.0
		puff.radius = 0.0025
		puff.height = 0.005
		dust.amount = 16
		dust.lifetime = 0.32
		dust.spread = 55.0
		dust.initial_velocity_min = 2.5
		dust.initial_velocity_max = 6.0
		dust.gravity = Vector3(0, -9.8, 0)
		dust.scale_amount_curve = Curve.new()
		dust.scale_amount_curve.add_point(Vector2(0, 1))
		dust.scale_amount_curve.add_point(Vector2(1, 0))
	elif stuff == "wood":                       # splinters
		var sliver := BoxMesh.new()
		sliver.size = Vector3(0.004, 0.004, 0.035)
		mat.albedo_color = Color(0.55, 0.40, 0.24)
		sliver.material = mat
		dust.mesh = sliver
		dust.amount = 12
		dust.lifetime = 0.9
		dust.gravity = Vector3(0, -9.8, 0)
		dust.initial_velocity_max = 3.0
		dust.angle_max = 360.0
		dust.particle_flag_rotate_y = true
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
	if stuff == "metal":
		hole.set_shader_parameter("stone", Vector3(0.34, 0.34, 0.36))       # bright scraped metal round it
	match stuff:
		"metal":
			out.stream = load("res://sounds/impact/impactMetal_%s_%03d.wav" % ["heavy" if randf() < 0.5 else "medium", randi_range(0, 4)])
			out.volume_db = 6.0
			out.pitch_scale = randf_range(0.9, 1.1)
		"wood":
			out.stream = load("res://sounds/impact/impact%s_%03d.wav" % ["Wood_heavy" if randf() < 0.5 else "Plank_medium", randi_range(0, 4)])
			out.volume_db = 4.0
			out.pitch_scale = randf_range(0.9, 1.1)
		_:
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
		elif current in FULL_AUTO:
			shoot()
	if _since > 0.15:
		_heat = move_toward(_heat, 0.0, delta * 1.6)
	if reloading > 0:
		reloading -= delta
		if reloading < RELOAD_TIME[current] * 0.45:
			_warhead[0].visible = true
		if reloading <= 0:
			var more := 1 if current == SHOTGUN else magazine(current) - int(ammo[current])
			if not Settings.endless:
				more = mini(more, spare[current])
				spare[current] -= more
			ammo[current] += more
			if current == SHOTGUN:
				reload()            # the next shell, until it is full
	if _screwing > 0:
		var before := _screwing
		_screwing -= delta
		if before > 0.8 and _screwing <= 0.8 and not silenced:
			_tube_nodes[current].visible = true
		if _screwing <= 0:
			silenced = not silenced
			_tube_nodes[current].visible = silenced
	elif current in TUBES:
		_tube_nodes[current].visible = silenced
	if _switch > 0:
		_switch -= delta
		if _switch < SWITCH_TIME / 2 and current != _next:
			_rigs[current].visible = false
			current = _next
			_rigs[current].visible = true
			melee.taken(current)
			_aim = 0.0
			_kick = 0.0
	elif ammo[current] == 0 and current != PISTOL and _wait < (-0.6 if current != GRENADE else 0.3) and reloading <= 0 and _wire_time <= 0:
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
	var behind := _eye_at(current, _extras.sight(current)) if _extras.dots.get(current, false) else _sights[current]
	position = (behind - _hip[current]) * eased + sway + Vector3(0, 0.012, 0.045) * kick
	rotation = Vector3(0.10 * kick, 0, 0)
	# the gun is ahead of the eyes: it turns first, and the view comes after it
	var view := Vector2(player._yaw, player._pitch)
	var turned := Vector2(wrapf(view.x - _view.x, -PI, PI), view.y - _view.y)
	_view = view
	_ahead = (_ahead + turned * (0.55 - 0.40 * eased)).limit_length(0.085 - 0.065 * eased)
	_ahead = _ahead.lerp(Vector2.ZERO, 1.0 - exp(-7.5 * delta))
	rotation += Vector3(_ahead.y, _ahead.x, -_ahead.x * 0.6)
	position += Vector3(-_ahead.x, _ahead.y, 0) * 0.12
	var dip := 0.0
	if reloading > 0 and current not in [SHOTGUN, RIFLE, SMG, SNIPER]:           # dip out of view and come back
		dip = sin(clampf(reloading / RELOAD_TIME[current], 0, 1) * PI)
	if _screwing > 0 and current != PISTOL:
		dip = 0.75 * sin(clampf(_screwing / 1.25, 0, 1) * PI)
	if _switch > 0:
		dip = maxf(dip, 1.0 - absf(_switch / SWITCH_TIME * 2.0 - 1.0))
	dip = maxf(dip, maxf(player._down, smoothstep(0.0, 1.0, _gone)))          # both hands on somebody, or put away
	position += Vector3(0.02, -0.28, 0.05) * dip * (1.5 if current in LONG or current == RPG else 1.0)
	rotation.x -= 0.7 * dip
	if current in LONG and current != SAW:           # the elbow goes down, out of the line of sight
		var lower := Basis(Vector3.RIGHT, 0.42 * eased) if current == SHOTGUN else Basis(Vector3.RIGHT, 0.2 * eased)
		_right[current].transform = Transform3D(lower, _hand[current] - lower * _hand[current])
	match current:
		PISTOL: _work_pistol()
		SHOTGUN: _work_shotgun()
		RIFLE, SMG: _work_rifle()
		SNIPER: _work_sniper()
		REVOLVER: _work_revolver()
		KNIFE, GRENADE, BAT, SPIKED, AXE, SAW: pass
	if current in [PISTOL, TASER, REVOLVER]:         # aimed: both elbows low, or the sleeves cover half the view
		var low := Basis(Vector3.RIGHT, 0.30 * eased)
		_right[current].transform = Transform3D(low, _hand[current] - low * _hand[current])
		if current == TASER:
			_left[TASER].position = LEFT_AT[TASER]
		_left[current].basis = low
		_left[current].position += Melee.HANDS[1] - low * Melee.HANDS[1]
	melee.process(delta)
	_glass.show_through(_aim if current == SNIPER and not away else 0.0, delta)
	_hot = maxf(0.0, _hot - delta * 0.07)
	_smoke.run(delta, _rigs[current].transform * _muzzles[current] + Vector3(0, 0, -0.17 if silenced else 0.0))
	_ears.run(delta, player.camera)
	_extras.run()
	if player.is_down():
		restock()
	_glow.albedo_color = Color(1.0, 0.16, 0.02) * smoothstep(0.45, 1.0, _hot)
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
	var rest: Vector3 = LEFT_AT[current]
	var drop := Vector3.ZERO
	if reloading > 0:
		var r: float = 1.0 - reloading / float(RELOAD_TIME[current])
		var turned := smoothstep(0.0, 0.15, r) - smoothstep(0.85, 1.0, r)
		rotation += Vector3(0.16, 0.12, -0.38) * turned
		position += Vector3(-0.03, 0.0, 0.03) * turned
		var at := Vector3(0.01, -0.10, 0.13)        # from the hand guard to the magazine
		var away := Vector3(-0.08, -0.42, 0.16)
		left = _along(r, [[0.0, Vector3.ZERO], [0.15, at], [0.22, at], [0.36, at + away], [0.46, at + away], [0.62, at], [0.70, at], [0.85, Vector3.ZERO]])
		if r > 0.22 and r < 0.62:
			drop = left - at
		bolt = 0.08 * sin(clampf((r - 0.78) / 0.14, 0.0, 1.0) * PI)
	_left[current].position = left + rest
	if current == RIFLE:
		_shift("bolt", Vector3(-bolt, 0, 0))
	_shift("magazine" if current == RIFLE else "smg_magazine" if current == SMG else "sniper_magazine", _guns[current].basis.inverse() * drop)


## After every shot the bolt turns up, comes back, throws the case out and goes home.
func _work_sniper() -> void:
	_work_rifle()
	var t := clampf((_since - 0.45) / 0.85, 0.0, 1.0)
	if not _pumped_bolt and _since > 0.45:
		_pumped_bolt = true
		_sounds.bolt.play()
		get_tree().create_timer(0.3).timeout.connect(func() -> void:
			if current == SNIPER:
				_throw_case())
	if _since < 0.3 and _kick > 0.0:
		_pumped_bolt = false
	var up := smoothstep(0.0, 0.2, t) - smoothstep(0.8, 1.0, t)
	var back := smoothstep(0.2, 0.45, t) - smoothstep(0.55, 0.8, t)
	var bolt: Array = _parts.sniper_bolt
	var axis := Vector3(0, 0.083, 0)
	var turn := Basis(Vector3.RIGHT, -0.9 * up)
	bolt[0].transform = Transform3D(turn, bolt[1] + axis - turn * axis - Vector3(0.075 * back, 0, 0))
	rotation += Vector3(0.04, 0.03, -0.16) * up
	position += Vector3(-0.01, -0.015, 0.0) * up


var _pumped_bolt := true


## The drum turns on with every shot and the hammer falls.
func _work_revolver() -> void:
	var want := float(magazine(REVOLVER) - ammo[REVOLVER]) * TAU / 6.0
	if want < _drum:
		_drum = want
	_drum = move_toward(_drum, want, 0.09)
	var axis := Vector3(0, 0.0015, 0)
	var turn := Basis(Vector3.RIGHT, _drum)
	_parts.drum[0].transform = Transform3D(turn, axis - turn * axis)
	var cocked := 0.55 * clampf((_since - 0.16) / 0.2, 0.0, 1.0) if ammo[REVOLVER] > 0 and reloading <= 0.0 else 0.0
	var pin := Vector3(-0.034, 0.0, 0)
	var fall := Basis(Vector3.BACK, cocked)
	_parts.hammer[0].transform = Transform3D(fall, pin - fall * pin)
	_left[REVOLVER].position = LEFT_AT[REVOLVER]
