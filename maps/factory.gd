extends Indoors
## The old factory: presses that still run, a belt that still moves, and barrels that go off.


func plan() -> Interior:
	crowd = 30
	return Works.new()


class Works extends Interior:
	const BELT := 17.0            # the belt runs along x at this d
	var begin := Vector2(5.0, 4.0)
	var steel: Material
	var rust: Material
	var green: Material
	var yellow: Material
	var heads: Array = []         # [node, when]
	var crates: Array[Node3D] = []
	var crane: Node3D

	func _init() -> void:
		wide = 56.0
		deep = 36.0

	func build() -> void:
		tall = 8.4
		paint = Color(0.35, 0.36, 0.34)
		steel = plain(Color(0.46, 0.47, 0.48), 0.38, 0.9)
		rust = stuff("rusty_metal_03", 1.6, Color(0.60, 0.55, 0.52))
		green = plain(Color(0.16, 0.36, 0.26), 0.45, 0.1)
		yellow = plain(Color(0.78, 0.52, 0.03), 0.5)
		hull(town._floor("hangar_concrete_floor", 4.0, Vector3(0.85, 0.82, 0.78), 0.001, 0.35), stuff("factory_brick", 2.6, Color(1.0, 0.92, 0.86)), stuff("corrugated_iron_02", 2.4, Color(0.55, 0.50, 0.46)), Color(1.0, 0.86, 0.68), 0.07)
		_beams()
		await get_tree().process_frame
		_presses()
		_belt()
		await get_tree().process_frame
		_store()
		_workshop()
		await get_tree().process_frame
		_office()
		_rest()

	func _beams() -> void:
		# beams, columns, high dirty windows with the evening behind them
		for k in 8:
			var x := 3.5 + k * 7.0
			box(p(x, deep / 2, tall - 0.28), Vector3(0.24, 0.46, deep), rust)
			for d: float in [0.35, deep - 0.35]:
				box(p(x, d, tall / 2), Vector3(0.34, tall, 0.4), rust)
			if k < 7:
				for d: float in [0.12, deep - 0.12]:
					var front := 0.05 if d < 1.0 else -0.05
					box(p(x + 3.5, d, 6.0), Vector3(5.2, 2.2, 0.06), glow(Color(0.95, 0.46, 0.17) if d < 1.0 else Color(0.14, 0.20, 0.34), 0.85))
					for j in 6:
						box(p(x + 0.9 + j * 1.04, d + front, 6.0), Vector3(0.06, 2.2, 0.06), rust)
					for j in 3:
						box(p(x + 3.5, d + front, 4.9 + j * 1.1), Vector3(5.2, 0.07, 0.06), rust)
		for k in 3:                        # the low sun comes in there
			var low := SpotLight3D.new()
			low.transform = Transform3D(Basis.IDENTITY, p(10.0 + k * 17.0, 0.5, 6.6)).looking_at(p(13.5 + k * 17.0, 12.0, 0.0))
			low.light_color = Color(1.0, 0.50, 0.20)
			low.light_energy = 11.0
			low.spot_range = 22.0
			low.spot_angle = 24.0
			low.shadow_enabled = k != 1
			low.light_volumetric_fog_energy = 1.1
			add_child(low)
		for x: float in [14.0, 42.0]:
			for d: float in [11.0, 25.0]:
				lump(x, d, Vector3(0.4, tall, 0.4), rust)
				for k in 5:
					box(p(x, d, 0.15 + k * 0.3), Vector3(0.42, 0.15, 0.42), yellow if k % 2 == 0 else plain(Color(0.04, 0.04, 0.04), 0.6))
		for k in 3:
			rod(p(0.1, 35.4 - k * 0.35, 4.2), p(55.9, 35.4 - k * 0.35, 4.2), [0.16, 0.09, 0.07][k], rust)
		for d: float in [8.6, 10.2, 24.2, 25.8]:
			box(p(wide / 2, d, 0.004), Vector3(wide - 2.0, 0.006, 0.09), yellow)

	## The head comes down, waits, and goes up again: 1.5 s, with the sound.
	func _presses() -> void:
		for k in 4:
			var x := 20.0 + k * 6.4
			var d := 13.0
			lump(x, d, Vector3(2.2, 0.75, 1.7), green)
			box(p(x, d, 0.78), Vector3(1.5, 0.08, 1.2), steel)
			for s: float in [-0.95, 0.95]:
				box(p(x + s, d, 1.95), Vector3(0.30, 2.5, 1.2), green)
				solid(p(x + s, d, 1.95), Vector3(0.30, 2.5, 1.2))
				box(p(x + s * 1.17, d - 0.2, 2.0), Vector3(0.02, 0.5, 0.36), yellow)
			box(p(x, d, 3.5), Vector3(2.5, 1.1, 1.6), green)
			solid(p(x, d, 3.5), Vector3(2.5, 1.1, 1.6))
			rod(p(x, d, 4.0), p(x, d, 4.9), 0.35, steel)
			var n := Node3D.new()
			n.set_meta("moves", true)
			n.position = p(x, d, 2.3)
			add_child(n)
			box(Vector3(0, 0, 0), Vector3(1.4, 0.36, 1.0), steel, n)
			box(Vector3(0, -0.24, 0), Vector3(1.1, 0.14, 0.8), rust, n)
			box(Vector3(0, 0.6, 0), Vector3(0.3, 1.0, 0.3), steel, n)
			heads.append([n, k * 0.375])
			if k % 2 == 0:
				hum("press", p(x, d, 1.2), -3.0, 4.0, 30.0)
				steam(p(x + 0.9, d, 4.0), Vector3(0.6, 1, 0), 0.9)

	func _belt() -> void:
		var rubber := plain(Color(0.035, 0.035, 0.04), 0.7)
		box(p(27.5, BELT, 0.84), Vector3(37.0, 0.07, 0.86), rubber)
		box(p(27.5, BELT, 0.64), Vector3(37.0, 0.05, 0.86), rubber)
		for s: float in [-0.47, 0.47]:
			box(p(27.5, BELT + s, 0.76), Vector3(37.2, 0.20, 0.06), yellow)
		for k in 19:
			var x := 9.4 + k * 2.0
			for s: float in [-0.42, 0.42]:
				box(p(x, BELT + s, 0.34), Vector3(0.07, 0.68, 0.07), green)
			rod(p(x, BELT - 0.42, 0.74), p(x, BELT + 0.42, 0.74), 0.06, steel)
		solid(p(27.5, BELT, 0.44), Vector3(37.0, 0.88, 1.0))
		block(27.5, BELT, 37.0, 1.0)
		for x: float in [8.6, 46.4]:
			lump(x, BELT, Vector3(1.6, 2.0, 1.7), green)
			box(p(x + (0.81 if x < 20 else -0.81), BELT, 1.12), Vector3(0.02, 0.5, 0.8), plain(Color(0.10, 0.10, 0.11), 0.5, 0.6))
		for k in 11:
			var n := Node3D.new()
			n.add_child(Town.model("cardboard_box_01" if k % 3 else "wooden_crate_02"))
			n.scale = Vector3.ONE * (0.9 if k % 3 else 0.62)
			n.rotation.y = randf_range(-0.2, 0.2) + (0.0 if k % 3 else PI / 2)
			add_child(n)
			crates.append(n)
		hum("belt", p(18, BELT, 0.8), -12.0, 3.0, 18.0)
		hum("belt", p(38, BELT, 0.8), -12.0, 3.0, 18.0)

	func _process(delta: float) -> void:
		super(delta)
		for h: Array in heads:
			var t := fmod(_time + h[1], 1.5) / 1.5
			(h[0] as Node3D).position.y = 2.3 - 1.12 * (smoothstep(0.0, 0.10, t) - smoothstep(0.35, 0.85, t))
		for k in crates.size():
			crates[k].position = p(9.2 + fposmod(k * 3.4 + _time * 0.8, 37.0), BELT, 0.88)
		if crane:
			crane.position.x = 27.0 + sin(_time * 0.12) * 11.0

	func _store() -> void:
		for r in 3:
			for k in 4:
				var x := 4.0 + k * 2.5
				var d := 27.6 + r * 2.9
				put("steel_frame_shelves_03", x, d, 0.0, 0.0, 1.0, Vector3(2.35, 2.3, 0.72))
				for j in 4:
					if (k * 3 + r + j) % 4 == 0:
						continue
					put(["cardboard_box_01", "metal_toolbox", "wooden_crate_01", "cement_bag"][(k + j + r) % 4], x - 0.78 + j * 0.52, d, j * 0.2, [0.45, 1.0, 1.55, 0.45][j], 0.8)
		for k in 5:
			put("wooden_crate_02", 15.6 + (k % 3) * 0.65, 33.6 + (k / 3) * 1.3, 0.0, 0.0, 1.0, Vector3(0.55, 0.5, 1.2))
		put("hand_truck", 14.2, 31.0, 0.6)
		put("industrial_storage_cart", 17.2, 28.2, 0.3, 0.0, 1.0, Vector3(1.6, 1.3, 1.1))
		for k in 4:
			put("cement_bag", 19.6 + (k % 2) * 0.1, 34.6, k * 0.1, 0.02 + k * 0.13)
		_lamp_high(8.0, 30.0, Color(1.0, 0.72, 0.40), "", true)

	func _workshop() -> void:
		for k in 3:
			put("old_drill_press", 48.4 + k * 1.7, 1.2, PI, 0.0, 1.0, Vector3(0.6, 1.1, 0.7))
		put("metal_tool_chest", 44.6, 0.9, PI)
		put("tool_cart", 46.0, 3.2, 0.5, 0.0, 1.0, Vector3(1.2, 0.9, 0.7))
		counter(51.0, 5.6, 4.0, 0.0, green, stuff("WoodFloor051", 1.2, Color(1.2, 1.0, 0.9)), 0.92, 0.8)
		for t: Array in [["machete", 49.6, 0.2], ["sledgehammer_01", 50.4, 0.5], ["bolt_cutters_01", 51.2, 0.9], ["rusted_hacksaw", 51.9, 0.3], ["handsaw_wood", 52.5, 1.4], ["metal_toolbox", 49.2, 0.1]]:
			drop_in(t[0], t[1], 5.6, 0.93, t[2], 1.0)
		put("portable_generator", 54.6, 7.8, -PI / 2, 0.0, 1.0, Vector3(0.6, 0.6, 0.85))
		put("wooden_stool_01", 50.6, 6.8)
		put("metal_stool_01", 52.0, 6.9)
		for k in 4:
			put("old_tyre", 54.8, 10.2, k * 0.4, k * 0.2)
		put("power_box_01", 55.8, 13.0, -PI / 2, 1.3)
		_lamp_high(50.0, 5.0, Color(1.0, 0.80, 0.52), "flicker", true)
		shine(p(51, 5.0, 2.6), Color(1.0, 0.85, 0.6), 1.2, 4.5)
		put("caged_hanging_light", 51.0, 5.6, 0.0, 3.1)

	## A box of glass from where somebody watched the hall.
	func _office() -> void:
		var keep := tall
		tall = 3.0
		var green_wall := stuff("peeling_painted_wall", 2.6, Color(0.8, 0.85, 0.8))
		wall(Vector2(44.0, 27.0), Vector2(44.0, deep - 0.14), green_wall, [[2.2, 1.1, 2.1]])
		_office_front(44.0, 55.86, 27.0, green_wall)
		swing(44.0, 29.2, 1.1, PI / 2)
		box(p(50, 31.5, 3.06), Vector3(12.0, 0.12, 9.0), plain(Color(0.4, 0.4, 0.38), 0.9))
		solid(p(50, 31.5, 3.06), Vector3(12.0, 0.12, 9.0), 8)
		for k in 2:
			put("metal_office_desk", 49.0 + k * 4.0, 29.4, 0.0, 0.0, 1.0, Vector3(2.0, 0.79, 0.95))
			put("SchoolChair_01", 49.0 + k * 4.0, 30.4, 0.1 - k * 0.4)
		for k in 4:
			put("drawer_cabinet", 46.0 + k * 1.2, 35.6, 0.0, 0.0, 1.0, Vector3(1.14, 1.88, 0.49))
		put("sofa_02", 54.9, 33.2, -PI / 2)
		put("desk_lamp_arm_01", 49.7, 29.3, 0.6, 0.79)
		television(53.5, 29.3, 0.2, 0.79, true)
		drop_in("clipboard", 48.6, 29.3, 0.8, 0.5, 0.2)
		radio(52.4, 29.2, PI, 0.79, true)
		put("wall_clock", 50.0, deep - 0.15, 0.0, 2.3)
		board("NO ACCIDENTS FOR\n0 DAYS", 52.4, deep - 0.16, 2.2, 0.0, 80, Color(0.95, 0.75, 0.1))
		tube(47.5, 31.5, 1.2, Color(0.95, 1.0, 0.88), "", true)
		tube(52.5, 31.5, 1.2, Color(0.95, 1.0, 0.88), "flicker", false)
		tall = keep

	func _office_front(x0: float, x1: float, d: float, mat: Material) -> void:
		for s: Array in [[0.5, 1.0], [2.7, 0.6]]:
			box(p((x0 + x1) / 2, d, s[0]), Vector3(x1 - x0, s[1], 0.14), mat)
			solid(p((x0 + x1) / 2, d, s[0]), Vector3(x1 - x0, s[1], 0.14))
		block((x0 + x1) / 2, d, x1 - x0, 0.14)
		var w := (x1 - x0) / 6
		for k in 6:
			box(p(x0 + k * w, d, 1.7), Vector3(0.08, 1.4, 0.10), steel)
			_pane(Vector2(w - 0.1, 1.38), p(x0 + (k + 0.5) * w, d, 1.7))

	func _rest() -> void:
		# barrels: shoot them
		for b: Array in [[22.0, 8.0], [22.7, 7.6], [22.2, 7.2], [39.4, 21.4], [40.1, 21.7], [33.0, 30.4], [33.7, 30.0], [33.2, 29.6], [33.9, 30.8], [12.0, 20.6], [53.8, 20.2], [54.4, 20.8], [6.2, 12.8]]:
			barrel(b[0], b[1], "Barrel_01", b[0])
		for b: Array in [[30.6, 33.8], [31.4, 34.2], [30.9, 34.7], [2.0, 16.0], [2.7, 16.4]]:
			put("barrel_03", b[0], b[1], b[0])
		for k in 3:
			put("small_lpg_tank", 36.4 + k * 0.6, 34.6, k)
		for s: Array in [[26.0, 22.4, 0.1], [29.4, 22.9, -0.2], [17.0, 6.4, 1.4]]:
			put("concrete_road_barrier", s[0], s[1], s[2], 0.0, 1.0, Vector3(1.55, 0.83, 0.64))
		put("industrial_storage_cart", 34.0, 6.2, 1.4, 0.0, 1.0, Vector3(1.6, 1.3, 1.1))
		put("industrial_storage_cart", 10.8, 23.0, 0.2, 0.0, 1.0, Vector3(1.6, 1.3, 1.1))
		put("wooden_crate_02", 36.0, 22.6, 0.5, 0.0, 1.0, Vector3(0.9, 0.5, 1.1))
		# tanks on legs, pipes, steam
		for k in 3:
			var x := 24.0 + k * 3.6
			rod(p(x, 31.4, 1.1), p(x, 31.4, 4.6), 1.25, rust)
			turned([[1.25, 0.0], [0.9, 0.45], [0.0, 0.6]], p(x, 31.4, 4.6), self, Vector3.ONE, rust)
			for s: float in [-0.8, 0.8]:
				for e: float in [-0.8, 0.8]:
					box(p(x + s, 31.4 + e, 0.55), Vector3(0.14, 1.1, 0.14), steel)
			_stand(x, 31.4, 0.0, Vector3(2.2, 4.6, 2.2))
			rod(p(x, 31.4, 5.0), p(x, 31.4, 7.4), 0.12, steel)
			rod(p(x, 30.14, 2.4), p(x, 29.9, 2.4), 0.16, plain(Color(0.8, 0.8, 0.75), 0.4))
		rod(p(24.0, 31.4, 7.4), p(31.2, 31.4, 7.4), 0.12, steel)
		hum("boiler", p(27.6, 31.4, 1.5), -9.0, 4.0, 22.0)
		for s: Array in [[21.8, 30.6], [39.0, 34.8], [9.0, 0.9]]:
			steam(p(s[0], s[1], 0.1), Vector3(0.1, 1, 0.1), 1.2)
			sound_of("steam", p(s[0], s[1], 0.3), -14.0, 2.0).autoplay = true
			box(p(s[0], s[1], 0.01), Vector3(0.9, 0.02, 0.9), stuff("metal_grate_rusty", 0.9))
		# the crane goes back and forth under the roof
		crane = put("overhead_crane", 27.0, 18.0, PI / 2, tall - 0.5)
		# lockers and a place to wash
		for k in 6:
			box(p(0.45, 22.0 + k * 0.62, 0.95), Vector3(0.5, 1.9, 0.58), stuff("blue_metal_plate", 1.2, Color(0.8, 0.8, 0.8)))
			box(p(0.72, 22.2 + k * 0.62, 1.1), Vector3(0.03, 0.14, 0.03), steel)
		_stand(0.45, 23.55, 0.0, Vector3(0.5, 1.9, 3.7))
		basin(0.5, 19.4, PI / 2)
		basin(0.5, 18.2, PI / 2, false)
		box(p(28, 0.42, 3.9), Vector3(5.6, 0.9, 0.04), plain(Color(0.05, 0.05, 0.05), 0.6))
		board("SAFETY FIRST", 28, 0.5, 3.9, PI, 260, Color(0.85, 0.62, 0.08))
		# the gate, shut
		box(p(0.2, 8.0, 2.0), Vector3(0.1, 4.0, 5.0), stuff("corrugated_iron_02", 1.4, Color(0.9, 0.7, 0.6)))
		for d: float in [5.4, 10.6]:
			box(p(0.26, d, 2.0), Vector3(0.2, 4.1, 0.2), yellow)
		neon("EXIT", 0.3, 12.0, 2.6, PI / 2, Color(1.0, 0.12, 0.08), 110, 0.6)
		for l: Array in [[10.0, 6.0, ""], [24.0, 6.0, "flicker"], [36.0, 6.0, ""], [10.0, 20.5, ""], [23.0, 20.5, ""], [36.0, 20.5, "flicker"], [49.0, 18.5, ""], [38.0, 30.0, ""], [22.0, 28.0, "dead"]]:
			_lamp_high(l[0], l[1], Color(1.0, 0.76, 0.46), l[2], int(l[0]) % 2 == 0)

	func _lamp_high(x: float, d: float, color: Color, how: String, shadow: bool) -> void:
		rod(p(x, d, tall), p(x, d, 6.3), 0.015, steel)
		var keep := tall
		tall = 6.4
		bulb("hang", x, d, 5.0, color, how, shadow, 0, 14.0)
		tall = keep

	func stains() -> void:
		for s: Array in [[20.0, 11.8, 1.2], [39.2, 11.7, 0.9], [51.5, 7.2, 0.8], [30.0, 25.0, 1.0], [8.0, 25.0, 0.6]]:
			late_stain(s[0], s[1], s[2])
