class_name Acoustics
extends Node
## How sound gets to you (Steam Audio, through addons/nexus_resonance): walls in between muffle it, low sounds
## get through better than high ones, glass lets more through than brick, and every place echoes in its own
## way. When a map is built its solid walls become one invisible shape for the sound, and every sound from
## then on goes through it. Off in the settings, or when the add-on is missing: plain 3D sound as before.

static var on := false
static var _runtime_config: Resource
static var _configs := {}          # unit size -> ResonancePlayerConfig
static var here: Acoustics
var _game: Node3D
var _holders := {}                 # "brick" / "glass" -> what holds that shape now
var _redo := {}                    # which of them to make again
var _again := -1.0                 # seconds until the shape is made again after walls or windows broke
var _making := false
const REVERB_BUS := &"ResonanceReverb"


static func available() -> bool:
	return ClassDB.class_exists(&"ResonanceRuntime") and ClassDB.class_exists(&"ResonancePlayer")


## A 3D sound player: simulated if it can be, plain if not. `unit`: the distance (m) at which it is at full volume.
static func player(unit := 12.0, bus := &"Master") -> AudioStreamPlayer3D:
	if not on:
		var plain := AudioStreamPlayer3D.new()
		plain.unit_size = unit
		return plain
	var out: AudioStreamPlayer3D = ClassDB.instantiate(&"ResonancePlayer")
	out.unit_size = unit
	out.set(&"player_config", _config_for(unit, bus))
	return out


static func _config_for(unit: float, bus: StringName) -> Resource:
	var key := "%s %s" % [snappedf(unit, 0.5), bus]
	if not _configs.has(key):
		var c: Resource = load("res://addons/nexus_resonance/scripts/resonance_player_config.gd").new()
		c.set(&"attenuation_mode", 0)          # 1/d, like Godot's own
		c.set(&"min_distance", snappedf(unit, 0.5))
		if bus != &"Master":                   # screams, guns, voices: their own volume
			c.set(&"bus_override", 0)
			c.set(&"bus_name", bus)
		c.set(&"occlusion_radius", 0.6)
		c.set(&"reverb_send", true)
		c.set(&"playback_coeff_smoothing_time", 0.08)
		_configs[key] = c
	return _configs[key]


## Before anybody makes a sound: the runtime, the reverb bus and the shape of the town.
func setup(game: Node3D) -> void:
	on = false
	_configs.clear()
	if not Settings.sound_sim or not available() or DisplayServer.get_name() == "headless":
		return
	_reverb_bus()
	var config: Resource = load("res://addons/nexus_resonance/scripts/resonance_runtime_config.gd").new()
	config.set(&"scene_type", 0)                  # Steam Audio's own rays, on the shape made below
	config.set(&"bus", &"World")
	config.set(&"reverb_bus_name", REVERB_BUS)
	config.set(&"reflection_type", 1)             # parametric: the size and hardness of the place, cheap
	config.set(&"realtime_rays", 1024)
	config.set(&"realtime_bounces", 4)
	config.set(&"realtime_simulation_duration", 1.5)
	config.set(&"occlusion_type", 0)              # one ray per sound for what is in the way
	config.set(&"transmission_type", 1)           # low, middle and high each by itself
	config.set(&"max_simulation_sources", 128)
	config.set(&"direct_sim_interval", 0.03)
	config.set(&"reflections_sim_interval", 0.15)
	config.set(&"direct_binaural", Settings.hrtf)
	config.set(&"reverb_binaural", false)
	_runtime_config = config
	var runtime: Node = ClassDB.instantiate(&"ResonanceRuntime")
	runtime.set(&"runtime", config)
	add_child(runtime)
	_game = game
	here = self
	await _shape_of(game)
	on = true


## A wall was blown open or a window broke: the sound gets through there now. Made again a moment later,
## once for everything that broke at about the same time.
static func changed(walls := false) -> void:
	if here and on:
		here._redo["brick" if walls else "glass"] = true
		if here._again < 0.0:
			here._again = 2.0


