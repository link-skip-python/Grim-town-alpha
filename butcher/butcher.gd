class_name Butcher
extends Node
## The Grimtown Butcher: you look like anybody else in town. A syringe from behind, your lockup by the harbour
## wrapped in plastic, heavy bin bags, and a boat out into the bay where nobody looks. Only when playing alone.
## The harbour is built by Butcher.build() into the town; the rest happens here, in the game.

static var on := false             # chosen in the menu

const SURFACE := -0.9              # of the water
const SWIM := SURFACE - 1.35       # where the feet are when swimming
const QUAY := Rect2(-42, -99, 39, 19)
const BAY := Rect2(-130, -230, 135, 131)
const LOCKUP := Rect2(-42, -92, 8, 10)
const TABLE := Vector3(-38.6, Town.CURB + 0.86, -87.0)
const DOOR := Vector3(-33.6, Town.CURB, -87.5)
const FAR_OUT := -128.0            # past this the bay is deep enough: bags sink and stay down
const WAKES := 240.0               # seconds until the syringe wears off
const SYRINGE_REACH := 1.5

static var _boat_node: Node3D

var game: Node3D
var dumped := 0
var finished := 0                  # people killed on the table
var _player: Player
var _syringe: Node3D
var _syringe_out := false
var _jab := 0.0
var _asleep := {}                  # npc -> seconds left
var _on_table: Npc
var _bags: Array[RigidBody3D] = []
var _carried: RigidBody3D
var _in_boat: Array[Node3D] = []
var _aboard := false
var _speed := 0.0
var _boat_yaw := PI
var _bob := 0.0
var _suspect := {}                 # npc -> how sure they are that something is wrong (1: they act)
var _told := {}                    # npc -> they called already
var _goal: Label
var _prompt: Label
var _eye: Label
var _motor: AudioStreamPlayer3D
var _splash: AudioStream
var _drop_tell := 0.0


# -- the harbour, built into the town -------------------------------------------------------------------

## Height of the ground for Town.height_at: NAN where the harbour is not.
static func height(p: Vector3) -> float:
	if QUAY.has_point(Vector2(p.x, p.z)):
		return Town.CURB
	if BAY.has_point(Vector2(p.x, p.z)):
		return SWIM
	return NAN


static func build(town: Town) -> void:
	var concrete := town._bare(Vector3(0.36, 0.35, 0.33), 0.9)
	var dark := town._bare(Vector3(0.20, 0.19, 0.18), 0.95)
	var steel := town._plain(Color(0.55, 0.57, 0.58), 0.35)
	steel.metallic = 0.85
	# the quay, a thick block of concrete standing in the water
	var c := QUAY.get_center()
	town._box(Vector3(c.x, Town.CURB - 2.0, c.y), Vector3(QUAY.size.x, 4.0, QUAY.size.y), concrete)
	town._bullet_stop(Vector3(c.x, Town.CURB - 2.0, c.y), Vector3(QUAY.size.x, 4.0, QUAY.size.y))
	town._box(Vector3(c.x, Town.CURB + 0.06, QUAY.position.y + 0.25), Vector3(QUAY.size.x, 0.12, 0.5), dark)     # the worn edge
	for i in 7:
		var at := Vector3(-38.0 + i * 5.6, Town.CURB, -98.4)
		var post := town._box(at + Vector3(0, 0.3, 0), Vector3(0.28, 0.6, 0.28), dark)
		post.rotation.y = 0.4
		town._solid(at + Vector3(0, 0.3, 0), Vector3(0.28, 0.6, 0.28))
	# walls: the town ends here
	_wall(town, Vector3(-17.0, 0, -80.0), Vector3(50.0, 3.2, 0.3), concrete)
	_wall(town, Vector3(-42.0, 0, -86.0), Vector3(0.3, 3.2, 12.0), concrete)
	# the bay, with the far shore across it
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 700)
	water.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://butcher/water.gdshader")
	for which: String in ["waves_a", "waves_b"]:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.012 if which == "waves_a" else 0.02
		noise.seed = 7 if which == "waves_a" else 19
		var tex := NoiseTexture2D.new()
		tex.width = 512
		tex.height = 512
		tex.seamless = true
		tex.as_normal_map = true
		tex.bump_strength = 6.0
		tex.noise = noise
		mat.set_shader_parameter(which, tex)
	water.material_override = mat
	water.position = Vector3(-60, SURFACE, -99 - 350)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	town.add_child(water)
	town._box(Vector3(-60, 2.0, -560), Vector3(900, 7.0, 40), dark)
	for i in 14:
		var glow := OmniLight3D.new()
		glow.position = Vector3(-300 + i * 45 + randf() * 20, 6.5, -538)
		glow.light_color = Color(1.0, 0.75, 0.45)
		glow.light_energy = 2.0
		glow.omni_range = 14.0
		town.add_child(glow)
	for side: Array in [[Vector3(BAY.position.x, 0, BAY.get_center().y), Vector3(0.5, 6, BAY.size.y)],
			[Vector3(BAY.end.x, 0, BAY.get_center().y), Vector3(0.5, 6, BAY.size.y)],
			[Vector3(BAY.get_center().x, 0, BAY.position.y), Vector3(BAY.size.x, 6, 0.5)]]:
		town._solid(side[0], side[1])
	_lockup(town, concrete, dark, steel)
	town._lamp(Vector3(-28.0, Town.CURB, -81.0))
	town._lamp(Vector3(-10.0, Town.CURB, -81.0))
	_boat_node = _boat(town)


