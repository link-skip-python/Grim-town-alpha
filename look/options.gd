class_name Options
extends RefCounted
## The settings screen: everything in one list that can be searched, with what each thing does, how it looks
## and how many frames it costs. The pictures and the costs are made by tools/options_test.gd.

const GROUPS := ["Gore", "Graphics", "Sound", "Controls", "Game"]
const LOOK_NAMES := ["Potato", "Low", "Medium", "High", "Ultra", "Custom"]
const LIST := [
	{"group": "Gore", "kind": "level", "key": "", "text": "Gore", "help": "How much you see. Off hides all of it, Full shows everything. The switches below change one thing at a time."},
	{"group": "Gore", "kind": "switch", "key": "blood", "text": "Blood and puddles", "help": "Blood sprays, soaks into clothes, runs down walls and lies in puddles."},
	{"group": "Gore", "kind": "switch", "key": "wounds", "text": "Wounds", "help": "Every weapon leaves its own hole, cut or bruise, and clothes tear."},
	{"group": "Gore", "kind": "switch", "key": "brains", "text": "Headshots", "help": "Strong shots break the head open."},
	{"group": "Gore", "kind": "switch", "key": "limbs", "text": "Limbs come off", "help": "Arms, legs and bodies can be torn apart, and the insides show."},
	{"group": "Gore", "kind": "switch", "key": "screen_blood", "text": "Blood on the screen", "help": "Drops land in your eyes when you stand close."},
	{"group": "Gore", "kind": "switch", "key": "slow_motion", "text": "Slow motion", "help": "Time slows down for a moment at the worst hits."},

	{"group": "Graphics", "kind": "look", "key": "", "text": "Everything", "help": "Sets all the graphics below in one go. High is meant for a good gaming PC."},
	{"group": "Graphics", "kind": "slider", "key": "brightness", "text": "Brightness", "low": 0.6, "high": 3.0, "help": "How bright the picture is.", "words": "dark light"},
	{"group": "Graphics", "kind": "choice", "key": "upscaling", "text": "Upscaling", "names": ["Off (MSAA)", "FSR 2 sharp", "FSR 2 balanced", "FSR 2 fast", "NVIDIA DLSS: DLAA", "NVIDIA DLSS: Quality", "NVIDIA DLSS: Balanced", "NVIDIA DLSS: Performance"], "help": "Draws fewer pixels and fills in the rest, for more fps. DLSS looks best but needs an NVIDIA RTX card. FSR works on every card.", "words": "resolution sharp blurry fps"},
	{"group": "Graphics", "kind": "choice", "key": "shadows", "text": "Sun shadows", "names": ["Off", "Simple", "Good", "Sharp"], "help": "How sharp the shadows of the sun are."},
	{"group": "Graphics", "kind": "slider", "key": "detail", "text": "Detail far away", "low": 0.4, "high": 2.5, "help": "How far away things keep all their detail: grass, leaves, people and small stuff.", "words": "grass distance"},
	{"group": "Graphics", "kind": "switch", "key": "mirrors", "text": "Reflections", "help": "Wet ground, glass and blood reflect what is around them, and corners are darker."},
	{"group": "Graphics", "kind": "switch", "key": "gray", "text": "Cloudy sky", "help": "A grey day instead of a sunny one.", "words": "weather sun"},
	{"group": "Graphics", "kind": "switch", "key": "fullscreen", "text": "Fullscreen", "help": "Fills the whole screen. Off: a window."},
	{"group": "Graphics", "kind": "switch", "key": "show_fps", "text": "Show frames per second", "help": "A number in the corner.", "words": "fps"},
	{"group": "Graphics", "kind": "choice", "key": "body_cam", "text": "Body camera", "names": ["Off", "Light", "Full"], "help": "Looks like a police body camera: bent edges, grain and a cheap lens.", "words": "fisheye"},
	{"group": "Graphics", "kind": "choice", "key": "film", "text": "Film look", "names": ["Realistic", "CCTV", "Old film", "Night vision"], "help": "Another look for the whole picture."},
	{"group": "Graphics", "kind": "switch", "key": "cam_text", "text": "Date and REC", "help": "The text of a body camera in the corner.", "rare": true},
	{"group": "Graphics", "kind": "choice", "key": "bounce", "text": "Bounce light", "names": ["What is on the screen", "Everywhere (slow)"], "help": "Light that bounces off walls and colours what is near.", "rare": true, "words": "sdfgi global illumination"},
	{"group": "Graphics", "kind": "switch", "key": "beams", "text": "Sunbeams", "help": "Sunlight shows in the air.", "rare": true},
	{"group": "Graphics", "kind": "switch", "key": "hair", "text": "Real hair", "help": "Every hair of the people closest to you is real and moves with their head and the wind. Heavy.", "words": "tressfx strands people"},
	{"group": "Graphics", "kind": "switch", "key": "lens", "text": "Dirty lens", "help": "Glare and dirt when you look at something bright.", "rare": true, "words": "glare"},
	{"group": "Graphics", "kind": "switch", "key": "depth_blur", "text": "Blur when aiming", "help": "What is behind your target goes out of focus.", "rare": true},
	{"group": "Graphics", "kind": "switch", "key": "motion_blur", "text": "Motion blur", "help": "The picture smears when you turn fast.", "rare": true},

	{"group": "Sound", "kind": "slider", "key": "volume", "text": "Volume", "low": 0.0, "high": 1.0, "help": "Everything together."},
	{"group": "Sound", "kind": "slider", "key": "screams", "text": "Screams", "low": 0.0, "high": 1.0, "help": "How loud people scream."},
	{"group": "Sound", "kind": "slider", "key": "voices", "text": "Voices", "low": 0.0, "high": 1.0, "help": "How loud people talk."},
	{"group": "Sound", "kind": "slider", "key": "guns", "text": "Guns and bangs", "low": 0.0, "high": 1.0, "help": "Shots and explosions."},
	{"group": "Sound", "kind": "slider", "key": "song_volume", "text": "Song", "low": 0.0, "high": 1.0, "help": "How loud the song is that starts with the first kill.", "words": "music"},
	{"group": "Sound", "kind": "choice", "key": "music", "text": "Song from the first kill", "names": [], "help": "Which song starts with the first kill.", "words": "music"},
	{"group": "Sound", "kind": "switch", "key": "hrtf", "text": "3D sound for headphones", "help": "You hear what is above, below and behind you. Turn it off for speakers. Starts with the next map."},
	{"group": "Sound", "kind": "slider", "key": "steps", "text": "Footsteps", "low": 0.0, "high": 1.0, "help": "Yours and theirs.", "rare": true},
	{"group": "Sound", "kind": "slider", "key": "town", "text": "Town sounds", "low": 0.0, "high": 1.0, "help": "Birds, wind, rain and the hum of the city.", "rare": true},
	{"group": "Sound", "kind": "switch", "key": "sound_sim", "text": "Real sound", "help": "Walls muffle sounds and rooms echo. Starts with the next map.", "rare": true},
	{"group": "Sound", "kind": "switch", "key": "ear_ringing", "text": "Ringing ears", "help": "Your ears ring after a loud bang close by.", "rare": true},
	{"group": "Sound", "kind": "switch", "key": "sound_arrows", "text": "Sound arrows", "help": "Arrows on the screen point to loud sounds. Helps when you can't hear well.", "rare": true, "words": "deaf"},

	{"group": "Controls", "kind": "slider", "key": "mouse", "text": "Mouse speed", "low": 0.2, "high": 3.0, "help": "How fast you turn.", "words": "sensitivity"},
	{"group": "Controls", "kind": "slider", "key": "movement", "text": "Camera sway", "low": 0.0, "high": 1.5, "help": "How much the camera moves with every step. Turn it down if you get motion sick."},
	{"group": "Controls", "kind": "switch", "key": "dot", "text": "Dot in the middle", "help": "A small dot that shows where you look.", "words": "crosshair"},
	{"group": "Controls", "kind": "switch", "key": "crosshair", "text": "Keep the dot while aiming", "help": "Shows the dot even when you look through the sights.", "rare": true},
	{"group": "Controls", "kind": "switch", "key": "sniper_assist", "text": "Sniper aim help", "help": "The scope leans towards the nearest head.", "rare": true},

	{"group": "Game", "kind": "switch", "key": "hints", "text": "Hints while playing", "help": "Shows a key the first time you can use it."},
	{"group": "Game", "kind": "switch", "key": "police", "text": "Police", "help": "They come when somebody calls them."},
	{"group": "Game", "kind": "switch", "key": "cant_die", "text": "You can't die", "help": "It still hurts. Only when you play alone.", "words": "god mode immortal"},
	{"group": "Game", "kind": "switch", "key": "endless", "text": "Endless ammo", "help": "There is always another magazine."},
	{"group": "Game", "kind": "switch", "key": "big_magazines", "text": "Bigger magazines", "help": "More shots before you reload."},
	{"group": "Game", "kind": "switch", "key": "subtitles", "text": "Subtitles", "help": "What people say, above their heads."},
	{"group": "Game", "kind": "switch", "key": "discord", "text": "Show the game on Discord", "help": "Your Discord profile shows what you are playing."},
	{"group": "Game", "kind": "switch", "key": "discord_calls", "text": "Show your Discord call", "help": "Who is in your call, down the right side.", "rare": true},
	{"group": "Game", "kind": "again", "key": "", "text": "Show the hints again", "help": "Forgets which hints you have seen.", "rare": true},
]

