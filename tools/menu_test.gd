extends "res://tools/gore_test.gd"
# Test: goes from the warning to the game and back with real clicks.

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	var before := [Settings.blood, Settings.wounds, Settings.brains, Settings.limbs]
	var map := Settings.map
	Settings.intro_seen = true
	Settings.setup_done = true
	Settings.keep_file = true
	var start: Node = load("res://start.tscn").instantiate()
	add_child(start)
	get_window().mode = Window.MODE_WINDOWED       # the clicks are aimed at a window
	process_mode = Node.PROCESS_MODE_ALWAYS
	await wait(1.1)
	await snap("1_warning")
	await press(start, "I am 18 or older and I agree")
	await wait(9.0)
	await snap("2_menu")
	await press(start, "Settings")
	await snap("3_settings")
	var level: OptionButton = start._page.find_children("*", "OptionButton", true, false)[0]
	level.select(0)
	level.item_selected.emit(0)
	await wait(0.1)
	print("off: ", Settings.blood, Settings.wounds, Settings.brains, Settings.limbs, " level ", Settings.level())
	await snap("4_off")
	level = start._page.find_children("*", "OptionButton", true, false)[0]
	level.item_selected.emit(2)
	await wait(0.1)
	await press(start, "Graphics")
	await snap("4b_graphics")
	await press(start, "Back")
	var chosen: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "town"
	await choose(start, chosen)
	var shots := 0
	while start.game == null or not start.game.ready_to_play:
		await get_tree().process_frame
		if start.game and start.game.town and start.game.town.progress > 0.3 + shots * 0.35 and shots < 2:
			shots += 1
			await snap("1_loading_%d" % shots)
	await wait(0.6)
	print("playing: mouse captured ", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, " camera ", start.game.player.camera.current)
	await snap("5_play")
	key(KEY_ESCAPE)
	await wait(0.3)
	print("paused ", get_tree().paused)
	await snap("6_pause")
	key(KEY_ESCAPE)
	await wait(0.3)
	print("paused after Esc again ", get_tree().paused, " captured ", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	key(KEY_ESCAPE)
	await wait(0.2)
	await press(start, "Main menu")
	await wait(2.0)
	print("back in the room ", start.game == null, " ", start.room != null)
	await snap("7_back")
	await choose(start, "subway")
	while start.game == null or not start.game.ready_to_play:
		await get_tree().process_frame
	await wait(1.0)
	print("second map ", Town.kind, " camera ", start.game.player.camera.current)
	await snap("8_second")
	Settings.map = map
	Settings.blood = before[0]; Settings.wounds = before[1]; Settings.brains = before[2]; Settings.limbs = before[3]
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().quit()


func choose(start: Node, map: String) -> void:
	await press(start, "Play")
	await snap("4c_maps")
	for b: TextureButton in start._page.find_children("*", "TextureButton", true, false):
		if b.get_meta("map") == map:
			b.pressed.emit()
			await wait(0.15)
			return


func press(start: Node, text: String) -> void:
	for b: Button in start._page.find_children("*", "Button", true, false):
		if b.text == text:
			b.pressed.emit()           # not a real click: somebody may be using the mouse
			await wait(0.15)
			return
	print("NO BUTTON ", text)
