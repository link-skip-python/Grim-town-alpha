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

const LOOK := ["upscaling", "bounce", "detail", "shadows", "mirrors", "beams", "lens", "depth_blur"]
const LOOKS := [          # Potato, Low, Medium, High, Ultra
	[3, 0, 0.4, 0, false, false, false, false],
	[3, 0, 0.6, 1, false, false, true, false],
	[2, 0, 0.8, 2, true, false, true, true],
	[1, 0, 1.0, 3, true, true, true, true],
	[1, 1, 2.0, 3, true, true, true, true],
]

const KEYS := ["map", "shadows", "mirrors", "blood", "wounds", "brains", "limbs", "screen_blood", "slow_motion", "upscaling", "bounce", "detail", "beams", "lens", "depth_blur", "show_fps", "volume", "screams", "voices", "subtitles", "mouse", "movement", "police", "cant_die", "fullscreen", "player_name", "head", "clothes"]

var map := "town"         # where to play next
var blood := true         # sprays, stains and puddles
var wounds := true        # bullet holes that you can see through
var brains := true        # headshots
var limbs := true         # limbs come off, bodies burst open
var screen_blood := true  # drops on the screen
var slow_motion := true   # time slows down for the worst hits
var upscaling := 1        # 0 sharp edges without it, 1 to 3 FSR 2 from fewer and fewer pixels
var bounce := 0           # light that bounces: 0 from what is on the screen, 1 everywhere (SDFGI)
var detail := 1.0         # how far away things keep their detail
var shadows := 3          # 0 none, 1 to 3 sharper
var mirrors := true       # wet ground and blood reflect, corners are darker
var beams := true         # sunbeams in the air
var lens := true          # glare and dirt on the lens
var depth_blur := true    # the background blurs when you aim
var show_fps := false
var volume := 0.8
var screams := 0.8
var voices := 0.9
var subtitles := true     # what people say, above their heads
var mouse := 1.0
var movement := 1.0       # how much the camera moves along with every step
var police := true        # they come when somebody calls them
var cant_die := false     # still hurts, never kills: only when playing alone
var fullscreen := false
var player_name := ""     # in games with others
var head := "Male_Adult_05"
var clothes := "Male_Adult_05"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "Screams")
	AudioServer.add_bus(bus + 1)
	AudioServer.set_bus_name(bus + 1, "Voices")
	var file := ConfigFile.new()
	if file.load(FILE) == OK:
		for key: String in KEYS:
			set(key, file.get_value("settings", key, get(key)))
	apply()


func level() -> Level:
	for preset: int in PRESETS:
		if PRESETS[preset] == [blood, wounds, brains, limbs]:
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
		if LOOKS[i] == LOOK.map(func(key: String) -> Variant: return get(key)):
			return i
	return LOOKS.size()


func use_look(which: int) -> void:
	if which < LOOKS.size():
		for i in LOOK.size():
			set(LOOK[i], LOOKS[which][i])


func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Screams"), linear_to_db(maxf(screams, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Voices"), linear_to_db(maxf(voices, 0.0001)))
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN) != fullscreen:
		DisplayServer.window_set_mode(mode)
	changed.emit()


func save() -> void:
	var file := ConfigFile.new()
	for key: String in KEYS:
		file.set_value("settings", key, get(key))
	file.save(FILE)
