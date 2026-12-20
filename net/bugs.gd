extends CanvasLayer
## F2: tell what is wrong. After a crash the game asks by itself, at the next start.
## Nothing leaves this PC before somebody has seen it and pressed Send: what they typed, the PC's parts, the settings
## and the end of the game's log, without names, folders, links or codes. It goes to a small web helper (tools/bug_helper),
## which puts it on the public list of the game on GitHub. The address is in net/bug_helper.json; there is no key in here.

const RUNNING := "user://running.json"         # there while the game runs: still there at the next start means it crashed
const LOGS := "user://logs"
const MOST := 2000                             # letters somebody can type
const LINES := 160                             # of the log
const RED := Color(0.78, 0.07, 0.06)
const PRIVATE := ["player_name", "hints_seen", "map"]         # settings that stay here
const NOISE := ["already has member", "gdtype.cpp", "generate_lod", "surface_tool.cpp:1284"]       # always there, means nothing

var url := ""
var crashed := false                           # last time, and nobody has asked about it yet
var sent := 0                                  # the number of the last report

var _page: Control
var _text: TextEdit
var _all: TextEdit
var _state: Label
var _send: Button
var _close_: Button
var _web := HTTPRequest.new()
var _crash := false
var _before := {}
var _report := {}
var _quiet_until := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90
	_web.timeout = 20.0
	_web.max_redirects = 0
	add_child(_web)
	_web.request_completed.connect(_answered)
	var told: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://net/bug_helper.json"))
	if told is Dictionary:
		url = str(told.get("url", ""))
	if OS.has_feature("template") and DisplayServer.get_name() != "headless":
		crashed = left_behind(RUNNING)
		_mark()


func _exit_tree() -> void:
	if OS.has_feature("template") and FileAccess.file_exists(RUNNING):
		var mine: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUNNING))
		if mine is Dictionary and int(mine.get("pid", 0)) == OS.get_process_id():
			DirAccess.remove_absolute(ProjectSettings.globalize_path(RUNNING))


## The game did not get to its own end last time. A second game that is open now does not count.
static func left_behind(file: String) -> bool:
	if not FileAccess.file_exists(file):
		return false
	var was: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	return not (was is Dictionary and int(was.get("pid", 0)) > 0 and OS.is_process_running(int(was.pid)))


func _mark() -> void:
	var f := FileAccess.open(RUNNING, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"pid": OS.get_process_id()}))


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_F2 and _page == null:
		get_viewport().set_input_as_handled()
		open()
	elif event.physical_keycode == KEY_ESCAPE and _page != null:
		get_viewport().set_input_as_handled()
		close()


## From the main menu, once: do you want to tell about the crash?
func ask_about_crash() -> void:
	if crashed and _page == null:
		crashed = false
		open(true)


func open(crash := false) -> void:
	if _page:
		return
	_crash = crash
	var game := get_tree().get_first_node_in_group("game")
	_before = {"mouse": Input.mouse_mode, "paused": get_tree().paused, "player": null}
	if not crash and not Net.online:
		get_tree().paused = true
	elif game and game.get("player"):
		_before.player = game.player
		_before.busy = game.player.busy
		game.player.busy = true
		game.player.aiming = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_report = collect(crash)
	_build()


func close() -> void:
	if _page == null:
		return
	_web.cancel_request()
	_page.queue_free()
	_page = null
	get_tree().paused = _before.paused
	if is_instance_valid(_before.player):
		_before.player.busy = _before.busy
	Input.mouse_mode = _before.mouse


# -- what is in a report ---------------------------------------------------------------------------------

func collect(crash: bool) -> Dictionary:
	var out := {"kind": "crash" if crash else "bug", "version": version(), "pc": _pc(), "settings": _chosen(), "log": tidy_log(_log_text(crash))}
	return out


static func version() -> String:
	return "%s (online %d)" % [ProjectSettings.get_setting("application/config/version", "1.1"), Net.VERSION]