static func _wall(town: Town, at: Vector3, size: Vector3, mat: Material) -> void:
	town._box(at + Vector3(0, size.y / 2, 0), size, mat)
	town._solid(at + Vector3(0, size.y / 2, 0), size)


## A rented lockup with the inside wrapped in plastic sheets, a steel table under a bare lamp.
static func _lockup(town: Town, concrete: Material, dark: Material, steel: Material) -> void:
	var plastic := StandardMaterial3D.new()
	plastic.albedo_color = Color(0.86, 0.90, 0.92, 0.42)
	plastic.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	plastic.roughness = 0.12
	plastic.metallic_specular = 0.9
	plastic.cull_mode = BaseMaterial3D.CULL_DISABLED
	var x0 := LOCKUP.position.x
	var x1 := LOCKUP.end.x
	var z0 := LOCKUP.position.y
	var z1 := LOCKUP.end.y
	var h := 3.0
	var y := Town.CURB
	_wall(town, Vector3((x0 + x1) / 2, y, z0), Vector3(x1 - x0, h, 0.25), dark)
	_wall(town, Vector3((x0 + x1) / 2, y, z1), Vector3(x1 - x0, h, 0.25), dark)
	_wall(town, Vector3(x0 + 0.2, y, (z0 + z1) / 2), Vector3(0.25, h, z1 - z0), dark)
	# the front, with a door
	_wall(town, Vector3(x1, y, (z0 + DOOR.z - 0.75) / 2), Vector3(0.25, h, DOOR.z - 0.75 - z0), dark)
	_wall(town, Vector3(x1, y, (DOOR.z + 0.75 + z1) / 2), Vector3(0.25, h, z1 - DOOR.z - 0.75), dark)
	town._box(Vector3(x1, y + h - 0.35, DOOR.z), Vector3(0.25, 0.7, 1.5), dark)
	town._box(Vector3((x0 + x1) / 2, y + h + 0.1, (z0 + z1) / 2), Vector3(x1 - x0 + 0.4, 0.2, z1 - z0 + 0.4), dark)
	town._solid(Vector3((x0 + x1) / 2, y + h + 0.1, (z0 + z1) / 2), Vector3(x1 - x0 + 0.4, 0.2, z1 - z0 + 0.4))
	var sign_ := Label3D.new()
	sign_.text = "UNIT 7"
	sign_.font_size = 64
	sign_.modulate = Color(0.75, 0.72, 0.65)
	sign_.position = Vector3(x1 + 0.14, y + h - 0.2, DOOR.z)
	sign_.rotation.y = PI / 2
	town.add_child(sign_)
	# plastic everywhere inside: floor, walls and ceiling
	var inner := Rect2(x0 + 0.4, z0 + 0.16, x1 - x0 - 0.56, z1 - z0 - 0.32)
	var m := Vector3(inner.get_center().x, y, inner.get_center().y)
	town._box(m + Vector3(0, 0.006, 0), Vector3(inner.size.x, 0.004, inner.size.y), plastic)
	town._box(m + Vector3(0, h - 0.02, 0), Vector3(inner.size.x, 0.004, inner.size.y), plastic)
	for side: Array in [[Vector3(0, h / 2, -inner.size.y / 2), Vector3(inner.size.x, h, 0.004)], [Vector3(0, h / 2, inner.size.y / 2), Vector3(inner.size.x, h, 0.004)],
			[Vector3(-inner.size.x / 2, h / 2, 0), Vector3(0.004, h, inner.size.y)]]:
		var sheet := town._box(m + side[0], side[1], plastic)
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the table
	var top := TABLE - Vector3(0, 0.03, 0)
	town._box(top, Vector3(2.0, 0.05, 0.85), steel)
	for dx: float in [-0.92, 0.92]:
		for dz: float in [-0.36, 0.36]:
			town._box(Vector3(top.x + dx, y + 0.42, top.z + dz), Vector3(0.05, 0.84, 0.05), steel)
	town._solid(Vector3(top.x, (y + top.y) / 2, top.z), Vector3(2.0, top.y - y, 0.85))
	town._prop("hanging_industrial_lamp", Vector3(TABLE.x, y + h - 0.05, TABLE.z))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(TABLE.x, y + 2.25, TABLE.z)
	lamp.light_color = Color(1.0, 0.93, 0.82)
	lamp.light_energy = 1.8
	lamp.omni_range = 7.5
	lamp.shadow_enabled = true
	town.add_child(lamp)
	town._prop("steel_frame_shelves_01", Vector3(x0 + 0.8, y, z0 + 2.2), PI / 2)
	town._prop("metal_tool_chest", Vector3(x0 + 2.4, y, z1 - 0.6), PI)
	town._prop("bleach_bottle", Vector3(x0 + 0.75, y + 0.02, z1 - 0.5))
	town._prop("bleach_bottle", Vector3(x0 + 0.95, y + 0.02, z1 - 0.45), 1.0)
	town._prop("handsaw_wood", Vector3(TABLE.x + 0.6, TABLE.y, TABLE.z + 0.3), 0.3)
	town._prop("machete", Vector3(TABLE.x + 0.75, TABLE.y, TABLE.z - 0.28), -0.2)
	var roll := town._box(Vector3(x0 + 0.8, y + 1.18, z0 + 2.0), Vector3(0.3, 0.3, 0.3), dark)
	roll.mesh = CylinderMesh.new()
	(roll.mesh as CylinderMesh).top_radius = 0.09
	(roll.mesh as CylinderMesh).bottom_radius = 0.09
	(roll.mesh as CylinderMesh).height = 0.32
	roll.scale = Vector3.ONE
	roll.rotation.x = PI / 2


