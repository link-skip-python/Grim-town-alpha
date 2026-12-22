extends Node
## What the player chose, kept in user://settings.cfg.

signal changed

enum Level { OFF, REDUCED, FULL, CUSTOM }

const FILE := "user://settings.cfg"
const PRESETS := {        # blood, wounds, brains, limbs
	Level.OFF: [false, false, false, false],
	Level.REDUCED: [true, true, false, false],
	Level.FULL: [true, true, true, true],
}

const LOOK := ["upscaling", "bounce", "detail", "shadows", "mirrors", "beams", "lens", "depth_blur", "hair"]
const LOOKS := [          # Potato, Low, Medium, High, Ultra
	[3, 0, 0.4, 0, false, false, false, false, false],
	[3, 0, 0.6, 1, false, false, true, false, false],
	[2, 0, 0.8, 2, true, false, true, true, false],
	[1, 0, 1.0, 3, true, true, true, true, true],
	[1, 1, 2.0, 3, true, true, true, true, true],
]

const KEYS := ["map", "shadows", "mirrors", "blood", "wounds", "brains", "limbs", "screen_blood", "slow_motion", "upscaling", "bounce", "detail", "brightness", "beams", "lens", "depth_blur", "hair", "body_cam", "look_v", "cam_text", "gray", "show_fps", "volume", "screams", "voices", "guns", "steps", "town", "song_volume", "subtitles", "mouse", "movement", "police", "cant_die", "endless", "big_magazines", "crosshair", "dot", "sniper_assist", "sound_sim", "hrtf", "film", "motion_blur", "sound_arrows", "ear_ringing", "music", "fullscreen", "discord", "discord_calls", "player_name", "internet", "head", "clothes", "weapon", "hints", "hints_seen", "intro_seen", "setup_done"]

var map := "town"         # where to play next
## The gore switches as you set them. While `stream_safe` is on (you stream on Discord, or F8) they all
## read as off, without changing what you chose or what is saved.
var _gore := {"blood": true, "wounds": true, "brains": true, "limbs": true, "screen_blood": true}
var stream_safe := false
var blood: bool:          # sprays, stains and puddles
	get: return _gore.blood and not stream_safe
	set(on): _gore.blood = on
var wounds: bool:         # bullet holes that you can see through
	get: return _gore.wounds and not stream_safe
	set(on): _gore.wounds = on
var brains: bool:         # headshots
	get: return _gore.brains and not stream_safe
	set(on): _gore.brains = on
var limbs: bool:          # limbs come off, bodies burst open
	get: return _gore.limbs and not stream_safe
	set(on): _gore.limbs = on
var screen_blood: bool:   # drops on the screen
	get: return _gore.screen_blood and not stream_safe
	set(on): _gore.screen_blood = on


## What you chose, even while the gore is hidden for a stream.
func wanted(key: String) -> Variant:
	return _gore[key] if _gore.has(key) else get(key)
