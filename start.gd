extends Node
## What you see first: the 18+ warning, then the main menu in an old bathroom, the choice of maps, and the
## menu again when the game is paused.

const RED := Color(0.78, 0.07, 0.06)
const WARNING := "This game contains extreme graphic violence: shootings, blood and gore, brain matter, dismemberment, exposed organs, electrocution and people screaming. Everyone in it is a fictional adult. It also has bright flashes and loud sudden noises, which may affect people with photosensitive epilepsy."
const TERMS := """By choosing "I am 18 or older and I agree" you confirm that:
•  You are at least 18 years old, or the legal age for this kind of content where you live.
•  You are choosing to see this content, and you play at your own risk.
•  As far as the law allows, the makers of this game are not responsible for any distress, trauma, injury or other harm that comes from playing it.
•  It is fiction. It does not encourage or approve of hurting anybody in real life.
•  You will stop playing if it upsets you. Gore can be turned down or off in Settings."""

const TIPS := ["Press E twice on a locked door to kick it in.", "X screws the silencer on the pistol: fewer people hear it.", "People who beg may run when you let them.", "E also works on lights, taps, televisions and cookers.",
	"Shots are heard across the whole square.", "Rolling on the ground puts a fire out.",
	"Space gets you over benches, counters and car bonnets.", "You heal when nobody has hit you for a while.", "C makes you small: behind a wall nobody sees you.", "When somebody phones, the police are on their way.", "L switches the torch on."]

var game: Node3D

var _layer := CanvasLayer.new()
var _page: Control
var room: MenuRoom
var _playing := false
var _menu_open := false
var _loads := 0
var _lobby: Lobby
var _count := 1
var _asked := false
var _ahead: Array[String] = []    # on their way from the disk
var _kept: Array[Resource] = []
var _have := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer.layer = 10
	add_child(_layer)
	_lobby = Lobby.new(self)
	add_child(_lobby)
	_read_ahead(Settings.map)
	_warning()


func _process(_delta: float) -> void:
	_read_on()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE and _menu_open:
		get_viewport().set_input_as_handled()
		_resume()


## Models and pictures come from the disk on other threads while somebody reads the warning.
func _read_ahead(map: String) -> void:
	var files: Array[String] = []
	for folder: String in ["res://weapon/", "res://people/"]:
		for file in ResourceLoader.list_directory(folder):
			if file.ends_with(".glb"):
				files.append(folder + file)
	var needs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://maps/needs.json"))
	for file: String in needs.get(map, []):
		files.append("res://" + file)
	if _asked:                          # that one is on its way already
		files.erase(_ahead[0])
		files.push_front(_ahead[0])
	_ahead = files.filter(func(f: String) -> bool: return not _have.has(f))
	_count = maxi(_ahead.size(), 1)


## One after the other: all at once they wait for each other.
func _read_on() -> void:
	if _ahead.is_empty():
		return
	if _asked:
		var how := ResourceLoader.load_threaded_get_status(_ahead[0])
		if how == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if how == ResourceLoader.THREAD_LOAD_LOADED:
			_kept.append(ResourceLoader.load_threaded_get(_ahead[0]))
			_have[_ahead[0]] = true
		_ahead.pop_front()
		_asked = false
	if _ahead:
		ResourceLoader.load_threaded_request(_ahead[0])
		_asked = true


func _collect(bar: BloodBar) -> void:
	while _ahead:
		bar.value = 0.4 * (1.0 - float(_ahead.size()) / _count)
		await get_tree().process_frame


# -- pages ----------------------------------------------------------------------------------------------