## A small open boat with an outboard motor, tied up at the quay.
static func _boat(town: Town) -> Node3D:
	var boat := Node3D.new()
	boat.position = Vector3(-20.0, SURFACE, -101.4)
	boat.rotation.y = PI / 2
	town.add_child(boat)
	var hull := town._plain(Color(0.10, 0.16, 0.22), 0.6)
	var inside := town._plain(Color(0.55, 0.55, 0.52), 0.8)
	var wood := town._plain(Color(0.36, 0.26, 0.17), 0.85)
	var black := town._plain(Color(0.05, 0.05, 0.05), 0.5)
	town._box(Vector3(0, -0.05, 0), Vector3(1.7, 0.5, 4.2), hull, boat)          # bottom and sides
	town._box(Vector3(0, 0.21, 0), Vector3(1.5, 0.03, 3.9), inside, boat)
	for s: float in [-1.0, 1.0]:
		town._box(Vector3(s * 0.82, 0.38, 0), Vector3(0.06, 0.36, 4.2), hull, boat)
	town._box(Vector3(0, 0.38, -2.1), Vector3(1.7, 0.36, 0.06), hull, boat)
	var bow := town._box(Vector3(0, 0.15, 2.4), Vector3(1.2, 0.6, 1.2), hull, boat)
	bow.rotation.y = PI / 4
	bow.scale = Vector3(1.0, 1.0, 0.7)
	town._box(Vector3(0, 0.42, -1.3), Vector3(1.5, 0.05, 0.35), wood, boat)       # the seat at the back
	town._box(Vector3(0, 0.42, 0.9), Vector3(1.5, 0.05, 0.35), wood, boat)
	town._box(Vector3(0, 0.6, -2.3), Vector3(0.36, 0.55, 0.42), black, boat)      # the motor
	town._box(Vector3(0, 0.05, -2.35), Vector3(0.12, 0.7, 0.12), black, boat)
	return boat


# -- playing --------------------------------------------------------------------------------------------

