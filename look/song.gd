class_name Song
extends AudioStreamPlayer
## Your own song, from music/ on this PC (never on GitHub, see .gitignore). At the first kill time slows for a
## moment, then it drops at START and plays on and on, from START again each time.

const START := 11.0
static var here: Song
var _started := false


func _ready() -> void:
	here = self
	bus = &"Song"
	volume_db = 0.0
	Settings.changed.connect(func() -> void:
		if not Settings.song and playing:
			stop()
		elif Settings.song and _started and not playing and stream:
			play(START))


## The first song in music/, next to the project or next to the game.
static func file() -> String:
	for folder: String in [ProjectSettings.globalize_path("res://music"), OS.get_executable_path().get_base_dir().path_join("music")]:
		var names := DirAccess.get_files_at(folder)
		for name: String in names:
			if name.get_extension().to_lower() in ["mp3", "ogg"]:
				return folder.path_join(name)
	return ""


static func first_kill() -> void:
	if here and not here._started and Settings.song:
		here._drop()


func _drop() -> void:
	_started = true
	var path := file()
	if path == "":
		return
	var song: AudioStream
	if path.get_extension().to_lower() == "mp3":
		var mp3 := AudioStreamMP3.load_from_file(path)
		mp3.loop = true
		mp3.loop_offset = START
		song = mp3
	else:
		var ogg := AudioStreamOggVorbis.load_from_file(path)
		ogg.loop = true
		ogg.loop_offset = START
		song = ogg
	stream = song
	var game := get_parent()
	if game.has_method("special"):
		game.special()
	await get_tree().create_timer(1.3, true, false, true).timeout     # once the slow motion is over
	if is_inside_tree() and Settings.song:
		play(START)


## While it plays, the world is a little quieter.
func _process(delta: float) -> void:
	var world := AudioServer.get_bus_index(&"World")
	var goal := -8.0 if playing else 0.0
	AudioServer.set_bus_volume_db(world, move_toward(AudioServer.get_bus_volume_db(world), goal, delta * 12.0))


func _exit_tree() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"World"), 0.0)
	if here == self:
		here = null
