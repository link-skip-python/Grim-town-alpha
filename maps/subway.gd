extends Indoors
## The subway station: a platform between two tracks, one train standing there, one that comes past.


func plan() -> Interior:
	crowd = 34
	return Station.new()


class Station extends Interior:
	const EDGE0 := 4.0            # where the platform starts and ends
	const EDGE1 := 18.0
	const DOWN := -1.05
	const CAR := 17.4
	const EVERY := 34.0           # seconds between trains
	var begin := Vector2(11.5, 5.4)
	var steel: Material
	var tiles: Material
	var train: AnimatableBody3D
	var _rush: AudioStreamPlayer3D
	var _coming := false

	func _init() -> void:
		wide = 64.0
		deep = 22.0

	func build() -> void:
		tall = 4.6
		paint = Color(0.3, 0.34, 0.4)
		steel = plain(Color(0.60, 0.62, 0.64), 0.28, 0.95)
		tiles = stuff("square_tiled_wall", 2.4, Color(0.82, 0.88, 0.86))
		var above := stuff("ribbed_concrete_wall", 3.0, Color(0.62, 0.64, 0.66))
		ends = [[2.0, 3.6, 3.5], [20.0, 3.6, 3.5]]
		hull(null, tiles, above, Color(0.85, 0.95, 1.0), 0.08, false)
		_floors()
		await get_tree().process_frame
		_walls()
		_platform()
		await get_tree().process_frame
		_standing()
		await get_tree().process_frame
		_passing()
		_lights()

	## The tracks are lower; a standing train has a floor.
	func level(at: Vector3) -> float:
		var d := -at.z
		if d < EDGE0 - 0.05:
			return DOWN
		if d > EDGE1 + 0.05 and not (at.x > 14.0 and at.x < 14.0 + CAR * 2 and d < 21.2):
			return DOWN
		return 0.0

	func _floors() -> void:
		ground_piece(0, EDGE0, wide, EDGE1, 0.0, town._floor("marble_tiles", 2.6, Vector3(0.52, 0.53, 0.54), 0.001, 0.12))
		walk(0.1, EDGE0, wide - 0.1, EDGE1)
		var stones := town._floor("gravel_floor_02", 2.2, Vector3(0.30, 0.28, 0.26), 0.01, 0.1)
		var edge := plain(Color(0.85, 0.62, 0.04), 0.5)
		var dark := stuff("painted_concrete", 3.0, Color(0.35, 0.33, 0.32))
		var rail := plain(Color(0.42, 0.36, 0.32), 0.3, 0.95)
		var wood := plain(Color(0.10, 0.075, 0.055), 0.9)
		for side in 2:
			var d0 := 0.0 if side == 0 else EDGE1
			ground_piece(-30, d0, wide + 30, d0 + 4.0, DOWN, stones)
			var lip := EDGE0 if side == 0 else EDGE1
			var out := -1.0 if side == 0 else 1.0
			box(p(wide / 2, lip + out * 0.02, DOWN / 2 - 0.06), Vector3(wide, -DOWN - 0.1, 0.06), dark)
			box(p(wide / 2, lip - out * 0.32, 0.003), Vector3(wide, 0.012, 0.36), edge)
			box(p(wide / 2, lip + out * 0.05, -0.05), Vector3(wide, 0.11, 0.16), plain(Color(0.5, 0.5, 0.48), 0.7))
			for k in 62:
				box(p(-29 + k * 2.0, d0 + 2.0, DOWN + 0.03), Vector3(0.26, 0.12, 2.5), wood)
			for s: float in [-0.72, 0.72]:
				box(p(wide / 2, d0 + 2.0 + s, DOWN + 0.17), Vector3(wide + 60, 0.14, 0.07), rail)
			box(p(wide / 2, d0 + (0.35 if side == 0 else 3.65), DOWN + 0.28), Vector3(wide + 60, 0.10, 0.12), edge)
			# the tunnels
			for e: float in [-15.0, wide + 15.0]:
				box(p(e, d0 + 0.05, 1.3), Vector3(30, 4.8, 0.1), dark)
				box(p(e, d0 + 3.95, 1.3), Vector3(30, 4.8, 0.1), dark)
				box(p(e, d0 + 2.0, 3.6), Vector3(30, 0.1, 4.0), dark)
				box(p(-30.0 if e < 0 else wide + 30.0, d0 + 2.0, 1.3), Vector3(0.1, 4.8, 4.0), plain(Color.BLACK, 1.0))
				for k in 4:
					box(p(e - 11.0 + k * 7.0, d0 + 0.15, 2.2), Vector3(0.3, 0.12, 0.08), glow(Color(1.0, 0.66, 0.25), 3.0))
		# nobody leaves through them
		for x: float in [-2.0, wide + 2.0]:
			solid(p(x, 11, 1.5), Vector3(0.2, 6, 22), 1)

	func _walls() -> void:
		var band := plain(Color(0.05, 0.16, 0.42), 0.35)
		for d: float in [0.15, 21.85]:
			var yaw := PI if d < 1.0 else 0.0
			box(p(wide / 2, d, 2.75), Vector3(wide, 0.34, 0.03), band)
			box(p(wide / 2, d, -0.5), Vector3(wide, 1.2, 0.03), stuff("painted_concrete", 3.0, Color(0.35, 0.33, 0.32)))
			for k in 5:
				board("CENTRAL", 6.4 + k * 12.8, d + (0.03 if d < 1.0 else -0.03), 2.75, yaw, 120, Color(0.95, 0.95, 0.92))
			var ads := [["FRESH COFFEE\n24 h", Color(0.28, 0.10, 0.03)], ["FLY SOMEWHERE ELSE", Color(0.04, 0.30, 0.42)], ["SLEEP TIGHT\nbeds & more", Color(0.16, 0.08, 0.30)], ["MIND THE GAP", Color(0.45, 0.06, 0.05)]]
			for k in 4:
				poster(ads[k][0], 12.8 + k * 12.8, d, 1.5, yaw, 2.6, 1.5, ads[k][1], Color(1, 0.95, 0.85), 0.7, 150)

	func _bench(x: float, d: float) -> void:
		for k in 4:
			box(p(x - 0.9 + k * 0.6, d, 0.45), Vector3(0.52, 0.05, 0.46), steel)
			box(p(x - 0.9 + k * 0.6, d + 0.22, 0.74), Vector3(0.52, 0.44, 0.03), steel)
		for s: float in [-0.9, 0.9]:
			box(p(x + s, d, 0.21), Vector3(0.06, 0.42, 0.4), steel)
		_stand(x, d, 0.0, Vector3(2.4, 0.9, 0.5))
		spot(x - 0.9, d - 0.02, 0.0, "moves/sit", 0.47, "rest")
		spot(x + 0.3, d - 0.02, 0.0, "moves/sit_b", 0.47)

	func _platform() -> void:
		var post := stuff("rounded_square_tiled_wall", 1.2, Color(0.30, 0.46, 0.70))
		for k in 8:
			for d: float in [7.6, 14.4]:
				var x := 4.0 + k * 8.0
				lump(x, d, Vector3(0.62, tall, 0.62), post)
				box(p(x, d, 0.12), Vector3(0.70, 0.24, 0.70), steel)
				if k % 2 == 1:
					poster(["EXIT  A", "TRACK 1", "TRACK 2", "EXIT  B"][k / 2], x, d - 0.32, 1.9, 0.0, 0.46, 0.3, Color(0.02, 0.10, 0.30), Color.WHITE, 0.8, 34)
		for k in 4:
			var x := 8.0 + k * 16.0
			_bench(x, 7.6)
			if k != 1:
				_bench(x + 0.6, 14.4)
			put("metal_trash_can", x + 2.2, 7.6)
			# signs hanging from the ceiling
			for s: float in [-1.2, 1.2]:
				rod(p(x + s, 11, 3.3), p(x + s, 11, tall), 0.015, steel)
			box(p(x, 11, 3.1), Vector3(3.0, 0.42, 0.10), plain(Color(0.02, 0.05, 0.14), 0.3))
			for f: float in [-1.0, 1.0]:
				board("<  1     CENTRAL     2  >" if k % 2 else "NEXT TRAIN   1 min", x, 11 + f * 0.056, 3.1, 0.0 if f < 0.0 else PI, 90, Color(1.0, 0.72, 0.2) if k % 2 == 0 else Color(0.95, 0.95, 0.95))
		# the kiosk
		var front := plain(Color(0.36, 0.05, 0.05), 0.4)
		box(p(32, 11, 2.62), Vector3(5.2, 0.16, 3.6), front)
		for sx: float in [-2.5, 2.5]:
			for sd: float in [-1.7, 1.7]:
				lump(32 + sx, 11 + sd, Vector3(0.14, 2.6, 0.14), steel)
		counter(32, 9.5, 4.6, 0.0, front, steel, 1.0, 0.5)
		shelves(32, 12.5, 4.4, 0.0, [0, 2, 5, 9, 12, 13], false, 5, 2.1)
		fridge(34.0, 11.2, -PI / 2, [12, 13, 14], 1.3)
		put("CashRegister_01", 31.0, 9.5, 0.0, 1.0, 0.9)
		pile("croissant", 33.0, 9.5, 1.02, 0.7, 0.3, 0.14, 1)
		neon("SNACKS", 32, 9.18, 2.42, 0.0, Color(1.0, 0.25, 0.12), 150, 0.8)
		shine(p(32, 10.8, 2.3), Color(1.0, 0.86, 0.66), 1.6, 4.5, true)
		for k in 4:
			put("bar_chair_round_01", 30.6 + k * 0.9, 8.75)
		# the stairs up, behind a shutter
		for e in 2:
			var x0 := 0.2 if e == 0 else wide - 0.2
			var out := 1.0 if e == 0 else -1.0
			for k in 12:
				var x := x0 + out * (5.6 - k * 0.45)
				box(p(x - out * 1.0, 11, 0.09 + k * 0.18), Vector3(2.4, 0.18, 4.2), plain(Color(0.34, 0.34, 0.33), 0.8))
				box(p(x + out * 0.19, 11, 0.16 + k * 0.18), Vector3(0.05, 0.03, 4.2), plain(Color(0.8, 0.6, 0.05), 0.5))
			for sd: float in [8.8, 13.2]:
				lump(x0 + out * 3.0, sd, Vector3(6.0, 1.1, 0.14), tiles)
				rod(p(x0 + out * 6.0, sd, 1.2), p(x0 + out * 0.2, sd, 3.4), 0.03, steel)
			box(p(x0 + out * 3.4, 11, 2.4), Vector3(0.06, 4.2, 4.3), stuff("corrugated_iron_02", 1.2, Color(0.8, 0.8, 0.8)))
			solid(p(x0 + out * 3.0, 11, 1.5), Vector3(5.8, 3.0, 4.3))
			block(x0 + out * 3.0, 11, 6.2, 4.6)
			neon("EXIT", x0 + out * 3.46, 11, 3.6, PI / 2 * out, Color(0.1, 1.0, 0.35), 150, 0.7)
		put("korean_public_payphone_01", 20.0, 7.25, 0.0, 1.1)
		put("korean_public_payphone_01", 44.0, 7.25, 0.0, 1.1)
		fridge(25.5, 14.4, 0.0, [12, 13], 1.2)
		fridge(26.9, 14.4, 0.0, [12, 13, 9], 1.2)
		put("WetFloorSign_01", 40.5, 12.4, 0.5)
		put("vintage_suitcase", 24.8, 8.3, 0.6)
		put("trashbag", 42.8, 14.9, 0.4)
		put("trashbag", 43.5, 14.6, 2.0)
		put("security_camera_01", 28.0, 7.2, 0.4, 3.6)
		put("ClassicConsole_01", 52.0, 13.6, PI)
		put("plastic_monobloc_chair_01", 53.3, 13.4, 2.6)
		for k in 4:
			put("street_rat", [12.0, 30.0, 47.0, 58.0][k], [2.0, 2.6, 1.2, 20.6][k], k * 1.9, DOWN + 0.02)
		radio(52.3, 13.6, PI, 0.95, false)

	## One car, its floor level with the platform. The doors of `open_side` (+1 or -1 along d) stand open.
	func _car(n: Node3D, x0: float, color: Color, open_side: float) -> void:
		var skin := plain(Color(0.66, 0.68, 0.70), 0.3, 0.8)
		var band := plain(color, 0.35)
		var floor_ := plain(Color(0.13, 0.14, 0.16), 0.75)
		var inside := plain(Color(0.74, 0.74, 0.70), 0.55)
		var seat := plain(color.lightened(0.15), 0.6)
		var mid := x0 + CAR / 2
		var long := CAR - 0.5
		box(Vector3(mid, -0.06, 0), Vector3(long, 0.12, 2.74), floor_, n)
		box(Vector3(mid, -0.45, 0), Vector3(long - 1.0, 0.6, 2.3), plain(Color(0.04, 0.04, 0.045), 0.8), n)
		box(Vector3(mid, 2.36, 0), Vector3(long, 0.14, 2.8), skin, n)
		box(Vector3(mid, 2.46, 0), Vector3(long - 0.4, 0.1, 2.2), skin, n)
		box(Vector3(mid, 2.27, 0), Vector3(long - 0.1, 0.03, 2.6), inside, n)
		for s: float in [-0.6, 0.6]:
			box(Vector3(mid, 2.245, s), Vector3(long - 1.0, 0.03, 0.16), glow(Color(0.92, 0.97, 1.0), 2.4), n)
		for e: float in [-1.0, 1.0]:
			box(Vector3(mid + e * (long / 2 - 0.04), 1.2, 0.92), Vector3(0.08, 2.3, 0.94), skin, n)
			box(Vector3(mid + e * (long / 2 - 0.04), 1.2, -0.92), Vector3(0.08, 2.3, 0.94), skin, n)
			box(Vector3(mid + e * (long / 2 - 0.04), 2.2, 0), Vector3(0.08, 0.3, 0.94), skin, n)
			for w: float in [-5.5, 5.5]:
				box(Vector3(mid + e * 0.9 + w, -0.78, 0), Vector3(0.72, 0.72, 1.55), plain(Color(0.10, 0.09, 0.085), 0.5, 0.8), n)
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.10, 0.13, 0.15, 0.45)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.roughness = 0.06
		glass.metallic = 0.4
		var doors_ := [-5.2, 0.0, 5.2]
		for side: float in [-1.0, 1.0]:
			var z := side * 1.38
			var from := -long / 2
			for at: float in doors_ + [long / 2 + 0.7]:
				var to := at - 0.7
				var w := to - from
				var c := mid + (from + to) / 2
				box(Vector3(c, 0.42, z), Vector3(w, 0.96, 0.07), skin, n)
				box(Vector3(c, 0.62, z + side * 0.037), Vector3(w, 0.26, 0.01), band, n)
				box(Vector3(c, 2.06, z), Vector3(w, 0.48, 0.07), skin, n)
				box(Vector3(c, 1.36, z), Vector3(w, 0.92, 0.02), glass, n)
				for b: float in [from + 0.05, to - 0.05]:
					box(Vector3(mid + b, 1.36, z), Vector3(0.10, 0.94, 0.07), skin, n)
				if w > 1.5:
					box(Vector3(c, 0.44, side * 1.10), Vector3(w - 0.3, 0.08, 0.46), seat, n)
					box(Vector3(c, 0.76, side * 1.31), Vector3(w - 0.3, 0.52, 0.06), seat, n)
					box(Vector3(c, 0.2, side * 1.12), Vector3(w - 0.4, 0.40, 0.36), plain(Color(0.2, 0.2, 0.2), 0.6), n)
				from = at + 0.7
			for at: float in doors_:
				box(Vector3(mid + at, 2.2, z), Vector3(1.42, 0.22, 0.07), skin, n)
				for leaf: float in [-1.0, 1.0]:
					var away := 0.62 if side == open_side else 0.0
					var dx := mid + at + leaf * (0.35 + away)
					var dz := z + (side * 0.05 if away else 0.0)
					box(Vector3(dx, 0.5, dz), Vector3(0.68, 1.04, 0.04), band, n)
					box(Vector3(dx, 1.5, dz), Vector3(0.68, 0.96, 0.015), glass, n)
					box(Vector3(dx, 2.04, dz), Vector3(0.68, 0.12, 0.04), band, n)
		for at: float in [-5.2, 0.0, 5.2]:
			for s: float in [-0.75, 0.75]:
				box(Vector3(mid + at + s * 1.3, 1.1, s * 0.9), Vector3(0.035, 2.2, 0.035), plain(Color(0.9, 0.7, 0.08), 0.3, 0.3), n)
		for s: float in [-0.7, 0.7]:
			box(Vector3(mid, 1.95, s), Vector3(long - 1.2, 0.03, 0.03), steel, n)

	func _front_of(n: Node3D, x: float, out: float, color: Color, on: bool) -> void:
		box(Vector3(x, 0.5, 0), Vector3(0.16, 1.2, 2.78), plain(color, 0.35), n)
		box(Vector3(x, 1.5, 0), Vector3(0.10, 0.9, 2.7), plain(Color(0.02, 0.025, 0.03), 0.06, 0.5), n)
		box(Vector3(x, 2.16, 0), Vector3(0.16, 0.44, 2.78), plain(Color(0.66, 0.68, 0.70), 0.3, 0.8), n)
		box(Vector3(x + out * 0.085, 2.18, 0), Vector3(0.01, 0.2, 1.2), glow(Color(1.0, 0.6, 0.12), 2.0), n)
		for s: float in [-0.95, 0.95]:
			box(Vector3(x + out * 0.085, 0.45, s), Vector3(0.03, 0.18, 0.32), glow(Color(1.0, 0.96, 0.86) if on else Color(1.0, 0.05, 0.02), 7.0 if on else 2.0), n)

	## The train you can walk into: 14 m to 49 m, on the back track.
	func _standing() -> void:
		var n := Node3D.new()
		n.position = p(0, 19.5, 0)
		add_child(n)
		var red := Color(0.42, 0.04, 0.04)
		for k in 2:
			_car(n, 14.0 + k * CAR, red, 1.0)
			walk(14.5 + k * CAR, 18.5, 14.0 + (k + 1) * CAR - 0.5, 20.4)
			for at: float in [-5.2, 0.0, 5.2]:
				var x := 14.0 + k * CAR + CAR / 2 + at
				walk(x - 0.95, 17.6, x + 0.95, 19.4)
				box(p(x, 18.06, 0.0), Vector3(1.3, 0.02, 0.22), steel)
			var mid := 14.0 + k * CAR + CAR / 2
			ground_piece(mid - CAR / 2 + 0.2, 18.1, mid + CAR / 2 - 0.2, 20.9, 0.0, null)
			# sides: solid between the doors, and the seats
			var from := -CAR / 2 + 0.25
			for at: float in [-5.2, 0.0, 5.2, CAR / 2 + 0.45]:
				var to := at - 0.7
				for side: float in [18.12, 20.88]:
					solid(p(mid + (from + to) / 2, side, 1.2), Vector3(to - from, 2.4, 0.08), 1)
					var inner := 18.45 if side < 19.0 else 20.6
					if to - from > 1.5:
						solid(p(mid + (from + to) / 2, inner, 0.24), Vector3(to - from - 0.3, 0.48, 0.5), 1)
				from = at + 0.7
			for at: float in [-5.2, 0.0, 5.2]:
				solid(p(mid + at, 20.88, 1.2), Vector3(1.4, 2.4, 0.08), 1)
			solid(p(mid, 19.5, 2.4), Vector3(CAR - 0.4, 0.2, 2.8), 8)
			shine(p(mid - 4.2, 19.5, 2.1), Color(0.9, 0.97, 1.0), 1.3, 5.5, true)
			shine(p(mid + 4.2, 19.5, 2.1), Color(0.9, 0.97, 1.0), 1.3, 5.5, false)
			for end: float in [mid - CAR / 2 + 0.3, mid + CAR / 2 - 0.3]:
				solid(p(end, 18.58, 1.2), Vector3(0.1, 2.4, 0.94), 1)
				solid(p(end, 20.42, 1.2), Vector3(0.1, 2.4, 0.94), 1)
		walk(14.0 + CAR - 0.7, 19.1, 14.0 + CAR + 0.7, 19.9)
		box(p(14.0 + CAR, 19.5, -0.02), Vector3(0.8, 0.05, 0.94), steel)
		ground_piece(14.0 + CAR - 0.5, 19.0, 14.0 + CAR + 0.5, 20.0, 0.0, null)
		_front_of(n, 14.16, -1.0, red, false)
		_front_of(n, 14.0 + CAR * 2 - 0.16, 1.0, red, false)
		solid(p(14.16, 19.5, 1.2), Vector3(0.2, 2.5, 2.8), 1)
		solid(p(14.0 + CAR * 2 - 0.16, 19.5, 1.2), Vector3(0.2, 2.5, 2.8), 1)
		hum("buzz", p(30, 19.5, 2.0), -20.0, 3.0, 14.0)

	func _passing() -> void:
		train = AnimatableBody3D.new()
		train.sync_to_physics = false
		train.collision_layer = 1 | 8
		train.position = p(-200, 2.0, 0)
		var shape := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(CAR * 3, 3.4, 2.8)
		shape.shape = b
		shape.position.y = 0.75
		train.add_child(shape)
		add_child(train)
		var body := Node3D.new()
		train.add_child(body)
		var kept := _boxes
		_boxes = []
		var blue := Color(0.04, 0.12, 0.36)
		for k in 3:
			_car(body, (k - 1.5) * CAR, blue, 0.0)
		_front_of(body, CAR * 1.5 - 0.2, 1.0, blue, true)
		_front_of(body, -CAR * 1.5 + 0.2, -1.0, blue, false)
		# as one piece, so that it moves as a whole and is quick to draw
		var one := {}
		for m in _boxes:
			var key := m.material_override
			if not one.has(key):
				one[key] = SurfaceTool.new()
				one[key].begin(Mesh.PRIMITIVE_TRIANGLES)
			one[key].append_from(m.mesh, 0, m.transform)
			m.queue_free()
		for key: Material in one:
			var m := MeshInstance3D.new()
			m.mesh = one[key].commit()
			m.material_override = key
			body.add_child(m)
		_boxes = kept
		var beam := SpotLight3D.new()
		beam.position = Vector3(CAR * 1.5 + 0.2, 0.6, 0)
		beam.rotation.y = -PI / 2
		beam.spot_range = 30.0
		beam.spot_angle = 30.0
		beam.light_energy = 12.0
		beam.light_volumetric_fog_energy = 3.0
		train.add_child(beam)
		for k in 3:
			var l := OmniLight3D.new()
			l.position = Vector3((k - 1) * CAR, 1.6, -1.0)
			l.light_energy = 1.6
			l.omni_range = 6.0
			l.light_color = Color(0.85, 0.93, 1.0)
			train.add_child(l)
		_rush = AudioStreamPlayer3D.new()
		_rush.stream = load("res://sounds/train.wav")
		_rush.unit_size = 14.0
		_rush.max_distance = 120.0
		_rush.position = p(wide / 2, 2.0, 1.0)
		_rush.volume_db = 2.0
		add_child(_rush)
		train.visible = false

	func _physics_process(_delta: float) -> void:
		if not train:
			return
		var t := fmod(Time.get_unix_time_from_system(), EVERY)      # the same on every computer, nearly
		var passing := t < 11.0
		if passing and not _coming and t < 1.0:
			_rush.play(t)
		_coming = passing
		train.visible = passing
		var x := wide / 2 + (t - 5.2) * 19.0 if passing else -200.0
		train.position = p(x, 2.0, 0)
		if not passing or not game or absf(x - wide / 2) > wide / 2 + CAR * 1.5:
			return
		var half := CAR * 1.5
		game.player.shake(0.010 * exp(-absf(to_local(game.player.global_position).x - x) * 0.05))
		for who: Node3D in [game.player] + game.people:
			var l := to_local(who.global_position)
			if -l.z > 3.3 or absf(l.x - x) > half + 0.4:
				continue
			if who == game.player:
				if not game.me.down():
					game.run_over(global_basis * Vector3(180, 60, 30))
			elif who.state != Npc.State.DEAD and not Net.joined:
				who.die(who.middle_of(), global_basis * Vector3(26, 8, 4))

	func _lights() -> void:
		var how := ["", "", "flicker", "", "dead", "", "flicker", ""]
		for k in 8:
			tube(4.0 + k * 8.0, 5.6, 1.5, Color(0.88, 0.97, 1.0), how[k], k % 2 == 0, 0, 9.5)
			tube(8.0 + k * 8.0 - 4.0, 16.4, 1.5, Color(0.88, 0.97, 1.0), how[(k + 3) % 8], k % 2 == 1, 0, 9.5)
			if k % 2 == 0:
				tube(8.0 + k * 8.0, 11.0, 1.3, Color(0.88, 0.97, 1.0), "", false, 0, 9.0)
		hum("buzz", p(20, 5.6, 4.0), -18.0, 2.0, 12.0)
		hum("drops", p(58, 2, 0), -10.0, 3.0, 22.0)
		steam(p(56.0, 3.2, DOWN), Vector3.UP, 1.0)

	func stains() -> void:
		for s: Array in [[21.0, 9.8, 0.9], [44.5, 16.6, 0.7], [27.5, 19.5, 0.9], [41.0, 19.4, 0.6], [12.0, 5.2, 0.6]]:
			late_stain(s[0], s[1], s[2])
