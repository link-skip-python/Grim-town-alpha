extends Node3D
## Sets up the sky, the town, the townspeople and the player.

signal paused                  # the player pressed Esc (start.gd shows the menu)

const PLAYER_MODEL := "Male_Adult_05"
const SUN := Vector3(-0.374, 0.745, 0.552)    # where the sun is in textures/sky.hdr (tools/sun.gd prints it)

var town: Town
var player: Player
var people: Array[Npc] = []
var ready_to_play := false
var capture_mouse := true      # off while the main menu is in front

var hud := CanvasLayer.new()

var _counter: Label
var _hint: Label
var _ammo: Label
var _dot: ColorRect
var _tick := 2.0


func _ready() -> void:
	_sky()
	town = Town.new()
	add_child(town)
	town.build()
	add_child(Gore.new())
	_hud()

	var infos: Array = JSON.parse_string(FileAccess.get_file_as_string("res://people/people.json"))
	player = Player.new()
	player.position = Vector3(0, Town.CURB, 12)
	add_child(player)
	player.setup(self, infos.filter(func(i: Dictionary) -> bool: return i.name == PLAYER_MODEL)[0])

	player.weapon.fired.connect(_on_shot)

	# the navigation map needs a moment before it can be asked for places
	var map := get_world_3d().navigation_map
	while NavigationServer3D.map_get_iteration_id(map) == 0 or not town.ready_to_walk():
		await get_tree().physics_frame
	var names := {"female": Npc.NAMES.female.duplicate(), "male": Npc.NAMES.male.duplicate()}
	for info: Dictionary in infos:
		if info.name == PLAYER_MODEL:
			continue
		var npc := Npc.new()
		npc.position = town.random_place()
		npc.rotation.y = randf() * TAU
		add_child(npc)
		npc.setup(self, info, names[info.sex].pop_back())
		people.append(npc)
	await Gore.here.warm_up(player.camera, people[0])
	ready_to_play = true
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	var near := _nearest()
	_hint.text = "E   Say hi to %s" % (near.person_name if near.met else "this person") if near else ""
	_counter.text = "People met: %d / %d" % [people.filter(func(p: Npc) -> bool: return p.met).size(), people.size()]
	_ammo.text = Weapon.NAMES[player.weapon.current] + "   " + ("Reloading" if player.weapon.reloading > 0 else "%d / %d" % [player.weapon.ammo[player.weapon.current], Weapon.MAGAZINE[player.weapon.current]])
	_dot.visible = player.weapon.aim_amount() < 0.5 or player.weapon.current == Weapon.RPG
	_tick -= delta
	if _tick < 0:
		_tick = 1.5
		_start_a_chat()
		for p in people:
			if p.global_position.distance_to(player.global_position) < 4.0:
				p.player_near()


func ground_height(p: Vector3) -> float:
	return Town.height_at(p)


func random_place() -> Vector3:
	return town.random_place()


func greet_nearest() -> void:
	var near := _nearest()
	if near:
		near.greet()


func _on_shot(from: Vector3, loudness: float) -> void:
	for p in people:
		if p.global_position.distance_to(from) < loudness:
			p.hear(from)


func pause() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	paused.emit()


## A rocket went off.
func explode(at: Vector3, normal: Vector3) -> void:
	Gore.here.explosion(at, normal)
	for p in people:
		p.blast(at)
	for piece: Node in Gore.here.get_children():       # what is already lying around
		if piece is RigidBody3D and piece.global_position.distance_to(at) < 6.0:
			piece.apply_central_impulse(((piece.global_position - at).normalized() + Vector3.UP * 0.6) * piece.mass * 7.0)
	player.shake(0.09 / (1.0 + player.global_position.distance_to(at) * 0.12))
	_on_shot(at, 80.0)
	await get_tree().create_timer(Npc.SEES, false, true).timeout
	Gore.here.sound("sounds/crowd.mp3", at, -4.0, 1.0, &"Screams")


