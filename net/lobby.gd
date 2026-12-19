class_name Lobby
extends Node
## The menu pages for playing with others: how you look, the list of games, the rules, the lobby, and
## the scores at the end. Built with the page helpers of start.gd.

const DEATH_NAMES := {"respawn": "Come back after 5 seconds", "revive": "Friends can help them up", "watch": "Watch the others"}

var ui: Node
var _view: SubViewport
var _model: Node3D
var _list: VBoxContainer
var _shown_games := ""
var _people: VBoxContainer
var _page := ""                # what is open: "", "looks", "games", "lobby", "game"
var _last_stats := {}
var _last_players := {}


func _init(p_ui: Node) -> void:
	ui = p_ui


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Net.lobby_changed.connect(func() -> void:
		if _page in ["joining", "lobby"] and Net.connected:
			_lobby())
	Net.refused.connect(func(why: String) -> void: _games(why))
	Net.begin.connect(_begin)
	Net.go.connect(_go)
	Net.ended.connect(_scores)


func _process(_delta: float) -> void:
	if Net.playing:
		_last_stats = Net.stats
	if _page == "games" and _list:
		_show_games()
	if _model and is_instance_valid(_model):
		_model.rotation.y += _delta * 0.5


func _open(page: String) -> void:
	_page = page
	Net.find_games(page == "games")


# -- how you look ------------------------------------------------------------------------------------------

func looks() -> Dictionary:
	return {"name": Settings.player_name, "head": Settings.head, "clothes": Settings.clothes, "discord": Discord.call.me if Discord.call else ""}


func open() -> void:
	_open("looks")
	var sides := _two_sides("Play with friends", "On the same Wi-Fi, or anywhere with a join code.")
	var box: VBoxContainer = sides[0]
	var go_on: Array[Button] = []
	var name_ := _field(Settings.player_name, "Your name", 16)
	name_.text_changed.connect(func(text: String) -> void:
		Settings.player_name = text.strip_edges()
		for b in go_on:
			b.disabled = Settings.player_name == "")
	ui._row(box, "Your name", name_)
	var heads := Person.infos().map(func(i: Dictionary) -> String: return i.name)
	var clothes_row := _chooser(box, "Clothes", func(by: int) -> void:
		var fits := Person.wardrobe(Settings.head)
		Settings.clothes = fits[posmod(fits.find(Settings.clothes) + by, fits.size())]
		_dress_model())
	var head_row := _chooser(box, "Character", func(by: int) -> void:
		Settings.head = heads[posmod(heads.find(Settings.head) + by, heads.size())]
		Settings.clothes = Settings.head
		_dress_model())
	box.move_child(head_row, clothes_row.get_index())
	ui._space(box, 14)
	go_on.append(ui._button(box, "Host a game", _rules))
	go_on.append(ui._button(box, "Find a game", _games))
	for b in go_on:
		b.disabled = Settings.player_name == ""
	ui._button(box, "Back", func() -> void:
		Settings.save()
		_open("")
		ui._main_menu())
	_preview(sides[1])


## Two columns: things to press on the left, something to look at on the right.
func _two_sides(title: String, under: String) -> Array:
	var box: VBoxContainer = ui._new_page(Color(0, 0, 0, 0.72), 1300, true)
	ui._label(box, title, 52, Color.WHITE)
	if under:
		ui._label(box, under, 18, Color(0.75, 0.72, 0.7))
	ui._space(box, 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 60)
	box.add_child(row)
	var out := []
	for width: int in [620, 560]:
		var side := VBoxContainer.new()
		side.custom_minimum_size.x = width
		side.add_theme_constant_override("separation", 12)
		row.add_child(side)
		out.append(side)
	return out


func _field(text: String, hint: String, length: int) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = text
	edit.placeholder_text = hint
	edit.max_length = length
	edit.custom_minimum_size = Vector2(290, 46)
	edit.add_theme_font_size_override("font_size", 22)
	return edit


