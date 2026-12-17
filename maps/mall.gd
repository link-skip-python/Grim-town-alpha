extends Indoors
## The shopping mall: a hall with a fountain, shops around it and a gallery above them.


func plan() -> Interior:
	crowd = 40
	return Mall.new()


class Mall extends Interior:
	const L := 9.0               # the shops on the left end here
	const R := 45.0              # and on the right they start here
	const BACK := 28.0           # the ones at the back
	const LOW := 3.3             # their ceiling
	var begin := Vector2(22.0, 2.4)
	var white: Material
	var steel: Material
	var cream: Material

	func _init() -> void:
		wide = 54.0
		deep = 38.0

	func build() -> void:
		tall = 7.4
		paint = Color(0.55, 0.50, 0.42)
		white = plain(Color(0.80, 0.78, 0.74), 0.6)
		cream = plain(Color(0.66, 0.60, 0.52), 0.7)
		steel = plain(Color(0.68, 0.69, 0.70), 0.22, 1.0)
		hull(town._floor("Tiles036", 2.4, Vector3(0.86, 0.80, 0.72), 0.001, 0.0), cream, plain(Color(0.72, 0.70, 0.68), 0.9), Color(1.0, 0.94, 0.86), 0.16)
		_frame()
		await get_tree().process_frame
		_fountain()
		_hall()
		await get_tree().process_frame
		_clothes(0.0, 0.0, 9.0)
		_toys(0.0, 9.0, 18.5)
		_furniture(0.0, 18.5, 28.0)
		await get_tree().process_frame
		_electronics(0.0, 10.0)
		_arcade(10.0, 19.0)
		_jeweller(19.0, 28.0)
		await get_tree().process_frame
		_food()
		_super()

	## A shop front in a wall along d at `x` (left or right side), from d0 to d1: glass, and a wide way in.
	func _front_side(x: float, d0: float, d1: float, name_: String, color: Color, yaw: float) -> void:
		var mid := (d0 + d1) / 2
		var frame := plain(Color(0.10, 0.10, 0.11), 0.3, 0.6)
		var into := 1.0 if yaw > 0.0 else -1.0
		box(p(x, mid, 2.92), Vector3(0.24, 0.80, d1 - d0), frame)
		solid(p(x, mid, 2.92), Vector3(0.24, 0.80, d1 - d0))
		for d: float in [d0 + 0.1, mid - 1.3, mid + 1.3, d1 - 0.1]:
			box(p(x, d, 1.26), Vector3(0.16, 2.52, 0.16), frame)
			solid(p(x, d, 1.26), Vector3(0.16, 2.52, 0.16))
			block(x, d, 0.16, 0.16)
		for s: Array in [[d0 + 0.18, mid - 1.38], [mid + 1.38, d1 - 0.18]]:
			var c: float = (s[0] + s[1]) / 2
			var w: float = s[1] - s[0]
			box(p(x, c, 0.1), Vector3(0.14, 0.2, w), frame)
			solid(p(x, c, 0.1), Vector3(0.14, 0.2, w))
			block(x, c, 0.14, w)
			var n := Node3D.new()
			n.position = p(x, c)
			n.rotation.y = PI / 2
			add_child(n)
			_pane(Vector2(w, 2.28), Vector3(0, 1.36, 0), n)
		neon(name_, x + into * 0.16, mid, 2.95, yaw, color, 190, 1.3)

	func _front_back(d: float, x0: float, x1: float, name_: String, color: Color) -> void:
		var mid := (x0 + x1) / 2
		var frame := plain(Color(0.10, 0.10, 0.11), 0.3, 0.6)
		box(p(mid, d, 2.92), Vector3(x1 - x0, 0.80, 0.24), frame)
		solid(p(mid, d, 2.92), Vector3(x1 - x0, 0.80, 0.24))
		for x: float in [x0 + 0.1, mid - 2.2, mid + 2.2, x1 - 0.1]:
			box(p(x, d, 1.26), Vector3(0.16, 2.52, 0.16), frame)
			solid(p(x, d, 1.26), Vector3(0.16, 2.52, 0.16))
			block(x, d, 0.16, 0.16)
		for s: Array in [[x0 + 0.18, mid - 2.28], [mid + 2.28, x1 - 0.18]]:
			var c: float = (s[0] + s[1]) / 2
			var w: float = s[1] - s[0]
			box(p(c, d, 0.1), Vector3(w, 0.2, 0.14), frame)
			solid(p(c, d, 0.1), Vector3(w, 0.2, 0.14))
			block(c, d, w, 0.14)
			for k in 2:
				_pane(Vector2(w / 2 - 0.04, 2.28), p(s[0] + w * (0.25 + k * 0.5), d, 1.36))
		neon(name_, mid, d - 0.16, 2.95, 0.0, color, 190, 1.3)

	func _frame() -> void:
		var flat := plain(Color(0.74, 0.72, 0.68), 0.9)
		var keep := tall
		tall = LOW
		for d: float in [9.0, 18.5]:
			wall(Vector2(0.14, d), Vector2(L, d), cream)
		for d: float in [10.0, 19.0]:
			wall(Vector2(R, d), Vector2(wide - 0.14, d), cream)
		wall(Vector2(L, BACK), Vector2(0.14, BACK), cream)
		wall(Vector2(R, BACK), Vector2(wide - 0.14, BACK), cream)
		wall(Vector2(27.0, BACK), Vector2(27.0, deep - 0.14), cream)
		for x: float in [L, R]:
			wall(Vector2(x, BACK), Vector2(x, deep - 0.14), cream)
			block(L / 2 if x == L else (R + wide) / 2, (BACK + deep) / 2, 9.0, 10.0)      # shut: nobody gets in there
		tall = keep
		# the gallery: floor, edge, railing, shut shops behind it
		for s: Array in [[L / 2, BACK / 2, L, BACK], [(R + wide) / 2, BACK / 2, wide - R, BACK], [wide / 2, (BACK + deep) / 2, wide, deep - BACK]]:
			box(p(s[0], s[1], LOW + 0.16), Vector3(s[2], 0.30, s[3]), flat)
			solid(p(s[0], s[1], LOW + 0.16), Vector3(s[2], 0.30, s[3]), 8 | 1)
		for s: Array in [[L, 1.0], [R, -1.0]]:
			box(p(s[0] + s[1] * 0.6, BACK / 2, LOW + 0.16), Vector3(1.2, 0.30, BACK), flat)
			box(p(s[0] + s[1] * 1.22, BACK / 2, LOW + 0.16), Vector3(0.05, 0.36, BACK), steel)
			box(p(s[0] + s[1] * 1.2, BACK / 2, LOW + 1.32), Vector3(0.06, 0.05, BACK), steel)
			box(p(s[0] + s[1] * 1.2, BACK / 2, LOW + 0.8), Vector3(0.015, 0.95, BACK), _clear())
			solid(p(s[0] + s[1] * 0.6, BACK / 2, LOW + 0.16), Vector3(1.2, 0.30, BACK), 8)
		box(p(wide / 2, BACK - 1.22, LOW + 0.16), Vector3(R - L, 0.36, 0.05), steel)
		box(p(wide / 2, BACK - 0.6, LOW + 0.16), Vector3(R - L, 0.30, 1.2), flat)
		box(p(wide / 2, BACK - 1.2, LOW + 1.32), Vector3(R - L, 0.05, 0.06), steel)
		box(p(wide / 2, BACK - 1.2, LOW + 0.8), Vector3(R - L, 0.95, 0.015), _clear())
		solid(p(wide / 2, BACK - 0.6, LOW + 0.16), Vector3(R - L, 0.30, 1.2), 8)
		var names := [["SHOES", Color(1.0, 0.35, 0.6)], ["BOOKS", Color(0.4, 0.8, 1.0)], ["HAIR", Color(1.0, 0.8, 0.3)], ["TRAVEL", Color(0.3, 1.0, 0.7)], ["OPTICS", Color(0.6, 0.6, 1.0)], ["GIFTS", Color(1.0, 0.4, 0.3)]]
		for k in 6:
			var left := k < 3
			var d := 4.8 + (k % 3) * 9.2
			var x := 3.0 if left else wide - 3.0
			var out := 1.0 if left else -1.0
			box(p(x, d, LOW + 1.75), Vector3(0.1, 2.8, 7.6), stuff("corrugated_iron_02", 1.6, Color(0.75, 0.75, 0.78)))
			box(p(x, d, LOW + 3.45), Vector3(0.2, 0.7, 8.8), plain(Color(0.12, 0.12, 0.13), 0.4))
			neon(names[k][0], x + out * 0.14, d, LOW + 3.45, PI / 2 * out, names[k][1], 150, 0.5)
		# glass roof: cold evening light through it
		for k in 5:
			var x := 13.0 + k * 7.0
			box(p(x, 14, tall - 0.01), Vector3(5.6, 0.06, 21.0), glow(Color(0.20, 0.30, 0.52), 0.55))
			for j in 8:
				box(p(x, 4.0 + j * 2.9, tall - 0.06), Vector3(5.7, 0.10, 0.10), steel)
			box(p(x, 14, tall - 0.06), Vector3(0.10, 0.10, 21.0), steel)
		for x: float in [L + 1.1, R - 1.1]:
			for d: float in [0.6, 9.2, 18.6, 26.9]:
				rod(p(x, d, 0.0), p(x, d, tall), 0.26, white, true)
				rod(p(x, d, 0.0), p(x, d, 0.25), 0.34, steel)

	static func _clear() -> StandardMaterial3D:
		var g := StandardMaterial3D.new()
		g.albedo_color = Color(0.75, 0.9, 0.95, 0.13)
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.roughness = 0.04
		return g

	func _fountain() -> void:
		var stone := stuff("Marble005", 1.6, Color(0.85, 0.82, 0.78))
		var c := p(27, 14.5)
		turned([[3.0, 0.0], [3.05, 0.45], [3.05, 0.52], [2.62, 0.52], [2.6, 0.12], [0.0, 0.12]], c, self, Vector3.ONE, stone)
		turned([[0.5, 0.1], [0.22, 0.4], [0.2, 1.0], [0.5, 1.12], [1.1, 1.30], [1.14, 1.36], [1.0, 1.34], [0.2, 1.2], [0.14, 1.75], [0.5, 1.86], [0.56, 1.92], [0.0, 1.88]], c, self, Vector3.ONE, stone)
		var water := StandardMaterial3D.new()
		water.albedo_color = Color(0.12, 0.30, 0.34, 0.6)
		water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		water.roughness = 0.03
		water.metallic = 0.3
		turned([[2.62, 0.40], [0.0, 0.40]], c, self, Vector3.ONE, water)
		turned([[1.06, 1.335], [0.0, 1.335]], c, self, Vector3.ONE, water)
		for k in 16:
			var a := k * TAU / 16
			solid(p(27 + sin(a) * 2.8, 14.5 + cos(a) * 2.8, 0.26), Vector3(0.9, 0.52, 0.9))
		solid(p(27, 14.5, 0.9), Vector3(0.6, 1.8, 0.6))
		block(27, 14.5, 5.0, 5.0)
		block(27, 14.5, 6.3, 2.6)
		block(27, 14.5, 2.6, 6.3)
		var jet := GPUParticles3D.new()
		var how := ParticleProcessMaterial.new()
		how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		how.emission_ring_axis = Vector3.UP
		how.emission_ring_radius = 0.5
		how.emission_ring_inner_radius = 0.02
		how.emission_ring_height = 0.0
		how.direction = Vector3.UP
		how.spread = 16.0
		how.initial_velocity_min = 2.6
		how.initial_velocity_max = 3.4
		jet.process_material = how
		var drop := QuadMesh.new()
		drop.size = Vector2(0.022, 0.12)
		var look := StandardMaterial3D.new()
		look.albedo_color = Color(0.82, 0.92, 1.0, 0.45)
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		look.emission_enabled = true
		look.emission = Color(0.4, 0.6, 0.8) * 0.4
		drop.material = look
		jet.draw_pass_1 = drop
		jet.amount = 420
		jet.lifetime = 1.0
		jet.visibility_aabb = AABB(Vector3(-3, -2, -3), Vector3(6, 4, 6))
		jet.position = c + Vector3(0, 1.9, 0)
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(jet)
		hum("fountain", c + Vector3(0, 1, 0), -8.0, 4.0, 26.0)
		for k in 4:
			var a := k * TAU / 4 + 0.4
			shine(c + Vector3(sin(a) * 1.9, 0.34, cos(a) * 1.9), Color(0.35, 0.85, 1.0), 0.9, 2.6)
		for s: float in [-1.0, 1.0]:
			put("planter_box_02", 27 + s * 4.4, 14.5, PI / 2)
			put("potted_plant_04", 27 + s * 4.4, 11.8, 0.0, 0.0, 3.2)
			put("potted_plant_02", 27 + s * 4.4, 17.2, 0.0, 0.0, 1.6)

	func _hall() -> void:
		for k in 3:
			for j in 3:
				if k == 1 and j == 1:
					shine(p(27, 14.5, 6.4), Color(1.0, 0.92, 0.80), 3.4, 14.0, true)
					continue
				var x := 15.0 + k * 12.0
				var d := 4.5 + j * 10.0
				rod(p(x, d, tall), p(x, d, 5.6), 0.012, steel)
				turned([[0.0, 0.5], [0.12, 0.46], [0.5, 0.1], [0.52, 0.0], [0.48, 0.0], [0.10, 0.40], [0.0, 0.42]], p(x, d, 5.1), self, Vector3.ONE, plain(Color(0.10, 0.10, 0.10), 0.4, 0.6))
				_ball(p(x, d, 5.25), 0.16, glow(Color(1.0, 0.88, 0.68), 4.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				shine(p(x, d, 4.9), Color(1.0, 0.89, 0.72), 2.6, 11.0, (k + j) % 2 == 0)
		for d: float in [6.0, 23.0]:
			for x: float in [16.5, 37.5]:
				put("sofa_03", x, d, 0.0 if d < 10 else PI, 0.0, 0.85, Vector3(2.3, 0.9, 0.8))
				put("potted_plant_04", x + 1.9, d, 0.0, 0.0, 3.2)
				put("metal_trash_can", x - 1.8, d)
		for s: Array in [["50 % OFF EVERYTHING", 13.0, 12.0, Color(0.55, 0.03, 0.05)], ["YOU DESERVE IT", 41.0, 12.0, Color(0.05, 0.22, 0.45)], ["FIND IT HERE", 13.0, 21.0, Color(0.30, 0.10, 0.40)], ["OPEN TILL MIDNIGHT", 41.0, 21.0, Color(0.02, 0.30, 0.20)]]:
			box(p(s[1], s[2], 1.1), Vector3(1.1, 2.2, 0.2), plain(Color(0.10, 0.10, 0.11), 0.3, 0.7))
			_stand(s[1], s[2], 0.0, Vector3(1.1, 2.2, 0.2))
			poster(s[0], s[1], s[2] - 0.08, 1.15, 0.0, 0.9, 1.9, s[3], Color.WHITE, 1.0, 70)
			poster(s[0], s[1], s[2] + 0.08, 1.15, PI, 0.9, 1.9, s[3], Color.WHITE, 1.0, 70)
		# the doors to the street, shut for the night
		var frame := plain(Color(0.10, 0.10, 0.11), 0.3, 0.6)
		for k in 4:
			var x := 23.4 + k * 2.4
			box(p(x, 0.18, 1.3), Vector3(2.2, 2.5, 0.03), plain(Color(0.02, 0.03, 0.05), 0.04, 0.3))
			box(p(x - 1.16, 0.2, 1.35), Vector3(0.12, 2.7, 0.12), frame)
		box(p(27, 0.2, 2.74), Vector3(9.8, 0.16, 0.14), frame)
		box(p(31.8, 0.2, 1.35), Vector3(0.12, 2.7, 0.12), frame)
		neon("GRAND CENTRAL MALL", 27, 0.22, 4.4, PI, Color(1.0, 0.62, 0.25), 300, 1.4)
		put("security_camera_01", 10.4, 5.0, 0.8, 3.0)

	func _ball(at: Vector3, r: float, mat: Material, parent: Node3D = self, many := false) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 14
		s.rings = 7
		m.mesh = s
		m.material_override = mat
		m.position = at
		parent.add_child(m)
		if many:
			_boxes.append(m)
		return m

	func _shop_light(x0: float, x1: float, d0: float, d1: float, color: Color, power := 1.5) -> void:
		for k in 2:
			for j in 2:
				box(p(lerpf(x0, x1, 0.28 + k * 0.44), lerpf(d0, d1, 0.28 + j * 0.44), LOW - 0.03), Vector3(0.6, 0.03, 0.6), glow(color, 2.6))
		shine(p((x0 + x1) / 2, (d0 + d1) / 2, 2.9), color, power, 7.5, true)

	func _till(x: float, d: float, yaw: float, long := 1.8) -> void:
		counter(x, d, long, yaw, plain(Color(0.14, 0.14, 0.15), 0.4), white, 0.98, 0.6)
		put("CashRegister_01", x, d, yaw + PI, 0.98, 0.9)

	## Clothes on rails and folded on tables, dummies in the window.
	func _clothes(x0: float, d0: float, d1: float) -> void:
		_front_side(L, d0 + 0.14, d1, "VELVET", Color(1.0, 0.30, 0.62), PI / 2)
		rug(4.5, 4.5, 8.7, 8.6, stuff("WoodFloor051", 2.0, Color(1.4, 1.3, 1.2)))
		var colors := [Color(0.40, 0.05, 0.08), Color(0.06, 0.10, 0.25), Color(0.65, 0.62, 0.56), Color(0.05, 0.05, 0.06), Color(0.30, 0.34, 0.18), Color(0.62, 0.36, 0.10), Color(0.16, 0.30, 0.36)]
		for r in 3:
			var d := 1.9 + r * 2.3
			for s: float in [1.7, 4.3]:
				rod(p(s, d, 0.02), p(s, d, 1.5), 0.016, steel)
			rod(p(1.7, d, 1.5), p(4.3, d, 1.5), 0.016, steel)
			block(3.0, d, 2.7, 0.5)
			solid(p(3.0, d, 0.8), Vector3(2.6, 1.5, 0.35), Pane.LAYER)
			for k in 26:
				var shirt := box(p(1.82 + k * 0.093, d, 1.08 - (k % 3) * 0.02), Vector3(0.035, 0.74, 0.42), plain(colors[(k / 5 + r) % 7], 0.95))
				shirt.rotation.y = randf_range(-0.1, 0.1)
				shirt.rotation.x = randf_range(-0.02, 0.02)
		lump(6.6, 4.6, Vector3(0.8, 0.8, 1.8), white)
		for k in 8:
			for j in 3:
				box(p(6.42 + (k % 2) * 0.36, 3.95 + (k / 2) * 0.43, 0.83 + j * 0.05), Vector3(0.30, 0.045, 0.34), plain(colors[(k + j) % 7], 0.95))
		_till(1.6, 8.2, 0.0)
		put("ornate_mirror_01", 0.2, 6.6, PI / 2, 1.2, 1.6)
		for k in 2:
			_dummy(8.1, 1.6 + k * 5.8, PI / 2, colors[k * 2], colors[k + 3])
		_shop_light(x0, L, d0, d1, Color(1.0, 0.86, 0.80))

	func _dummy(x: float, d: float, yaw: float, top: Color, low: Color) -> void:
		var n := Node3D.new()
		n.position = p(x, d)
		n.rotation.y = yaw
		add_child(n)
		var skin := plain(Color(0.82, 0.80, 0.77), 0.25)
		turned([[0.18, 0.0], [0.17, 0.03], [0.0, 0.03]], Vector3.ZERO, n, Vector3.ONE, steel)
		for s: float in [-0.09, 0.09]:
			turned([[0.05, 0.03], [0.045, 0.1], [0.065, 0.4], [0.06, 0.48], [0.09, 0.85], [0.0, 0.9]], Vector3(s, 0, 0), n, Vector3.ONE, plain(low, 0.9))
			turned([[0.035, 0.75], [0.03, 0.8], [0.045, 1.1], [0.05, 1.36], [0.0, 1.42]], Vector3(s * 2.4, 0, 0), n, Vector3.ONE, skin)
		turned([[0.15, 0.80], [0.17, 0.92], [0.13, 1.08], [0.18, 1.30], [0.16, 1.42], [0.06, 1.48], [0.0, 1.48]], Vector3.ZERO, n, Vector3(1, 1, 0.66), plain(top, 0.9))
		turned([[0.05, 1.46], [0.048, 1.54], [0.075, 1.60], [0.09, 1.70], [0.075, 1.79], [0.0, 1.83]], Vector3.ZERO, n, Vector3(0.9, 1, 1.1), skin)
		_stand(x, d, yaw, Vector3(0.45, 1.8, 0.35))

	## Balls, blocks, bears.
	func _toys(x0: float, d0: float, d1: float) -> void:
		_front_side(L, d0, d1, "TOY BOX", Color(1.0, 0.85, 0.15), PI / 2)
		rug(4.5, (d0 + d1) / 2, 8.7, d1 - d0 - 0.2, plain(Color(0.34, 0.20, 0.10), 1.0))
		var bright := [Color(0.85, 0.06, 0.05), Color(0.05, 0.30, 0.80), Color(0.95, 0.72, 0.02), Color(0.06, 0.55, 0.14), Color(0.90, 0.30, 0.60)]
		for r in 2:
			shelves(3.0, 11.2 + r * 2.6, 3.4, 0.0, [0, 1, 2, 3], true, 4, 1.6)
		for k in 3:
			lump(6.7, 11.0 + k * 2.6, Vector3(0.9, 0.5, 0.9), plain(bright[k], 0.5))
			for j in 6:
				_bear(6.45 + (j % 3) * 0.26, 10.8 + k * 2.6 + (j / 3) * 0.36, 0.5, randf_range(-0.5, 0.5) + PI / 2, [Color(0.35, 0.18, 0.07), Color(0.62, 0.45, 0.28), Color(0.75, 0.72, 0.68)][(j + k) % 3])
		for k in 22:
			_ball(p(0.75 + (k % 4) * 0.23, 17.0 + (k / 4 % 3) * 0.23, 0.12 + (k / 12) * 0.19), 0.11, plain(bright[k % 5], 0.35), self, true)
		lump(1.1, 17.25, Vector3(1.1, 0.42, 1.0), _clear())
		_till(5.2, 17.6, 0.0)
		_shop_light(x0, L, d0, d1, Color(1.0, 0.95, 0.85))

	func _bear(x: float, d: float, y: float, yaw: float, color: Color) -> void:
		var n := Node3D.new()
		n.position = p(x, d, y)
		n.rotation.y = yaw
		add_child(n)
		var fur := plain(color, 1.0)
		var nose := plain(Color(0.03, 0.02, 0.02), 0.4)
		for b: Array in [[0.0, 0.09, 0.0, 0.085, fur], [0.0, 0.225, 0.01, 0.068, fur], [-0.05, 0.285, 0.0, 0.026, fur], [0.05, 0.285, 0.0, 0.026, fur], [0.0, 0.21, 0.062, 0.03, plain(color.lightened(0.3), 1.0)], [0.0, 0.22, 0.09, 0.011, nose],
				[-0.026, 0.245, 0.06, 0.008, nose], [0.026, 0.245, 0.06, 0.008, nose], [-0.06, 0.03, 0.08, 0.034, fur], [0.06, 0.03, 0.08, 0.034, fur], [-0.085, 0.12, 0.04, 0.028, fur], [0.085, 0.12, 0.04, 0.028, fur]]:
			_ball(Vector3(b[0], b[1], b[2]), b[3], b[4], n, true)

	func _furniture(x0: float, d0: float, d1: float) -> void:
		_front_side(L, d0, d1, "HOME & SOFA", Color(0.45, 0.95, 0.70), PI / 2)
		rug(4.5, (d0 + d1) / 2, 8.7, d1 - d0 - 0.2, stuff("WoodFloor051", 2.6, Color(2.0, 1.9, 1.8)))
		put("sofa_03", 2.6, 20.4, PI, 0.0, 1.0, Vector3(2.7, 0.95, 0.93))
		put("modern_coffee_table_01", 2.6, 21.8, 0.0)
		put("mid_century_lounge_chair", 5.4, 21.2, -1.2)
		put("modern_arm_chair_01", 6.8, 19.8, 2.6)
		put("GothicBed_01", 2.2, 25.6, PI / 2, 0.0, 1.0, Vector3(2.0, 0.9, 2.3))
		put("ClassicNightstand_01", 0.6, 24.0, PI / 2)
		put("round_wooden_table_01", 6.6, 25.6)
		put("dining_chair_02", 6.6, 24.6, PI)
		put("dining_chair_02", 6.6, 26.6, 0.0)
		put("modern_wooden_cabinet", 4.9, 27.6, 0.0)
		_till(7.7, 22.0, PI / 2, 1.2)
		_shop_light(x0, L, d0, d1, Color(1.0, 0.82, 0.60), 1.8)

	func _electronics(d0: float, d1: float) -> void:
		_front_side(R, d0 + 0.14, d1, "VOLT", Color(0.25, 0.60, 1.0), -PI / 2)
		rug(49.5, 5.0, 8.7, 9.6, plain(Color(0.10, 0.11, 0.14), 0.9))
		# a wall of televisions
		for r in 3:
			box(p(53.55, 5.0, 0.42 + r * 0.68), Vector3(0.6, 0.04, 8.4), white)
			for k in 7:
				television(53.5, 1.6 + k * 1.13, -PI / 2, 0.44 + r * 0.68, (k * 3 + r) % 5 == 0)
		_stand(53.6, 5.0, 0.0, Vector3(0.6, 2.4, 8.4), true)
		for k in 2:
			lump(50.2, 3.0 + k * 3.8, Vector3(0.9, 0.86, 2.4), white)
			for j in 4:
				put(["gaming_console", "Camera_01", "gaming_console", "Camera_01"][j], 50.2, 2.2 + k * 3.8 + j * 0.55, PI / 2, 0.86)
				box(p(50.45, 2.2 + k * 3.8 + j * 0.55, 0.90), Vector3(0.02, 0.06, 0.12), glow(Color(0.5, 0.8, 1.0), 1.5))
		lump(47.2, 1.0, Vector3(1.4, 0.9, 0.5), white)
		radio(47.2, 1.0, PI, 0.9, false)
		_till(47.4, 8.8, 0.0)
		_shop_light(R, wide, d0, d1, Color(0.82, 0.92, 1.0))

	func _arcade(d0: float, d1: float) -> void:
		_front_side(R, d0, d1, "ARCADE", Color(0.85, 0.20, 1.0), -PI / 2)
		rug(49.5, 14.5, 8.7, 8.8, plain(Color(0.10, 0.04, 0.16), 1.0))
		var colors := [Color(1.0, 0.15, 0.35), Color(0.10, 0.80, 1.0), Color(1.0, 0.75, 0.05), Color(0.30, 1.0, 0.30), Color(0.75, 0.25, 1.0)]
		for k in 7:
			_machine(53.35, 11.0 + k * 1.16, -PI / 2, colors[k % 5], k)
		for k in 4:
			_machine(47.6 + k * 1.2, 18.45, 0.0, colors[(k + 2) % 5], 10 + k)
			_machine(48.4 + k * 1.05, 14.2, 0.0, colors[(k + 1) % 5], 20 + k)
			_machine(48.4 + k * 1.05, 15.1, PI, colors[(k + 3) % 5], 30 + k)
		shine(p(48, 12.4, 2.8), Color(0.75, 0.2, 1.0), 1.6, 6.5, true)
		shine(p(51, 17.0, 2.8), Color(0.1, 0.6, 1.0), 1.6, 6.5)
		hum("arcade", p(50, 15, 1.4), -14.0, 3.0, 18.0)

	func _machine(x: float, d: float, yaw: float, color: Color, number_: int) -> void:
		var n := Node3D.new()
		n.position = p(x, d)
		n.rotation.y = yaw
		add_child(n)
		var body := plain(Color(0.03, 0.03, 0.04), 0.4)
		var side := plain(color.darkened(0.3), 0.4)
		box(Vector3(0, 0.45, 0), Vector3(0.66, 0.90, 0.62), body, n)
		for s: float in [-0.35, 0.35]:
			box(Vector3(s, 0.92, -0.05), Vector3(0.03, 1.84, 0.72), side, n)
		box(Vector3(0, 1.28, -0.18), Vector3(0.66, 0.9, 0.36), body, n)
		box(Vector3(0, 0.95, 0.20), Vector3(0.66, 0.05, 0.34), body, n).rotation.x = 0.2
		box(Vector3(0, 1.74, 0.02), Vector3(0.64, 0.18, 0.5), glow(color, 1.8), n)
		for k in 4:
			box(Vector3(-0.02 + k * 0.07, 1.0, 0.22 + (k % 2) * 0.05), Vector3(0.035, 0.03, 0.035), glow(color, 1.0), n)
		box(Vector3(-0.18, 1.03, 0.22), Vector3(0.02, 0.10, 0.02), plain(Color(0.8, 0.05, 0.05), 0.3), n)
		var screen := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.54, 0.42)
		screen.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://rooms/screen.gdshader")
		mat.set_shader_parameter("seed", number_ * 3.7)
		mat.set_shader_parameter("on", 1.0)
		screen.material_override = mat
		screen.position = Vector3(0, 1.36, 0.015)
		screen.rotation.x = -0.12
		n.add_child(screen)
		if number_ % 3 == 0:
			shine(p(x, d, 1.4) + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.5), color, 0.5, 1.8)
		_stand(x, d, yaw, Vector3(0.72, 1.84, 0.7))

	func _jeweller(d0: float, d1: float) -> void:
		_front_side(R, d0, d1, "AURUM", Color(1.0, 0.72, 0.28), -PI / 2)
		rug(49.5, 23.5, 8.7, 8.8, stuff("Marble017", 1.8, Color(3.0, 3.0, 3.0)))
		var gold := plain(Color(1.0, 0.70, 0.22), 0.15, 1.0)
		var velvet := plain(Color(0.10, 0.01, 0.03), 1.0)
		for k in 4:
			var x := 48.2 + (k % 2) * 3.4
			var d := 21.6 + (k / 2) * 3.4
			lump(x, d, Vector3(1.7, 0.82, 0.6), plain(Color(0.07, 0.06, 0.06), 0.25))
			box(p(x, d, 0.83), Vector3(1.6, 0.02, 0.5), velvet)
			for j in 10:
				var ring := MeshInstance3D.new()
				var t := TorusMesh.new()
				t.inner_radius = 0.018 + (j % 3) * 0.012
				t.outer_radius = t.inner_radius + 0.007
				t.rings = 14
				t.ring_segments = 6
				ring.mesh = t
				ring.material_override = gold if j % 4 else steel
				ring.position = p(x - 0.68 + j * 0.15, d + (j % 2) * 0.16 - 0.08, 0.86)
				ring.rotation.x = 0.5
				add_child(ring)
				_boxes.append(ring)
			_pane(Vector2(1.66, 0.34), p(x, d - 0.29, 1.02))
			_pane(Vector2(1.66, 0.34), p(x, d + 0.29, 1.02))
			shine(p(x, d, 1.5), Color(1.0, 0.88, 0.62), 0.9, 2.4)
		for k in 3:
			put("wall_clock", 53.8, 21.5 + k * 2.0, -PI / 2, 1.9)
		_till(51.8, 27.4, 0.0)
		_shop_light(R, wide, d0, d1, Color(1.0, 0.84, 0.58), 1.2)

	func _food() -> void:
		_front_back(BACK, L, 27.0, "FOOD COURT", Color(1.0, 0.42, 0.10))
		var signs := ["BURGER BROS\n\nCLASSIC  4.50\nDOUBLE  6.00\nBACON  6.50", "GREEN BOWL\n\nSALAD  5.00\nSOUP  4.00\nTEA  2.00", "SWEET SPOT\n\nCAKE  3.50\nCROISSANT  2.00\nCOFFEE  2.50"]
		for k in 3:
			var x := 11.6 + k * 5.4
			counter(x, 35.4, 4.4, 0.0, plain([Color(0.5, 0.05, 0.04), Color(0.05, 0.30, 0.12), Color(0.45, 0.25, 0.04)][k], 0.4), steel, 1.0, 0.7)
			poster(signs[k], x, 37.7, 2.2, 0.0, 3.4, 1.4, [Color(0.50, 0.05, 0.03), Color(0.03, 0.32, 0.12), Color(0.48, 0.26, 0.05)][k], Color(1, 0.96, 0.86), 1.1, 62)
			put("CashRegister_01", x + 1.6, 35.4, PI, 1.0, 0.9)
			shine(p(x, 36.4, 2.6), Color(1.0, 0.85, 0.62), 1.2, 4.5)
			spot(x + 1.6, 34.6, PI, "moves/wait", 0.0, "order")
			spot(x + 1.5, 36.2, 0.0, "moves/type", 0.0, "serve", true)
		for k in 3:
			drop_in("hamburger_buns", 10.4 + k * 0.7, 35.3, 1.01, k * 1.1, 0.2)
			drop_in("food_apple_01", 15.6 + k * 0.4, 35.35, 1.01, k * 2.0, 0.2)
			drop_in(["strawberry_chocolate_cake", "carrot_cake", "croissant"][k], 21.0 + k * 0.6, 35.35, 1.01, k * 0.5, 0.4)
		stove(13.2, 37.4, 0.0)
		fridge(19.0, 37.4, 0.0, [12, 13, 14], 1.4)
		for k in 8:
			var x := 11.6 + (k % 4) * 4.2
			var d := 30.2 + (k / 4) * 2.7
			put("round_wooden_table_01", x, d, 0.0, 0.0, 0.9)
			for a: float in [0.6, 0.6 + PI]:
				put("plastic_monobloc_chair_01", x + sin(a) * 0.95, d - cos(a) * 0.95, a + PI)
				spot(x + sin(a) * 0.95, d - cos(a) * 0.95, a + PI, "moves/sit" if a < 1.0 else "moves/sit_b", 0.45, "rest")
			if k % 2 == 0:
				drop_in("hamburger_buns", x + 0.1, d, 0.72, k, 0.2)
				drop_in("tea_set_01", x - 0.2, d + 0.1, 0.72, k, 0.4)
		_shop_light(L, 18.0, BACK, 35.0, Color(1.0, 0.88, 0.70), 1.6)
		_shop_light(18.0, 27.0, BACK, 35.0, Color(1.0, 0.88, 0.70), 1.6)

	func _super() -> void:
		_front_back(BACK, 27.0, R, "FRESH MARKET", Color(0.35, 1.0, 0.40))
		for k in 4:
			shelves(30.6 + k * 3.4, 33.0, 5.2, PI / 2, [[0, 1, 5], [2, 4, 9, 10], [3, 6, 11, 8], [7, 12, 13]][k])
		for k in 5:
			fridge(31.0 + k * 1.5, 37.45, 0.0, [12, 13, 5, 7], 1.4)
		for k in 3:
			lump(39.6 + k * 1.7, 37.0, Vector3(1.4, 0.7, 0.9), stuff("WoodFloor051", 1.4, Color(1.4, 1.3, 1.2)))
			pile(["food_apple_01", "lemon", "food_avocado_01"][k], 39.6 + k * 1.7, 37.0, 0.72, 1.2, 0.7, 0.085, 2)
		_till(29.4, 29.9, PI / 2, 1.6)
		_till(42.6, 29.9, PI / 2, 1.6)
		_shop_light(27.0, 36.0, BACK, deep, Color(0.95, 1.0, 0.96), 1.7)
		_shop_light(36.0, R, BACK, deep, Color(0.95, 1.0, 0.96), 1.7)