func _pc() -> Dictionary:
	var memory := OS.get_memory_info()
	var view := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2.ZERO
	var driver := OS.get_video_adapter_driver_info() if DisplayServer.get_name() != "headless" else PackedStringArray()
	return {
		"Windows": "%s %s" % [OS.get_distribution_name(), OS.get_version()],
		"Processor": "%s, %d threads" % [OS.get_processor_name().strip_edges(), OS.get_processor_count()],
		"Memory": "%.0f GB" % (float(memory.get("physical", 0)) / 1073741824.0),
		"Graphics card": RenderingServer.get_video_adapter_name(),
		"Driver": " ".join(driver),
		"Drawn with": RenderingServer.get_current_rendering_method() + " " + RenderingServer.get_video_adapter_api_version(),
		"Screen": "%d x %d, picture %d x %d" % [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y, view.x, view.y],
		"Frames per second": str(int(Engine.get_frames_per_second())),
	}


func _chosen() -> Dictionary:
	var out := {}
	for key: String in Settings.KEYS:
		if not key in PRIVATE:
			out[key] = Settings.wanted(key)
	return out


## This time's log, or after a crash the one of last time: Godot gives that one a date when the game starts again.
func _log_text(last_time: bool) -> String:
	if not last_time:
		return FileAccess.get_file_as_string(LOGS + "/godot.log")
	var newest := ""
	var when := 0
	for file in DirAccess.get_files_at(LOGS):
		if file != "godot.log" and file.ends_with(".log"):
			var at := FileAccess.get_modified_time(LOGS + "/" + file)
			if at >= when:
				when = at
				newest = file
	return FileAccess.get_file_as_string(LOGS + "/" + newest) if newest else ""


## The end of the log without what is always there, and without anything that tells who somebody is.
static func tidy_log(text: String) -> String:
	var out := PackedStringArray()
	var last := ""
	for line in text.replace("\r", "").split("\n"):
		if line.strip_edges().is_empty() or line == last or NOISE.any(func(n: String) -> bool: return n in line) or "discord" in line.to_lower():
			continue
		last = line
		out.append(line.left(300))
	return private(("\n".join(out.slice(maxi(0, out.size() - LINES)))).right(24000))


## Names, folders, addresses, links and codes are taken out.
static func private(text: String) -> String:
	for rule: Array in [["(?i)\\b(https?|wss?)://(?!godotengine\\.org)[^\\s\"']+", "<link>"],
			["[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}", "<mail>"],
			["(?i)[a-z]:[\\\\/]+(users|documents and settings)[\\\\/]+[^\\\\/\\r\\n\"':]+", "<home>"],
			["\\b\\d{1,3}(\\.\\d{1,3}){3}\\b", "<address>"],
			["(?i)\\b[0-9a-f]{1,4}(:[0-9a-f]{0,4}){4,7}\\b", "<address>"],
			["\\b(?=[A-Za-z_-]*\\d)[A-Za-z0-9_-]{24,}\\b", "<code>"]]:
		var find := RegEx.create_from_string(rule[0])
		text = find.sub(text, rule[1], true)
	var names := PackedStringArray([OS.get_environment("USERNAME"), OS.get_environment("COMPUTERNAME"), OS.get_environment("USERDOMAIN"), Settings.player_name])
	for id: int in Net.players:
		names.append(str(Net.players[id].get("name", "")))
	for name_ in names:
		if name_.strip_edges().length() > 2 and name_ != "Player":
			var escaped := RegEx.create_from_string("([\\\\^$.|?*+()\\[\\]{}])").sub(name_, "\\$1", true)
			text = RegEx.create_from_string("(?i)(?<![A-Za-z0-9])" + escaped + "(?![A-Za-z0-9])").sub(text, "<name>", true)
	return text


## The whole report as somebody reads it before it goes.
static func as_text(report: Dictionary, typed: String) -> String:
	var out := "WHAT YOU WROTE\n%s\n\nGAME\n%s\n\nYOUR PC\n" % [typed if typed else "(nothing)", report.version]
	for key: String in report.pc:
		out += "%s: %s\n" % [key, report.pc[key]]
	out += "\nYOUR SETTINGS\n"
	for key: String in report.settings:
		out += "%s: %s\n" % [key, report.settings[key]]
	return out + "\nTHE GAME'S LOG\n" + (report.log if report.log else "(empty)")


# -- sending ---------------------------------------------------------------------------------------------

