extends Node
## Discord Rich Presence: your Discord profile says you are playing Human Brutalising Simulator, on which map, alone or with
## how many, and for how long. DiscordCall talks to the Discord app on this PC; when Discord is not running, or the
## setting is off, nothing happens and the game does not notice.

const APP_ID := "1583637517629001910"   # the game on discord.com/developers/applications
const EVERY := 5.0                 # seconds between looks at what you are doing
const AGAIN := 6                   # after so many looks Discord is told again, also without news: it drops one sometimes

var _shown := ""                   # what Discord was last told, as JSON
var _since := 0                    # when this game started, for the time played
var _wait := 1.0
var _looks := 0                    # since Discord was last told
var call: DiscordCall           # who is in your voice call, down the side


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(StreamSafe.new())            # F8 works without Discord too
	var testing := Array(OS.get_cmdline_args()).any(func(a: String) -> bool: return a.contains("res://tools/")) and not OS.has_environment("GRIM_DISCORD")
	if testing or APP_ID == "" or OS.get_name() != "Windows" or DisplayServer.get_name() == "headless":
		set_process(false)
		return
	call = DiscordCall.new()
	add_child(call)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	var activity := _activity() if Settings.discord else {}
	var said := JSON.stringify(activity)
	_looks += 1
	if said == _shown and _looks < AGAIN:
		return
	_looks = 0
	_shown = said
	call.tell(activity)


## The town is there and you are in it (the game runs inside the menu's scene).
static func in_game() -> bool:
	return is_instance_valid(Room.game) and Room.game.get("ready_to_play") == true


## What you are doing now, as Discord wants it.
func _activity() -> Dictionary:
	var playing := in_game()
	if not playing:
		_since = 0
		return {"details": "In the menu", "assets": {"large_image": "grimtown", "large_text": "Human Brutalising Simulator"}}
	if _since == 0:
		_since = int(Time.get_unix_time_from_system())
	var place: String = "The Butcher" if Butcher.on and not Net.online else "Zombies" if Zombies.on and not Net.online else Town.MAPS.get(Town.kind, ["Human Brutalising Simulator"])[0]
	var who := "Multiplayer" if Net.online else "Alone"
	var out := {"details": place, "state": who, "timestamps": {"start": _since},
		"assets": {"large_image": "grimtown", "large_text": "Human Brutalising Simulator"}}
	if Net.online:
		out.party = {"size": [Net.players.size(), Net.MAX_PLAYERS]}
	return out


func _exit_tree() -> void:
	if call and not call.stop():
		# Discord does not answer and the thread waits for it: Windows would keep the game open behind your back
		Stream.stop()
		Net.leave()
		OS.kill(OS.get_process_id())