var slow_motion := true   # time slows down for the worst hits
var upscaling := 5        # 0 sharp edges without it, 1 to 3 FSR 2 from fewer and fewer pixels, 4 to 7 NVIDIA DLSS (DLAA, Quality, Balanced, Performance)
var bounce := 0           # light that bounces: 0 from what is on the screen, 1 everywhere (SDFGI)
var detail := 1.0         # how far away things keep their detail
var brightness := 1.6     # how bright the picture is: 1 as it was, more is brighter
var shadows := 3          # 0 none, 1 to 3 sharper
var mirrors := true       # wet ground and blood reflect, corners are darker
var beams := true         # sunbeams in the air
var lens := true          # glare and dirt on the lens
var hair := true          # real strands of hair on the nearest people (TressFX)
var depth_blur := true    # the background blurs when you aim
var body_cam := 0         # 0 off, 1 light, 2 real (like a police body camera): fisheye, dark round edges, grain
var look_v := 0           # 2: the real look has been switched on once
var cam_text := false     # REC, date and time
var gray := false         # a cloudy sky instead of a sunny one
var show_fps := false
var discord := true        # your Discord profile shows what you are playing
var discord_calls := true  # who is in your Discord call, down the right side
var volume := 0.8
var screams := 0.8
var voices := 0.9
var guns := 0.9
var steps := 0.8           # footsteps
var town := 0.8            # birds, wind, rain, the city hum
var song_volume := 0.9
var subtitles := true     # what people say, above their heads
var mouse := 1.0
var movement := 1.0       # how much the camera moves along with every step
var police := true        # they come when somebody calls them
var cant_die := false     # still hurts, never kills: only when playing alone
var endless := true       # always another magazine
var big_magazines := false
var crosshair := false    # without it: use the sights
var dot := true           # the dot in the middle at all
var sound_sim := true     # walls muffle sound, places echo (look/acoustics.gd)
var film := 0                # look preset: 0 realistic, 1 CCTV, 2 old film, 3 night vision
var motion_blur := false
var sound_arrows := false     # arrows on screen point to loud sounds
var ear_ringing := true   # loud bangs close by or indoors leave your ears ringing
var hrtf := true          # headphones: hear what is above, behind and below
var sniper_assist := false   # through the sniper scope the view leans towards the nearest head
var music := 1            # the song from the first kill: 0 none, then look/song.gd choices()
var fullscreen := false
var player_name := ""     # in games with others
var internet := false     # the games I host can be joined from anywhere, with a code
var head := "Male_Adult_05"
var clothes := "Male_Adult_05"
var weapon := 0           # what you held last
var hints := true         # a key, the first time you can use it
var hints_seen := ""      # which ones you have had
var intro_seen := false
var setup_done := false   # the questions after the intro
var had_file := false     # played before
var keep_file := false    # tests: nothing is written


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _poor_start():
		return
	# everything in the world goes through "World", so that your song (look/song.gd) can be heard over it
	var world := AudioServer.bus_count
	AudioServer.add_bus(world)
	AudioServer.set_bus_name(world, "World")
	AudioServer.add_bus(world + 1)
	AudioServer.set_bus_name(world + 1, "Song")
	get_tree().node_added.connect(_to_world)
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "Screams")
	AudioServer.add_bus(bus + 1)
	AudioServer.set_bus_name(bus + 1, "Voices")
	AudioServer.add_bus(bus + 2)
	AudioServer.set_bus_name(bus + 2, "Guns")
	AudioServer.add_bus(bus + 3)
	AudioServer.set_bus_name(bus + 3, "Outside")             # the town around you, dull indoors (look/ambience.gd)
	AudioServer.add_bus_effect(bus + 3, AudioEffectLowPassFilter.new())
	(AudioServer.get_bus_effect(bus + 3, 0) as AudioEffectLowPassFilter).cutoff_hz = 20000.0
	for b: int in [bus, bus + 1, bus + 2, bus + 3]:
		AudioServer.set_bus_send(b, &"World")
	AudioServer.add_bus(bus + 4)                                # a voice through a police megaphone: thin and rough
	AudioServer.set_bus_name(bus + 4, "Megaphone")
	AudioServer.set_bus_send(bus + 4, &"Voices")
	var thin := AudioEffectBandPassFilter.new()
	thin.cutoff_hz = 1500.0
	thin.resonance = 0.8
	var rough := AudioEffectDistortion.new()
	rough.mode = AudioEffectDistortion.MODE_OVERDRIVE
	rough.drive = 0.55
	rough.post_gain = -6.0
	AudioServer.add_bus_effect(bus + 4, rough)
	AudioServer.add_bus_effect(bus + 4, thin)
	AudioServer.add_bus(bus + 5)
	AudioServer.set_bus_name(bus + 5, "Steps")
	AudioServer.set_bus_send(bus + 5, &"World")
	var echo := AudioEffectReverb.new()
	echo.wet = 0.0
	AudioServer.add_bus_effect(bus + 2, echo)
	# many shots or screams at once get no louder, only fuller
	for b: int in [bus, bus + 2]:
		var squeeze := AudioEffectCompressor.new()
		squeeze.threshold = -16.0
		squeeze.ratio = 6.0
		squeeze.attack_us = 200.0
		squeeze.release_ms = 180.0
		AudioServer.add_bus_effect(b, squeeze)
	var top := AudioEffectHardLimiter.new()
	top.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, top)
	var file := ConfigFile.new()
	if file.load(FILE) == OK or file.load(OS.get_user_data_dir().get_base_dir() + "/Town Square/settings.cfg") == OK:       # its name until December 2026
		had_file = true
		for key: String in KEYS:
			set(key, file.get_value("settings", key, get(key)))
	if look_v < 3:            # December 2026: the body camera is off unless they switch it on
		body_cam = 0
		look_v = 3
	apply()