func _ready() -> void:
	_player = game.player
	_goal = _label(Control.PRESET_TOP_LEFT, 24)
	_goal.position.y += 40
	_prompt = _label(Control.PRESET_CENTER_BOTTOM, 28)
	_prompt.position.y -= 150
	_eye = _label(Control.PRESET_TOP_RIGHT, 30)
	_eye.position.y += 40
	_syringe = _make_syringe()
	_syringe.visible = false
	_player.camera.add_child(_syringe)
	_motor = AudioStreamPlayer3D.new()
	_motor.stream = load("res://weapon/saw_idle.wav")
	_motor.volume_db = -14.0
	_motor.pitch_scale = 0.55
	_motor.max_distance = 80.0
	_boat_node.add_child(_motor)
	_splash = load("res://sounds/fall_road.wav")
	game.tell("You are the Grimtown Butcher. Nobody knows. Keep it that way.", 7.0)


func _label(preset: Control.LayoutPreset, size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.82))
	game.hud.add_child(label)
	label.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 24)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if preset == Control.PRESET_CENTER_BOTTOM else HORIZONTAL_ALIGNMENT_RIGHT if preset == Control.PRESET_TOP_RIGHT else HORIZONTAL_ALIGNMENT_LEFT
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset == Control.PRESET_CENTER_BOTTOM else Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_TOP_RIGHT else Control.GROW_DIRECTION_END
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_CENTER_BOTTOM else Control.GROW_DIRECTION_END
	return label