func _warning() -> void:
	var box := _new_page(Color(0.02, 0.015, 0.015), 900)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var badge := _label(box, "18+", 150, RED)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pulse := badge.create_tween().set_loops()       # slow on purpose: no strobing
	pulse.tween_property(badge, "modulate:a", 0.25, 0.55).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(badge, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	var title := _label(box, "WARNING: GRAPHIC CONTENT", 40, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(box, WARNING, 21, Color(0.92, 0.88, 0.86))
	_label(box, TERMS, 18, Color(0.72, 0.68, 0.66))
	_space(box, 10)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	_button(row, "I am 18 or older and I agree", main_menu, 430)
	_button(row, "Leave", get_tree().quit, 200)


## Back to the room: whatever was played is over.
func main_menu() -> void:
	_playing = false
	_menu_open = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_loads += 1                    # a map that is still on its way is not wanted any more
	if is_instance_valid(game):
		_new_page(Color(0.02, 0.015, 0.015), 900)
		game.queue_free()
		game = null
		for i in 3:
			await get_tree().process_frame
	if not is_instance_valid(room):
		room = MenuRoom.new()
		add_child(room)
	_main_menu()


## Which map: pictures to choose from.
func _maps() -> void:
	var box := _new_page(Color(0, 0, 0, 0.55), 1240)
	_scratched(_label(box, "Where?", 64, Color(0.92, 0.88, 0.80)), 0.42).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_space(box, 4)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 18)
	box.add_child(grid)
	for key: String in Town.MAPS:
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 3)
		grid.add_child(card)
		var b := TextureButton.new()
		b.texture_normal = load("res://look/maps/%s.jpg" % key)
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED
		b.custom_minimum_size = Vector2(398, 214)
		b.modulate = Color(0.62, 0.60, 0.56)
		b.mouse_entered.connect(func() -> void:
			b.modulate = Color(1.12, 1.06, 1.0)
			_read_ahead(key))
		b.mouse_exited.connect(func() -> void: b.modulate = Color(0.62, 0.60, 0.56))
		b.set_meta("map", key)
		b.pressed.connect(func() -> void:
			Settings.map = key
			Settings.save()
			_read_ahead(key)
			_play_alone())
		card.add_child(b)
		_label(card, Town.MAPS[key][0], 24, Color(0.95, 0.92, 0.86))
		_label(card, Town.MAPS[key][1], 15, Color(0.66, 0.62, 0.57))
	_space(box, 2)
	_button(box, "Back", _main_menu, 300).size_flags_horizontal = Control.SIZE_SHRINK_CENTER


## The Butcher: a story mode of our own. Alone only.
func _butcher() -> void:
	var box := _new_page(Color(0, 0, 0, 0.6), 760, true)
	_scratched(_label(box, "The Grimtown Butcher", 54, Color(0.72, 0.05, 0.05)), 0.4).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var text := _label(box, "By day you are nobody: a quiet neighbour with a lockup by the harbour. Pick someone alone, come up behind them with the syringe, "
		+ "and get them to Unit 7 before anyone notices. Plastic on the walls, heavy-duty bags, and the boat out past the last lights. Nobody can know.", 19, Color(0.82, 0.78, 0.72))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 700
	_space(box, 12)
	_label(box, "G syringe   F drag   E use, bag, boat   W/S/A/D steer the boat", 16, Color(0.6, 0.56, 0.52)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_space(box, 16)
	for item: Array in [["Start by day", "town"], ["Start at night", "night"]]:
		_carved(_button(box, item[0], func() -> void:
			Butcher.on = true
			Settings.map = item[1]
			Settings.save()
			_play_alone()))
	_button(box, "Back", _main_menu, 300).size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _play_alone() -> void:
	var which := _loads + 1
	await load_town(Town.MAPS[Settings.map][0] + "...")
	if which == _loads:
		_play()


## Dead: everything goes dark, and there is a fresh town.
func _again() -> void:
	if Net.online or not _playing:
		return
	_menu_open = false
	get_tree().paused = false
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0)
	_layer.add_child(dark)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fade := dark.create_tween()
	fade.tween_property(dark, "color:a", 1.0, 1.2)
	await fade.finished
	dark.queue_free()
	if _playing:
		_play_alone()


