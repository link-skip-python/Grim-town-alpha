class_name Pharmacy
extends Fittings
## The pharmacy: a waiting corner, shelves, and the counter with the medicine behind it.


func build() -> void:
	deep = 8.5
	var floor_ := town._floor("Tiles036", 1.8, Vector3(0.80, 0.84, 0.82), 0.002, 0.0)
	var walls := plain(Color(0.70, 0.76, 0.73), 0.8)
	var green := plain(Color(0.03, 0.34, 0.17), 0.4)
	shell(2, floor_, walls, stuff("OfficeCeiling003", 2.4))
	for s: float in [0.15, wide - 0.15]:
		box(p(s, 4.2, 1.0), Vector3(0.03, 0.12, 8.2), green)

	# behind the counter
	counter(9.4, 4.9, 7.6, 0.0, plain(Color(0.78, 0.80, 0.78), 0.35), plain(Color(0.05, 0.30, 0.17), 0.25), 1.02, 0.6)
	box(p(9.4, 4.57, 0.62), Vector3(7.5, 0.10, 0.02), green)
	for i in 3:
		shelves(7.0 + i * 2.35, 8.1, 2.25, 0.0, [[14, 14, 15, 4], [15, 14, 6], [14, 5, 15, 14]][i], false, 5, 2.1)
	put("CashRegister_01", 7.0, 4.9, PI, 1.02, 0.9)
	put("CashRegister_01", 11.6, 4.9, PI, 1.02, 0.9)
	for i in 6:
		drop_in(["multi_cleaner_bottle", "bleach_bottle", "all_purpose_cleaner"][i % 3], 8.0 + i * 0.42, 4.85, 1.02, i * 1.1, 0.4, 0.8)
	drop_in("medical_box", 12.5, 4.9, 1.02, PI, 1.2)
	basin(14.45, 7.4, -PI / 2, false)
	# the cross on the wall, lit
	var lit := glow(Color(0.08, 1.0, 0.35), 2.2)
	box(p(9.4, 8.34, 2.62), Vector3(0.50, 0.16, 0.05), lit)
	box(p(9.4, 8.34, 2.62), Vector3(0.16, 0.50, 0.05), lit)

	# the store and the consulting room on the left
	wall(Vector2(0.14, 5.4), Vector2(4.6, 5.4), walls, [[3.2, 1.2, 2.1]])
	wall(Vector2(4.6, 5.33), Vector2(4.6, 8.36), walls)
	swing(3.34, 5.4, 1.2, 0.0)
	board("CONSULTING ROOM", 3.34, 5.3, 2.3, 0.0, 30, Color(0.03, 0.30, 0.15))
	put("vintage_day_bed", 1.3, 7.75, 0.0, 0.0, 1.0, Vector3(2.0, 0.5, 0.85))
	put("wheelchair_01", 3.9, 7.6, -2.4, 0.0, 1.0, Vector3(0.7, 0.9, 0.7))
	put("vintage_crutches_01", 0.35, 6.4, PI / 2)
	put("wall_clock", 2.4, 8.35, 0.0, 2.1)
	put("ClassicNightstand_01", 2.75, 8.05, 0.0, 0.0, 1.0, Vector3(0.55, 0.7, 0.42))
	drop_in("medical_box", 2.75, 8.05, 0.70, 0.2, 1.2, 0.85)
	lamp("tube", 2.3, 7.0, 1, 1.0, Color(0.94, 1.0, 0.98))
	switch(2.4, 5.5, PI, 1)

	# waiting
	for i in 4:
		put("plastic_monobloc_chair_01", 0.55, 1.4 + i * 0.8, PI / 2 + [0.05, -0.1, 0.0, 0.12][i], 0.0, 0.95, Vector3(0.5, 0.45, 0.5))
		spot(0.55, 1.4 + i * 0.8, PI / 2, "moves/sit_b" if i % 2 else "moves/sit", 0.44)
	spot(7.0, 4.15, PI, "moves/wait", 0.0, "order")
	spot(7.0, 5.65, 0.0, "moves/type", 0.0, "serve", true)
	spot(6.45, 2.7, -PI / 2, "moves/buy")
	spot(10.6, 1.8, PI, "moves/buy")
	put("modern_coffee_table_01", 1.75, 2.5, 0.0, 0.0, 0.9, Vector3(0.55, 0.36, 1.05))
	put("potted_plant_02", 0.5, 4.8, 1.0, 0.0, 1.2, Vector3(0.4, 0.5, 0.4))
	shelves(5.6, 2.9, 2.4, PI / 2, [14, 15, 4, 6, 15], true, 4, 1.5)
	shelves(10.6, 2.7, 3.0, 0.0, [15, 14, 4, 15, 14], true, 4, 1.5)
	shelves(14.55, 2.8, 3.2, -PI / 2, [14, 15, 15, 2], false, 5, 1.9)
	put("WetFloorSign_01", 13.2, 3.9, -0.4)
	put("korean_fire_extinguisher_01", 4.95, 5.8, PI / 2)
	put("hanging_picture_frame_03", 0.16, 2.9, PI / 2, 1.8, 1.2)
	for at: Vector2 in [Vector2(2.2, 2.6), Vector2(7.5, 2.4), Vector2(12.4, 2.4), Vector2(7.5, 6.6), Vector2(12.2, 6.6)]:
		lamp("tube", at.x, at.y, 0, 1.0, Color(0.94, 1.0, 0.98), at.x == 7.5 and at.y < 3.0)
	switch(4.72, 6.8, PI / 2, 0)
