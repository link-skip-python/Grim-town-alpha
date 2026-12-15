class_name Chat
extends Control
## What the players say to each other: T to type, Enter to send.

const KEEP := 12.0

var player: Player
var _lines := VBoxContainer.new()
var _edit := LineEdit.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.position += Vector2(24, -70)
	box.custom_minimum_size.x = 560
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_lines)
	_edit.max_length = 120
	_edit.placeholder_text = "Say something..."
	_edit.visible = false
	_edit.add_theme_font_size_override("font_size", 20)
	box.add_child(_edit)
	_edit.text_submitted.connect(func(text: String) -> void:
		Net.say(text)
		close())
	_edit.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			_edit.accept_event()
			close())
	Net.said.connect(hear)


func open() -> void:
	player.busy = true
	player.aiming = false
	_edit.text = ""
	_edit.visible = true
	_edit.grab_focus()


func close() -> void:
	if _edit.visible:
		player.busy = false
		_edit.release_focus()
		_edit.visible = false


func hear(who: String, text: String) -> void:
	var line := Label.new()
	line.text = "%s: %s" % [who, text] if who else text
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", 20)
	line.add_theme_constant_override("outline_size", 7)
	line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	line.modulate = Color.WHITE if who else Color(0.8, 0.8, 0.8)
	_lines.add_child(line)
	if _lines.get_child_count() > 8:
		_lines.get_child(0).queue_free()
	var tween := line.create_tween()
	tween.tween_property(line, "modulate:a", 0.0, 1.0).set_delay(KEEP)
	tween.tween_callback(line.queue_free)
