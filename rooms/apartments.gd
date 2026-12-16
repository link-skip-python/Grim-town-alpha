class_name Apartments
extends Fittings
## Two flats on the ground floor with a hall between them.


func build() -> void:
	deep = 10.5
	var hall := town._floor("Tiles060", 1.8, Vector3(0.80, 0.80, 0.76), 0.001, 0.0)
	var paper := plain(Color(0.46, 0.42, 0.36), 0.85)
	shell(3, hall, paper, plain(Color(0.68, 0.66, 0.62), 0.9))
	_hall(paper)
	_left()
	_right()


func _hall(paper: Material) -> void:
	var left := plain(Color(0.50, 0.44, 0.34), 0.85)
	var right := plain(Color(0.30, 0.38, 0.40), 0.85)
	wall(Vector2(9.1, 0.2), Vector2(9.1, 10.36), paper, [[3.3, 1.2, 2.1]], left)
	wall(Vector2(11.9, 10.36), Vector2(11.9, 0.2), paper, [[6.86, 1.2, 2.1]], right)
	swing(9.1, 3.5, 1.2, PI / 2)
	swing(11.9, 3.5, 1.2, PI / 2)
	board("1", 9.19, 3.5, 2.28, PI / 2, 60)
	board("2", 11.81, 3.5, 2.28, -PI / 2, 60)
	# letter boxes, a plant and what somebody left there
	var steel := plain(Color(0.45, 0.42, 0.36), 0.35, 0.9)
	for i in 8:
		box(p(9.22, 5.2 + (i % 4) * 0.34, 1.25 + (i / 4) * 0.30), Vector3(0.12, 0.28, 0.32), steel)
		box(p(9.285, 5.2 + (i % 4) * 0.34, 1.32 + (i / 4) * 0.30), Vector3(0.01, 0.02, 0.2), plain(Color(0.02, 0.02, 0.02), 0.9))
	put("potted_plant_01", 11.4, 9.8, 1.0, 0.0, 1.1, Vector3(0.5, 0.6, 0.5))
	put("ornate_mirror_01", 11.82, 6.5, -PI / 2, 1.6, 1.5)
	put("wooden_bookshelf_worn", 9.9, 10.05, 0.0, 0.0, 0.8, Vector3(1.15, 1.6, 0.5))
	drop_in("cardboard_box_01", 11.45, 8.6, 0.0, 0.5, 2.0)
	rug(10.5, 4.6, 1.2, 5.5, stuff("Carpet012", 1.2, Color(3.0, 0.6, 0.5)))
	lamp("ball", 10.5, 2.4, 0, 0.9, Color(1.0, 0.82, 0.58))
	lamp("ball", 10.5, 7.2, 0, 0.9, Color(1.0, 0.82, 0.58))
	switch(9.19, 2.5, PI / 2, 0)


