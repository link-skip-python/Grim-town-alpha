extends "res://tools/gore_test.gd"
# Makes the pictures and the costs for the settings screen (look/options). Nothing is saved to the settings.

const VIEW := [Vector3(-6.5, 0.12, 17.5), Vector3(2, 2.0, -6)]
var costs := {}


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	seed(8)
	Settings.keep_file = true
	Settings.police = false
	Settings.cam_text = false
	Settings.body_cam = 0
	Settings.film = 0
	Settings.gray = false
	Settings.motion_blur = false
	Settings.brightness = 1.6
	Settings.use_preset(Settings.Level.FULL)
	Settings.use_look(3)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	while not game.ready_to_play:
		await get_tree().process_frame
	pl = game.player
	game.hud.visible = false
	pl.weapon.visible = false
	pl.set_process_unhandled_input(false)
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await wait(1.0)
	Gore.here.pool(Vector3(-3.6, 0.2, 12.6), 1.2)
	await stand()
	await wait(2.0)
	var before := await gpu()
	if FileAccess.file_exists(out + "/pics"):       # only the pictures that show one spot next to itself
		await _closer()
		get_tree().quit()
		return
	for job: Array in [["shadows", [0, 1, 2, 3]], ["detail", [0.4, 1.0, 1.75, 2.5]], ["mirrors", [false, true]], ["gray", [false, true]], ["body_cam", [0, 1, 2]], ["film", [0, 1, 2, 3]],
			["bounce", [0, 1]], ["beams", [false, true]], ["lens", [false, true]], ["motion_blur", [false, true]], ["upscaling", [0, 1, 2, 3, 4, 5, 6, 7]]]:
		await compare(job[0], job[1], job[0] in ["motion_blur", "upscaling"])
	var after := await gpu()
	print("gpu ms at the start %.2f, at the end %.2f" % [before, after])
	# aiming at somebody close
	for i in FirstTime.STEPS.size():
		Settings.brightness = FirstTime.STEPS[i]
		await wait(1.2)
		var im := await grab()
		im.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
		im.save_jpg(out + "/bright_%d.jpg" % i, 0.88)
	strips("brightness", [await at_brightness(0.6), await at_brightness(3.0)])
	Settings.brightness = 1.6
	var p := who("Female_Adult_01", pl.global_position + Vector3(0.75, 0, -2.4), 0.0)
	freeze(p)
	pl.look_toward(p.middle_of() + Vector3(0, 0.45, 0))
	pl.aiming = true
	await compare("depth_blur", [false, true], true)
	pl.aiming = false
	await _closer()
	var f := FileAccess.open(out + "/costs.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(costs, "\t"))
	f.close()
	get_tree().quit()


## Somebody in the sun behind a puddle, then what the gore switches do.
func _closer() -> void:
	var p := who("Business_Female_02", Vector3(-3.4, 0.12, 11.4), 0.4)
	freeze(p)
	pl.global_position = Vector3(-3.9, 0.12, 15.2)
	pl.reset_physics_interpolation()
	await wait(0.3)
	pl.look_toward(Vector3(-3.4, 0.9, 11.6))
	pl.set_physics_process(false)           # nobody pushes the camera
	for job: Array in [["film", [0, 1, 2, 3]], ["body_cam", [0, 1, 2]]]:
		await compare(job[0], job[1], false, 0.5)
	p.global_position = Vector3(30, 0.12, 30)
	for job: Array in [["blood", "chest"], ["wounds", "chest"], ["brains", "head"], ["limbs", "forearm_R"]]:
		var two: Array[Image] = []
		for on: bool in [false, true]:
			Settings.use_preset(Settings.Level.FULL)
			Settings.set(job[0], on)
			var v := who("Male_Adult_13", pl.global_position + Vector3(0.05, 0, -1.05 if job[0] != "limbs" else -1.5), 0.0)
			v.body.heal()
			freeze(v)
			await wait(0.2)
			var look_at_ := v.body.pose()[v.body.skeleton.find_bone(job[1])].origin + Vector3(0, 0.06 if job[0] != "limbs" else 0.15, 0)
			pl.look_toward(look_at_)
			var from := pl.camera.global_position
			var dir := (look_at_ - from).normalized()
			if job[0] == "limbs":
				if on:
					v.body.sever("forearm_R", Vector3(0.5, 1.0, -0.5))
			else:
				var hits := v.body.trace(from, dir, 4.0)
				if hits:
					var hit: Dictionary = hits[0]
					hit.power = 1.5
					hit.burst = 2 if job[0] == "brains" else 0
					v._wound(hit, dir)
			await wait(2.2)
			two.append(await grab())
			v.body.heal()
			v.global_position = Vector3(30, 0.12, 30)
		strips(job[0], two, 0.5)
	Settings.use_preset(Settings.Level.FULL)


func stand() -> void:
	pl.global_position = VIEW[0]
	pl.reset_physics_interpolation()
	await wait(0.3)
	pl.look_toward(VIEW[1])


func at_brightness(value: float) -> Image:
	Settings.brightness = value
	await wait(1.0)
	return await grab()


## The same view with every choice, next to each other, and what each one costs against the cheapest.
func compare(key: String, values: Array, no_picture := false, middle := -1.0) -> void:
	var old: Variant = Settings.get(key)
	var shots: Array[Image] = []
	var times: Array[float] = []
	for value: Variant in values:
		Settings.set(key, value)
		Settings.apply()
		await wait(1.1)
		times.append(await gpu())
		if not no_picture or key == "depth_blur":
			shots.append(await grab())
	Settings.set(key, old)
	Settings.apply()
	if shots:
		strips(key, shots, middle)
	var least: float = times.min()
	costs[key] = times.map(func(t: float) -> float: return snappedf((t - least) / maxf(t, 0.01) * 100.0, 0.1))
	print(key, " ms ", times.map(func(t: float) -> float: return snappedf(t, 0.01)), " costs % ", costs[key])


func gpu() -> float:
	var all: Array[float] = []
	for i in 50:
		await get_tree().process_frame
		all.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	all.sort()
	return all[25]


func grab() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


## With `middle`, every strip shows the same spot.
func strips(key: String, shots: Array, middle := -1.0) -> void:
	var w: int = shots[0].get_width()
	var h: int = shots[0].get_height()
	var all := Image.create(w, h, false, Image.FORMAT_RGB8)
	for i in shots.size():
		var one: Image = shots[i]
		one.convert(Image.FORMAT_RGB8)
		var a := w * i / shots.size()
		var b := w * (i + 1) / shots.size()
		all.blit_rect(one, Rect2i(a if middle < 0.0 else int(w * middle) - (b - a) / 2, 0, b - a, h), Vector2i(a, 0))
		if i:
			all.fill_rect(Rect2i(a - 2, 0, 4, h), Color.WHITE)
	all.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	all.save_jpg(out + "/%s.jpg" % key, 0.88)
