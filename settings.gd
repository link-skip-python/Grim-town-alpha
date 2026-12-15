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

const KEYS := ["blood", "wounds", "brains", "limbs", "screen_blood", "volume", "screams", "mouse", "fullscreen", "player_name", "head", "clothes"]

var blood := true         # sprays, stains and puddles
var wounds := true        # bullet holes that you can see through
var brains := true        # headshots
var limbs := true         # limbs come off, bodies burst open
var screen_blood := true  # drops on the screen
var volume := 0.8
var screams := 0.8
var mouse := 1.0
var fullscreen := false
var player_name := ""     # in games with others
var head := "Male_Adult_05"
var clothes := "Male_Adult_05"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "Screams")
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


func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Screams"), linear_to_db(maxf(screams, 0.0001)))
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN) != fullscreen:
		DisplayServer.window_set_mode(mode)
	changed.emit()


func save() -> void:
	var file := ConfigFile.new()
	for key: String in KEYS:
		file.set_value("settings", key, get(key))
	file.save(FILE)