## A family home: living room and kitchen in front, bedroom and bathroom behind.
func _left() -> void:
	var inner := plain(Color(0.50, 0.44, 0.34), 0.85)
	var blue := plain(Color(0.30, 0.36, 0.44), 0.85)
	var tiles := stuff("Tiles009", 1.4)
	var wood := town._floor("WoodFloor057", 2.4, Vector3(0.80, 0.74, 0.68), 0.0008, 0.0)
	box(p(4.6, 5.3, 0.003), Vector3(8.88, 0.006, 10.0), wood)
	box(p(7.35, 8.45, 0.006), Vector3(3.3, 0.008, 3.7), town._floor("Tiles036", 1.4, Vector3(0.75, 0.82, 0.85), 0.0025, 0.0))
	wall(Vector2(0.14, 6.5), Vector2(9.03, 6.5), inner, [[4.6, 1.2, 2.1], [7.2, 1.2, 2.1]], blue)
	wall(Vector2(5.7, 6.5), Vector2(5.7, 10.36), tiles, [], blue)
	swing(4.74, 6.5, 1.2, 0.0)
	swing(7.34, 6.5, 1.2, 0.0)

	# living room
	rug(2.6, 2.7, 3.2, 2.6, stuff("Carpet012", 1.4, Color(4.2, 3.2, 2.2)))
	put("sofa_02", 2.5, 4.4, 0.0, 0.0, 1.0, Vector3(1.8, 0.6, 0.8))
	put("ArmChair_01", 0.75, 2.8, PI / 2 - 0.3, 0.0, 1.0, Vector3(0.75, 0.6, 0.75))
	put("modern_coffee_table_01", 2.5, 2.9, PI / 2, 0.0, 1.0, Vector3(0.6, 0.39, 1.2))
	drop_in("potted_plant_04", 2.1, 2.9, 0.39, 0.0, 0.4)
	put("modern_wooden_cabinet", 2.6, 0.75, PI, 0.0, 0.85, Vector3(2.1, 0.58, 0.45))
	television(2.6, 0.78, PI, 0.58)
	radio(1.75, 0.75, PI, 0.58)
	put("wooden_bookshelf_worn", 0.45, 5.4, PI / 2, 0.0, 0.95, Vector3(1.3, 1.95, 0.55))
	for level in 3:
		put("book_encyclopedia_set_01", 0.45, 5.75, PI / 2, [0.46, 0.83, 1.2][level], 0.95)
	put("hanging_picture_frame_02", 2.4, 6.41, 0.0, 1.75, 1.3)
	put("hanging_picture_frame_03", 1.4, 6.41, 0.0, 1.7)
	put("wall_clock", 0.16, 3.9, PI / 2, 2.0)
	curtains(0, Color(0.32, 0.10, 0.08))
	curtains(1, Color(0.32, 0.10, 0.08))

	# kitchen corner
	var cup := plain(Color(0.62, 0.64, 0.58), 0.4)
	var top := stuff("Marble017", 1.4)
	counter(6.3, 0.85, 1.5, PI, cup, top)
	stove(7.33, 0.85, PI)
	counter(8.3, 0.85, 1.3, PI, cup, top)
	tap(6.2, 0.68, PI, 0.92, 0.9)
	put("vintage_microwave", 8.3, 0.85, PI, 0.92, 0.6)
	put("WoodenTable_01", 6.9, 4.9, 0.0, 0.0, 1.3, Vector3(2.2, 0.72, 0.85))
	for i in 4:
		put("painted_wooden_chair_01", 6.35 + (i % 2) * 1.1, 4.2 if i < 2 else 5.6, PI if i < 2 else 0.0, 0.0, 0.95, Vector3(0.4, 0.45, 0.4))
	drop_in("pot_enamel_01", 6.9, 4.9, 0.72, 0.4, 0.8)
	drop_in("food_apple_01", 7.4, 4.8, 0.72, 0.4, 0.2)
	drop_in("lemon", 7.55, 4.95, 0.72, 0.4, 0.2)
	curtains(2, Color(0.55, 0.50, 0.38))

	# bedroom
	put("GothicBed_01", 2.0, 9.2, 0.0, 0.0, 1.0, Vector3(1.45, 0.6, 2.0))
	put("ClassicNightstand_01", 3.1, 10.05, 0.0, 0.0, 0.8, Vector3(0.45, 0.56, 0.35))
	drop_in("alarm_clock_01", 3.05, 10.0, 0.56, 0.2, 0.3)
	put("painted_wooden_cabinet", 0.55, 7.3, PI / 2, 0.0, 1.0, Vector3(1.2, 1.18, 0.55))
	put("ornate_mirror_01", 0.16, 7.3, PI / 2, 1.75, 1.2)
	rug(3.2, 8.6, 1.3, 2.0, stuff("Carpet012", 1.2, Color(1.4, 2.0, 3.6)))
	put("ArmChair_01", 4.9, 9.7, -0.6, 0.0, 0.9, Vector3(0.7, 0.6, 0.7))
	put("hanging_picture_frame_02", 2.0, 10.34, 0.0, 2.1, 1.1)

	# bathroom
	bath(6.75, 9.85, 0.0)
	toilet(8.65, 9.6, -PI / 2)
	basin(8.72, 8.0, -PI / 2)
	rug(7.2, 8.6, 1.0, 0.6, stuff("Carpet012", 0.8, Color(4.5, 4.5, 4.0)))

	lamp("ball", 2.6, 3.0, 1, 1.0, Color(1.0, 0.80, 0.55), true)
	lamp("ball", 7.0, 3.4, 2, 0.9, Color(1.0, 0.86, 0.66))
	lamp("ball", 2.8, 8.4, 3, 0.8, Color(1.0, 0.76, 0.50))
	lamp("ball", 7.3, 8.5, 4, 0.8, Color(1.0, 0.95, 0.86))
	switch(9.01, 2.6, -PI / 2, 1)
	switch(9.01, 4.5, -PI / 2, 2)
	switch(3.8, 6.6, PI, 3)
	switch(6.4, 6.6, PI, 4)