## A plastic syringe with a long needle, held low in the right hand.
func _make_syringe() -> Node3D:
	var held := Node3D.new()
	held.position = Vector3(0.16, -0.15, -0.34)
	held.rotation = Vector3(-PI / 2 + 0.12, 0.18, 0)
	var clear := StandardMaterial3D.new()
	clear.albedo_color = Color(0.85, 0.9, 0.95, 0.45)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.roughness = 0.1
	var liquid := StandardMaterial3D.new()
	liquid.albedo_color = Color(0.75, 0.82, 0.55)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.8, 0.8, 0.82)
	metal.metallic = 1.0
	metal.roughness = 0.25
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.9, 0.9, 0.88)
	for part: Array in [[0.0095, 0.10, 0.0, clear], [0.0085, 0.06, -0.018, liquid], [0.0016, 0.05, 0.075, metal], [0.0035, 0.012, 0.054, white],
			[0.007, 0.03, -0.065, white], [0.016, 0.004, -0.081, white], [0.012, 0.004, -0.048, white]]:
		var m := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = part[0]
		cyl.bottom_radius = part[0]
		cyl.height = part[1]
		cyl.radial_segments = 12
		m.mesh = cyl
		m.material_override = part[3]
		m.position = Vector3(0, part[2], 0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		held.add_child(m)
	return held


func _input(event: InputEvent) -> void:
	if not game.ready_to_play or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or _player.busy or _player.is_down():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_G:
				_hold_syringe(not _syringe_out)
				get_viewport().set_input_as_handled()
			KEY_E:
				if _use():
					get_viewport().set_input_as_handled()
			KEY_F:
				if _aboard:
					_throw_bag()
					get_viewport().set_input_as_handled()
			KEY_SPACE:
				if _climb_out():
					get_viewport().set_input_as_handled()
			KEY_Q, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0:
				_hold_syringe(false)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _syringe_out:
		_inject()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_hold_syringe(false)


func _hold_syringe(yes: bool) -> void:
	if yes and (_carried or _aboard):
		return
	_syringe_out = yes
	_syringe.visible = yes
	if yes:
		_player.weapon.put_away(true)


## From behind, they hardly feel it; from the front they see it coming.
func _inject() -> void:
	if _jab > 0.0:
		return
	_jab = 0.45
	var tween := _syringe.create_tween()
	tween.tween_property(_syringe, "position", Vector3(0.10, -0.10, -0.55), 0.09)
	tween.tween_property(_syringe, "position", Vector3(0.16, -0.15, -0.34), 0.3)
	var eye := _player.camera.global_position
	var ahead := -_player.camera.global_basis.z
	var best: Npc = null
	var least := SYRINGE_REACH
	for p: Npc in game.people:
		if p.state >= Npc.State.STUNNED or p.cleaner:
			continue
		var to := p.middle_of() + Vector3(0, 0.35, 0) - eye
		var far := to.length()
		if far < least and to.normalized().dot(ahead) > 0.55:
			least = far
			best = p
	if not best:
		return
	var from_me := (_player.global_position - best.global_position) * Vector3(1, 0, 1)
	var looks := -best.global_basis.z
	var seen_coming := from_me.normalized().dot(looks) > 0.35 and best.state in [Npc.State.IDLE, Npc.State.MEET, Npc.State.CHAT, Npc.State.GREET, Npc.State.WAVE]
	if seen_coming and randf() < 0.75:
		best.mind.fear = 1.0
		best.panic()
		_player.knock(-from_me.normalized())
		_raise(best, 1.2)
		return
	best.sedate(_player.global_position)
	_asleep[best] = WAKES
	Gore.here.sound("sounds/fall_road.wav", best.global_position, -22.0, 1.8)
	for p: Npc in game.people:          # anyone who saw it
		if p != best and p.state < Npc.State.FLEE and p.global_position.distance_to(_player.global_position) < 18.0 and p.mind.sees(_player.global_position + Vector3(0, 1.2, 0)):
			_raise(p, 0.9 * _light())


## E: whatever there is to do here. Returns whether something was done.
func _use() -> bool:
	if _aboard:
		_leave_boat()
		return true
	if _carried:
		_put_down()
		return true
	var dragged := _player.dragging
	if dragged and dragged.state == Npc.State.DEAD and _near_table(dragged.middle_of()) and not _on_table:
		_player.dragging = null
		_lay_on_table(dragged)
		return true
	if _on_table and _near_table(_player.global_position, 2.0):
		if _on_table.asleep:
			_finish(_on_table)
		else:
			_bag(_on_table)
		return true
	var bag := _bag_ahead()
	if bag:
		_pick_up(bag)
		return true
	if _boat_node.global_position.distance_to(_player.global_position) < 3.2:
		_board()
		return true
	return false


func _near_table(at: Vector3, reach := 1.9) -> bool:
	return Vector2(at.x - TABLE.x, at.z - TABLE.z).length() < reach


func _lay_on_table(who: Npc) -> void:
	_on_table = who
	var doll := who.body.doll
	var pelvis := doll.get_node("pelvis") as PhysicalBone3D
	var head := doll.get_node_or_null("head") as PhysicalBone3D
	var turn := 0.0
	if head:
		var lies := (head.global_position - pelvis.global_position) * Vector3(1, 0, 1)
		turn = atan2(lies.z, lies.x)                  # turned so that they lie along the table, head to the wall
	var middle := pelvis.global_position
	for part: PhysicalBone3D in doll.get_children():
		var off := (part.global_position - middle).rotated(Vector3.UP, turn - PI)
		off.y = clampf(off.y, -0.05, 0.25) * 0.4
		part.global_position = Vector3(TABLE.x + 0.15, TABLE.y + 0.14, TABLE.z) + off * Vector3(1, 1, 0.8)
		part.linear_velocity = Vector3.ZERO
		part.angular_velocity = Vector3.ZERO
	_player.weapon.bloody(0.05)


## Done quietly, on the plastic.
func _finish(who: Npc) -> void:
	who.asleep = false
	_asleep.erase(who)
	finished += 1
	_hold_syringe(false)
	var chest := who.middle_of() + Vector3(0, 0.12, 0)
	Gore.here.sound("weapon/hit_person.wav", chest, -6.0, 0.9)
	Gore.here.spray(chest, Vector3(0.2, 1.0, 0.1).normalized(), 1.2, 2.0)
	Gore.here.pool(Vector3(TABLE.x, TABLE.y + 0.01, TABLE.z), 0.6)
	_player.weapon.bloody(0.35)
	Net.score(1, "kills")
	_player.shake(0.15)
	game.tell("It is done. Now bag them.", 3.0)


## Into heavy-duty bin bags, two of them; the table is free again.
func _bag(who: Npc) -> void:
	_on_table = null
	who._hide_away()
	who._come_back(who._life)
	for i in 2:
		var bag := _make_bag()
		bag.position = Vector3(TABLE.x - 0.4 + i * 0.8, Town.CURB + 0.4, TABLE.z + 0.9)
		game.add_child(bag)
		_bags.append(bag)
	Gore.here.sound("sounds/drag.wav", Vector3(TABLE.x, TABLE.y, TABLE.z), -10.0, 1.3)


func _make_bag() -> RigidBody3D:
	var bag := RigidBody3D.new()
	bag.mass = 40.0
	bag.collision_layer = 0
	bag.collision_mask = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.55, 0.5, 0.7)
	shape.shape = box
	shape.position.y = 0.25
	bag.add_child(shape)
	var look := Town.model("trashbag")
	look.scale = Vector3(1.15, 0.95, 1.4)
	bag.add_child(look)
	return bag


