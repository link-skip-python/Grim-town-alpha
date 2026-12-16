extends "res://tools/gore_test.gd"
# Test: goes from the warning to the game and back with real clicks.

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	var before := [Settings.blood, Settings.wounds, Settings.brains, Settings.limbs]
	var start: Node = load("res://start.tscn").instantiate()
	add_child(start)
	get_window().mode = Window.MODE_WINDOWED       # the clicks are aimed at a window
	process_mode = Node.PROCESS_MODE_ALWAYS
	await wait(1.1)
	await snap("1_warning")
	await press(start, "I am 18 or older and I agree")
	print("agreed, game: ", start.game)
	while start.game == null or not start.game.ready_to_play:
		await get_tree().process_frame
	await wait(0.5)
	await snap("2_menu")
	await press(start, "Settings")
	await snap("3_settings")
	var level: OptionButton = start._page.find_children("*", "OptionButton", true, false)[0]
	level.select(0)
	level.item_selected.emit(0)
	await wait(0.1)
	print("off: ", Settings.blood, Settings.wounds, Settings.brains, Settings.limbs, " level ", Settings.level())
	await snap("4_off")
	level.item_selected.emit(2)
	await press(start, "Graphics")
	await snap("4b_graphics")
	await press(start, "Back")
	await press(start, "Back")
	await press(start, "Play")
	await wait(0.4)
	print("playing: mouse captured ", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, " camera ", start.game.player.camera.current)
	await snap("5_play")
	key(KEY_ESCAPE)
	await wait(0.3)
	print("paused ", get_tree().paused)
	await snap("6_pause")
	key(KEY_ESCAPE)
	await wait(0.3)
	print("paused after Esc again ", get_tree().paused, " captured ", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	Settings.blood = before[0]; Settings.wounds = before[1]; Settings.brains = before[2]; Settings.limbs = before[3]
	Settings.save()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().quit()


func press(start: Node, text: String) -> void:
	for b: Button in start._page.find_children("*", "Button", true, false):
		if b.text == text:
			for pressed: bool in [true, false]:
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = pressed
				e.position = b.get_screen_transform() * (b.size / 2)
				e.global_position = e.position
				Input.parse_input_event(e)
				await get_tree().process_frame
			await wait(0.15)
			return
	print("NO BUTTON ", text)