## A new town, for playing alone or with others.
func load_town(text: String) -> void:
	_playing = false
	_menu_open = false
	get_tree().paused = false
	var box := _new_page(Color(0.02, 0.015, 0.015), 900)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_label(box, text, 30, Color(0.8, 0.76, 0.74)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_space(box, 24)
	var bar := BloodBar.new()
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(bar)
	var tip := _label(box, TIPS.pick_random(), 19, Color(0.55, 0.50, 0.48))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loads += 1
	var which := _loads
	if is_instance_valid(game):
		game.queue_free()
		game = null
	if is_instance_valid(room):
		room.queue_free()
		room = null
	_read_ahead(Net.rules.get("map", "town") if Net.online else Settings.map)
	for i in 3:
		await get_tree().process_frame
	if which != _loads:            # another town is on its way already
		return
	await _collect(bar)
	if which != _loads:
		return
	var began := Time.get_ticks_msec()
	game = load("res://main.tscn").instantiate()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	game.capture_mouse = false
	add_child(game)
	game.paused.connect(_pause)
	game.died.connect(_again)
	while which == _loads and not game.ready_to_play:
		if game.town:
			bar.value = 0.4 + 0.6 * game.town.progress
		await get_tree().process_frame
	_kept.clear()
	_have.clear()
	print("town ready in ", Time.get_ticks_msec() - began, " ms")


func _hold_player(held: bool) -> void:
	game.player.process_mode = Node.PROCESS_MODE_DISABLED if held else Node.PROCESS_MODE_INHERIT
	game.hud.visible = not held
	game.player.weapon.visible = not held


func _main_menu() -> void:
	var box := _new_page(Color(0, 0, 0, 0.0), 560, true)
	var title := _scratched(_label(box, "GRIMTOWN", 104, Color(0.62, 0.02, 0.02)), 0.45)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(0.10, 0.0, 0.0, 0.8))
	_scratched(_label(box, "18+   EXTREME GORE", 22, Color(0.80, 0.76, 0.62)), 0.30)
	_space(box, 44)
	Butcher.on = false
	for item: Array in [["Play", _maps], ["The Grimtown Butcher", _butcher], ["Play with friends", _lobby.open], ["Let a friend play on a phone", _phone.bind(_main_menu)], ["Settings", _settings.bind(_main_menu)], ["Quit", get_tree().quit]]:
		_carved(_button(box, item[0], item[1]))


func _play() -> void:
	_playing = true
	_close()
	_hold_player(false)
	game.player.camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _pause() -> void:
	_menu_open = true
	if Net.online:
		game.player.busy = true        # the others play on
		game.player.aiming = false
	else:
		get_tree().paused = true
	_pause_menu()


func _pause_menu() -> void:
	var box := _new_page(Color(0, 0, 0, 0.6), 460, true)
	_label(box, "Menu" if Net.online else "Paused", 60, Color.WHITE)
	_space(box, 24)
	_button(box, "Keep playing", _resume)
	_button(box, "Settings", _settings.bind(_pause_menu))
	_button(box, "Let a friend play on a phone", _phone.bind(_pause_menu))
	if Net.online:
		if Net.hosting:
			_button(box, "Clean town", func() -> void:
				Net.fresh_town()
				_resume())
			_button(box, "End the game for everybody", Net.finish)
		else:
			_button(box, "Leave the game", _lobby.walk_away)
		return
	_button(box, "Clean up the blood", func() -> void:
		Gore.here.clear()
		for p: Npc in game.people:
			if p.state == Npc.State.DEAD:
				p.renew()
		_resume())
	_button(box, "Main menu", main_menu)
	_button(box, "Quit", get_tree().quit)