func _bag_ahead() -> RigidBody3D:
	var eye := _player.camera.global_position
	var ahead := -_player.camera.global_basis.z
	for bag in _bags:
		if not is_instance_valid(bag) or bag in _in_boat:
			continue
		var to := bag.global_position + Vector3(0, 0.25, 0) - eye
		if to.length() < 2.2 and to.normalized().dot(ahead) > 0.6:
			return bag
	return null


func _pick_up(bag: RigidBody3D) -> void:
	_carried = bag
	bag.freeze = true
	_hold_syringe(false)
	_player.weapon.put_away(true)


## Down where you stand, or into the boat when it is right there.
func _put_down() -> void:
	var bag := _carried
	_carried = null
	if _boat_node.global_position.distance_to(_player.global_position) < 3.5:
		_in_boat.append(bag)
		bag.reparent(_boat_node)
		var n := _in_boat.size() - 1
		bag.position = Vector3(-0.35 + (n % 2) * 0.7, 0.23 + (n / 4) * 0.4, 0.4 - (n / 2 % 2) * 0.9)
		bag.rotation = Vector3(0, n * 0.7, 0)
		return
	bag.global_position = _player.global_position + (-_player.camera.global_basis.z * Vector3(1, 0, 1)).normalized() * 0.8 + Vector3(0, 0.3, 0)
	bag.freeze = false


func _board() -> void:
	_aboard = true
	_hold_syringe(false)
	_player.weapon.put_away(true)
	_player.dragging = null
	_player.set_physics_process(false)
	_player.velocity = Vector3.ZERO
	_motor.play()


func _leave_boat() -> void:
	var quay_z := QUAY.position.y + 0.6
	var near_quay := _boat_node.global_position.z > QUAY.position.y - 3.6 and _boat_node.global_position.x > QUAY.position.x and _boat_node.global_position.x < QUAY.end.x
	_aboard = false
	_motor.stop()
	_speed = 0.0
	_player.set_physics_process(true)
	if near_quay:
		_player.global_position = Vector3(clampf(_boat_node.global_position.x, QUAY.position.x + 1.0, QUAY.end.x - 1.0), Town.CURB, quay_z)
	else:
		_player.global_position = _boat_node.global_position + Vector3(1.6, 0, 0).rotated(Vector3.UP, _boat_yaw) + Vector3(0, SWIM - SURFACE, 0)
		Gore.here.sound("sounds/fall_road.wav", _player.global_position, -6.0, 0.5)
	_player.reset_physics_interpolation()


## Over the side, one at a time.
func _throw_bag() -> void:
	if _in_boat.is_empty():
		return
	var bag: RigidBody3D = _in_boat.pop_back()
	var side := Vector3(1.4, 0, 0).rotated(Vector3.UP, _boat_yaw)
	bag.reparent(game)
	bag.global_position = _boat_node.global_position + side + Vector3(0, 0.3, 0)
	bag.freeze = false
	bag.linear_velocity = side * 1.2
	Gore.here.sound("sounds/fall_road.wav", bag.global_position, -4.0, 0.45)


## Swimming: up onto the quay, where it is close.
func _climb_out() -> bool:
	var p := _player.global_position
	if p.y > SURFACE - 0.5 or not BAY.has_point(Vector2(p.x, p.z)):
		return false
	if p.z < QUAY.position.y - 1.4 or p.x < QUAY.position.x or p.x > QUAY.end.x:
		return false
	var top := Vector3(p.x, Town.CURB, QUAY.position.y + 0.5)
	_player._climb = {"from": p, "top": Vector3(p.x, Town.CURB + 0.04, QUAY.position.y + 0.1), "to": top, "time": 0.0, "long": 1.3}
	return true


func _light() -> float:
	return 0.45 if Town.kind == "night" else 1.0


func _process(delta: float) -> void:
	if not game.ready_to_play:
		return
	_jab = maxf(0.0, _jab - delta)
	_bob += delta
	if _syringe_out and not _player.weapon.away:
		_hold_syringe(false)
	_wake_up(delta)
	_carry()
	_bags_in_water(delta)
	_float_boat()
	var p := _player.global_position
	var wet := not _aboard and BAY.has_point(Vector2(p.x, p.z)) and p.y < SURFACE - 0.3
	_player.slow = 0.42 if wet else 0.55 if _carried else 1.0
	if Engine.get_process_frames() % 6 == 0:
		_watched(delta * 6.0)
	_show_goal()