func _process(delta: float) -> void:
	if _again < 0.0 or _making:
		return
	_again -= delta
	if _again < 0.0:
		_making = true
		var parts := _redo.keys()
		_redo.clear()
		var old := parts.map(func(p: String) -> Node: return _holders.get(p))
		await _shape_of(_game, parts)     # the old shape stays until the new one is there
		for h: Node in old:
			if is_instance_valid(h):
				h.queue_free()
		_making = false


## Where you hear from: under the camera.
func hear_with(camera: Camera3D) -> void:
	if not on:
		return
	var ear: Node3D = ClassDB.instantiate(&"ResonanceListener")
	ear.set(&"apply_reverb", true)
	camera.add_child(ear)


func _reverb_bus() -> void:
	if AudioServer.get_bus_index(REVERB_BUS) >= 0:
		return
	var at := AudioServer.bus_count
	AudioServer.add_bus(at)
	AudioServer.set_bus_name(at, REVERB_BUS)
	AudioServer.set_bus_send(at, &"World")
	AudioServer.add_bus_effect(at, ClassDB.instantiate(&"ResonanceAudioEffect"))


## Every solid wall, floor and window of the map as triangles: brick for the walls, glass for the windows.
func _shape_of(game: Node3D, parts := ["brick", "glass"]) -> void:
	var walls := SurfaceTool.new()
	var glass := SurfaceTool.new()
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var counts := [0, 0]
	var n := 0
	for body: Node in game.find_children("*", "StaticBody3D", true, false) + game.find_children("*", "AnimatableBody3D", true, false):
		var solid := body as CollisionObject3D
		if solid.collision_layer & Ragdoll.WORLD == 0 and solid.collision_layer & Pane.LAYER == 0:
			continue
		var is_glass := solid.collision_layer & Pane.LAYER != 0 and solid.collision_layer & Ragdoll.WORLD == 0
		if not ("glass" if is_glass else "brick") in parts:
			continue
		for shape_node: Node in solid.get_children():
			var cs := shape_node as CollisionShape3D
			if cs == null or cs.disabled or cs.shape == null:
				continue
			var faces := _faces(cs.shape)
			if faces.is_empty():
				continue
			var xf := cs.global_transform
			var tool := glass if is_glass else walls
			for v in faces:
				tool.add_vertex(xf * v)
			counts[1 if is_glass else 0] += faces.size() / 3
		n += 1
		if n % 400 == 0:
			await get_tree().process_frame
	for part: Array in [[walls, "brick", counts[0]], [glass, "glass", counts[1]]]:
		if part[2] == 0 or not part[1] in parts:
			continue
		var holder := MeshInstance3D.new()         # never drawn: it only holds the shape
		holder.layers = 0
		holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(holder)
		_holders[part[1]] = holder
		var geo: Node3D = ClassDB.instantiate(&"ResonanceGeometry")
		geo.set(&"geometry_override", (part[0] as SurfaceTool).commit())
		geo.set(&"material", load("res://addons/nexus_resonance/materials/%s.tres" % part[1]))
		holder.add_child(geo)
		await get_tree().process_frame
		geo.call(&"refresh_geometry")
	print("acoustics: ", counts[0], " wall and ", counts[1], " glass triangles")


static func _faces(shape: Shape3D) -> PackedVector3Array:
	if shape is ConcavePolygonShape3D:
		return (shape as ConcavePolygonShape3D).get_faces()
	if shape is BoxShape3D:
		var box := BoxMesh.new()
		box.size = (shape as BoxShape3D).size
		return box.get_faces()
	if shape is CylinderShape3D:
		var c := CylinderMesh.new()
		c.top_radius = (shape as CylinderShape3D).radius
		c.bottom_radius = c.top_radius
		c.height = (shape as CylinderShape3D).height
		c.radial_segments = 8
		c.rings = 0
		return c.get_faces()
	if shape is ConvexPolygonShape3D:
		var points := (shape as ConvexPolygonShape3D).points
		if points.size() < 4:
			return PackedVector3Array()
		var aabb := AABB(points[0], Vector3.ZERO)
		for p in points:
			aabb = aabb.expand(p)
		var box := BoxMesh.new()                   # near enough for a sound
		box.size = aabb.size
		var out := box.get_faces()
		for i in out.size():
			out[i] += aabb.get_center()
		return out
	return PackedVector3Array()