## A row with a button on either side.
func _chooser(box: Control, text: String, change: Callable) -> Control:
	var arrows := HBoxContainer.new()
	arrows.add_theme_constant_override("separation", 10)
	ui._row(box, text, arrows)
	ui._button(arrows, "<", change.bind(-1), 140)
	ui._button(arrows, ">", change.bind(1), 140)
	return arrows.get_parent()


func _preview(side: Control) -> void:
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(460, 640)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(frame)
	_view = SubViewport.new()
	_view.size = Vector2i(460, 640)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	frame.add_child(_view)
	var camera := Camera3D.new()
	camera.fov = 32
	_view.add_child(camera)
	camera.look_at_from_position(Vector3(0, 1.1, 3.7), Vector3(0, 0.94, 0))
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.7, 0.75, 0.85)
	air.environment.ambient_light_energy = 0.5
	_view.add_child(air)
	var lamp := DirectionalLight3D.new()
	lamp.rotation = Vector3(-0.6, 0.6, 0)
	_view.add_child(lamp)
	_model = null
	_dress_model()


func _dress_model() -> void:
	var turned := 0.0
	if _model and is_instance_valid(_model):
		turned = _model.rotation.y
		_model.queue_free()
	_model = Person.build(Settings.head, Settings.clothes)
	_view.add_child(_model)
	_model.rotation.y = turned
	Person.prepare_animations(_model).play("idle")


# -- hosting -----------------------------------------------------------------------------------------------

func _rules() -> void:
	Settings.save()
	_open("rules")
	var box: VBoxContainer = ui._new_page(Color(0, 0, 0, 0.72), 760, true)
	ui._label(box, "Host a game", 52, Color.WHITE)
	ui._space(box, 8)
	var place := OptionButton.new()
	for key: String in Town.MAPS:
		place.add_item(Town.MAPS[key][0])
	place.select(maxi(0, Town.MAPS.keys().find(Net.rules.get("map", "town"))))
	ui._style(place, 20)
	place.item_selected.connect(func(i: int) -> void:
		Net.rules.map = Town.MAPS.keys()[i]
		ui._read_ahead(Net.rules.map))
	ui._row(box, "Map", place)
	var password := _field("", "None", 24)
	password.secret = true
	ui._row(box, "Password", password)
	var far := CheckButton.new()
	far.disabled = Tunnel.program() == ""
	far.button_pressed = Settings.internet and not far.disabled
	far.toggled.connect(func(on: bool) -> void: Settings.internet = on)
	ui._row(box, "Friends can join over the internet" + (" (cloudflared is not installed)" if far.disabled else ""), far)
	var count := HBoxContainer.new()
	var number := Label.new()
	number.add_theme_font_size_override("font_size", 22)
	number.custom_minimum_size.x = 44
	var slider := HSlider.new()
	slider.min_value = 5
	slider.max_value = 35
	slider.step = 5
	slider.custom_minimum_size = Vector2(240, 30)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void:
		Net.rules.people = int(value)
		number.text = str(int(value)))
	slider.value = Net.rules.people
	number.text = str(int(Net.rules.people))
	count.add_child(number)
	count.add_child(slider)
	ui._row(box, "People in town", count)
	var checks: Array[CheckButton] = []
	for i in Weapon.COUNT:
		var check := CheckButton.new()
		check.button_pressed = Net.rules.weapons[i]
		checks.append(check)
		check.toggled.connect(func(on: bool) -> void:
			Net.rules.weapons[i] = on
			if not true in Net.rules.weapons:        # at least one
				check.button_pressed = true)
		ui._row(box, Weapon.NAMES[i], check)
	var hurt := CheckButton.new()
	hurt.button_pressed = Net.rules.friendly_fire
	hurt.toggled.connect(func(on: bool) -> void: Net.rules.friendly_fire = on)
	ui._row(box, "Players can hurt each other", hurt)
	var police := CheckButton.new()
	police.button_pressed = Net.rules.get("police", true)
	police.toggled.connect(func(on: bool) -> void: Net.rules.police = on)
	ui._row(box, "Police come when somebody calls them", police)
	var death := OptionButton.new()
	for key: String in Net.DEATHS:
		death.add_item(DEATH_NAMES[key])
	death.select(Net.DEATHS.find(Net.rules.death))
	ui._style(death, 20)
	death.item_selected.connect(func(i: int) -> void: Net.rules.death = Net.DEATHS[i])
	ui._row(box, "When a player dies", death)
	var wrong: Label = ui._label(box, "", 18, ui.RED.lightened(0.35))
	ui._button(box, "Open the lobby", func() -> void:
		Settings.save()
		if Net.host(looks(), password.text, far.button_pressed):
			_lobby()
		else:
			wrong.text = "Could not open a game. Is another game already being hosted on this PC?")
	ui._button(box, "Back", open)


