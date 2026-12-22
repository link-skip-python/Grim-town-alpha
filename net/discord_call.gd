class_name DiscordCall
extends CanvasLayer
## Who is in your Discord voice call, down the right side of the screen: their picture, their name, who is
## talking, who is muted, and for the people playing the game with you whether they are in the lobby or playing.
## Discord asks you once ("Human Brutalising Simulator wants to ...", Authorize); after that the game remembers. Needs the app's
## secret in net/discord_secret.txt, which never goes on GitHub; without it, or with Discord closed, no list.

const SCOPES := ["rpc", "rpc.voice.read"]
const REDIRECT := "http://localhost"
const TOKEN_FILE := "user://discord_token.cfg"
const ROW := 34

var me := ""                       # your Discord user id, once Discord said it
var _secret := ""
var _thread: Thread
var _lock := Mutex.new()
var _members := {}                 # user id -> {name, avatar, muted, deaf, talking}
var _channel := ""
var _quit := false
var _pinged := false
var _activity := {}
var _untold := false
var _changed := false
var _given_up := false             # you said no to the question, or the secret is wrong: not again this time
var _box: VBoxContainer
var _faces := {}                   # user id -> ImageTexture
var _asking := {}                  # user id -> HTTPRequest fetching the picture
var _rows := {}                    # user id -> row Control
var _look_again := 0.0


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	if FileAccess.file_exists("res://net/discord_secret.txt"):
		_secret = FileAccess.get_file_as_string("res://net/discord_secret.txt").strip_edges()
	_box = VBoxContainer.new()
	_box.anchor_left = 1.0
	_box.anchor_right = 1.0
	_box.anchor_top = 0.22
	_box.offset_left = -250
	_box.offset_right = -14
	_box.add_theme_constant_override("separation", 4)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_thread = Thread.new()
	_thread.start(_listen)


func _process(delta: float) -> void:
	var page: Control = get_tree().get_first_node_in_group("wide_page")      # the settings need the whole screen
	_box.visible = Settings.discord and Settings.discord_calls and not _members.is_empty() and not (page and page.is_visible_in_tree())
	_look_again -= delta
	_lock.lock()
	var changed := _changed
	_changed = false
	var members := _members.duplicate(true)
	_lock.unlock()
	if changed or _look_again <= 0.0:
		_look_again = 1.0                          # the lobby and playing change without Discord saying so
		_show(members)


## You are sharing your screen or camera in the call, as far as Discord tells the game.
func streaming() -> bool:
	_lock.lock()
	var on: bool = _members.has(me) and _members[me].stream
	_lock.unlock()
	return on


# -- the list --------------------------------------------------------------------------------------------

func _show(members: Dictionary) -> void:
	for id: String in _rows.keys():
		if not members.has(id):
			_rows[id].queue_free()
			_rows.erase(id)
	var order := members.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return (a == me) if (a == me) != (b == me) else str(members[a].name).naturalnocasecmp_to(members[b].name) < 0)
	for i in order.size():
		var id: String = order[i]
		if not _rows.has(id):
			_rows[id] = _row()
			_box.add_child(_rows[id])
		_box.move_child(_rows[id], i)
		_fill(_rows[id], id, members[id])


func _row() -> Control:
	var back := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.06, 0.62)
	style.set_corner_radius_all(6)
	style.content_margin_left = 5
	style.content_margin_right = 8
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	style.border_color = Color(0.25, 0.85, 0.35)
	back.add_theme_stylebox_override("panel", style)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 7)
	back.add_child(line)
	var face := TextureRect.new()
	face.name = "Face"
	face.custom_minimum_size = Vector2(ROW - 6, ROW - 6)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.material = _round()
	line.add_child(face)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -3)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	var who := Label.new()
	who.name = "Who"
	who.add_theme_font_size_override("font_size", 15)
	who.clip_text = true
	words.add_child(who)
	var doing := Label.new()
	doing.name = "Doing"
	doing.add_theme_font_size_override("font_size", 11)
	doing.add_theme_color_override("font_color", Color(0.62, 0.62, 0.62))
	words.add_child(doing)
	var mic := Label.new()
	mic.name = "Mic"
	mic.add_theme_font_size_override("font_size", 11)
	mic.add_theme_color_override("font_color", Color(0.95, 0.35, 0.32))
	line.add_child(mic)
	for part: Control in back.find_children("*", "Control", true, false):
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE        # clicks go to whatever lies under the list
	return back


