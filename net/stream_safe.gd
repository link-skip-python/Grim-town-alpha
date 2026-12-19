class_name StreamSafe
extends CanvasLayer
## Safe for a stream: while you stream on Discord (if Discord tells the game), or after F8, there is no gore:
## blood, holes, brains and limbs all read as off, and what was already lying about is cleared. F8 again, or
## the end of the stream, brings it back. A small tag in the corner says when it is on.

var _by_hand := false
var _tag: Label


func _ready() -> void:
	layer = 61
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tag = Label.new()
	_tag.text = "STREAM SAFE: no gore (F8)"
	_tag.add_theme_font_size_override("font_size", 14)
	_tag.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	_tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_tag.add_theme_constant_override("outline_size", 4)
	_tag.anchor_left = 0.5
	_tag.anchor_right = 0.5
	_tag.offset_left = -150
	_tag.offset_right = 150
	_tag.offset_top = 58
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.visible = false
	add_child(_tag)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F8:
		_by_hand = not _by_hand


func _process(_delta: float) -> void:
	var streaming: bool = Discord.call != null and Discord.call.streaming()
	var safe := _by_hand or streaming
	if safe != Settings.stream_safe:
		Settings.stream_safe = safe
		if safe and Gore.here:
			Gore.here.clear()                     # the blood and pieces already there go too
		Settings.changed.emit()
	_tag.visible = safe
	_tag.text = "STREAM SAFE: no gore (streaming)" if streaming and not _by_hand else "STREAM SAFE: no gore (F8)"
