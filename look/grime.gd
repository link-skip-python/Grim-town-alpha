class_name Grime
## A lived-in town: tags on the walls, rust running down from the windows, cracks in the road,
## dead leaves in the gutters and rubbish piled by the doors.

const TAGS := 16


static func dress(town: Town) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var tags: Array[Texture2D] = []
	for i in TAGS:
		tags.append(load("res://textures/decal/tag%d.png" % i))
	var leak: Texture2D = load("res://textures/decal/leak.png")
	var cracks: Array = []
	for i in 4:
		cracks.append([load("res://textures/decal/crack%d.png" % i), load("res://textures/decal/crack%d_n.png" % i)])
	var leaves: Array[Texture2D] = []
	for i in 3:
		leaves.append(load("res://textures/decal/leaves%d.png" % i))
	var holder := Node3D.new()
	holder.name = "Grime"
	town.add_child(holder)

	# the four rows of houses round the square: their local +Z faces the square, the wall is at z = 0
	var wall := Basis(Vector3.RIGHT, PI / 2)              # a decal looks down its -Y: turn it to look into the wall
	for side in 4:
		var row := Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3(0, 0, -Town.WALL).rotated(Vector3.UP, side * PI / 2))
		for i in 9:                                         # tags low down, where a hand with a can reaches
			var x := rng.randf_range(-31.0, 31.0)
			var s := rng.randf_range(1.0, 1.9)
			var at := Vector3(x, Town.CURB + rng.randf_range(0.55, 1.4), 0.15)
			_decal(holder, tags[rng.randi() % TAGS], null, Vector3(s, 0.9, s), row * Transform3D(wall.rotated(Vector3(0, 0, 1), rng.randf_range(-0.08, 0.08)), at), 0.9)
		for i in 14:                                        # dirty water from the sills
			var x := rng.randf_range(-31.0, 31.0)
			var high := rng.randf_range(4.5, 9.0)
			var long := rng.randf_range(2.0, 3.6)
			_decal(holder, leak, null, Vector3(rng.randf_range(0.5, 0.9), 0.9, long), row * Transform3D(wall, Vector3(x, high - long / 2, 0.15)), 0.8)
		# rubbish by the doors: bags, boxes, crates, a tyre
		var joints: Array[float] = []                     # where two houses meet: never in front of a door
		var column := 0
		for width: int in Town.ROWS[side]:
			column += absi(width)
			if width > 0 and column < 22:
				joints.append(-Town.WALL + column * 3.0)
		for x: float in joints:
			if rng.randf() < 0.3:
				continue
			x += rng.randf_range(-0.5, 0.5)
			var base := row * Vector3(x, Town.CURB, 0.55)
			town._block(base, Vector2(2.4, 1.3), side * PI / 2)
			var yaw := side * PI / 2
			for b in rng.randi_range(1, 4):
				var off := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(0.0, 0.35)).rotated(Vector3.UP, yaw)
				town._prop("trashbag", base + off, rng.randf() * TAU, rng.randf_range(0.8, 1.1))
			if rng.randf() < 0.5:
				var thing: String = ["cardboard_box_01", "plastic_crate_01", "plastic_crate_02", "wooden_crate_01", "old_tyre", "cardboard_box_01"][rng.randi() % 6]
				town._prop(thing, base + Vector3(rng.randf_range(0.7, 1.1), 0, 0.1).rotated(Vector3.UP, yaw), yaw + rng.randf_range(-0.5, 0.5))

	# the ring road and the side streets: cracks and patches
	var flat := Basis.IDENTITY
	for i in 70:
		var at := _on_road(town, rng)
		var c: Array = cracks[rng.randi() % 4]
		var long := rng.randf_range(2.0, 4.5)
		_decal(holder, c[0], c[1], Vector3(long, 0.4, long / 4.0), Transform3D(flat.rotated(Vector3.UP, rng.randf() * TAU), at + Vector3(0, 0.02, 0)), 0.85, Color(0.32, 0.31, 0.30))
	# leaves blown into the gutters and under the trees
	for i in 90:
		var at: Vector3
		if i < 50:                                          # along the kerbs of the ring road
			var along := rng.randf_range(-Town.ROAD, Town.ROAD)
			var edge := (Town.PLAZA + 0.35) if rng.randf() < 0.5 else (Town.ROAD - 0.35)
			edge *= 1.0 if rng.randf() < 0.5 else -1.0
			at = Vector3(along, 0.0, edge) if rng.randf() < 0.5 else Vector3(edge, 0.0, along)
		else:                                               # on the square
			at = Vector3(rng.randf_range(-Town.PLAZA, Town.PLAZA), Town.CURB, rng.randf_range(-Town.PLAZA, Town.PLAZA))
		var s := rng.randf_range(0.7, 1.6)
		_decal(holder, leaves[rng.randi() % 3], null, Vector3(s, 0.5, s), Transform3D(flat.rotated(Vector3.UP, rng.randf() * TAU), at + Vector3(0, 0.05, 0)), 1.0, Color(0.5, 0.45, 0.4))
	# litter on the pavements
	for i in 24:
		var side := rng.randi() % 4
		var row := Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3(0, 0, -Town.WALL).rotated(Vector3.UP, side * PI / 2))
		var at := row * Vector3(rng.randf_range(-30.0, 30.0), Town.CURB, rng.randf_range(0.3, 6.5))
		var thing: String = ["wine_bottles_01", "bleach_bottle"][rng.randi() % 2]
		if thing == "wine_bottles_01":
			var p := town._prop(thing, at, rng.randf() * TAU, 1.0, func(b: AABB) -> bool: return b.get_center().x < -0.05)
			p.rotation.z = PI / 2                           # lying in the street
			p.position.y += 0.04
		else:
			var p := town._prop(thing, at, rng.randf() * TAU, 0.9)
			p.rotation.x = PI / 2
			p.position.y += 0.05


## A spot somewhere on the ring road, not on a crossing.
static func _on_road(town: Town, rng: RandomNumberGenerator) -> Vector3:
	if rng.randf() < 0.25 and town.roads.size() > 0:
		var r: Rect2 = town.roads[rng.randi() % town.roads.size()]
		return Vector3(rng.randf_range(r.position.x, r.end.x), 0.0, rng.randf_range(r.position.y, r.end.y))
	var along := rng.randf_range(-Town.ROAD + 1.0, Town.ROAD - 1.0)
	var across := rng.randf_range(Town.PLAZA + 0.4, Town.ROAD - 0.4) * (1.0 if rng.randf() < 0.5 else -1.0)
	return Vector3(along, 0.0, across) if rng.randf() < 0.5 else Vector3(across, 0.0, along)


static func _decal(parent: Node3D, tex: Texture2D, normal: Texture2D, size: Vector3, at: Transform3D, strength: float, tint := Color.WHITE) -> void:
	var d := Decal.new()
	d.texture_albedo = tex
	if normal:
		d.texture_normal = normal
	d.size = size
	d.albedo_mix = strength
	d.normal_fade = 0.4                       # only on the faces it looks at, not on the sides of things
	d.upper_fade = 0.15
	d.lower_fade = 0.15
	d.distance_fade_enabled = true
	d.distance_fade_begin = 45.0
	d.distance_fade_length = 15.0
	d.cull_mask = 1
	d.modulate = tint
	d.transform = at
	parent.add_child(d)