func _fill(row: Control, id: String, m: Dictionary) -> void:
	var style: StyleBoxFlat = row.get_theme_stylebox("panel")
	style.set_border_width_all(2 if m.talking else 0)
	(row.find_child("Who", true, false) as Label).text = m.name
	(row.find_child("Who", true, false) as Label).add_theme_color_override("font_color", Color(0.55, 1.0, 0.6) if m.talking else Color(0.93, 0.92, 0.9))
	var doing := _doing(id)
	(row.find_child("Doing", true, false) as Label).text = doing
	(row.find_child("Doing", true, false) as Label).visible = doing != ""
	(row.find_child("Mic", true, false) as Label).text = "deafened" if m.deaf else "muted" if m.muted else ""
	(row.find_child("Face", true, false) as TextureRect).texture = _face(id, m.avatar)


## In the menu, in the lobby or playing: known for you, and for those in your game.
func _doing(id: String) -> String:
	var playing: bool = Discord.in_game()
	if id == me:
		return "Playing Human Brutalising Simulator" if playing else "In the Human Brutalising Simulator lobby" if Net.online else "In the Human Brutalising Simulator menu"
	if Net.online:
		for p: Dictionary in Net.players.values():
			if p.get("discord", "") == id:
				return "Playing Human Brutalising Simulator" if Net.playing else "In the Human Brutalising Simulator lobby"
	return ""


## Their Discord picture, fetched once from Discord's pictures.
func _face(id: String, avatar: String) -> Texture2D:
	if _faces.has(id):
		return _faces[id]
	if not _asking.has(id):
		var ask := HTTPRequest.new()
		add_child(ask)
		_asking[id] = ask
		ask.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
			var img := Image.new()
			if result == HTTPRequest.RESULT_SUCCESS and code == 200 and img.load_png_from_buffer(body) == OK:
				_faces[id] = ImageTexture.create_from_image(img)
			ask.queue_free())
		var url := "https://cdn.discordapp.com/avatars/%s/%s.png?size=64" % [id, avatar] if avatar != "" else \
			"https://cdn.discordapp.com/embed/avatars/%d.png" % ((id.to_int() >> 22) % 6)
		ask.request(url)
	return null


static var _circle: ShaderMaterial

static func _round() -> ShaderMaterial:
	if _circle == null:
		var s := Shader.new()
		s.code = "shader_type canvas_item;\nvoid fragment() { COLOR = texture(TEXTURE, UV); COLOR.a *= 1.0 - smoothstep(0.47, 0.5, distance(UV, vec2(0.5))); }"
		_circle = ShaderMaterial.new()
		_circle.shader = s
	return _circle


# -- talking to Discord, on its own thread (the pipe waits, the game must not) ----------------------------

## One connection for everything: Discord leaves the next ones hanging when a few come within a minute.
func _listen() -> void:
	while not _quit:
		var pipe := _open() if Settings.discord else null
		if pipe == null:
			_clear()
			_rest(15000 if Settings.discord else 1000)      # Discord is not running: look again later
			continue
		_lock.lock()
		_untold = true                            # what you are doing, for this connection too
		_lock.unlock()
		var signed := _wants_calls() and _sign_in(pipe)
		if signed:
			_send(pipe, 1, {"cmd": "SUBSCRIBE", "evt": "VOICE_CHANNEL_SELECT", "args": {}, "nonce": _nonce()})
			_send(pipe, 1, {"cmd": "GET_SELECTED_VOICE_CHANNEL", "args": {}, "nonce": _nonce()})
		while Settings.discord and (signed or not _wants_calls()):
			var got := _read(pipe)                # what Discord says from now on
			if got.is_empty():
				break
			_heard(pipe, got)
		_send(pipe, 2, {})
		pipe.close()
		_clear()
		_rest(5000)


func _wants_calls() -> bool:
	return Settings.discord_calls and _secret != "" and not _given_up


## What your profile should say; sent as soon as the connection is free.
func tell(activity: Dictionary) -> void:
	_lock.lock()
	_activity = activity
	_untold = true
	_lock.unlock()


func _tell_now(pipe: FileAccess) -> void:
	_lock.lock()
	var send := _untold and not _activity.is_empty()
	var activity := _activity
	_untold = false
	_lock.unlock()
	if send:
		_send(pipe, 1, {"cmd": "SET_ACTIVITY", "nonce": _nonce(), "args": {"pid": OS.get_process_id(), "activity": activity}})