## Now and then the graphics card refuses Vulkan when the game starts, and Godot falls back to its simplest renderer: jagged,
## flat and noisy. Start once more by itself; if that does not help, say so. True: this one is closing.
func _poor_start() -> bool:
	if not OS.has_feature("template") or DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return false
	if not "--again" in OS.get_cmdline_user_args():
		print("poor graphics: starting again")
		if OS.create_process(OS.get_executable_path(), ["--", "--again"]) > 0:
			get_tree().quit()
			return true
	OS.alert("Your graphics card did not start properly, so the game will look much worse than it should.\n\nRestart your PC. If that does not help, update your graphics driver.", "Human Brutalising Simulator")
	return false


## A sound that would go straight out goes through "World" instead.
func _to_world(node: Node) -> void:
	if node is AudioStreamPlayer3D or node is AudioStreamPlayer or node is AudioStreamPlayer2D:
		if node.bus == &"Master":
			node.bus = &"World"


func level() -> Level:
	for preset: int in PRESETS:
		if PRESETS[preset] == [_gore.blood, _gore.wounds, _gore.brains, _gore.limbs]:
			return preset as Level
	return Level.CUSTOM


func use_preset(preset: Level) -> void:
	if PRESETS.has(preset):
		blood = PRESETS[preset][0]
		wounds = PRESETS[preset][1]
		brains = PRESETS[preset][2]
		limbs = PRESETS[preset][3]


## 0 Potato to 4 Ultra, 5: mixed by hand.
func look_level() -> int:
	for i in LOOKS.size():
		if _look(i) == LOOK.map(func(key: String) -> Variant: return get(key)):
			return i
	return LOOKS.size()


func use_look(which: int) -> void:
	if which < LOOKS.size():
		for i in LOOK.size():
			set(LOOK[i], _look(which)[i])


## An RTX card gets DLSS where the others get FSR.
func _look(which: int) -> Array:
	var out: Array = LOOKS[which].duplicate()
	if Look.has_dlss():
		var screen := DisplayServer.screen_get_size()
		# DLSS from fewer pixels gets blocky on a small screen, and full resolution hardly costs anything there
		out[0] = {3: 7, 2: 6, 1: 4 if screen.x * screen.y <= 1920 * 1200 else 5}[out[0]]
	return out


func apply() -> void:
	RenderingServer.global_shader_parameter_set(&"depth_now", 1.0 if detail >= 0.8 else 0.0)      # bricks stick out, from Medium up
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Screams"), linear_to_db(maxf(screams, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Voices"), linear_to_db(maxf(voices, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Guns"), linear_to_db(maxf(guns, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Steps"), linear_to_db(maxf(steps, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Song"), linear_to_db(maxf(song_volume, 0.0001)))
	# "Outside" (town) is set by look/ambience.gd, which also turns it down indoors
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN) != fullscreen:
		DisplayServer.window_set_mode(mode)
	changed.emit()


func save() -> void:
	if keep_file:
		return
	var file := ConfigFile.new()
	for key: String in KEYS:
		file.set_value("settings", key, wanted(key))
	file.save(FILE)