func _nearest() -> Npc:
	var best: Npc = null
	var best_distance := 3.2
	for p in people:
		var to := p.global_position + Vector3(0, 1.4, 0) - player.camera.global_position
		var ahead := to.normalized().dot(-player.camera.global_basis.z)
		var d := to.length() + (1.0 - ahead) * 4.0      # prefer whoever you are looking at
		if ahead > 0.7 and d < best_distance and p.state < Npc.State.GREET:
			best = p
			best_distance = d
	return best


## Two people who pass close to each other may stop for a chat.
func _start_a_chat() -> void:
	if people.filter(func(p: Npc) -> bool: return p.partner != null).size() > people.size() / 3:
		return
	var map := get_world_3d().navigation_map
	for a in people:
		for b in people:
			if a == b or not a.can_chat() or not b.can_chat():
				continue
			var gap := b.global_position - a.global_position
			gap.y = 0
			var mid := (a.global_position + b.global_position) / 2
			if gap.length() > 6.0 or gap.length() < 0.5 or Town.height_at(mid) == 0.0:
				continue
			var side := gap.normalized() * 0.6
			var pa := NavigationServer3D.map_get_closest_point(map, mid - side)
			var pb := NavigationServer3D.map_get_closest_point(map, mid + side)
			var crowded := people.any(func(p: Npc) -> bool:
				return p != a and p != b and p.global_position.distance_to(mid) < 2.0)
			if crowded or pa.distance_to(pb) < 1.0 or pa.distance_to(pb) > 1.6:
				continue
			a.meet(b, pa)
			b.meet(a, pb)
			return


func _sky() -> void:
	var material := PanoramaSkyMaterial.new()
	material.panorama = load("res://textures/sky.hdr")
	var sky := Sky.new()
	sky.sky_material = material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.ssao_enabled = true
	env.ssao_intensity = 1.6
	env.ssil_enabled = true
	env.ssr_enabled = true             # wet blood mirrors people and buildings
	env.ssr_max_steps = 32
	env.ssr_fade_in = 0.05
	env.ssr_fade_out = 2.0
	env.glow_enabled = true
	env.glow_intensity = 0.25
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var probe := ReflectionProbe.new()     # what the screen does not show: the buildings around the square
	probe.size = Vector3(90, 40, 90)
	probe.origin_offset = Vector3(0, -15, 8)
	probe.position.y = 18
	probe.box_projection = true
	probe.max_distance = 120.0
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.cull_mask = 1
	add_child(probe)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.look_at_from_position(SUN * 10, Vector3.ZERO)
	sun.light_color = Color(1.0, 0.95, 0.87)
	sun.light_energy = 1.7
	sun.light_angular_distance = 0.5
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.directional_shadow_max_distance = 70.0


func _hud() -> void:
	var layer := hud
	add_child(layer)
	_counter = _text(layer, Control.PRESET_TOP_LEFT, 26)
	_hint = _text(layer, Control.PRESET_CENTER_BOTTOM, 28)
	_hint.position.y -= 60
	var help := _text(layer, Control.PRESET_BOTTOM_LEFT, 18)
	help.text = "WASD walk   Shift run   Left click shoot   Right click aim   1 pistol   2 taser   3 RPG   R reload   E say hi   Esc menu"
	help.modulate.a = 0.75
	_ammo = _text(layer, Control.PRESET_BOTTOM_RIGHT, 34)
	_dot = ColorRect.new()
	_dot.color = Color(1, 1, 1, 0.85)
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.custom_minimum_size = Vector2(5, 5)
	layer.add_child(_dot)
	_dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)


func _text(layer: CanvasLayer, preset: Control.LayoutPreset, size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	layer.add_child(label)
	label.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 24)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset == Control.PRESET_CENTER_BOTTOM else Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_BOTTOM_RIGHT else Control.GROW_DIRECTION_END
	label.grow_vertical = Control.GROW_DIRECTION_END if preset == Control.PRESET_TOP_LEFT else Control.GROW_DIRECTION_BEGIN
	return label