# -- joining -----------------------------------------------------------------------------------------------

func _games(message := "") -> void:
	Settings.save()
	_open("games")
	var box: VBoxContainer = ui._new_page(Color(0, 0, 0, 0.72), 820, true)
	ui._label(box, "Games on your network", 52, Color.WHITE)
	if message:
		ui._label(box, message, 22, ui.RED.lightened(0.35))
	_list = VBoxContainer.new()
	_list.custom_minimum_size.y = 260
	_list.add_theme_constant_override("separation", 10)
	box.add_child(_list)
	_shown_games = "?"
	var address := _field("", "some-words-like-these", 100)
	ui._row(box, "Friend somewhere else? Their join code", address)
	var by_hand := HBoxContainer.new()
	var password := _field("", "Password, if any", 24)
	password.custom_minimum_size.x = 180
	password.secret = true
	by_hand.add_child(password)
	var knock := func() -> void:
		if address.text.strip_edges() != "":
			_knock(address.text.strip_edges(), password.text)
	address.text_submitted.connect(func(_t: String) -> void: knock.call())
	password.text_submitted.connect(func(_t: String) -> void: knock.call())
	ui._button(by_hand, "Join", knock, 110)
	ui._row(box, "Its password", by_hand)
	ui._button(box, "Back", open)


func _show_games() -> void:
	var now := JSON.stringify(Net.games.values().map(func(g: Dictionary) -> Array: return [g.town, g.players, g.locked, g.started, g.address]))
	if now == _shown_games:
		return
	_shown_games = now
	for child in _list.get_children():
		child.queue_free()
	if Net.games.is_empty():
		ui._label(_list, "Looking for games...", 22, Color(0.75, 0.72, 0.7))
	for g: Dictionary in Net.games.values():
		var why := "already playing" if g.started else "full" if g.players >= Net.MAX_PLAYERS else "other version" if g.version != Net.VERSION else ""
		var button: Button = ui._button(_list, "%s      %d / %d%s%s" % [g.town, g.players, Net.MAX_PLAYERS, "      password" if g.locked else "", "      " + why if why else ""],
			func() -> void: _join(g.address, g.locked))
		button.disabled = why != ""


func _join(address: String, locked: bool) -> void:
	if address == "":
		return
	if locked:
		_open("password")
		var box: VBoxContainer = ui._new_page(Color(0, 0, 0, 0.72), 560, true)
		ui._label(box, "Password", 52, Color.WHITE)
		var password := _field("", "", 24)
		password.secret = true
		box.add_child(password)
		password.grab_focus()
		password.text_submitted.connect(func(text: String) -> void: _knock(address, text))
		ui._button(box, "Join", func() -> void: _knock(address, password.text))
		ui._button(box, "Back", _games)
	else:
		_knock(address, "")


func _knock(address: String, password: String) -> void:
	_open("joining")
	var box: VBoxContainer = ui._new_page(Color(0, 0, 0, 0.72), 560, true)
	ui._label(box, "Joining...", 40, Color.WHITE)
	ui._button(box, "Cancel", func() -> void:
		Net.leave()
		_games())
	Net.join(address, looks(), password)