func _resume() -> void:
	_menu_open = false
	game.player.busy = false
	get_tree().paused = false
	_close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _settings(back: Callable) -> void:
	var box := _new_page(Color(0, 0, 0, 0.72), 700, true)
	_label(box, "Settings", 52, Color.WHITE)
	_space(box, 8)
	var cam := CheckButton.new()
	cam.button_pressed = Settings.body_cam > 0
	cam.toggled.connect(func(on: bool) -> void:
		Settings.body_cam = 2 if on else 0
		Settings.apply())
	_row(box, "Body camera look (fisheye)", cam)
	var checks := {}
	var level := OptionButton.new()
	for item: String in ["Off", "Reduced", "Full", "Custom"]:
		level.add_item(item)
	level.set_item_disabled(3, true)
	_style(level, 22)
	_row(box, "Gore", level)
	var refresh := func() -> void:
		level.select(Settings.level())
		for key: String in checks:
			checks[key].set_pressed_no_signal(Settings.wanted(key))
	for item: Array in [["blood", "Blood and puddles"], ["wounds", "See-through bullet holes"], ["brains", "Brains fly out"], ["limbs", "Limbs come off, insides show"], ["screen_blood", "Blood on the screen"]]:
		var check := CheckButton.new()
		checks[item[0]] = check
		_row(box, "     " + item[1], check)
		check.toggled.connect(func(on: bool) -> void:
			Settings.set(item[0], on)
			refresh.call())
	level.item_selected.connect(func(i: int) -> void:
		Settings.use_preset(i)
		refresh.call())
	refresh.call()
	_space(box, 8)
	_switch(box, "slow_motion", "Slow motion for special kills")
	_slider(box, "volume", "Volume", 0.0, 1.0)
	_slider(box, "screams", "Screams", 0.0, 1.0)
	_slider(box, "voices", "Voices", 0.0, 1.0)
	_slider(box, "guns", "Guns and bangs", 0.0, 1.0)
	_slider(box, "steps", "Footsteps", 0.0, 1.0)
	_slider(box, "town", "Town: birds, wind, rain, city", 0.0, 1.0)
	_slider(box, "song_volume", "Song", 0.0, 1.0)
	_switch(box, "sound_sim", "Real sound: walls muffle, rooms echo (next map)")
	_switch(box, "hrtf", "3D sound for headphones (next map)")
	_switch(box, "ear_ringing", "Ears ring after loud bangs")
	_switch(box, "sound_arrows", "Arrows that point to loud sounds")
	_switch(box, "subtitles", "Subtitles above heads")
	_slider(box, "mouse", "Mouse speed", 0.2, 3.0)
	_slider(box, "movement", "Camera moves with every step", 0.0, 1.5)
	_switch(box, "police", "Police come when somebody calls them")
	_switch(box, "cant_die", "You cannot die (when playing alone)")
	_switch(box, "endless", "Endless ammo")
	_switch(box, "big_magazines", "Bigger magazines")
	_switch(box, "dot", "Dot in the middle of the screen")
	_switch(box, "crosshair", "Keep the dot while aiming")
	_switch(box, "sniper_assist", "Aim assist for the sniper")
	_choice(box, "music", "Song from the first kill", ["None"] + Song.choices().map(func(c: Array) -> String: return c[0]))
	_label(box, "Changes to gore apply to what happens from now on.", 16, Color(0.7, 0.67, 0.65))
	_space(box, 8)
	_button(box, "Graphics", _graphics.bind(_settings.bind(back)))
	_button(box, "Back", func() -> void:
		Settings.save()
		back.call())


