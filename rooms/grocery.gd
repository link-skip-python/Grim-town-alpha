class_name Grocery
extends Fittings
## The grocery store: fruit by the window, four rows of shelves, fridges along the back and a store room.


func build() -> void:
	deep = 10.5
	var floor_ := town._floor("Terrazzo012", 1.1, Vector3(0.85, 0.85, 0.82), 0.0, 0.0)
	var walls := plain(Color(0.66, 0.68, 0.64), 0.85)
	shell(3, floor_, walls, stuff("OfficeCeiling006", 2.4))
	var band := plain(Color(0.07, 0.30, 0.10), 0.5)
	for x: float in [0.16, wide - 0.16]:
		box(p(x, 4.3, 2.55), Vector3(0.03, 0.35, 8.0), band)

	# the store room
	wall(Vector2(0.14, 8.4), Vector2(17.86, 8.4), walls, [[15.9, 1.2, 2.1]])
	swing(16.04, 8.4, 1.2, 0.0)
	board("STAFF ONLY", 16.04, 8.3, 2.3, 0.0, 34, Color(0.5, 0.05, 0.04))
	for x: float in [1.2, 2.6, 4.0, 9.0]:
		put("worn_metal_rack", x, 9.95, 0.0, 0.0, 1.0, Vector3(0.95, 1.9, 0.62))
		for level in 3:
			drop_in("cardboard_box_01", x + 0.1 * level - 0.1, 9.95, [0.12, 0.66, 1.2][level] + 0.02, level * 0.4 + x, 1.5, 0.85)
	for i in 5:
		drop_in("cardboard_box_01", 5.6 + (i % 3) * 0.55, 10.0, 0.0 if i < 3 else 0.34, i * 0.21, 2.0, 1.0)
	for i in 3:
		drop_in("plastic_crate_02", 11.0, 10.0, i * 0.25, 0.05 * i, 1.5)
		drop_in("plastic_crate_01", 12.0, 10.0, i * 0.26, -0.08 * i, 1.5)
	put("wooden_broom", 13.2, 10.2, 0.0, 0.12)
	lamp("tube", 4.0, 9.4, 1, 0.9, Color(0.93, 1.0, 0.95))
	lamp("tube", 12.5, 9.4, 1, 0.9, Color(0.93, 1.0, 0.95))
	switch(15.0, 8.5, PI, 1)

	# shelves: [x, the labels on it]
	shelves(3.0, 5.0, 3.6, PI / 2, [0, 7, 4, 2, 6])
	shelves(5.8, 5.0, 3.6, PI / 2, [8, 9, 10, 11, 1, 3])
	shelves(12.4, 5.0, 3.6, PI / 2, [5, 6, 2, 0, 9])
	shelves(15.2, 5.0, 3.6, PI / 2, [12, 13, 12, 13, 1, 4])
	for i in 4:
		board(["BREAKFAST", "TINS & PASTA", "SNACKS", "DRINKS"][i], [3.0, 5.8, 12.4, 15.2][i], 3.14, 2.25, 0.0, 60, Color(0.95, 0.95, 0.9))
		box(p([3.0, 5.8, 12.4, 15.2][i], 3.17, 2.25), Vector3(1.0, 0.26, 0.03), band)
		for s: float in [-0.4, 0.4]:
			box(p([3.0, 5.8, 12.4, 15.2][i] + s, 3.17, 2.7), Vector3(0.008, 0.7, 0.008), plain(Color(0.3, 0.3, 0.3), 0.4, 1.0))
	for i in 6:
		fridge(1.0 + i * 1.46 + (3.2 if i > 3 else 0.0), 7.95, 0.0, [[12, 13], [12, 12, 13], [0, 4, 13], [13, 12], [9, 12], [4, 13]][i])
	board("COLD DRINKS  ·  MILK  ·  READY MEALS", 8.0, 8.31, 2.4, 0.0, 60, Color(0.10, 0.35, 0.55))

	# fruit and vegetables
	_stall(2.2, 1.55, [["food_apple_01", 0.10], ["lemon", 0.075], ["food_lime_01", 0.07]])
	_stall(5.6, 1.55, [["yellow_onion", 0.085], ["food_avocado_01", 0.10], ["food_apple_01", 0.10]])
	board("FRESH TODAY", 3.9, 0.5, 2.42, PI, 50, Color(0.1, 0.4, 0.12))

	# the tills
	var front := plain(Color(0.10, 0.32, 0.13), 0.4)
	for x: float in [13.2, 15.8]:
		counter(x, 1.9, 1.9, PI / 2, front, plain(Color(0.03, 0.03, 0.032), 0.5), 0.9, 0.7)
		put("CashRegister_01", x, 2.45, PI / 2, 0.9, 0.9)
		drop_in("plastic_crate_01", x, 1.35, 0.9, 0.2, 0.8, 0.8)
		spot(x + 0.8, 2.3, -PI / 2, "moves/type", 0.0, "serve", true)
		spot(x - 0.75, 2.4, PI / 2, "moves/wait", 0.0, "order")
	for at: Array in [[3.95, 4.2, -PI / 2], [4.85, 5.6, PI / 2], [11.45, 4.6, PI / 2], [13.35, 5.8, -PI / 2], [6.75, 4.0, -PI / 2], [3.0, 7.1, PI], [10.0, 7.1, PI]]:
		spot(at[0], at[1], at[2], "moves/buy")
	board("PAY HERE", 14.5, 2.9, 2.35, 0.0, 56, Color(0.75, 0.1, 0.06))
	put("WetFloorSign_01", 8.6, 6.4, 0.6)
	put("metal_trash_can", 17.3 + 0.55, 0.9, 0.0, 0.0, 1.0, Vector3.ZERO, func(b: AABB) -> bool: return b.get_center().x < -0.15)
	put("wall_clock", 9.0, 8.31, 0.0, 2.75, 1.2)
	put("korean_fire_extinguisher_01", 17.55, 7.0, -PI / 2)
	radio(16.6, 8.0, 0.0, 1.0, true)
	box(p(16.6, 8.12, 0.98), Vector3(0.7, 0.03, 0.4), plain(Color(0.7, 0.7, 0.68), 0.5))
	for x: float in [2.2, 6.6, 11.2, 15.8]:
		for d: float in [1.9, 5.8]:
			lamp("tube", x, d, 0, 1.05, Color(0.96, 1.0, 0.96), x == 6.6 and d < 3.0)
	switch(17.0, 8.3, 0.0, 0)


## A slanted wooden stall with three crates of fruit on it.
func _stall(x: float, d: float, fruit: Array) -> void:
	var wood := stuff("WoodFloor051", 1.4, Color(0.9, 0.8, 0.7))
	box(p(x, d, 0.36), Vector3(2.5, 0.72, 0.95), wood)
	_stand(x, d, 0.0, Vector3(2.5, 0.75, 0.95))
	var sheet := plain(Color(0.05, 0.16, 0.06), 0.9)
	for i in fruit.size():
		var at := x - 0.8 + i * 0.8
		box(p(at, d, 0.74), Vector3(0.74, 0.04, 0.86), sheet)
		for s: float in [-1.0, 1.0]:
			box(p(at + s * 0.375, d, 0.79), Vector3(0.018, 0.12, 0.88), wood)
			box(p(at, d + s * 0.435, 0.79), Vector3(0.74, 0.12, 0.018), wood)
		pile(fruit[i][0], at, d, 0.76, 0.70, 0.82, fruit[i][1], 2)
		board(["1.20", "0.90", "2.10"][i], at, d - 0.5, 0.64, 0.0, 44, Color(0.95, 0.92, 0.8))
