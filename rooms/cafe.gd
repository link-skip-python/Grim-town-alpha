class_name Cafe
extends Fittings
## Café Luna: tables by the window, the bar on the right, and a kitchen and toilet behind.


func build() -> void:
	deep = 9.0
	var floor_ := town._floor("Tiles012", 2.4, Vector3(0.85, 0.82, 0.78), 0.0012, 0.0)
	var white := town._floor("Tiles036", 1.6, Vector3(0.8, 0.8, 0.8), 0.0025, 0.0)
	var walls := stuff("PaintedPlaster012", 3.0, Color(1.15, 1.35, 1.2))
	var tiles := stuff("Tiles009", 1.4)
	shell(2, floor_, walls, plain(Color(0.62, 0.58, 0.50), 0.9))
	var wood := stuff("WoodFloor027", 1.6, Color(1.3, 1.2, 1.1))
	var stone := stuff("Marble017", 1.5)

	# the kitchen and the toilet at the back
	wall(Vector2(0.14, 6.3), Vector2(7.6, 6.3), walls, [[5.6, 1.2, 2.1], [1.4, 1.2, 2.1]], tiles)
	wall(Vector2(3.0, 6.3), Vector2(3.0, 8.86), tiles)
	wall(Vector2(7.6, 6.23), Vector2(7.6, 8.86), tiles, [], walls)
	swing(1.54, 6.3, 1.2, 0.0)
	swing(5.74, 6.3, 1.2, 0.0)
	box(p(1.5, 7.6, 0.004), Vector3(2.9, 0.008, 2.5), white)
	box(p(5.3, 7.6, 0.004), Vector3(4.5, 0.008, 2.5), white)
	toilet(0.75, 8.4, 0.0)
	basin(2.2, 8.55, 0.0)
	board("WC", 1.54, 6.2, 2.3, 0.0)
	stove(3.5, 8.5, 0.0)
	counter(4.9, 8.5, 2.1, 0.0, plain(Color(0.45, 0.46, 0.46), 0.35, 0.7), stuff("Marble005", 1.5))
	tap(5.3, 8.65, 0.0, 0.92, 0.9)
	put("worn_metal_rack", 6.75, 8.45, 0.0, 0.0, 1.0, Vector3(0.95, 1.9, 0.62))
	drop_in("wooden_crate_01", 6.7, 8.45, 0.98, 0.1, 2.0, 0.8)
	lamp("tube", 5.3, 7.5, 1, 1.0, Color(0.95, 1.0, 0.95))
	lamp("ball", 1.5, 7.5, 2, 0.8)
	switch(6.5, 6.4, PI, 1)
	switch(2.4, 6.4, PI, 2)

	# the bar
	var dark := plain(Color(0.11, 0.065, 0.04), 0.45)
	counter(11.2, 5.0, 5.8, 0.0, wood, stone, 1.06, 0.66)
	counter(11.9, 8.5, 5.6, 0.0, dark, stone, 0.94, 0.6)
	for i in 5:
		put("bar_chair_round_01", 9.2 + i * 1.1, 4.25, 0.3 * i, 0.0, 1.0, Vector3(0.42, 0.75, 0.42))
	put("CashRegister_01", 9.1, 5.0, PI, 1.06)
	for level in 2:
		box(p(12.0, 8.72, 1.62 + level * 0.46), Vector3(4.8, 0.035, 0.26), wood)
	for i in 3:
		put("wine_bottles_01", 9.9 + i * 0.85, 8.72, 0.0, 1.64)
		put("wine_bottles_01", 10.3 + i * 0.85, 8.72, 0.0, 2.10)
	var cups := Goods.new()                # jars on the shelf
	cups.position = p(13.4, 8.72, 1.64)
	add_child(cups)
	goods.append(cups)
	for i in 10:
		cups.put(Goods.tin(), Transform3D(Basis(Vector3.UP, i * 1.7), Vector3(-0.5 + i * 0.1, 0.0 if i % 2 else 0.0, 0.0)), [2, 6][i % 2])
	cups.finish()
	_coffee_machine(11.2, 8.45)
	tap(13.6, 8.65, 0.0, 0.94, 0.92)
	put("tea_set_01", 12.6, 8.45, 0.0, 0.94, 0.9)
	_cakes(11.0, 5.0)
	spot(9.75, 4.05, PI, "moves/wait", 0.0, "order")
	spot(9.4, 5.8, 0.0, "moves/type", 0.0, "serve", true)
	radio(9.6, 8.5, 0.0, 0.94, true)
	_menu()

	# tables and chairs
	for at: Vector2 in [Vector2(2.0, 1.75), Vector2(2.0, 4.4), Vector2(4.75, 2.9), Vector2(11.0, 1.7), Vector2(13.4, 1.7)]:
		_table(at.x, at.y)
	for i in 3:
		put("potted_plant_01", [0.55, 14.5, 5.6][i], [5.7, 3.2, 0.9][i], i * 2.0, 0.0, 0.95, Vector3(0.45, 0.6, 0.45))
	put("wall_clock", 7.6 - 0.09, 7.5, -PI / 2, 2.1)
	put("wall_clock", 4.0, 6.21, 0.0, 2.2, 1.3)
	put("hanging_picture_frame_02", 0.16, 2.0, PI / 2, 1.75, 1.2)
	put("hanging_picture_frame_03", 0.16, 3.4, PI / 2, 1.8, 1.3)
	put("hanging_picture_frame_02", 0.16, 4.7, PI / 2, 1.75, 1.0)
	put("korean_fire_extinguisher_01", 7.95, 8.55, 0.0)
	put("standing_chalkboard_01", 5.2, 0.75, 0.5, 0.0, 0.8, Vector3(0.7, 1.2, 0.5))
	for i in 5:
		lamp("hang", 2.0 + (i % 2) * 2.75 if i < 2 else 9.4 + (i - 2) * 2.0, [1.75, 2.9, 4.9, 4.9, 4.9][i], 0, 0.8, Color(1.0, 0.78, 0.52), i == 1)
	lamp("ball", 2.0, 4.4, 0, 0.8, Color(1.0, 0.78, 0.52))
	lamp("ball", 12.2, 1.7, 0, 0.8, Color(1.0, 0.78, 0.52))
	lamp("ball", 7.5, 2.8, 0, 0.9, Color(1.0, 0.78, 0.52))
	switch(7.6 + 0.08, 6.6, PI / 2, 0)