func _heard(pipe: FileAccess, got: Dictionary) -> void:
	var data: Variant = got.get("data")
	var evt: Variant = got.get("evt")
	if got.get("cmd") == "GET_SELECTED_VOICE_CHANNEL":
		_in_channel(pipe, data if data is Dictionary else {})
	elif evt == "VOICE_CHANNEL_SELECT":
		_send(pipe, 1, {"cmd": "GET_SELECTED_VOICE_CHANNEL", "args": {}, "nonce": _nonce()})
	elif evt in ["VOICE_STATE_CREATE", "VOICE_STATE_UPDATE"] and data is Dictionary:
		_lock.lock()
		_members[str(data.user.id)] = _member(data)
		if str(data.user.id) == me:
			print("Discord: your voice state has ", _members[me].keys)      # does Discord say when you stream?
		_changed = true
		_lock.unlock()
	elif evt == "VOICE_STATE_DELETE" and data is Dictionary:
		_lock.lock()
		_members.erase(str(data.user.id))
		_changed = true
		_lock.unlock()
	elif evt in ["SPEAKING_START", "SPEAKING_STOP"] and data is Dictionary:
		_lock.lock()
		var id := str(data.get("user_id", ""))
		if _members.has(id):
			_members[id].talking = evt == "SPEAKING_START"
			_changed = true
		_lock.unlock()


## A new call (or none): everybody in it, and from now on what happens in it.
func _in_channel(pipe: FileAccess, channel: Dictionary) -> void:
	var events := ["VOICE_STATE_CREATE", "VOICE_STATE_UPDATE", "VOICE_STATE_DELETE", "SPEAKING_START", "SPEAKING_STOP"]
	if _channel != "":
		for e: String in events:
			_send(pipe, 1, {"cmd": "UNSUBSCRIBE", "evt": e, "args": {"channel_id": _channel}, "nonce": _nonce()})
	_lock.lock()
	_members.clear()
	_channel = str(channel.get("id", "")) if channel.get("id") != null else ""
	for state: Dictionary in channel.get("voice_states", []):
		_members[str(state.user.id)] = _member(state)
	_changed = true
	_lock.unlock()
	if _channel != "":
		for e: String in events:
			_send(pipe, 1, {"cmd": "SUBSCRIBE", "evt": e, "args": {"channel_id": _channel}, "nonce": _nonce()})


func _member(state: Dictionary) -> Dictionary:
	var user: Dictionary = state.get("user", {})
	var voice: Dictionary = state.get("voice_state", {})
	var name_: Variant = state.get("nick")
	if not name_ is String or name_ == "":
		name_ = user.get("global_name") if user.get("global_name") is String else user.get("username", "?")
	return {"name": str(name_).left(24), "avatar": str(user.get("avatar")) if user.get("avatar") is String else "",
		"muted": bool(voice.get("mute", false)) or bool(voice.get("self_mute", false)) or bool(state.get("mute", false)),
		"deaf": bool(voice.get("deaf", false)) or bool(voice.get("self_deaf", false)),
		"talking": false, "keys": voice.keys() + state.keys(),
		"stream": bool(voice.get("self_stream", false)) or bool(state.get("self_stream", false)) or bool(voice.get("self_video", false))}


func _clear() -> void:
	_lock.lock()
	_members.clear()
	_channel = ""
	_changed = true
	_lock.unlock()


## Allowed to read your calls: the saved key, a fresh one from the old, or Discord asks you once.
func _sign_in(pipe: FileAccess) -> bool:
	var saved := ConfigFile.new()
	saved.load(TOKEN_FILE)
	var token: String = saved.get_value("discord", "access", "")
	if token != "" and Time.get_unix_time_from_system() > float(saved.get_value("discord", "until", 0.0)) - 3600.0:
		token = _keep(_post({"grant_type": "refresh_token", "refresh_token": saved.get_value("discord", "refresh", "")}))
	if token != "" and _authenticate(pipe, token):
		return true
	_send(pipe, 1, {"cmd": "AUTHORIZE", "args": {"client_id": Discord.APP_ID, "scopes": SCOPES}, "nonce": _nonce()})
	var answer := _read(pipe)
	while answer.get("cmd") == "DISPATCH":
		answer = _read(pipe)
	if _quit or answer.is_empty():
		return false
	if answer.get("evt") == "ERROR" or not answer.get("data") is Dictionary or not answer.data.has("code"):
		_given_up = true                          # you said no: not asked again until the game starts again
		return false
	token = _keep(_post({"grant_type": "authorization_code", "code": answer.data.code, "redirect_uri": REDIRECT}))
	if token == "" or not _authenticate(pipe, token):
		_given_up = true
		push_warning("Discord: could not sign in for the call list")
		return false
	return true


func _authenticate(pipe: FileAccess, token: String) -> bool:
	_send(pipe, 1, {"cmd": "AUTHENTICATE", "args": {"access_token": token}, "nonce": _nonce()})
	var answer := _read(pipe)
	return answer.get("cmd") == "AUTHENTICATE" and answer.get("evt") != "ERROR"