func _physics_process(delta: float) -> void:
	if not _aboard:
		return
	var throttle := float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)) * 0.5
	var steer := float(Input.is_physical_key_pressed(KEY_A)) - float(Input.is_physical_key_pressed(KEY_D))
	_speed = move_toward(_speed, throttle * 7.0, delta * (2.2 if throttle != 0.0 else 1.0))
	_boat_yaw += steer * delta * 0.9 * clampf(absf(_speed) / 2.0, 0.25, 1.0)
	var ahead := Vector3(sin(_boat_yaw), 0, cos(_boat_yaw))
	var at := _boat_node.global_position + ahead * _speed * delta
	at.x = clampf(at.x, BAY.position.x + 3.0, BAY.end.x - 3.0)
	at.z = clampf(at.z, BAY.position.y + 3.0, QUAY.position.y - 2.4)
	_boat_node.global_position = Vector3(at.x, _boat_node.global_position.y, at.z)
	_player.global_position = _boat_node.global_position + Vector3(0, 0.45 - 1.6 + 1.25, 0) + ahead * -1.3
	_player.velocity = Vector3.ZERO
	_motor.pitch_scale = 0.55 + absf(_speed) * 0.07


func _float_boat() -> void:
	_boat_node.rotation = Vector3(sin(_bob * 1.3) * 0.025, _boat_yaw, sin(_bob * 0.9 + 1.0) * 0.035)
	_boat_node.position.y = SURFACE + sin(_bob * 1.1) * 0.05


func _carry() -> void:
	if not _carried:
		return
	if not is_instance_valid(_carried):
		_carried = null
		return
	var ahead := (-_player.camera.global_basis.z * Vector3(1, 0, 1)).normalized()
	_carried.global_position = _player.global_position + ahead * 0.55 + Vector3(0, 0.45, 0)
	_carried.rotation.y = _player._yaw


## Far out, they go down and stay there; close to the quay they float, for anyone to see.
func _bags_in_water(delta: float) -> void:
	_drop_tell -= delta
	for bag: RigidBody3D in _bags.duplicate():
		if not is_instance_valid(bag):
			_bags.erase(bag)
			continue
		if bag.freeze or not BAY.has_point(Vector2(bag.global_position.x, bag.global_position.z)) or bag.global_position.y > SURFACE + 0.1:
			continue
		if bag.global_position.z < FAR_OUT:
			bag.linear_velocity = bag.linear_velocity.lerp(Vector3(0, -0.7, 0), 1.0 - exp(-2.0 * delta))
			if bag.global_position.y < SURFACE - 6.0:
				_bags.erase(bag)
				bag.queue_free()
				dumped += 1
				game.tell("Gone. The bay keeps it.   In the bay: %d" % dumped, 4.0)
		else:
			bag.linear_velocity = bag.linear_velocity.lerp(Vector3(0, (SURFACE - 0.15 - bag.global_position.y) * 2.0, 0), 1.0 - exp(-3.0 * delta))
			if _drop_tell < 0.0:
				_drop_tell = 8.0
				game.tell("Too close to the shore: it floats. Take it further out.", 4.0)


## The syringe wears off: they get up, run, and tell the police.
func _wake_up(delta: float) -> void:
	for who: Npc in _asleep.keys():
		if not is_instance_valid(who) or not who.asleep or who.state not in [Npc.State.DEAD, Npc.State.STUNNED] or who.stashed:
			_asleep.erase(who)
			continue
		_asleep[who] -= delta
		if _asleep[who] > 0.0 or who.state != Npc.State.DEAD or who == _on_table and _player.global_position.distance_to(who.middle_of()) < 3.0:
			continue
		_asleep.erase(who)
		if who == _on_table:
			_on_table = null
		if _player.dragging == who:
			_player.dragging = null
		who.come_round()
		_told[who] = true
		get_tree().create_timer(7.0).timeout.connect(func() -> void:
			if is_instance_valid(who) and who.state < Npc.State.STUNNED:
				who.mind.call_police())