func _lobby() -> void:
	_open("lobby")
	var box: VBoxContainer = ui._new_page(Color(0, 0, 0, 0.72), 760, true)
	ui._label(box, "Lobby", 52, Color.WHITE)
	var by_seat: Array = Net.players.values()
	by_seat.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.seat < b.seat)
	for i in Net.MAX_PLAYERS:
		var text: String = by_seat[i].name + ("   (host)" if by_seat[i].seat == 0 else "") if i < by_seat.size() else "..."
		ui._label(box, "%d   %s" % [i + 1, text], 28, Color.WHITE if i < by_seat.size() else Color(0.5, 0.48, 0.46))
	ui._space(box, 8)
	var weapons := []
	for i in Weapon.COUNT:
		if Net.rules.weapons[i]:
			weapons.append(Weapon.NAMES[i])
	ui._label(box, "%s.   %d people.   %s.\nPlayers %s hurt each other.   When a player dies: %s." % [Town.MAPS.get(Net.rules.get("map", "town"), ["Town square"])[0], Net.rules.people, ", ".join(weapons),
		"can" if Net.rules.friendly_fire else "can not", DEATH_NAMES[Net.rules.death].to_lower()], 20, Color(0.8, 0.77, 0.75))
	if Net.is_host:
		var mine := Array(IP.get_local_addresses()).filter(func(a: String) -> bool: return a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32)))
		ui._label(box, "Friends find this game in their list. If not, your address is %s. If Windows asks, allow the game on private networks." % " or ".join(mine), 18, Color(0.7, 0.67, 0.65))
		if Net.tunnel:
			if Net.tunnel.code != "":
				ui._label(box, "Join code:  " + Net.tunnel.code, 24, Color.WHITE)
				ui._button(box, "Copy the join code", func() -> void: DisplayServer.clipboard_set(Net.tunnel.code if Net.tunnel else ""))
			else:
				ui._label(box, Net.tunnel.trouble if Net.tunnel.trouble != "" else "Making a join code for friends somewhere else...", 20, Color(0.8, 0.77, 0.75))
		ui._button(box, "Start", Net.start)
	else:
		ui._label(box, "Waiting for the host to start...", 22, Color(0.8, 0.77, 0.75))
	ui._button(box, "Leave", func() -> void:
		Net.leave()
		open())


# -- the game itself ---------------------------------------------------------------------------------------

func _begin() -> void:
	_open("game")
	_last_players = Net.players.duplicate(true)
	await ui.load_town(Town.MAPS.get(Net.rules.get("map", "town"), ["Town square"])[0] + "...")
	if not Net.playing or _page != "game":            # it ended meanwhile
		return
	ui._hold_player(true)
	var box: VBoxContainer = ui._new_page(Color(0.02, 0.015, 0.015), 900)
	ui._label(box, "Waiting for the others...", 30, Color(0.8, 0.76, 0.74)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui._button(box, "Leave", Net.finish if Net.hosting else walk_away)
	Net.loaded(ui.game)


func _go() -> void:
	ui._play()


func walk_away() -> void:
	Net.leave()
	_scores("You left the game.")


func _scores(message: String) -> void:
	if _page != "game":            # only the lobby closed
		_games(message)
		return
	_open("scores")
	var stats := _last_stats
	var players := _last_players
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await ui.main_menu()
	var box: VBoxContainer = ui._new_page(Color(0, 0, 0, 0.72), 860, true)
	ui._label(box, "Scores", 60, Color.WHITE)
	if message:
		ui._label(box, message, 22, Color(0.85, 0.8, 0.78))
	ui._space(box, 10)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 50)
	grid.add_theme_constant_override("v_separation", 12)
	box.add_child(grid)
	for title: String in ["", "Kills", "Headshots", "Limbs"]:
		_cell(grid, title, Color(0.7, 0.67, 0.65))
	var order := players.keys().filter(func(id: int) -> bool: return stats.has(id))
	order.sort_custom(func(a: int, b: int) -> bool: return stats[a].kills > stats[b].kills)
	for id: int in order:
		_cell(grid, players[id].name, Color.WHITE)
		for key: String in ["kills", "headshots", "limbs"]:
			_cell(grid, str(stats[id][key]), Color.WHITE)
	ui._space(box, 16)
	ui._button(box, "Main menu", func() -> void:
		_open("")
		ui._main_menu())


func _cell(grid: Control, text: String, color: Color) -> void:
	var label: Label = ui._label(grid, text, 26, color)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.custom_minimum_size.x = 130