## Keeps the key Discord gave (in your own settings folder) and returns it.
func _keep(answer: Dictionary) -> String:
	if not answer.has("access_token"):
		return ""
	var saved := ConfigFile.new()
	saved.set_value("discord", "access", answer.access_token)
	saved.set_value("discord", "refresh", answer.get("refresh_token", ""))
	saved.set_value("discord", "until", Time.get_unix_time_from_system() + float(answer.get("expires_in", 604800)))
	saved.save(TOKEN_FILE)
	return answer.access_token


## Asks discord.com for a key, straight from this thread.
func _post(fields: Dictionary) -> Dictionary:
	fields.client_id = Discord.APP_ID
	fields.client_secret = _secret
	var web := HTTPClient.new()
	if web.connect_to_host("discord.com", 443, TLSOptions.client()) != OK:
		return {}
	var waited := 0
	while web.get_status() in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING] and waited < 15000 and not _quit:
		web.poll()
		OS.delay_msec(20)
		waited += 20
	if web.get_status() != HTTPClient.STATUS_CONNECTED:
		return {}
	web.request(HTTPClient.METHOD_POST, "/api/oauth2/token", ["Content-Type: application/x-www-form-urlencoded", "User-Agent: HumanBrutalisingSimulator"], web.query_string_from_dict(fields))
	while web.get_status() == HTTPClient.STATUS_REQUESTING and waited < 30000 and not _quit:
		web.poll()
		OS.delay_msec(20)
		waited += 20
	var body := PackedByteArray()
	while web.get_status() == HTTPClient.STATUS_BODY and waited < 30000 and not _quit:
		web.poll()
		var chunk := web.read_response_body_chunk()
		if chunk.is_empty():
			OS.delay_msec(20)
			waited += 20
		body.append_array(chunk)
	var got: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not got is Dictionary or not got.has("access_token"):
		push_warning("Discord: no key (%d) %s" % [web.get_response_code(), body.get_string_from_utf8().left(200)])
		return {}
	return got


func _open() -> FileAccess:
	for i in 10:
		var pipe := FileAccess.open("\\\\?\\pipe\\discord-ipc-%d" % i, FileAccess.READ_WRITE)
		if pipe == null:
			continue
		_pinged = true                             # no ping before Discord has said hello
		if _send(pipe, 0, {"v": 1, "client_id": Discord.APP_ID}):
			var ready := _read(pipe)
			if ready.get("evt") == "READY":
				me = str(ready.data.user.id)
				_pinged = false
				return pipe
		pipe.close()
	return null


static func _nonce() -> String:
	return str(Time.get_ticks_usec()) + str(randi())


static func _send(pipe: FileAccess, op: int, what: Dictionary) -> bool:
	var body := JSON.stringify(what).to_utf8_buffer()
	pipe.store_32(op)
	pipe.store_32(body.size())
	pipe.store_buffer(body)
	pipe.flush()
	return pipe.get_error() == OK


## What Discord says next. A read waits until something comes, and the game could not close meanwhile. So there is
## always a ping on its way that Discord answers at once, and between two pings the game may stop.
func _read(pipe: FileAccess) -> Dictionary:
	while not _quit:
		if not _pinged:
			_pinged = _send(pipe, 3, {"n": 1})
			if not _pinged:
				return {}
		var op := pipe.get_32()
		var size := pipe.get_32()
		if pipe.get_error() != OK or size <= 0 or size > 1048576:
			return {}
		var got: Variant = JSON.parse_string(pipe.get_buffer(size).get_string_from_utf8())
		if op == 4:                                # the answer: nothing (more) to tell
			_pinged = false
			_tell_now(pipe)
			OS.delay_msec(50)
		elif op == 3 and got is Dictionary:
			_send(pipe, 4, got)
		elif op == 2 or not got is Dictionary:
			return {}
		elif got.get("cmd") == "SET_ACTIVITY":
			if got.get("evt") == "ERROR":
				push_warning("Discord: " + str(got.get("data")))
		else:
			return got
	return {}


func _rest(msec: int) -> void:
	var until := Time.get_ticks_msec() + msec
	while not _quit and Time.get_ticks_msec() < until:
		OS.delay_msec(50)


## The game closes. False: the thread still waits for Discord.
func stop() -> bool:
	_quit = true
	for i in 40:
		if _thread == null or not _thread.is_alive():
			break
		OS.delay_msec(25)
	if _thread == null:
		return true
	if _thread.is_alive():
		return false
	_thread.wait_to_finish()
	_thread = null
	return true
