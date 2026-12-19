class_name Tunnel
extends Node
## A way into this PC's game from anywhere: Cloudflare's quick tunnel (cloudflared, no account), for as long as the
## game is hosted. `code` is the first part of the link it gets; friends type it in and need only the game.

signal changed

var port := 0
var code := ""
var trouble := ""
var _pid := 0
var _pipes := {}
var _said := ""
var _since := 0.0
var _name := ""                        # the link's first part, before everybody can find it
var _ask: HTTPRequest
var _ask_again := 0.0


static func program() -> String:
	for place: String in [OS.get_environment("ProgramFiles(x86)") + "/cloudflared/cloudflared.exe", OS.get_environment("ProgramFiles") + "/cloudflared/cloudflared.exe",
			OS.get_environment("LOCALAPPDATA") + "/Microsoft/WinGet/Links/cloudflared.exe"]:
		if FileAccess.file_exists(place):
			return place
	return ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pipes = OS.execute_with_pipe(program(), ["tunnel", "--no-autoupdate", "--url", "http://127.0.0.1:%d" % port], false) if program() != "" else {}
	_pid = _pipes.get("pid", 0)
	if _pid == 0:
		_fail.call_deferred("Could not start cloudflared, so only friends on your network can join.")


func _process(delta: float) -> void:
	if _pid == 0:
		return
	_since += delta
	var got: PackedByteArray = _pipes.stderr.get_buffer(4096)      # always read: a full pipe would stop it
	if code == "":
		_said += got.get_string_from_utf8()
		var link := RegEx.create_from_string("https://([a-z0-9-]+)\\.trycloudflare\\.com").search(_said)
		if _name == "" and link and link.get_string(1) != "api" and "Registered tunnel connection" in _said:
			_name = link.get_string(1)
			_ask = HTTPRequest.new()
			_ask.timeout = 4.0
			_ask.request_completed.connect(_known)
			add_child(_ask)
		if _name != "":
			_ask_again -= delta
			if _ask_again < 0.0 and _ask.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
				_ask_again = 1.5
				_ask.request("https://cloudflare-dns.com/dns-query?type=A&name=%s.trycloudflare.com" % _name, ["Accept: application/dns-json"])
			if _since > 30.0:                # could not be asked: it will be there by now
				_ready_now()
		elif _since > 40.0 and trouble == "":
			_fail("Cloudflare did not answer, so only friends on your network can join.")
	if not OS.is_process_running(_pid):
		_pid = 0
		code = ""
		_fail("The internet link closed. Open the lobby again for a new code.")


## A new name takes Cloudflare some ten seconds, and a PC that looks too early remembers for minutes that it does not
## exist. So the code is shown only when the name is there, asked over the web and not through this PC's own lookup.
func _known(_result: int, _status: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var got: Variant = JSON.parse_string(body.get_string_from_utf8()) if not body.is_empty() else null
	if got is Dictionary and got.get("Status") == 0.0 and not (got.get("Answer", []) as Array).is_empty():
		_ready_now()


func _ready_now() -> void:
	if code == "" and _pid:
		code = _name
		changed.emit()


func _fail(why: String) -> void:
	trouble = why
	changed.emit()


func close() -> void:
	if _pid:
		OS.kill(_pid)
		_pid = 0


func _exit_tree() -> void:
	close()
