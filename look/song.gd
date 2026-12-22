class_name Song
extends AudioStreamPlayer
## The song from the first kill: time slows for a moment, then it drops, and it plays on and on.
## Chosen in the settings: the game's own (tools/make_soundtrack.py), or one of yours from music/ on this PC
## (never on GitHub, see .gitignore).

const OWN := ["Human Brutalising Simulator (made for the game)", "res://sounds/soundtrack.wav", 0.0]
const STARTS := {"jane": 11.0}          # where some of yours start, by the start of their file name
static var here: Song
var _started := false
var _playing := ""
var _from := 0.0


func _ready() -> void:
	here = self
	bus = &"Song"
	finished.connect(func() -> void: play(_from))
	Settings.changed.connect(_changed)


## [name, path, start] of every song there is to choose from.
static func choices() -> Array:
	var out := [OWN]
	for folder: String in [ProjectSettings.globalize_path("res://music"), OS.get_executable_path().get_base_dir().path_join("music")]:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		var names := Array(DirAccess.get_files_at(folder))
		names.sort()
		for name: String in names:
			if name.get_extension().to_lower() in ["mp3", "ogg"] and not out.any(func(c: Array) -> bool: return c[0] == name.get_basename().capitalize()):
				var start := 0.0
				for key: String in STARTS:
					if name.to_lower().begins_with(key):
						start = STARTS[key]
				out.append([name.get_basename().capitalize(), folder.path_join(name), start])
	return out


static func first_kill() -> void:
	if here and not here._started and Settings.music > 0:
		here._drop()


func _drop() -> void:
	_started = true
	var game := get_parent()
	if game.has_method("special"):
		game.special()
	await get_tree().create_timer(1.3, true, false, true).timeout     # once the slow motion is over
	if is_inside_tree():
		_changed()


func _changed() -> void:
	if not _started:
		return
	var all := choices()
	if Settings.music <= 0 or Settings.music > all.size():
		stop()
		_playing = ""
		return
	var pick: Array = all[Settings.music - 1]
	if pick[1] == _playing and playing:
		return
	_playing = pick[1]
	_from = pick[2]
	if pick[1].begins_with("res://"):
		stream = load(pick[1])
	elif pick[1].get_extension().to_lower() == "mp3":
		stream = AudioStreamMP3.load_from_file(pick[1])
	else:
		stream = AudioStreamOggVorbis.load_from_file(pick[1])
	play(_from)


## While it plays, the world is a little quieter.
func _process(delta: float) -> void:
	var world := AudioServer.get_bus_index(&"World")
	var goal := -8.0 if playing else 0.0
	AudioServer.set_bus_volume_db(world, move_toward(AudioServer.get_bus_volume_db(world), goal, delta * 12.0))


func _exit_tree() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"World"), 0.0)
	if here == self:
		here = null