func _table(x: float, d: float) -> void:
	put("round_wooden_table_01", x, d, 0.0, 0.0, 0.76, Vector3(0.75, 0.76, 0.75))
	for i in 3:
		var a := i * TAU / 3 + x
		var at := Vector2(x + sin(a) * 0.72, d - cos(a) * 0.72)
		put("dining_chair_02", at.x, at.y, a + PI, 0.0, 0.95, Vector3(0.4, 0.5, 0.4))
	for i in 2:
		var a := i * TAU / 3 + x
		spot(x + sin(a) * 0.72, d - cos(a) * 0.72, a + PI, "moves/sit_b" if i else "moves/sit", 0.45, "rest" if i else "")
	drop_in(["croissant", "carrot_cake", "croissant"][int(x) % 3], x + 0.12, d - 0.1, 0.71, x, 0.3)
	drop_in("potted_plant_04", x - 0.2, d + 0.16, 0.71, d, 0.4, 0.6)
	var n := Node3D.new()
	n.position = p(x - 0.1, d - 0.24, 0.71)
	add_child(n)
	turned([[0.07, 0.004], [0.075, 0.014], [0.0, 0.010]], Vector3.ZERO, n)
	turned([[0.028, 0.012], [0.04, 0.05], [0.042, 0.075], [0.038, 0.075], [0.035, 0.066], [0.0, 0.066]], Vector3.ZERO, n)
	turned([[0.0, 0.067], [0.036, 0.067]], Vector3(0, 0.001, 0), n, Vector3.ONE, plain(Color(0.10, 0.045, 0.02), 0.2))


func _coffee_machine(x: float, d: float) -> void:
	var steel := plain(Color(0.72, 0.73, 0.74), 0.22, 1.0)
	var red := plain(Color(0.45, 0.03, 0.02), 0.25)
	var black := plain(Color(0.03, 0.03, 0.03), 0.4)
	var n := Node3D.new()
	n.position = p(x, d, 0.94)
	add_child(n)
	box(Vector3(0, 0.05, 0), Vector3(0.78, 0.08, 0.46), steel, n)
	box(Vector3(0, 0.28, -0.12), Vector3(0.74, 0.40, 0.22), steel, n)
	box(Vector3(0, 0.44, 0.02), Vector3(0.80, 0.14, 0.50), red, n)
	box(Vector3(0, 0.52, 0.02), Vector3(0.74, 0.02, 0.42), steel, n)
	for s: float in [-0.2, 0.2]:
		box(Vector3(s, 0.34, 0.10), Vector3(0.09, 0.07, 0.09), steel, n)
		box(Vector3(s, 0.30, 0.22), Vector3(0.03, 0.03, 0.18), black, n)
		turned([[0.03, 0.0], [0.038, 0.06], [0.034, 0.06], [0.0, 0.05]], Vector3(s, 0.10, 0.10), n)
	for k in 8:
		turned([[0.028, 0.0], [0.038, 0.06], [0.034, 0.06], [0.0, 0.02]], Vector3(-0.31 + k * 0.088, 0.53, 0.06 * (k % 2)), n)


## Cakes under glass on the bar.
func _cakes(x: float, d: float) -> void:
	var y := 1.06
	box(p(x, d, y + 0.01), Vector3(1.5, 0.02, 0.5), plain(Color(0.8, 0.8, 0.78), 0.3))
	for i in 5:
		drop_in(["carrot_cake", "strawberry_chocolate_cake", "croissant", "strawberry_chocolate_cake", "croissant"][i], x - 0.56 + i * 0.28, d, y + 0.02, i * 1.3, 0.4)
	var brass := plain(Color(0.70, 0.55, 0.28), 0.3, 1.0)
	for s: float in [-0.75, 0.75]:
		for e: float in [-0.24, 0.24]:
			box(p(x + s, d + e, y + 0.17), Vector3(0.014, 0.32, 0.014), brass)
	_pane(Vector2(1.48, 0.30), p(x, d - 0.24, y + 0.17))


func _menu() -> void:
	box(p(12.0, 8.84, 2.72), Vector3(4.4, 0.42, 0.03), plain(Color(0.02, 0.022, 0.02), 0.9))
	board("COFFEE  2.50     LATTE  3.20     TEA  2.00     CAKE  3.80", 12.0, 8.81, 2.78, 0.0, 46)
	board("today: carrot cake, strawberry tart, croissants", 12.0, 8.81, 2.63, 0.0, 30, Color(0.85, 0.70, 0.40))
