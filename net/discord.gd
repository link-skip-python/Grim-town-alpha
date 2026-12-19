extends Node
## Discord Rich Presence: your Discord profile says you are playing Grimtown, on which map, alone or with
## how many, and for how long. Talks to the Discord app on this PC through its local pipe; when Discord is not
## running, or the setting is off, nothing happens and the game does not notice.

const APP_ID := "1583637517629001910"   # Grimtown on discord.com/developers/applications
const EVERY := 5.0                 # seconds between looks at what you are doing

var _thread: Thread
var _lock := Mutex.new()
var _wanted := {}                  # the newest activity to send; the thread takes it
var _quit := false
var _shown := ""                   # what Discord was last told, as JSON
var _since := 0                    # when this game started, for the time played
var _wait := 1.0
var call: DiscordCall           # who is in your voice call, down the side


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(StreamSafe.new())            # F8 works without Discord too
	if APP_ID == "" or OS.get_name() != "Windows" or DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_thread = Thread.new()
	_thread.start(_talk)
	call = DiscordCall.new()
	add_child(call)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	var activity := _activity() if Settings.discord else {}
	var said := JSON.stringify(activity)
	if said == _shown:
		return
	_shown = said
	_lock.lock()
	_wanted = {"activity": activity}
	_lock.unlock()


## The town is there and you are in it (the game runs inside the menu's scene).
static func in_game() -> bool:
	return is_instance_valid(Room.game) and Room.game.get("ready_to_play") == true


## What you are doing now, as Discord wants it.
func _activity() -> Dictionary:
	var playing := in_game()
	if not playing:
		_since = 0
		return {"details": "In the menu", "assets": {"large_image": "grimtown", "large_text": "Grimtown"}}
	if _since == 0:
		_since = int(Time.get_unix_time_from_system())
	var place: String = "The Grimtown Butcher" if Butcher.on and not Net.online else Town.MAPS.get(Town.kind, ["Grimtown"])[0]
	var who := "Multiplayer" if Net.online else "Alone"
	var out := {"details": place, "state": who, "timestamps": {"start": _since},
		"assets": {"large_image": "grimtown", "large_text": "Grimtown"}}
	if Net.online:
		out.party = {"size": [Net.players.size(), Net.MAX_PLAYERS]}
	return out


## On its own thread: the pipe waits for answers, and the game must not.
func _talk() -> void:
	var pipe: FileAccess = null
	while not _quit:
		if pipe == null:
			pipe = _connect()
			if pipe == null:
				for i in 150:                     # Discord is not running: look again in 15 s
					if _quit:
						return
					OS.delay_msec(100)
				continue
			_lock.lock()
			_wanted = {"activity": JSON.parse_string(_shown) if _shown != "" else {}}   # tell the new pipe too
			_lock.unlock()
		_lock.lock()
		var send := _wanted
		_wanted = {}
		_lock.unlock()
		if send.is_empty():
			OS.delay_msec(100)
			continue
		var activity: Dictionary = send.activity
		var frame := {"cmd": "SET_ACTIVITY", "nonce": str(Time.get_ticks_usec()),
			"args": {"pid": OS.get_process_id(), "activity": activity if not activity.is_empty() else null}}
		if not _send(pipe, 1, frame) or _read(pipe).is_empty():
			pipe = null                           # Discord closed: start again
	if pipe:
		_send(pipe, 2, {})
		pipe.close()


func _connect() -> FileAccess:
	for i in 10:
		var pipe := FileAccess.open("\\\\?\\pipe\\discord-ipc-%d" % i, FileAccess.READ_WRITE)     # Godot opens a pipe by this name only
		if pipe == null:
			continue
		if _send(pipe, 0, {"v": 1, "client_id": APP_ID}):
			var ready := _read(pipe)
			if ready.get("evt") == "READY":
				return pipe
		pipe.close()
	return null


func _send(pipe: FileAccess, op: int, what: Dictionary) -> bool:
	var body := JSON.stringify(what).to_utf8_buffer()
	pipe.store_32(op)
	pipe.store_32(body.size())
	pipe.store_buffer(body)
	pipe.flush()
	return pipe.get_error() == OK


func _read(pipe: FileAccess) -> Dictionary:
	var op := pipe.get_32()
	var size := pipe.get_32()
	if pipe.get_error() != OK or size <= 0 or size > 65536:
		return {}
	var got: Variant = JSON.parse_string(pipe.get_buffer(size).get_string_from_utf8())
	if op == 2 or not got is Dictionary:      # closed, with the reason
		if got is Dictionary:
			push_warning("Discord: %s" % got.get("message", ""))
		return {}
	return got


func _exit_tree() -> void:
	if _thread:
		_quit = true
		_thread.wait_to_finish()
