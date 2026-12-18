class_name Voice
extends AudioStreamPlayer3D
## Somebody's voice: one of twelve British ones (tools/make_voices.py), all lines of it in one file.

static var lines := {}          # kind -> texts, also "names"
static var _all := []           # number -> {sex, lines: kind -> [from, how long, mouth]}
static var _streams := {}
static var _talking := 0

var number := 0
var _from := 0.0
var _long := 0.0
var _mouth := ""
var _then := []                 # what comes after it
var _counted := false
var megaphone := false          # the next line goes through a police megaphone


static func learn() -> void:
	if lines.is_empty():
		lines = JSON.parse_string(FileAccess.get_file_as_string("res://voices/lines.json"))
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://voices/voices.json"))
		lines.names = Array(Npc.NAMES.female + Npc.NAMES.male).map(func(n: String) -> String: return n + "!")


## Which of the twelve: always the same for the same person.
func choose(sex: String, who: int) -> void:
	learn()
	number = posmod(who * 5 + 1, 6) + (0 if sex == "female" else 6)
	unit_size = 5.0
	max_db = 3.0
	max_distance = 60.0
	attenuation_filter_cutoff_hz = 9000.0
	bus = &"Voices"
	set_process(false)


## Too many at once is only noise.
static func busy() -> bool:
	return _talking >= 4


## Say it, after what they are saying now if `after`. Returns how long it takes.
func say(kind: String, which: int, loud := 0.0, after := false) -> float:
	var known: Array = _all[number].lines.get(kind, [])
	if which < 0 or which >= known.size():
		return 0.0
	if after and is_processing():
		_then = [kind, which, loud]
		return known[which][1]
	if not _streams.has(number):
		_streams[number] = load("res://voices/%d.ogg" % number)
	stream = _streams[number]
	_from = known[which][0]
	_long = known[which][1]
	_mouth = known[which][2]
	_then = []
	volume_db = loud + (4.0 if megaphone else 0.0)
	bus = &"Megaphone" if megaphone else &"Voices"
	unit_size = 14.0 if megaphone else 5.0
	megaphone = false
	play(_from)
	if not _counted:
		_counted = true
		_talking += 1
	set_process(true)
	return _long


func hush() -> void:
	_then = []
	stop()
	set_process(false)
	_long = 0.0
	if _counted:
		_counted = false
		_talking -= 1


func _exit_tree() -> void:
	hush()


func _process(_delta: float) -> void:
	if playing and get_playback_position() - _from < _long + 0.02 and get_playback_position() >= _from - 0.1:
		return
	if _then:
		var next := _then
		say(next[0], next[1], next[2])
	else:
		hush()


## How open the mouth is right now.
func mouth() -> float:
	if not is_processing():
		return 0.0
	var at := int((get_playback_position() + AudioServer.get_time_since_last_mix() - _from) * 25.0)
	if at < 0 or at >= _mouth.length():
		return 0.0
	return (_mouth.unicode_at(at) - 97) / 25.0