## The game, streamed to a web page on somebody's phone: they play with touch buttons, you watch.
func _phone(back: Callable) -> void:
	var box := _new_page(Color(0, 0, 0, 0.75), 900, true)
	_label(box, "Play on a phone", 52, Color.WHITE)
	_space(box, 8)
	if not Stream.running:
		_label(box, "Your friend opens a link in their phone's browser (Safari or Chrome), turns the phone sideways and plays with touch buttons. You see what they do here. Only people with the link can join. 18+ only.", 20, Color(0.85, 0.82, 0.78))
		_space(box, 8)
		_button(box, "Start", func() -> void:
			Stream.start()
			_phone(back))
	else:
		var far := Stream.link if Stream.link else "making a link for the internet..." if _tunnel_ready() else "(cloudflared is not installed, so only phones on your Wi-Fi can join)"
		_label(box, "Far away (internet):", 22, Color.WHITE)
		_label(box, far, 20, Color(1.0, 0.85, 0.5))
		if Stream.link:
			_button(box, "Copy the internet link", func() -> void: DisplayServer.clipboard_set(Stream.link))
		_space(box, 6)
		_label(box, "Same Wi-Fi:", 22, Color.WHITE)
		_label(box, Stream.local_link, 20, Color(1.0, 0.85, 0.5))
		_button(box, "Copy the Wi-Fi link", func() -> void: DisplayServer.clipboard_set(Stream.local_link))
		_space(box, 6)
		_label(box, "Phones playing: %d" % Stream.viewers, 20, Color(0.8, 0.8, 0.8))
		_button(box, "Stop", func() -> void:
			Stream.stop()
			_phone(back))
	_space(box, 8)
	_button(box, "Back", back)
	if not Stream.changed.is_connected(_phone_changed):
		Stream.changed.connect(_phone_changed.bind(back))
	_phone_back = back
	_on_phone_page = box


var _phone_back := Callable()
var _on_phone_page: Control = null


func _phone_changed(_back: Callable) -> void:
	if is_instance_valid(_on_phone_page) and _on_phone_page.is_inside_tree():
		_phone(_phone_back)


func _tunnel_ready() -> bool:
	return FileAccess.file_exists(OS.get_environment("LOCALAPPDATA") + "/Microsoft/WinGet/Links/cloudflared.exe") \
		or FileAccess.file_exists(OS.get_environment("ProgramFiles") + "/cloudflared/cloudflared.exe") \
		or FileAccess.file_exists(OS.get_environment("ProgramFiles(x86)") + "/cloudflared/cloudflared.exe")


func _graphics(back: Callable) -> void:
	var box := _new_page(Color(0, 0, 0, 0.45), 700, true)
	_label(box, "Graphics", 52, Color.WHITE)
	_space(box, 8)
	var look := OptionButton.new()
	for item: String in ["Potato", "Low", "Medium", "High", "Ultra", "Custom"]:
		look.add_item(item)
	look.set_item_disabled(5, true)
	look.select(Settings.look_level())
	_style(look, 22)
	_row(box, "Everything", look)
	look.item_selected.connect(func(i: int) -> void:
		Settings.use_look(i)
		Settings.apply()
		_graphics(back))
	_choice(box, "film", "Look", ["Realistic", "CCTV", "Old film", "Night vision"])
	_slider(box, "brightness", "Brightness", 0.6, 3.0)
	_switch(box, "motion_blur", "Motion blur")
	_choice(box, "upscaling", "Upscaling", ["Off (MSAA)", "FSR 2 sharp", "FSR 2 balanced", "FSR 2 fast", "NVIDIA DLSS: DLAA", "NVIDIA DLSS: Quality", "NVIDIA DLSS: Balanced", "NVIDIA DLSS: Performance"])
	_choice(box, "bounce", "Bounce light", ["What is on the screen", "Everywhere (SDFGI, slow)"])
	_slider(box, "detail", "Detail far away", 0.4, 2.5)
	_choice(box, "shadows", "Sun shadows", ["Off", "Simple", "Good", "Sharp"])
	_switch(box, "mirrors", "Reflections and dark corners")
	_switch(box, "beams", "Sunbeams")
	_switch(box, "lens", "Glare and dirt on the lens")
	_switch(box, "gray", "Cloudy sky")
	_choice(box, "body_cam", "Body camera look", ["Off", "Light", "Full"])
	_switch(box, "cam_text", "Body camera: date and REC")
	_switch(box, "depth_blur", "Blur behind the target when aiming")
	_switch(box, "fullscreen", "Fullscreen")
	_switch(box, "show_fps", "Show frames per second")
	_switch(box, "discord", "Show what you are playing on Discord")
	_switch(box, "discord_calls", "Show who is in your Discord call")
	_label(box, "The game never lowers these by itself.", 16, Color(0.7, 0.67, 0.65))
	_space(box, 8)
	_button(box, "Back", func() -> void:
		Settings.save()
		back.call())