func _press_send() -> void:
	var typed := _text.text.strip_edges()
	if not _crash and typed.length() < 4:
		_say("Write down what went wrong first.")
		return
	if url.is_empty():
		_say("This version can't send reports yet.")
		return
	if Time.get_ticks_msec() < _quiet_until:
		_say("You just sent one. Wait a moment before the next.")
		return
	_send.disabled = true
	_say("Sending...")
	var body := _report.duplicate()
	body.text = private(typed)
	if _web.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		_failed("Could not send it.")


func _answered(result: int, status: int, _headers: PackedStringArray, data: PackedByteArray) -> void:
	if _page == null:
		return
	var got: Variant = JSON.parse_string(data.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS else null
	if status == 201 and got is Dictionary and got.has("number"):
		sent = int(got.number)
		_quiet_until = Time.get_ticks_msec() + 20000
		_say("Sent, thank you! It is report number %d." % sent)
		_send.visible = false
		_text.editable = false
		_close_.text = "Close"
	elif status == 429:
		_failed("Too many reports right now. Try again in a minute.")
	else:
		_failed("Could not send it. Check your internet, then try again.")


func _failed(why: String) -> void:
	_send.disabled = false
	_say(why)


func _say(what: String) -> void:
	_state.text = what


# -- the window ------------------------------------------------------------------------------------------

func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.72)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page = shade
	var middle := CenterContainer.new()
	shade.add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _box(Color(0.05, 0.04, 0.04, 0.98), 28))
	middle.add_child(frame)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 860
	box.add_theme_constant_override("separation", 12)
	frame.add_child(box)
	_label(box, "The game closed by itself last time" if _crash else "Report a bug", 38, Color.WHITE)
	_label(box, "Do you want to send a report about it? If you remember what you were doing, write it here." if _crash else "What went wrong, and what were you doing?", 20, Color(0.86, 0.83, 0.80))
	_text = _field(150)
	_text.placeholder_text = "Write here"
	_text.text_changed.connect(func() -> void:
		if _text.text.length() > MOST:
			var at := _text.get_caret_column()
			var line := _text.get_caret_line()
			_text.text = _text.text.left(MOST)
			_text.set_caret_line(mini(line, _text.get_line_count() - 1))
			_text.set_caret_column(at)
		if _all.visible:
			_all.text = as_text(_report, private(_text.text.strip_edges())))
	box.add_child(_text)
	_label(box, "Anyone can read reports: they go on the game's public page on GitHub. Don't write names or private things. Your PC's parts, your game settings and the game's log go along, without your name and folders.", 17, Color(0.95, 0.80, 0.50))
	_all = _field(260)
	_all.editable = false
	_all.visible = false
	_all.add_theme_font_size_override("font_size", 15)
	var see := _button("See everything that gets sent")
	see.pressed.connect(func() -> void:
		_all.visible = not _all.visible
		see.text = "Hide it" if _all.visible else "See everything that gets sent"
		_all.text = as_text(_report, private(_text.text.strip_edges())))
	box.add_child(see)
	box.add_child(_all)
	_state = _label(box, "", 19, Color.WHITE)
	_state.custom_minimum_size.y = 28
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	_send = _button("Send to GitHub")
	_send.pressed.connect(_press_send)
	_close_ = _button("Don't send")
	_close_.pressed.connect(close)
	for b: Button in [_send, _close_]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	_text.grab_focus.call_deferred()


func _label(parent: Control, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _field(height: float) -> TextEdit:
	var field := TextEdit.new()
	field.custom_minimum_size.y = height
	field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	field.add_theme_font_size_override("font_size", 20)
	for state: String in ["normal", "focus", "read_only"]:
		field.add_theme_stylebox_override(state, _box(Color(0.11, 0.10, 0.10), 12))
	return field


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 50
	b.add_theme_font_size_override("font_size", 21)
	for state: Array in [["normal", Color(0.16, 0.13, 0.13)], ["hover", RED.darkened(0.25)], ["pressed", RED.darkened(0.5)], ["disabled", Color(0.10, 0.09, 0.09)]]:
		b.add_theme_stylebox_override(state[0], _box(state[1], 10))
	return b


static func _box(color: Color, margin: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(4)
	box.set_content_margin_all(margin)
	return box
