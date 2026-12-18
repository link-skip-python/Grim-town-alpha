extends Node
## Stream the game to a phone's web browser, and take its touches back as a controller.
## A small web server in the game: GET / is the page (stream/page.html), /ws a WebSocket that sends the picture as JPEG
## and the sound as 16-bit samples, and receives the sticks and buttons. The link holds a code: without it, nothing.
## For somebody far away, cloudflared (if installed) makes a public https link to it.

signal changed

const PORT := 8765
const WIDTH := 960                    # the picture sent, 16:9
const RATE := 22050                   # sound sent, mono
const GUID := "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"

var running := false
var code := ""
var link := ""                        # the public link, once the tunnel has one
var local_link := ""
var viewers := 0
var quality := 0.55

var _server := TCPServer.new()
var _waiting: Array[Dictionary] = []  # connections still sending their request
var _sockets: Array[Dictionary] = []  # {peer, buffer, acked, sent}
var _page := ""
var _capture: AudioEffectCapture
var _tunnel := {}                     # what OS.execute_with_pipe gave
var _tunnel_text := ""
var _next_frame := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func start() -> void:
	if running:
		return
	if _server.listen(PORT) != OK:
		push_warning("stream: port %d is taken" % PORT)
		return
	running = true
	code = ""
	var letters := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	for i in 6:
		code += letters[randi() % letters.length()]
	_page = FileAccess.get_file_as_string("res://stream/page.html")
	local_link = "http://%s:%d/?k=%s" % [_lan_address(), PORT, code]
	_capture = AudioEffectCapture.new()
	_capture.buffer_length = 0.5
	AudioServer.add_bus_effect(0, _capture)
	_open_tunnel()
	changed.emit()


func stop() -> void:
	if not running:
		return
	running = false
	for s: Dictionary in _sockets + _waiting:
		s.peer.disconnect_from_host()
	_sockets.clear()
	_waiting.clear()
	_server.stop()
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _capture:
			AudioServer.remove_bus_effect(0, i)
			break
	_capture = null
	if _tunnel.has("pid"):
		OS.kill(_tunnel.pid)
	_tunnel = {}
	link = ""
	viewers = 0
	Pad.virtual_off()
	changed.emit()


func _exit_tree() -> void:
	stop()


func _lan_address() -> String:
	for a: String in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."):
			return a
	return "127.0.0.1"


## cloudflared's quick tunnel: a public https link without an account, for as long as the game streams.
func _open_tunnel() -> void:
	var exe := ""
	for place: String in [OS.get_environment("ProgramFiles") + "/cloudflared/cloudflared.exe", OS.get_environment("ProgramFiles(x86)") + "/cloudflared/cloudflared.exe",
			OS.get_environment("LOCALAPPDATA") + "/Microsoft/WinGet/Links/cloudflared.exe"]:
		if FileAccess.file_exists(place):
			exe = place
	if exe == "":
		return
	_tunnel = OS.execute_with_pipe(exe, ["tunnel", "--no-autoupdate", "--url", "http://localhost:%d" % PORT], false)


func _process(delta: float) -> void:
	if not running:
		return
	_read_tunnel()
	while _server.is_connection_available():
		var peer := _server.take_connection()
		peer.set_no_delay(true)
		_waiting.append({"peer": peer, "text": PackedByteArray(), "since": 0.0})
	for w: Dictionary in _waiting.duplicate():
		w.since += delta
		var peer: StreamPeerTCP = w.peer
		peer.poll()
		var n := peer.get_available_bytes()
		if n > 0:
			w.text.append_array(peer.get_data(n)[1])
		var text: String = w.text.get_string_from_utf8()
		if text.contains("\r\n\r\n"):
			_waiting.erase(w)
			_answer(peer, text)
		elif w.since > 5.0 or peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_waiting.erase(w)
			peer.disconnect_from_host()
	for s: Dictionary in _sockets.duplicate():
		_read_socket(s)
	if _sockets.size() != viewers:
		viewers = _sockets.size()
		if viewers == 0:
			Pad.virtual_off()
		changed.emit()
	if _sockets.is_empty():
		if _capture:
			_capture.clear_buffer()
		return
	_send_sound()
	_next_frame -= delta
	if _next_frame <= 0.0:
		_next_frame = 1.0 / 30.0
		_send_picture()


func _read_tunnel() -> void:
	if link or not _tunnel.has("stderr"):
		return
	var pipe: FileAccess = _tunnel.stderr
	var got := pipe.get_buffer(4096)
	if got.is_empty():
		return
	_tunnel_text += got.get_string_from_utf8()
	var found := RegEx.create_from_string("https://[a-z0-9-]+\\.trycloudflare\\.com").search(_tunnel_text)
	if found:
		link = found.get_string() + "/?k=" + code
		changed.emit()


func _answer(peer: StreamPeerTCP, request: String) -> void:
	var first := request.get_slice("\r\n", 0)
	var path := first.get_slice(" ", 1)
	var headers := {}
	for line: String in request.split("\r\n").slice(1):
		if line.contains(":"):
			headers[line.get_slice(":", 0).strip_edges().to_lower()] = line.substr(line.find(":") + 1).strip_edges()
	if path.begins_with("/ws") and headers.get("upgrade", "").to_lower() == "websocket":
		if not path.contains("k=" + code):
			_send_http(peer, "403 Forbidden", "text/plain", "Wrong code".to_utf8_buffer())
			return
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA1)
		ctx.update((headers.get("sec-websocket-key", "") + GUID).to_utf8_buffer())
		var accept := Marshalls.raw_to_base64(ctx.finish())
		peer.put_data(("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: %s\r\n\r\n" % accept).to_utf8_buffer())
		_sockets.append({"peer": peer, "buffer": PackedByteArray(), "waiting": 0, "out": PackedByteArray()})
		return
	if path == "/" or path.begins_with("/?"):
		_send_http(peer, "200 OK", "text/html; charset=utf-8", _page.to_utf8_buffer())
	else:
		_send_http(peer, "404 Not Found", "text/plain", "Not here".to_utf8_buffer())