static var _group := "Gore"
static var _rare := false
static var _costs := {}

var start: Node
var back: Callable
var _find := LineEdit.new()
var _list := VBoxContainer.new()
var _tabs := {}
var _name: Label
var _help: Label
var _picture := TextureRect.new()
var _marks := HBoxContainer.new()
var _cost: Label
var _bar := ProgressBar.new()


## Opens the page. It lives as long as the page does.
func open(p_start: Node, p_back: Callable) -> void:
	start = p_start
	back = p_back
	if _costs.is_empty() and FileAccess.file_exists("res://look/options/costs.json"):
		_costs = JSON.parse_string(FileAccess.get_file_as_string("res://look/options/costs.json"))
	var box: VBoxContainer = start._new_page(Color(0, 0, 0, 0.66), 1440)
	box.set_meta("page", self)
	box.add_to_group("wide_page")
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	box.add_child(top)
	var title: Label = start._label(top, "Settings", 46, Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_find.placeholder_text = "Search"
	_find.clear_button_enabled = true
	_find.custom_minimum_size = Vector2(420, 50)
	_find.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_find.add_theme_font_size_override("font_size", 22)
	_find.text_changed.connect(func(_t: String) -> void: _fill())
	top.add_child(_find)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	box.add_child(tabs)
	for group: String in GROUPS:
		var b: Button = start._button(tabs, group, func() -> void:
			_group = group
			_find.text = ""
			_fill(), 150)
		b.custom_minimum_size.y = 48
		_tabs[group] = b
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(gap)
	start._label(tabs, "Advanced", 20, Color(0.8, 0.77, 0.75)).autowrap_mode = TextServer.AUTOWRAP_OFF
	var rare := CheckButton.new()
	rare.button_pressed = _rare
	rare.toggled.connect(func(on: bool) -> void:
		_rare = on
		_fill())
	tabs.add_child(rare)
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 40)
	box.add_child(both)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(840, 540)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	both.add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 2)
	scroll.add_child(_list)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(560, 540)
	side.add_theme_constant_override("separation", 10)
	both.add_child(side)
	_picture.custom_minimum_size = Vector2(560, 315)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	side.add_child(_picture)
	_marks.add_theme_constant_override("separation", 0)
	side.add_child(_marks)
	_name = start._label(side, "", 28, Color.WHITE)
	_help = start._label(side, "", 20, Color(0.85, 0.82, 0.79))
	_cost = start._label(side, "", 18, Color(0.95, 0.80, 0.50))
	_bar.custom_minimum_size = Vector2(560, 10)
	_bar.show_percentage = false
	_bar.max_value = 50.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.78, 0.40, 0.10)
	_bar.add_theme_stylebox_override("fill", fill)
	var under := StyleBoxFlat.new()
	under.bg_color = Color(1, 1, 1, 0.12)
	_bar.add_theme_stylebox_override("background", under)
	side.add_child(_bar)
	var b: Button = start._button(box, "Back", func() -> void:
		Settings.save()
		back.call(), 300)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_fill()


