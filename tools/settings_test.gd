extends "res://tools/menu_test.gd"
# Test: the questions after the intro, and the settings screen with its search. Nothing is saved.


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	Settings.keep_file = true
	Settings.intro_seen = true
	Settings.setup_done = false
	Settings.had_file = true
	var start: Node = load("res://start.tscn").instantiate()
	add_child(start)
	process_mode = Node.PROCESS_MODE_ALWAYS
	await wait(1.0)
	await press(start, "I am 18 or older and I agree")
	await snap("1_gore")
	await press(start, "Full")
	await snap("2_bright")
	await press(start, "Next")
	await wait(2.0)
	await snap("3_testing")
	while not start._page.find_children("*", "Button", true, false):
		await wait(0.2)
	await wait(0.4)
	await snap("4_graphics")
	var best := ""
	for b: Button in start._page.find_children("*", "Button", true, false):
		if "best" in b.text:
			best = b.text
	print("best: ", best)
	await press(start, best)
	await wait(0.6)
	print("in the menu, setup done ", Settings.setup_done, " look ", Options.LOOK_NAMES[Settings.look_level()], " upscaling ", Settings.upscaling)
	await press(start, "Settings")
	for group: String in Options.GROUPS:
		await press(start, group)
		print(group, ": rows ", start._page.find_children("*", "PanelContainer", true, false).size())
		await snap("5_" + group)
	var find: LineEdit = start._page.find_children("*", "LineEdit", true, false)[0]
	for word: String in ["shadow", "fps", "xyzzy"]:
		find.text = word
		find.text_changed.emit(word)
		await wait(0.1)
		print("search ", word, ": ", start._page.find_children("*", "PanelContainer", true, false).size())
	find.text = "fps"
	find.text_changed.emit("fps")
	await snap("6_search")
	await press(start, "Graphics")
	for c: CheckButton in start._page.find_children("*", "CheckButton", true, false).slice(0, 1):
		c.button_pressed = true
	await wait(0.1)
	print("advanced: rows ", start._page.find_children("*", "PanelContainer", true, false).size())
	await press(start, "Back")
	print("back in the menu ", start._page.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text == "Play"))
	get_tree().quit()