func _send_http(peer: StreamPeerTCP, status: String, type: String, body: PackedByteArray) -> void:
	peer.put_data(("HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n" % [status, type, body.size()]).to_utf8_buffer())
	peer.put_data(body)
	peer.disconnect_from_host()


# -- WebSocket frames -----------------------------------------------------------------------------

func _frame(kind: int, data: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray([0x80 | kind])
	var n := data.size()
	if n < 126:
		out.append(n)
	elif n < 65536:
		out.append_array([126, n >> 8, n & 255])
	else:
		out.append(127)
		for i in 8:
			out.append((n >> (8 * (7 - i))) & 255)
	out.append_array(data)
	return out


func _read_socket(s: Dictionary) -> void:
	var peer: StreamPeerTCP = s.peer
	peer.poll()
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_sockets.erase(s)
		return
	_flush(s)
	var n := peer.get_available_bytes()
	if n > 0:
		s.buffer.append_array(peer.get_data(n)[1])
	while true:
		var b: PackedByteArray = s.buffer
		if b.size() < 2:
			return
		var kind := b[0] & 15
		var size := b[1] & 127
		var at := 2
		if size == 126:
			if b.size() < 4:
				return
			size = (b[2] << 8) | b[3]
			at = 4
		elif size == 127:
			_sockets.erase(s)        # nothing from the page is that big
			peer.disconnect_from_host()
			return
		var masked := (b[1] & 128) != 0
		if b.size() < at + (4 if masked else 0) + size:
			return
		var mask := b.slice(at, at + 4) if masked else PackedByteArray([0, 0, 0, 0])
		at += 4 if masked else 0
		var data := b.slice(at, at + size)
		for i in data.size():
			data[i] ^= mask[i % 4]
		s.buffer = b.slice(at + size)
		if kind == 8:
			_sockets.erase(s)
			peer.disconnect_from_host()
			return
		if kind == 9:
			_queue(s, _frame(10, data))
		elif kind == 1:
			_command(s, data.get_string_from_utf8())


## What the page sends: sticks, buttons, taps, and "got it" for each picture.
func _command(s: Dictionary, text: String) -> void:
	var m: Variant = JSON.parse_string(text)
	if not m is Dictionary:
		return
	match str(m.get("t", "")):
		"ok":
			s.waiting = maxi(0, int(s.waiting) - 1)
		"sticks":
			Pad.virtual_sticks(Vector2(float(m.get("lx", 0)), float(m.get("ly", 0))), Vector2(float(m.get("rx", 0)), float(m.get("ry", 0))))
		"look":                  # a swipe, like Roblox: the camera turns with the finger
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				var move := InputEventMouseMotion.new()
				move.relative = Vector2(float(m.get("dx", 0)), float(m.get("dy", 0))) * 2.2
				move.position = get_viewport().get_visible_rect().size / 2
				Input.parse_input_event(move)
		"btn":
			Pad.virtual_button(str(m.get("b", "")), bool(m.get("d", false)))
		"tap":
			var size := get_viewport().get_visible_rect().size
			var at := Vector2(float(m.get("x", 0.5)), float(m.get("y", 0.5))) * size
			for down: bool in [true, false]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = down
				click.position = at
				click.global_position = at
				Input.parse_input_event(click)


func _send_picture() -> void:
	var ready_ := _sockets.filter(func(s: Dictionary) -> bool: return int(s.waiting) < 2 and s.out.size() < 200000)       # nobody gets more than they can take
	if ready_.is_empty():
		return
	var texture := get_viewport().get_texture()
	if texture == null or DisplayServer.get_name() == "headless":
		return
	var image := texture.get_image()
	if image == null:
		return
	image.resize(WIDTH, int(WIDTH * image.get_height() / float(image.get_width())), Image.INTERPOLATE_BILINEAR)
	var jpeg := image.save_jpg_to_buffer(quality)
	var message := PackedByteArray([1])
	message.append_array(jpeg)
	var out := _frame(2, message)
	for s: Dictionary in ready_:
		_queue(s, out)
		s.waiting = int(s.waiting) + 1


func _send_sound() -> void:
	if not _capture:
		return
	var n := _capture.get_frames_available()
	if n < 512:
		return
	var frames := _capture.get_buffer(n)
	var step := AudioServer.get_mix_rate() / RATE
	var count := int(frames.size() / step)
	var data := PackedByteArray([2])
	data.resize(1 + count * 2)
	for i in count:
		var f: Vector2 = frames[int(i * step)]
		data.encode_s16(1 + i * 2, int(clampf((f.x + f.y) * 0.5, -1.0, 1.0) * 32767.0))
	var out := _frame(2, data)
	for s: Dictionary in _sockets:
		if s.out.size() < 400000:
			_queue(s, out)


## Never wait for a slow phone: send what the connection takes now, keep the rest for the next frame.
func _queue(s: Dictionary, bytes: PackedByteArray) -> void:
	s.out.append_array(bytes)
	_flush(s)


func _flush(s: Dictionary) -> void:
	if s.out.is_empty():
		return
	var got: Array = s.peer.put_partial_data(s.out)
	if got[0] == OK and got[1] > 0:
		s.out = s.out.slice(got[1])
