extends Indoors
## The abandoned hospital.


func plan() -> Interior:
	crowd = 30
	return Wards.new()


class Wards extends Interior:
	const A0 := 14.5            # the hallway from left to right
	const A1 := 17.5
	const B0 := 21.5            # the hallway from front to back
	const B1 := 24.5
	var begin := Vector2(15.0, 2.2)
	var peel: Material
	var tiles: Material
	var green: Material
	var steel: Material
	var cover: Material
	var old: Material

	func _init() -> void:
		wide = 46.0
		deep = 32.0

	func build() -> void:
		paint = Color(0.42, 0.48, 0.44)
		peel = stuff("peeling_painted_wall", 2.6, Color(0.80, 0.86, 0.78))
		tiles = stuff("square_tiled_wall", 2.0, Color(0.84, 0.90, 0.84))
		green = stuff("rounded_square_tiled_wall", 1.6, Color(0.72, 0.95, 0.80))
		old = stuff("peeling_painted_wall", 3.4, Color(1.0, 0.90, 0.74))
		steel = plain(Color(0.55, 0.57, 0.57), 0.32, 0.95)
		cover = plain(Color(0.62, 0.66, 0.60), 0.95)
		hull(town._floor("worn_tile_floor", 2.2, Vector3(0.95, 1.0, 0.93), 0.004, 0.2), old, stuff("OfficeCeiling006", 2.4, Color(0.62, 0.62, 0.56)), Color(0.7, 1.0, 0.82), 0.06)
		_walls()
		await get_tree().process_frame
		_reception()
		_ward(0.0, 10.5, 0.0, A0, true)
		_ward(0.0, 12.0, A1, 32.0, false)
		await get_tree().process_frame
		_theatre()
		_showers()
		_lab()
		await get_tree().process_frame
		_morgue()
		_boiler()
		_archive()
		_side_room()
		await get_tree().process_frame
		_halls()

	func _door(x: float, d: float, width: float, turn: float, text: String, side := 1.0) -> void:
		swing(x, d, width, turn)
		if text != "":
			var off := 0.085 * side
			if turn == 0.0:
				board(text, x, d - off, 2.22, 0.0 if side > 0.0 else PI, 46, Color(0.10, 0.16, 0.13))
			else:
				board(text, x - off, d, 2.22, -PI / 2 if side > 0.0 else PI / 2, 46, Color(0.10, 0.16, 0.13))

	func _walls() -> void:
		# along the long hallway, front side and back side
		wall(Vector2(0, A0), Vector2(B0, A0), peel, [[5.0, 1.8, 2.1], [16.0, 2.6, 2.5]], old)
		wall(Vector2(B1, A0), Vector2(46, A0), peel, [[4.0, 1.8, 2.1], [15.5, 1.1, 2.1]], tiles)
		wall(Vector2(0, A1), Vector2(B0, A1), old, [[6.0, 1.8, 2.1], [16.5, 1.1, 2.1]], peel)
		wall(Vector2(B1, A1), Vector2(46, A1), tiles, [[5.5, 1.8, 2.1], [17.0, 1.1, 2.1]], peel)
		# along the short one
		wall(Vector2(B0, 0), Vector2(B0, A0), old, [[6.0, 3.4, 2.5]], peel)
		wall(Vector2(B0, A1), Vector2(B0, 32), old, [[10.5, 1.1, 2.1]], peel)
		wall(Vector2(B1, 0), Vector2(B1, A0), peel, [[2.5, 1.1, 2.1]], tiles)
		wall(Vector2(B1, A1), Vector2(B1, 32), peel, [], tiles)
		# between the rooms
		wall(Vector2(10.5, 0), Vector2(10.5, A0), old)
		wall(Vector2(12.0, A1), Vector2(12.0, 32), old)
		wall(Vector2(12.0, 24.0), Vector2(B0, 24.0), old)
		wall(Vector2(34.0, 0), Vector2(34.0, A0), tiles, [[2.5, 1.1, 2.1]], green)
		wall(Vector2(B1, 5.0), Vector2(34.0, 5.0), tiles, [[5.0, 1.8, 2.1]])
		wall(Vector2(34.0, 6.5), Vector2(46, 6.5), green, [[8.5, 1.1, 2.1]], tiles)
		wall(Vector2(37.0, A1), Vector2(37.0, 32), tiles, [], stuff("painted_concrete", 2.5, Color(0.6, 0.62, 0.6)))
		_door(5.0, A0, 1.8, 0.0, "WARD 1", -1.0)
		_door(28.5, A0, 1.8, 0.0, "OPERATING ROOM", -1.0)
		_door(40.0, A0, 1.1, 0.0, "LABORATORY", -1.0)
		_door(6.0, A1, 1.8, 0.0, "WARD 2")
		_door(16.5, A1, 1.1, 0.0, "ISOLATION")
		_door(30.0, A1, 1.8, 0.0, "MORGUE")
		_door(41.5, A1, 1.1, 0.0, "BOILER ROOM")
		_door(B0, 28.0, 1.1, PI / 2, "ARCHIVE", -1.0)
		_door(B1, 2.5, 1.1, PI / 2, "SCRUB ROOM", 1.0)
		_door(34.0, 2.5, 1.1, PI / 2, "")
		_door(29.5, 5.0, 1.8, 0.0, "")
		_door(42.5, 6.5, 1.1, 0.0, "")
		# a worn green band at hip height in the hallways
		var band := plain(Color(0.16, 0.28, 0.22), 0.55)
		for s: Array in [[0.0, 4.0, A0 + 0.085], [6.0, 14.6, A0 + 0.085], [17.4, B0, A0 + 0.085], [B1, 27.5, A0 + 0.085], [29.5, 39.4, A0 + 0.085], [40.6, 46.0, A0 + 0.085],
				[0.0, 5.0, A1 - 0.085], [7.0, 15.9, A1 - 0.085], [17.1, B0, A1 - 0.085], [B1, 29.0, A1 - 0.085], [31.0, 40.9, A1 - 0.085], [42.1, 46.0, A1 - 0.085]]:
			box(p((s[0] + s[1]) / 2, s[2], 1.05), Vector3(s[1] - s[0], 0.14, 0.02), band)

	## Pipes under the ceiling, tubes, and what was left standing there.
	func _halls() -> void:
		var rust := stuff("rusty_metal_03", 0.8)
		for k in 3:
			rod(p(0.1, A1 - 0.25 - k * 0.14, tall - 0.18), p(45.9, A1 - 0.25 - k * 0.14, tall - 0.18), [0.055, 0.035, 0.028][k], rust)
			rod(p(B0 + 0.25 + k * 0.14, 0.1, tall - 0.32), p(B0 + 0.25 + k * 0.14, 31.9, tall - 0.32), [0.05, 0.035, 0.028][k], rust)
		for k in 15:
			box(p(1.5 + k * 3.1, A1 - 0.39, tall - 0.1), Vector3(0.03, 0.2, 0.46), steel)
		var how := ["", "flicker", "", "dead", "", "flicker", ""]
		for k in 7:
			tube(3.2 + k * 6.6, 16.0, 1.15, Color(0.80, 1.0, 0.86), how[k], k % 2 == 0)
		for k in 4:
			tube(23.0, [3.0, 10.0, 22.0, 28.5][k], 1.15, Color(0.82, 1.0, 0.86), ["", "dead", "flicker", ""][k], k % 2 == 0)
		hum("buzz", p(9.8, 16.0, 2.8), -17.0, 2.0, 12.0)
		hum("buzz", p(23.0, 22.0, 2.8), -17.0, 2.0, 12.0)
		put("wheelchair_01", 9.0, 15.2, 1.2, 0.0, 1.0, Vector3(0.7, 0.9, 0.7))
		put("wheelchair_01", 24.0, 30.4, 2.6, 0.0, 1.0, Vector3(0.7, 0.9, 0.7))
		_trolley(19.0, 17.0, 0.08, true)
		_trolley(35.5, 15.05, -0.05, false)
		_trolley(22.1, 12.2, PI / 2 + 0.06, true)
		put("WetFloorSign_01", 26.2, 15.6, 0.5)
		put("plastic_monobloc_chair_01", 12.6, 15.0, PI - 0.2)
		put("plastic_monobloc_chair_01", 1.0, 16.9, 1.9)
		put("trashbag", 45.2, 15.2, 0.7)
		put("trashbag", 44.6, 14.95, 2.1)
		put("metal_trash_can", 33.0, 17.1)
		put("vintage_crutches_01", 13.6, 17.2, 0.0)
		put("security_camera_01", 21.7, 17.3, 0.6, 2.6)
		put("fire_alarm", 25.6, A0 + 0.1, PI, 1.5)
		put("street_rat", 43.2, 16.9, 1.0)
		put("street_rat", 24.1, 25.2, 2.4)
		for k in 9:
			var junk: String = ["clipboard", "medical_box", "book_encyclopedia_set_01"][k % 3]
			drop_in(junk, [4.4, 7.7, 11.9, 20.6, 22.8, 31.5, 38.2, 23.9, 43.6][k], [16.8, 15.3, 17.0, 15.4, 19.2, 16.9, 15.1, 6.4, 16.2][k], 0.01, k * 1.7, 0.4)
		board("EXIT", 23.0, 0.16, 2.45, PI, 60, Color(0.9, 0.9, 0.85))
		neon("EXIT", 0.17, 16.0, 2.45, PI / 2, Color(0.1, 1.0, 0.35), 70, 0.5)
		neon("EXIT", 45.83, 16.0, 2.45, -PI / 2, Color(1.0, 0.12, 0.08), 70, 0.5)

	## A stretcher on wheels.
	func _trolley(x: float, d: float, yaw: float, sheet: bool) -> void:
		var n := Node3D.new()
		n.position = p(x, d)
		n.rotation.y = yaw
		add_child(n)
		for s: float in [-0.82, 0.82]:
			for e: float in [-0.24, 0.24]:
				box(Vector3(s, 0.44, e), Vector3(0.035, 0.72, 0.035), steel, n)
				box(Vector3(s, 0.06, e), Vector3(0.11, 0.11, 0.035), plain(Color(0.06, 0.06, 0.06), 0.8), n)
			box(Vector3(s * 1.16, 0.95, 0), Vector3(0.03, 0.03, 0.55), steel, n)
			box(Vector3(s * 1.16, 0.85, 0.27), Vector3(0.03, 0.2, 0.03), steel, n)
			box(Vector3(s * 1.16, 0.85, -0.27), Vector3(0.03, 0.2, 0.03), steel, n)
		box(Vector3(0, 0.78, 0), Vector3(1.94, 0.05, 0.60), steel, n)
		box(Vector3(0, 0.30, 0), Vector3(1.62, 0.02, 0.48), steel, n)
		box(Vector3(0, 0.85, 0), Vector3(1.88, 0.10, 0.56), plain(Color(0.20, 0.25, 0.24), 0.5), n)
		if sheet:
			box(Vector3(0.15, 0.905, 0), Vector3(1.4, 0.02, 0.60), cover, n)
			box(Vector3(0.15, 0.78, 0.305), Vector3(1.4, 0.26, 0.012), cover, n)
			box(Vector3(0.15, 0.80, -0.305), Vector3(1.4, 0.22, 0.012), cover, n)
			box(Vector3(-0.72, 0.94, 0), Vector3(0.36, 0.09, 0.46), cover, n)
		_stand(x, d, yaw, Vector3(1.95, 0.92, 0.62))

	func _bed(x: float, d: float, yaw: float, made: bool) -> void:
		put("old_bed_frame", x, d, yaw, 0.0, 1.0, Vector3(0.92, 0.6, 2.0))
		var n := Node3D.new()
		n.position = p(x, d)
		n.rotation.y = yaw
		add_child(n)
		box(Vector3(0, 0.56, 0), Vector3(0.82, 0.14, 1.84), plain(Color(0.50, 0.47, 0.38), 0.95), n)
		if made:
			box(Vector3(0, 0.64, 0.2), Vector3(0.86, 0.03, 1.35), cover, n)
			box(Vector3(0, 0.68, -0.72), Vector3(0.56, 0.10, 0.34), cover, n)

	func _drip_stand(x: float, d: float) -> void:
		rod(p(x, d, 0.05), p(x, d, 1.85), 0.012, steel)
		box(p(x, d, 0.04), Vector3(0.42, 0.03, 0.04), steel)
		box(p(x, d, 0.04), Vector3(0.04, 0.03, 0.42), steel)
		box(p(x, d, 1.85), Vector3(0.28, 0.015, 0.015), steel)
		box(p(x + 0.11, d, 1.70), Vector3(0.10, 0.22, 0.03), plain(Color(0.35, 0.03, 0.02) if int(x) % 2 else Color(0.7, 0.75, 0.6), 0.2))

	func _ward(x0: float, x1: float, d0: float, d1: float, front: bool) -> void:
		var mid := (x0 + x1) / 2
		var beds := 4
		for side: float in [-1.0, 1.0]:
			for k in beds:
				var d := d0 + 2.2 + k * (d1 - d0 - 3.4) / (beds - 0.6) + (0.0 if front else 1.1)
				var x := x0 + 1.25 if side < 0.0 else x1 - 1.25
				if k == 1 and side > 0.0:
					_trolley(x - 0.6, d, 0.5, true)
					continue
				_bed(x, d, PI / 2 if side < 0.0 else -PI / 2, (k + int(side)) % 2 == 0)
				put("ClassicNightstand_01", x0 + 0.42 if side < 0.0 else x1 - 0.42, d + 0.85, PI / 2 * -side, 0.0, 0.85)
				if k % 2 == 0:
					_drip_stand(x - side * 0.2, d - 0.72)
				var inner := x + (1.5 if side < 0.0 else -1.5)
				if (k + int(side > 0)) % 2 == 0:
					cloth(Vector2(x, d + 1.28), Vector2(inner, d + 1.28), 2.2, 0.35, Color(0.48, 0.58, 0.50))
		tube(mid, d0 + 3.6, 1.2, Color(0.85, 1.0, 0.88), "" if front else "flicker", true)
		tube(mid, d0 + 10.4, 1.2, Color(0.85, 1.0, 0.88), "flicker" if front else "", true)
		put("wheelchair_01", mid + 0.4, d0 + 6.6, 0.8, 0.0, 1.0, Vector3(0.7, 0.9, 0.7))
		drop_in("medical_box", mid - 1.0, d0 + 4.0, 0.01, 0.6, 0.8)
		put("wall_clock", mid, d0 + 0.17 if front else d1 - 0.16, PI if front else 0.0, 2.2)
		basin(mid + 2.2, d0 + 0.42 if front else d1 - 0.42, PI if front else 0.0)
		television(mid - 1.4, (d0 + 0.5) if front else (d1 - 0.5), PI if front else 0.0, 1.0, front)
		lump(mid - 1.4, (d0 + 0.5) if front else (d1 - 0.5), Vector3(0.8, 1.0, 0.5), plain(Color(0.35, 0.36, 0.33), 0.6))

	func _reception() -> void:
		counter(13.6, 9.4, 4.4, 0.0, stuff("WoodFloor027", 2.0, Color(0.55, 0.5, 0.42)), plain(Color(0.62, 0.62, 0.55), 0.4), 1.08, 0.7)
		box(p(13.6, 11.6, 1.9), Vector3(4.4, 0.04, 0.35), plain(Color(0.35, 0.34, 0.3), 0.7))
		put("korean_public_payphone_01", 11.0, 4.4, PI / 2, 1.1)
		put("ClassicConsole_01", 12.0, 13.9, 0.0)
		put("drawer_cabinet", 14.6, 14.1, 0.0, 0.0, 1.0, Vector3(1.14, 1.88, 0.49))
		drop_in("clipboard", 12.6, 9.4, 1.09, 0.4, 0.2)
		drop_in("clipboard", 14.4, 9.35, 1.09, 2.4, 0.2)
		radio(15.2, 9.4, PI, 1.08, false)
		board("ST. MERCY HOSPITAL", 13.6, 9.03, 0.75, 0.0, 70, Color(0.16, 0.24, 0.20))
		board("RECEPTION", 13.6, 11.40, 1.9, 0.0, 52, Color(0.8, 0.82, 0.72))
		for r in 2:
			for k in 5:
				if r * 5 + k in [3, 7]:
					continue
				put("SchoolChair_01", 12.2 + k * 0.72, 4.0 + r * 1.7, randf_range(-0.12, 0.12) + PI * r, 0.0, 1.0)
		put("SchoolChair_01", 17.6, 6.9, 2.0)
		put("wheelchair_01", 19.8, 12.8, 2.2, 0.0, 1.0, Vector3(0.7, 0.9, 0.7))
		put("potted_plant_04", 20.8, 1.0, 0.0, 0.0, 3.0)
		put("metal_trash_can", 20.8, 2.4)
		tube(13.6, 8.0, 1.2, Color(0.95, 1.0, 0.85), "", true)
		tube(14.0, 3.0, 1.2, Color(0.95, 1.0, 0.85), "flicker", true)
		tube(19.0, 6.0, 1.1, Color(0.95, 1.0, 0.85), "", false)
		tube(19.0, 12.4, 1.1, Color(0.95, 1.0, 0.85), "dead", false)
		# the way out, boarded up
		var planks := stuff("WoodFloor051", 1.6, Color(0.50, 0.42, 0.34))
		box(p(15.6, 0.16, 1.15), Vector3(2.2, 2.3, 0.06), plain(Color(0.12, 0.13, 0.13), 0.4, 0.6))
		for k in 5:
			var b := box(p(15.6 + randf_range(-0.1, 0.1), 0.24, 0.35 + k * 0.44), Vector3(2.7, 0.2, 0.035), planks)
			b.rotation.z = randf_range(-0.14, 0.14)
		for s: float in [16.0, 18.4]:
			var moon := stuff("worn_cracked_plaster", 2.0, Color(0.1, 0.12, 0.14))
			box(p(s + 2.6, 0.16, 1.7), Vector3(1.5, 1.2, 0.05), moon) if s > 17.0 else null

	func _theatre() -> void:
		# the table under the big lamp
		var x := 29.2
		var d := 10.0
		box(p(x, d, 0.06), Vector3(0.7, 0.12, 0.5), steel)
		rod(p(x, d, 0.1), p(x, d, 0.8), 0.11, steel)
		box(p(x, d, 0.84), Vector3(2.0, 0.08, 0.58), steel)
		box(p(x, d, 0.91), Vector3(1.96, 0.08, 0.54), plain(Color(0.10, 0.16, 0.15), 0.45))
		for s: float in [-1.0, 1.0]:
			box(p(x - 0.35, d + s * 0.55, 0.90), Vector3(0.12, 0.04, 0.6), plain(Color(0.10, 0.16, 0.15), 0.45))
			box(p(x - 0.35, d + s * 0.72, 0.94), Vector3(0.13, 0.03, 0.05), plain(Color(0.30, 0.20, 0.12), 0.8))
		_stand(x, d, 0.0, Vector3(2.0, 0.94, 0.6))
		rod(p(x, d, tall), p(x, d, 2.35), 0.035, steel)
		turned([[0.10, 0.30], [0.46, 0.10], [0.50, 0.0], [0.47, 0.0], [0.0, 0.03]], p(x, d, 2.1), self, Vector3.ONE, plain(Color(0.75, 0.76, 0.72), 0.35, 0.3))
		for k in 7:
			var a := k * TAU / 6
			var r := 0.0 if k == 6 else 0.30
			var eye := MeshInstance3D.new()
			var disc := CylinderMesh.new()
			disc.top_radius = 0.10
			disc.bottom_radius = 0.10
			disc.height = 0.02
			disc.radial_segments = 16
			eye.mesh = disc
			eye.material_override = glow(Color(1.0, 0.97, 0.86), 5.0)
			eye.position = p(x + sin(a) * r, d + cos(a) * r, 2.10)
			add_child(eye)
		var beam := SpotLight3D.new()
		beam.position = p(x, d, 2.08)
		beam.rotation.x = -PI / 2
		beam.spot_range = 4.0
		beam.spot_angle = 48.0
		beam.light_energy = 7.0
		beam.light_color = Color(1.0, 0.96, 0.84)
		beam.shadow_enabled = true
		beam.light_volumetric_fog_energy = 2.0
		beam.distance_fade_enabled = true
		beam.distance_fade_begin = 40.0
		add_child(beam)
		tube(32.4, 12.6, 0.8, Color(0.8, 1.0, 0.88), "flicker")
		tube(26.0, 7.0, 0.7, Color(0.8, 1.0, 0.88), "dead")
		# tools on trolleys and trays
		for t: Array in [[27.2, 11.4], [31.2, 8.6], [31.0, 11.3]]:
			box(p(t[0], t[1], 0.88), Vector3(0.75, 0.03, 0.48), steel)
			box(p(t[0], t[1], 0.40), Vector3(0.70, 0.02, 0.44), steel)
			for s: float in [-0.34, 0.34]:
				for e: float in [-0.2, 0.2]:
					box(p(t[0] + s, t[1] + e, 0.44), Vector3(0.025, 0.88, 0.025), steel)
			_stand(t[0], t[1], 0.0, Vector3(0.75, 0.9, 0.48))
		drop_in("rusted_hacksaw", 27.2, 11.4, 0.90, 0.6, 0.5)
		drop_in("handsaw_wood", 31.2, 8.6, 0.90, 1.2, 0.5)
		drop_in("bolt_cutters_01", 31.0, 11.3, 0.90, 0.3, 1.0)
		for k in 9:
			box(p(27.0 + k * 0.045, 11.28 + (k % 3) * 0.01, 0.90), Vector3(0.008, 0.006, 0.14 + (k % 2) * 0.03), steel)
			box(p(31.0 + k * 0.045, 8.48, 0.90), Vector3(0.009, 0.006, 0.15), steel)
		_drip_stand(30.5, 9.2)
		_drip_stand(28.0, 10.9)
		put("propane_tank", 33.4, 6.0)
		put("propane_tank", 33.4, 6.5)
		put("metal_stool_01", 29.0, 11.4, 0.4)
		cloth(Vector2(25.0, 8.6), Vector2(25.0, 13.4), 2.3, 0.2, Color(0.42, 0.55, 0.47))
		put("drawer_cabinet", 33.6, 9.5, -PI / 2, 0.0, 1.0, Vector3(1.14, 1.88, 0.49))
		hum("buzz", p(x, d, 2.3), -14.0, 1.6, 10.0)
		# scrub room
		for k in 3:
			basin(26.2 + k * 1.1, 0.42, PI, k != 1)
		put("old_bed_frame", 32.6, 1.5, 0.0, 0.0, 1.0, Vector3(0.92, 0.6, 2.0))
		shelves(31.8, 4.7, 2.2, 0.0, [14, 15, 14], false, 4, 1.8)
		put("WetFloorSign_01", 29.6, 3.0, 0.8)
		tube(29.0, 2.4, 1.1, Color(0.85, 1.0, 0.9), "", true)

	func _showers() -> void:
		for k in 5:
			var x := 35.2 + k * 2.1
			if k < 4:
				box(p(x + 1.05, 0.9, 1.0), Vector3(0.08, 2.0, 1.6), green)
				solid(p(x + 1.05, 0.9, 1.0), Vector3(0.08, 2.0, 1.6))
				block(x + 1.05, 0.9, 0.08, 1.6)
			rod(p(x, 0.22, 1.1), p(x, 0.22, 2.2), 0.014, steel)
			rod(p(x, 0.22, 2.2), p(x, 0.55, 2.2), 0.014, steel)
			turned([[0.02, 0.06], [0.09, 0.0], [0.0, 0.0]], p(x, 0.55, 2.14), self, Vector3.ONE, steel)
			tap(x, 0.2, PI, 1.0, 0.05)
			if k in [1, 3]:
				cloth(Vector2(x - 0.95, 1.7), Vector2(x + 0.5, 1.7), 2.05, 0.15, Color(0.55, 0.52, 0.40))
		bath(43.6, 5.4, 0.0)
		toilet(35.0, 5.9, 0.0)
		toilet(36.4, 5.9, 0.0)
		basin(38.2, 6.1, 0.0)
		basin(39.4, 6.1, 0.0)
		tube(38.0, 3.4, 1.1, Color(0.75, 1.0, 0.82), "flicker", true)
		tube(43.4, 3.2, 1.0, Color(0.75, 1.0, 0.82), "", true)
		hum("drops", p(40.0, 1.0, 1.0), -8.0, 2.5, 18.0)

	func _lab() -> void:
		var top := plain(Color(0.08, 0.09, 0.09), 0.3)
		var front := plain(Color(0.45, 0.48, 0.44), 0.6)
		counter(37.5, 10.6, 4.4, 0.0, front, top)
		counter(43.0, 10.6, 3.2, PI, front, top)
		put("chemistry_set", 37.2, 10.6, 0.3, 0.92)
		put("industrial_microscope", 38.9, 10.55, PI, 0.92)
		put("industrial_microscope", 42.4, 10.6, 0.2, 0.92)
		put("chemistry_set", 43.8, 10.55, 2.0, 0.92)
		put("metal_stool_01", 37.0, 11.5)
		put("metal_stool_01", 42.6, 9.7)
		shelves(45.6, 10.4, 4.0, -PI / 2, [14, 15, 14, 6], false, 5, 2.1)
		shelves(37.0, 6.85, 3.2, PI, [14, 15, 14, 4], false, 5, 2.1)
		# jars with what was cut out
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.62, 0.80, 0.42, 0.34)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.roughness = 0.05
		var meat := plain(Color(0.45, 0.10, 0.08), 0.35)
		for k in 7:
			var at := p(35.9 + k * 0.36, 10.72, 0.92) if k < 4 else p(41.7 + (k - 4) * 0.9, 10.78, 0.92)
			turned([[0.0, 0.0], [0.085, 0.0], [0.09, 0.02], [0.09, 0.24], [0.07, 0.27]], at, self, Vector3.ONE, glass)
			turned([[0.075, 0.27], [0.08, 0.31], [0.0, 0.31]], at, self, Vector3.ONE, steel)
			turned([[0.0, 0.03], [0.05, 0.06], [0.062, 0.11], [0.04, 0.16], [0.05, 0.19], [0.0, 0.22]], at, self, Vector3(1, 1, 0.7), meat)
		shine(p(36.5, 10.5, 1.5), Color(0.55, 1.0, 0.35), 0.5, 2.6)
		tube(38.4, 9.2, 1.1, Color(0.88, 1.0, 0.92), "", true)
		tube(43.0, 12.6, 1.1, Color(0.88, 1.0, 0.92), "flicker", true)
		put("clipboard", 40.6, 12.4, 0.4, 0.01)

	func _morgue() -> void:
		# a wall of drawers, one pulled out
		var dark := plain(Color(0.05, 0.055, 0.055), 0.7)
		lump(30.7, 31.4, Vector3(9.0, 2.5, 0.9), dark)
		for c in 10:
			for r in 3:
				var at := p(26.65 + c * 0.9, 30.93, 0.45 + r * 0.78)
				if c == 4 and r == 1:
					continue
				box(at, Vector3(0.84, 0.72, 0.05), steel)
				box(at + Vector3(0, 0.05, 0.05), Vector3(0.22, 0.03, 0.03), plain(Color(0.3, 0.3, 0.3), 0.3, 1.0))
				box(at + Vector3(0, 0.22, 0.028), Vector3(0.13, 0.07, 0.006), plain(Color(0.75, 0.72, 0.6), 0.9))
		box(p(30.25, 30.1, 1.1), Vector3(0.74, 0.04, 1.75), steel)
		_stand(30.25, 30.1, 0.0, Vector3(0.74, 1.15, 1.75))
		# the tables where they are opened
		for k in 2:
			var x := 28.2 + k * 4.6
			lump(x, 23.6, Vector3(0.7, 0.78, 0.5), tiles)
			box(p(x, 23.6, 0.84), Vector3(0.9, 0.06, 2.2), steel)
			for s: float in [-0.43, 0.43]:
				box(p(x + s, 23.6, 0.89), Vector3(0.03, 0.06, 2.2), steel)
			for s: float in [-1.085, 1.085]:
				box(p(x, 23.6 + s, 0.89), Vector3(0.9, 0.06, 0.03), steel)
			_stand(x, 23.6, 0.0, Vector3(0.9, 0.9, 2.2))
			tap(x, 24.75, 0.0, 0.88, 0.0)
			tube(x, 23.4, 1.3, Color(0.75, 0.95, 1.0), "" if k == 0 else "flicker", true)
		_trolley(35.4, 20.4, PI / 2, true)
		_trolley(26.0, 19.2, 0.0, true)
		_trolley(35.4, 28.4, PI / 2, false)
		put("sledgehammer_01", 36.3, 25.0, PI / 2, 0.0)
		put("tool_cart", 25.6, 26.2, PI / 2, 0.0, 0.8, Vector3(1.0, 0.8, 0.6))
		drop_in("rusted_hacksaw", 25.6, 26.2, 0.80, 0.3, 0.5)
		drop_in("bleach_bottle", 33.6, 30.6, 0.01, 0.3, 0.6)
		put("metal_trash_can", 25.2, 22.0)
		board("MORGUE", 30.7, 30.9, 2.68, 0.0, 70, Color(0.5, 0.55, 0.5))
		tube(30.7, 28.6, 0.9, Color(0.75, 0.95, 1.0), "", false)
		hum("fridge", p(30.7, 31.0, 1.0), -10.0, 3.0, 14.0)
		shine(p(30.3, 30.9, 1.3), Color(0.6, 0.85, 1.0), 0.5, 2.2)

	func _boiler() -> void:
		var rust := stuff("rusty_metal_03", 1.4)
		var pipe := stuff("rusty_metal_03", 0.6, Color(0.8, 0.7, 0.6))
		for k in 2:
			var d := 23.0 + k * 4.6
			rod(p(42.0, d, 1.3), p(45.4, d, 1.3), 1.05, rust)
			_stand(43.7, d, 0.0, Vector3(3.4, 2.35, 2.1))
			for s: float in [42.6, 44.8]:
				box(p(s, d, 0.3), Vector3(0.25, 0.6, 1.5), stuff("painted_concrete", 1.5))
			rod(p(43.7, d, 2.2), p(43.7, d, tall), 0.16, pipe)
			rod(p(41.97, d, 1.1), p(41.92, d, 1.1), 0.42, plain(Color(0.10, 0.09, 0.08), 0.6, 0.6))
			box(p(41.9, d, 0.95), Vector3(0.02, 0.14, 0.34), glow(Color(1.0, 0.32, 0.05), 5.0))
			shine(p(41.5, d, 0.95), Color(1.0, 0.38, 0.08), 1.6, 5.0, k == 0)
			for j in 3:
				rod(p(37.25, d - 0.5 + j * 0.3, tall - 0.3 - j * 0.12), p(42.4, d - 0.5 + j * 0.3, tall - 0.3 - j * 0.12), 0.05, pipe)
		for j in 5:
			rod(p(37.3, 19.0 + j * 0.32, 0.1), p(37.3, 19.0 + j * 0.32, tall - 0.2), 0.06, pipe)
		hum("boiler", p(43.0, 25.0, 1.2), -4.0, 4.0, 20.0)
		put("power_box_01", 45.8, 19.3, -PI / 2, 1.3)
		put("metal_tool_chest", 38.2, 30.8, 0.0)
		barrel(45.2, 30.9)
		barrel(44.5, 31.2, "Barrel_01", 1.0)
		put("barrel_03", 39.6, 31.1)
		put("tool_cart", 38.4, 26.4, PI / 2, 0.0, 1.0, Vector3(1.2, 0.9, 0.7))
		put("sledgehammer_01", 37.5, 29.2, PI / 2)
		put("cardboard_box_01", 38.0, 22.8, 0.3)
		bulb("hang", 39.6, 28.6, 1.2, Color(1.0, 0.66, 0.34), "flicker", true)
		bulb("hang", 39.6, 20.4, 1.2, Color(1.0, 0.66, 0.34), "", true)

	func _archive() -> void:
		for k in 3:
			var d := 26.2 + k * 2.1
			for s: float in [13.4, 15.8]:
				put("steel_frame_shelves_03", s, d, 0.0, 0.0, 1.0, Vector3(2.35, 2.3, 0.72))
				for j in 5:
					put("cardboard_box_01" if j % 2 else "book_encyclopedia_set_01", s - 0.8 + j * 0.42, d, j * 0.3, [0.98, 0.45, 1.55, 0.98, 0.45][j], 0.8)
		for k in 3:
			put("drawer_cabinet", 17.8 + k * 1.2, 31.6, 0.0, 0.0, 1.0, Vector3(1.14, 1.88, 0.49))
		put("metal_office_desk", 19.2, 25.6, PI, 0.0, 1.0, Vector3(2.0, 0.79, 0.95))
		put("SchoolChair_01", 19.2, 24.7, 0.2)
		put("desk_lamp_arm_01", 19.9, 25.5, 0.6, 0.79)
		shine(p(19.7, 25.6, 1.2), Color(1.0, 0.78, 0.46), 0.8, 3.2)
		drop_in("clipboard", 19.0, 25.6, 0.80, 0.5, 0.2)
		for k in 7:
			drop_in("clipboard", 17.4 + k * 0.5, 28.0 + (k % 3) * 0.6, 0.005, k * 1.3, 0.2)
		bulb("hang", 18.8, 28.6, 1.1, Color(1.0, 0.76, 0.46), "", true)
		bulb("hang", 14.6, 25.2, 0.8, Color(1.0, 0.76, 0.46), "flicker", true)

	## One bed, straps, and scratches on the wall.
	func _side_room() -> void:
		_bed(16.8, 22.2, 0.0, false)
		for s: float in [21.7, 22.6]:
			box(p(16.8, s, 0.645), Vector3(0.95, 0.02, 0.08), plain(Color(0.28, 0.17, 0.09), 0.8))
		_drip_stand(17.7, 22.8)
		put("SchoolChair_01", 14.0, 20.4, 1.2)
		put("Camera_01", 13.2, 22.6, PI + 0.5, 0.0)
		put("trashbag", 20.8, 23.3, 1.0)
		for k in 11:
			box(p(14.0 + k * 0.10 + (k / 5) * 0.12, 23.915, 1.5), Vector3(0.012, 0.22, 0.006), plain(Color(0.14, 0.12, 0.10), 1.0))
		board("it still hears you", 19.2, 23.91, 1.5, 0.0, 60, Color(0.25, 0.02, 0.01))
		bulb("ball", 16.8, 20.6, 0.9, Color(1.0, 0.86, 0.62), "flicker", true)

	## What happened here before you came.
	func stains() -> void:
		for s: Array in [[29.2, 10.9, 0.9], [28.0, 9.0, 0.5], [30.2, 30.0, 0.5], [28.2, 22.2, 0.7], [37.3, 1.3, 0.7], [16.8, 21.0, 0.5], [19.3, 16.2, 0.8], [5.0, 8.2, 0.5], [40.2, 15.8, 0.6], [22.8, 24.6, 0.8]]:
			late_stain(s[0], s[1], s[2] * 1.8)
		for k in 10:               # somebody was dragged down the hallway to the morgue
			late_stain(19.8 + k * 1.02, 16.2 + sin(k * 0.8) * 0.22, 0.4)
