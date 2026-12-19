extends Node
# Test: F8 hides the gore (the switches read off, what you chose and what is saved stay), F8 again brings it back.
func _f8() -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_F8
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame

func _ready() -> void:
	await get_tree().process_frame
	Settings.blood = true
	Settings.limbs = true
	print("before: blood ", Settings.blood, " limbs ", Settings.limbs, " safe ", Settings.stream_safe)
	await _f8()
	print("after F8: blood ", Settings.blood, " limbs ", Settings.limbs, " safe ", Settings.stream_safe, " wanted blood ", Settings.wanted("blood"), " level ", Settings.level())
	var cfg := ConfigFile.new()
	for key: String in ["blood", "limbs"]:
		cfg.set_value("s", key, Settings.wanted(key))
	print("would save: ", cfg.get_value("s", "blood"), " ", cfg.get_value("s", "limbs"))
	await _f8()
	print("after F8 again: blood ", Settings.blood, " limbs ", Settings.limbs, " safe ", Settings.stream_safe)
	get_tree().quit()