func _fill() -> void:
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	var words := _find.text.to_lower().split(" ", false)
	for group: String in _tabs:
		_tabs[group].modulate = Color.WHITE if words.is_empty() and group == _group else Color(0.55, 0.55, 0.55)
	var first := {}
	var hidden := 0
	for item: Dictionary in LIST:
		if item.key == "hair" and not HairLook.here():
			continue
		if words.is_empty():
			if item.group != _group:
				continue
			if item.get("rare", false) and not _rare:
				hidden += 1
				continue
		else:
			var all: String = ("%s %s %s %s" % [item.text, item.help, item.get("words", ""), item.group]).to_lower()
			if Array(words).any(func(w: String) -> bool: return not w in all):
				continue
		if first.is_empty():
			first = item
		_row(item)
	if first.is_empty():
		start._label(_list, "Nothing found.", 22, Color(0.75, 0.72, 0.7))
	elif hidden:
		start._space(_list, 8)
		start._label(_list, "%d more under Advanced" % hidden, 16, Color(0.6, 0.57, 0.55))
	_tell(first)


func _row(item: Dictionary) -> void:
	var line := PanelContainer.new()
	var plain := StyleBoxFlat.new()
	plain.bg_color = Color(1, 1, 1, 0.0)
	plain.content_margin_left = 14
	plain.content_margin_right = 14
	plain.content_margin_top = 5
	plain.content_margin_bottom = 5
	plain.set_corner_radius_all(4)
	line.add_theme_stylebox_override("panel", plain)
	line.custom_minimum_size.y = 46
	_list.add_child(line)
	var control := _control(item)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(row)
	var label: Label = start._label(row, item.text, 21, Color(0.92, 0.9, 0.88))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	var look := func() -> void:
		for other: Control in _list.get_children():
			if other is PanelContainer:
				(other.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a = 0.0
		plain.bg_color.a = 0.10
		_tell(item)
	line.mouse_entered.connect(look)
	control.mouse_entered.connect(look)
	control.focus_entered.connect(look)


func _control(item: Dictionary) -> Control:
	var key: String = item.key
	match item.kind:
		"switch":
			var check := CheckButton.new()
			check.button_pressed = Settings.wanted(key)
			check.toggled.connect(func(on: bool) -> void: _choose(item, on))
			return check
		"slider":
			var slider := HSlider.new()
			slider.min_value = item.low
			slider.max_value = item.high
			slider.step = 0.05
			slider.value = Settings.get(key)
			slider.custom_minimum_size = Vector2(260, 30)
			slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			slider.value_changed.connect(func(value: float) -> void: _choose(item, value))
			return slider
		"again":
			var b := Button.new()
			b.text = "Reset"
			start._style(b, 19)
			b.pressed.connect(func() -> void:
				Settings.hints_seen = ""
				Settings.hints = true
				b.text = "Done")
			return b
	var names: Array = item.get("names", [])
	var now := 0
	if item.kind == "level":
		names = ["Off", "Reduced", "Full", "Custom"]
		now = Settings.level()
	elif item.kind == "look":
		names = LOOK_NAMES
		now = Settings.look_level()
	else:
		now = Settings.get(key)
	if key == "music":
		names = ["None"] + Song.choices().map(func(c: Array) -> String: return c[0])
	var list := OptionButton.new()
	for one: String in names:
		list.add_item(one)
	if item.kind != "choice":
		list.set_item_disabled(names.size() - 1, true)
	if key == "upscaling" and not Look.has_dlss():
		for i in range(4, 8):
			list.set_item_disabled(i, true)
	list.select(mini(now, names.size() - 1))
	start._style(list, 19)
	list.item_selected.connect(func(i: int) -> void: _choose(item, i))
	return list


func _choose(item: Dictionary, value: Variant) -> void:
	match item.kind:
		"level": Settings.use_preset(value)
		"look": Settings.use_look(value)
		_: Settings.set(item.key, value)
	Settings.apply()
	if item.kind != "slider" and (item.kind in ["level", "look"] or item.group == "Gore" or item.key in Settings.LOOK):
		_fill.call_deferred()             # the others change along
	_tell.call_deferred(item)


## What it does, on the right.
func _tell(item: Dictionary) -> void:
	if not is_instance_valid(_marks):
		return
	for old in _marks.get_children():
		_marks.remove_child(old)
		old.queue_free()
	_picture.visible = false
	_cost.text = ""
	_bar.visible = false
	_name.text = item.get("text", "")
	_help.text = item.get("help", "")
	if item.is_empty():
		return
	var file := "res://look/options/%s.jpg" % item.key
	if item.key != "" and ResourceLoader.exists(file):
		_picture.texture = load(file)
		_picture.visible = true
		var names: Array = item.get("names", ["Off", "On"] if item.kind == "switch" else ["Less", "More"])
		for one: String in names:
			var mark: Label = start._label(_marks, one, 16, Color(0.8, 0.77, 0.74))
			mark.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _costs.has(item.key):
		var each: Array = _costs[item.key]
		var now: Variant = Settings.wanted(item.key)
		var at := roundi(inverse_lerp(item.low, item.high, now) * (each.size() - 1)) if item.kind == "slider" else int(now)
		var share := clampf(float(each[clampi(at, 0, each.size() - 1)]), 0.0, 90.0)
		_cost.text = "Costs almost no fps the way it is set now." if share < 1.5 else "Costs about %d%% of your fps the way it is set now." % roundi(share)
		_bar.visible = true
		_bar.value = share
