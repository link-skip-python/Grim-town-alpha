class_name FirstTime
extends RefCounted
## After the intro, once: how much gore, how bright, and graphics that fit this PC.

const GORE := [["Full", 2, "Everything: wounds, headshots and bodies that come apart."], ["Reduced", 1, "Blood and wounds, but nobody comes apart."], ["Off", 0, "No blood at all."]]
const LOOKS_LIKE := ["Plain, runs on almost anything", "For older PCs", "Good looks, easy on the PC", "How the game is meant to look", "Everything on, for the fastest PCs"]
const STEPS := [0.6, 1.1, 1.6, 2.2, 3.0]          # the brightness of the pictures
const STREET := 2.4                               # the streets take about this many times as long as the bathroom

var start: Node


func open(p_start: Node) -> void:
	start = p_start
	_gore()


func _title(box: VBoxContainer, number: int, text: String, more: String) -> void:
	box.set_meta("page", self)
	start._label(box, "%d of 3" % number, 18, Color(0.62, 0.58, 0.54))
	start._label(box, text, 50, Color.WHITE)
	start._label(box, more, 21, Color(0.84, 0.81, 0.78))
	start._space(box, 12)


func _gore() -> void:
	var box: VBoxContainer = start._new_page(Color(0.02, 0.015, 0.015), 980)
	_title(box, 1, "How much gore?", "You can change this at any time in Settings.")
	for item: Array in GORE:
		start._button(box, item[0], func() -> void:
			Settings.use_preset(item[1])
			Settings.screen_blood = item[1] > 0
			Settings.apply()
			_bright())
		start._label(box, item[2], 18, Color(0.68, 0.64, 0.61)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		start._space(box, 8)


func _bright() -> void:
	var box: VBoxContainer = start._new_page(Color(0.02, 0.015, 0.015), 1180)
	_title(box, 2, "How bright?", "Slide until it looks right: you can see what is in the shade, and the sky is not washed out.")
	var frame := Control.new()
	frame.custom_minimum_size = Vector2(1180, 440)
	frame.clip_contents = true
	box.add_child(frame)
	var layers: Array[TextureRect] = []
	for i in STEPS.size():
		var one := TextureRect.new()
		one.texture = load("res://look/options/bright_%d.jpg" % i)
		one.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		one.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		frame.add_child(one)
		one.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layers.append(one)
	var show := func(value: float) -> void:
		for i in STEPS.size():
			layers[i].modulate.a = 1.0 if i == 0 else clampf(inverse_lerp(STEPS[i - 1], STEPS[i], value), 0.0, 1.0)
	var slider := HSlider.new()
	slider.min_value = 0.6
	slider.max_value = 3.0
	slider.step = 0.05
	slider.value = Settings.brightness
	slider.custom_minimum_size = Vector2(1180, 44)
	slider.value_changed.connect(func(value: float) -> void:
		Settings.brightness = value
		show.call(value))
	box.add_child(slider)
	show.call(Settings.brightness)
	start._space(box, 6)
	start._button(box, "Next", _graphics)


func _graphics() -> void:
	var box: VBoxContainer = start._new_page(Color(0, 0, 0, 0.72), 980)
	_title(box, 3, "Graphics", "Testing your PC...")
	var bar := BloodBar.new()
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(bar)
	var mine := Settings.LOOK.map(func(key: String) -> Variant: return Settings.get(key))
	var best := await _measure(bar)
	if not is_instance_valid(box) or box.is_queued_for_deletion():
		return
	box = start._new_page(Color(0, 0, 0, 0.72), 980)
	_title(box, 3, "Graphics", "%s is the best fit for your %s." % [Options.LOOK_NAMES[best], RenderingServer.get_video_adapter_name()])
	if Settings.had_file:
		start._button(box, "Keep what I have", func() -> void:
			for i in mine.size():
				Settings.set(Settings.LOOK[i], mine[i])
			_done())
		start._space(box, 6)
	for i: int in [4, 3, 2, 1, 0]:
		var b: Button = start._button(box, Options.LOOK_NAMES[i] + ("   (best for this PC)" if i == best else ""), func() -> void:
			Settings.use_look(i)
			_done())
		b.modulate = Color.WHITE if i == best else Color(0.68, 0.68, 0.68)
		start._label(box, LOOKS_LIKE[i], 16, Color(0.66, 0.62, 0.59)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _done() -> void:
	Settings.setup_done = true
	Settings.apply()
	Settings.save()
	start.main_menu()


## How long this graphics card works on one picture of the old bathroom, with everything on High.
func _measure(bar: BloodBar) -> int:
	var tree := start.get_tree()
	Settings.use_look(3)
	Settings.apply()
	if not is_instance_valid(start.room):
		start.room = MenuRoom.new()
		start.add_child(start.room)
	var view := start.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var times: Array[float] = []
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 4200:
		await tree.process_frame
		var gone := (Time.get_ticks_msec() - began) / 4200.0
		if is_instance_valid(bar):
			bar.value = gone
		if gone > 0.45:
			times.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
	RenderingServer.viewport_set_measure_render_time(view, false)
	times.sort()
	var ms: float = times[times.size() / 2] if times else 0.0
	print("graphics test: ", snappedf(ms, 0.01), " ms on ", RenderingServer.get_video_adapter_name())
	return fitting(ms, RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU)


static func fitting(ms: float, real_card: bool) -> int:
	if ms <= 0.0:                     # it does not tell
		return 3 if real_card else 1
	var street := ms * STREET
	var best := 4 if street < 6.0 else 3 if street < 13.0 else 2 if street < 19.0 else 1 if street < 32.0 else 0
	return best if real_card else mini(best, 2)
