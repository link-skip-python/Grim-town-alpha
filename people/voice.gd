class_name Voice
extends AudioStreamPlayer3D
## Somebody's voice: one of twenty-four British ones (tools/make_voices.py), all lines of it in one file. Each voice
## says only some of the lines, so that no two people sound like they read the same script.

const COUNT := 24
static var lines := {}          # kind -> texts, also "names"
static var tags := {}           # kind -> for each text, when it fits: [] always, or ["night", "kind", "gun", "@work"...]
static var _all := []           # number -> {sex, lines: kind -> for each text [from, how long, mouth], or null if not this voice
static var _recent: Array[String] = []  # what the town said lately: nobody repeats it soon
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
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://voices/lines.json"))
		var tag := RegEx.create_from_string("^\\[([^\\]]+)\\] *")
		for kind: String in raw:
			var texts := []
			var when := []
			for text: String in raw[kind]:
				var got: Array[String] = []
				var found := tag.search(text)
				while found:
					got.append(found.get_string(1))
					text = text.substr(found.get_end())
					found = tag.search(text)
				texts.append(text)
				when.append(got)
			lines[kind] = texts
			tags[kind] = when
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://voices/voices.json"))
		lines.names = Array(Npc.NAMES.female + Npc.NAMES.male).map(func(n: String) -> String: return n + "!")


## Which of the twenty-four: always the same for the same person.
func choose(sex: String, who: int) -> void:
	learn()
	var k := posmod(who * 7 + 1, 12)
	number = (k if k < 6 else k + 6) + (0 if sex == "female" else 6)
	unit_size = 5.0
	max_db = 3.0
	max_distance = 60.0
	attenuation_filter_cutoff_hz = 9000.0
	bus = &"Voices"
	set_process(false)


## Which lines of this kind this voice has and that fit now. `now` holds what is true (night, kind, gun, mate...),
## and "@": the topic of the question being answered, if any;
## the ones made for this very moment come first when there are any. -1 if nothing fits.
func pick(kind: String, now: Dictionary) -> int:
	var known: Array = _all[number].lines.get(kind, []) if number < _all.size() and _all[number] else []
	var fitting: Array[int] = []
	var plain: Array[int] = []
	var when: Array = tags.get(kind, [])
	for again in 2:                 # the second time also what was said lately, if that is all there is
		for i in mini(known.size(), when.size()):
			if known[i] == null or (again == 0 and (kind + str(i)) in _recent):
				continue
			var ok := true
			for t: String in when[i]:
				if (now.get("@", t) != t) if t.begins_with("@") else not now.has(t):
					ok = false
					break
			if ok:
				(fitting if when[i].size() else plain).append(i)
		if fitting.size() or plain.size():
			break
	var which := -1
	if fitting.size() and (plain.is_empty() or randf() < 0.65):
		which = fitting.pick_random()
	elif plain.size():
		which = plain.pick_random()
	if which >= 0:
		_recent.append(kind + str(which))
		if _recent.size() > 80:
			_recent.pop_front()
	return which


## The weapon somebody sees in the hands of the one who has it, as the lines name it.
static func weapon_tag(w: int) -> String:
	match w:
		Weapon.PISTOL, Weapon.SHOTGUN, Weapon.RIFLE, Weapon.SMG, Weapon.REVOLVER, Weapon.SNIPER, Weapon.MG:
			return "gun"
		Weapon.KNIFE, Weapon.AXE:
			return "blade"
		Weapon.BAT, Weapon.SPIKED:
			return "bat"
		Weapon.SAW:
			return "saw"
		Weapon.FLAMER:
			return "fire"
		Weapon.RPG, Weapon.GRENADE:
			return "boom"
		Weapon.TASER:
			return "taser"
		Weapon.FIST:
			return "fist"
	return ""


## Too many at once is only noise.
static func busy() -> bool:
	return _talking >= 4


## Say it, after what they are saying now if `after`. Returns how long it takes.
func say(kind: String, which: int, loud := 0.0, after := false) -> float:
	var known: Array = _all[number].lines.get(kind, [])
	if which < 0 or which >= known.size() or known[which] == null:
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