## Somebody who lives alone and does not tidy up.
func _right() -> void:
	var inner := plain(Color(0.30, 0.38, 0.40), 0.85)
	var rose := plain(Color(0.46, 0.36, 0.33), 0.85)
	var tiles := stuff("Tiles009", 1.4)
	box(p(14.95, 5.3, 0.003), Vector3(5.96, 0.006, 10.0), town._floor("WoodFloor051", 2.2, Vector3(0.72, 0.66, 0.62), 0.0008, 0.0))
	box(p(13.2, 8.75, 0.006), Vector3(2.4, 0.008, 3.2), town._floor("Tiles012", 1.2, Vector3(0.8, 0.8, 0.78), 0.001, 0.0))
	wall(Vector2(11.97, 7.1), Vector2(17.86, 7.1), inner, [[1.2, 1.2, 2.1], [4.2, 1.2, 2.1]], rose)
	wall(Vector2(14.5, 7.1), Vector2(14.5, 10.36), rose, [], tiles)
	swing(13.17, 7.1, 1.2, 0.0)
	swing(16.17, 7.1, 1.2, 0.0)

	put("Sofa_01", 17.3, 3.6, -PI / 2, 0.0, 1.05, Vector3(1.7, 0.6, 0.7))
	put("WoodenTable_01", 15.9, 3.6, PI / 2, 0.0, 0.75, Vector3(1.35, 0.41, 0.5))
	put("painted_wooden_cabinet", 12.35, 5.2, PI / 2, 0.0, 0.7, Vector3(0.85, 0.82, 0.4))
	television(12.35, 5.2, PI / 2, 0.82)
	drop_in("wine_bottles_01", 15.75, 3.9, 0.41, 1.3, 0.8)
	drop_in("croissant", 15.95, 3.2, 0.41, 0.7, 0.1)
	drop_in("wooden_crate_01", 17.3, 5.6, 0.0, 0.4, 3.0)
	drop_in("cardboard_box_01", 17.3, 6.4, 0.0, 0.9, 2.0)
	drop_in("cardboard_box_01", 16.8, 6.6, 0.0, 0.2, 2.0, 0.9)
	var cup := plain(Color(0.42, 0.30, 0.20), 0.5)
	var top := plain(Color(0.55, 0.53, 0.48), 0.4)
	counter(16.75, 0.85, 1.9, PI, cup, top)
	stove(15.5, 0.85, PI)
	tap(16.9, 0.68, PI, 0.92, 0.9)
	radio(16.1, 0.8, PI, 0.92)
	put("hanging_picture_frame_03", 17.84, 3.6, -PI / 2, 1.8, 1.2)
	put("potted_plant_02", 12.4, 0.8, 0.4, 0.0, 1.2, Vector3(0.45, 0.5, 0.45))
	curtains(4, Color(0.16, 0.20, 0.22))
	curtains(5, Color(0.16, 0.20, 0.22))

	put("vintage_day_bed", 16.2, 9.8, 0.0, 0.0, 1.0, Vector3(2.0, 0.5, 0.85))
	put("Shelf_01", 14.62, 8.7, PI / 2, 0.0, 0.9, Vector3(0.9, 1.9, 0.26))
	put("book_encyclopedia_set_01", 14.72, 9.0, PI / 2, 0.74, 0.8)
	put("ClassicNightstand_01", 17.5, 9.1, -PI / 2, 0.0, 0.75, Vector3(0.45, 0.53, 0.35))
	put("desk_lamp_arm_01", 17.5, 9.1, -PI / 2, 0.58, 0.6)
	basin(12.35, 8.2, PI / 2)
	toilet(12.45, 9.4, PI / 2)
	bath(13.95, 9.5, PI / 2)

	lamp("ball", 14.8, 3.4, 5, 1.0, Color(1.0, 0.82, 0.60))
	lamp("ball", 16.2, 8.6, 6, 0.8, Color(1.0, 0.74, 0.48))
	lamp("ball", 13.2, 8.7, 7, 0.7, Color(1.0, 0.95, 0.86))
	switch(11.99, 2.6, PI / 2, 5)
	switch(15.2, 7.2, PI, 6)
	switch(12.2, 7.2, PI, 7)
