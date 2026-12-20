extends "res://tools/menu_test.gd"
# Test: reporting a bug from the game, the question after a crash, and what is taken out of the log.
# First: node tools/bug_helper/test.mjs serve


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.keep_file = true
	Settings.intro_seen = true
	Settings.setup_done = true
	Settings.player_name = "Zork.The(Great"
	var who_ := OS.get_environment("USERNAME")
	var dirty := "at C:\\Users\\%s\\Downloads\\x.gd\nfrom C:/Users/%s/y and %s on %s\nhttps://abc.trycloudflare.com/?k=SECRET 192.168.1.20 me.two@mail.com\nkey ghp_1234567890abcdefghijklmnop\nDiscord: hello Bob\nZork.The(Great joined\nat: foo (res://npc.gd:120)" % [who_, who_, who_, OS.get_environment("COMPUTERNAME")]
	var clean := Bugs.tidy_log(dirty)
	print(clean.replace(who_, "<<LEAK>>"))
	var bad := [who_, OS.get_environment("COMPUTERNAME"), "trycloudflare", "SECRET", "192.168", "mail.com", "ghp_", "Bob", "Zork"].filter(func(w: String) -> bool: return w.to_lower() in clean.to_lower())
	print("left in the log: ", bad.size(), " | place in the code kept: ", "npc.gd:120" in clean)
	# a crash leaves its mark
	var mark := "user://bugs_test.json"
	for pid: int in [0, 4000000, OS.get_process_id()]:
		var f := FileAccess.open(mark, FileAccess.WRITE)
		f.store_string(JSON.stringify({"pid": pid}))
		f.close()
		print("mark of ", "this very game" if pid == OS.get_process_id() else str(pid), ": crashed ", Bugs.left_behind(mark))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(mark))
	print("no mark: crashed ", Bugs.left_behind(mark))

	var start: Node = load("res://start.tscn").instantiate()
	add_child(start)
	await wait(0.5)
	Bugs.crashed = true
	await press(start, "I am 18 or older and I agree")
	await wait(1.5)
	print("asks after a crash: ", Bugs._page != null and Bugs._crash)
	await snap("1_crash")
	Bugs.url = ""
	Bugs._press_send()
	print("without an address: ", Bugs._state.text)
	Bugs.close()
	print("asks again: ", Bugs.crashed)
	Settings.map = "town"
	await choose(start, "town")
	while start.game == null or not start.game.ready_to_play:
		await get_tree().process_frame
	await wait(0.6)
	var mouse := Input.mouse_mode
	key(KEY_F2)
	await wait(0.3)
	print("F2 in the game: open ", Bugs._page != null, " paused ", get_tree().paused, " mouse free ", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	Bugs.url = "http://127.0.0.1:8791/"
	Bugs._press_send()
	print("nothing typed: ", Bugs._state.text)
	Bugs._text.text = "I fell through the floor of the bakery, says %s" % who_
	Bugs._text.text_changed.emit()
	for b: Button in Bugs._page.find_children("*", "Button", true, false):
		if b.text.begins_with("See"):
			b.pressed.emit()
	await wait(0.2)
	await snap("2_report")
	print("what they see has the name: ", who_.to_lower() in Bugs._all.text.to_lower(), " | letters ", Bugs._all.text.length())
	Bugs._press_send()
	for i in 50:
		await wait(0.1)
		if Bugs.sent:
			break
	print("sent: ", Bugs._state.text)
	await snap("3_sent")
	key(KEY_ESCAPE)
	await wait(0.2)
	print("closed ", Bugs._page == null, " paused ", get_tree().paused, " mouse as before ", Input.mouse_mode == mouse)
	key(KEY_F2)
	await wait(0.2)
	Bugs._text.text = "and another one"
	Bugs._press_send()
	print("a second one at once: ", Bugs._state.text)
	Bugs._quiet_until = 0
	Bugs._web.timeout = 3.0
	Bugs.url = "http://127.0.0.1:9/"
	Bugs._press_send()
	for i in 60:
		await wait(0.1)
		if Bugs._state.text != "Sending...":
			break
	print("no internet: ", Bugs._state.text, " | can try again ", not Bugs._send.disabled, " | text still there ", Bugs._text.text != "")
	Bugs.close()
	get_tree().quit()