## Worn letters.
func _scratched(what: Control, worn: float) -> Label:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://look/scratch.gdshader")
	mat.set_shader_parameter("worn", worn)
	what.material = mat
	return what as Label


## A button that is only writing on the wall; it bleeds when you look at it.
func _carved(b: Button) -> void:
	_scratched(b, 0.44)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 40)
	b.add_theme_constant_override("outline_size", 8)
	b.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.01, 0.75))
	b.add_theme_color_override("font_color", Color(0.84, 0.81, 0.68))
	b.add_theme_color_override("font_hover_color", Color(0.86, 0.05, 0.04))
	b.add_theme_color_override("font_pressed_color", Color(0.5, 0.02, 0.02))
	for state: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var drips := Drips.new()
	b.add_child(drips)
	drips.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# -- building blocks ---------------------------------------------------------------------------------------

func _close() -> void:
	if _page:
		_page.queue_free()
		_page = null


func _new_page(shade: Color, width: float, left := false) -> VBoxContainer:
	_close()
	var back := ColorRect.new()
	back.color = shade
	_layer.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page = back
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 110 if left and side == "left" else 30)
	back.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()             # a long page scrolls instead of running off the screen
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var holder := VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll.add_child(holder)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = width
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if left else Control.SIZE_SHRINK_CENTER
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	holder.add_child(box)
	return box


func _label(parent: Control, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _space(parent: Control, height: float) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = height
	parent.add_child(space)


func _row(parent: Control, text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := _label(row, text, 22, Color(0.92, 0.9, 0.88))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)


func _switch(parent: Control, key: String, text: String) -> void:
	var check := CheckButton.new()
	check.button_pressed = Settings.get(key)
	check.toggled.connect(func(on: bool) -> void:
		Settings.set(key, on)
		Settings.apply())
	_row(parent, text, check)


func _slider(parent: Control, key: String, text: String, low: float, high: float) -> void:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value = Settings.get(key)
	slider.custom_minimum_size = Vector2(280, 30)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row(parent, text, slider)
	slider.value_changed.connect(func(value: float) -> void:
		Settings.set(key, value)
		Settings.apply())


func _choice(parent: Control, key: String, text: String, names: Array) -> void:
	var list := OptionButton.new()
	for item: String in names:
		list.add_item(item)
	list.select(Settings.get(key))
	_style(list, 20)
	_row(parent, text, list)
	list.item_selected.connect(func(i: int) -> void:
		Settings.set(key, i)
		Settings.apply())


func _button(parent: Control, text: String, action: Callable, width := 0.0) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 58)
	_style(button, 25)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _style(button: Button, size: int) -> void:
	button.add_theme_font_size_override("font_size", size)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = {"normal": Color(0.12, 0.10, 0.10, 0.92), "hover": RED.darkened(0.25), "pressed": RED.darkened(0.5), "focus": Color.TRANSPARENT}[state]
		box.set_corner_radius_all(4)
		box.content_margin_left = 20
		box.content_margin_right = 20
		box.content_margin_top = 8
		box.content_margin_bottom = 8
		if state == "focus":
			box.set_border_width_all(2)
			box.border_color = Color(1, 1, 1, 0.5)
		button.add_theme_stylebox_override(state, box)