## Who sees you do something odd, and how long they look.
func _watched(step: float) -> void:
	var odd := 0.0
	if _syringe_out:
		odd += 0.6
	if _player.dragging:
		odd += 1.4
	if _carried:
		odd += 0.7
	if not _player.weapon.away:
		odd += 0.5
	if _player.weapon.blood > 0.15:
		odd += 0.5
	if Input.is_physical_key_pressed(KEY_SHIFT) and _player.velocity.length() > 3.5:
		odd += 0.2
	var p := _player.global_position
	if LOCKUP.has_point(Vector2(p.x, p.z)):
		odd = 0.0
	var most := 0.0
	for who: Npc in _suspect.keys():
		if not is_instance_valid(who) or who.state >= Npc.State.STUNNED:
			_suspect.erase(who)
		else:
			_suspect[who] = maxf(0.0, _suspect[who] - step * 0.08)
	if odd > 0.0:
		for who: Npc in game.people:
			if who.state >= Npc.State.FLEE or who.cleaner or who.global_position.distance_to(p) > 24.0:
				continue
			var far := who.global_position.distance_to(p)
			if not who.mind.sees(p + Vector3(0, 1.2, 0), 3.0):
				continue
			_raise(who, odd * step * 0.55 * (1.0 - far / 26.0) * _light())
	for who: Npc in _suspect.keys():
		most = maxf(most, _suspect[who])
	_eye.text = "" if most < 0.05 else "Seen  " + "■".repeat(ceili(most * 5.0)) + "□".repeat(5 - ceili(most * 5.0))
	_eye.modulate = Color(1, 1, 1) if most < 0.6 else Color(1, 0.45, 0.4)


func _raise(who: Npc, much: float) -> void:
	_suspect[who] = _suspect.get(who, 0.0) + much
	if _suspect[who] >= 1.0 and not _told.has(who):
		_told[who] = true
		who.mind.fear = 1.0
		who.panic()
		get_tree().create_timer(4.0).timeout.connect(func() -> void:
			if is_instance_valid(who) and who.state < Npc.State.STUNNED:
				who.mind.call_police())


func _show_goal() -> void:
	var p := _player.global_position
	var goal := ""
	var to := Vector3.INF
	var lockup := Vector3(DOOR.x + 1.5, 0, DOOR.z)
	var any_asleep := _asleep.keys().any(func(n: Npc) -> bool: return is_instance_valid(n) and n != _on_table)
	if _aboard:
		goal = "W/S speed, A/D steer.  F: drop a bag over the side.  E: get out" if _in_boat else "Nothing in the boat.  E: get out"
		if _in_boat and _boat_node.global_position.z > FAR_OUT:
			goal += "\nFurther out: the water is deep past the last lights"
	elif _on_table:
		goal = "E: finish it" if _on_table.asleep else "E: bag them"
	elif _carried:
		goal = "Carry it to the boat.  E: put it down (in the boat when you are next to it)"
		to = _boat_node.global_position
	elif _bags.any(func(b: RigidBody3D) -> bool: return is_instance_valid(b) and not b in _in_boat):
		goal = "E: pick up a bag and take it to the boat"
		to = _bags.filter(func(b: RigidBody3D) -> bool: return is_instance_valid(b) and not b in _in_boat)[0].global_position
	elif _in_boat:
		goal = "Bags are in the boat.  E next to the boat: get in"
		to = _boat_node.global_position
	elif _player.dragging:
		goal = "Drag them to your lockup, Unit 7 by the harbour.  E at the table"
		to = lockup if not LOCKUP.has_point(Vector2(p.x, p.z)) else Vector3(TABLE.x, 0, TABLE.z)
	elif any_asleep:
		goal = "They are out.  F: drag them before anyone sees"
	else:
		goal = "Find somebody alone.  G: syringe, come up behind them, click"
	if to != Vector3.INF and _player.global_position.distance_to(to) > 3.0:
		goal += "\n" + _arrow(to) + "  %d m" % int((to - p).length())
	if p.y < SURFACE - 0.3 and not _aboard:
		goal = "Swimming.  Space at the quay wall: climb out"
	_goal.text = goal + ("\nIn the bay: %d" % dumped if dumped else "")
	_prompt.text = ""
	if not _aboard and not _carried and _bag_ahead():
		_prompt.text = "E   Pick up the bag"
	elif not _aboard and _boat_node.global_position.distance_to(p) < 3.2 and not _carried:
		_prompt.text = "E   Get in the boat"


## Which way, as seen from where I look.
func _arrow(to: Vector3) -> String:
	var d := (to - _player.global_position) * Vector3(1, 0, 1)
	var want := atan2(-d.x, -d.z)
	var turn := wrapf(want - _player._yaw, -PI, PI)
	var arrows := ["↑", "↖", "←", "↙", "↓", "↘", "→", "↗"]
	return arrows[posmod(roundi(turn / (PI / 4)), 8)]
