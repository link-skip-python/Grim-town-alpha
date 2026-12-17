extends Indoors
## The room behind the main menu: a bathroom nobody has cleaned, with one tube that does not want to die.


func plan() -> Interior:
	return Bathroom.new()


class Bathroom extends Interior:
	var begin := Vector2(0.8, 0.8)
	var _chain: Array[Node3D] = []

	func _init() -> void:
		wide = 7.2
		deep = 5.6

	func build() -> void:
		tall = 2.9
		var tiles := stuff("square_tiled_wall", 2.0, Color(0.86, 0.84, 0.70))
		hull(town._floor("worn_tile_floor", 1.6, Vector3(0.92, 0.88, 0.76), 0.004, 0.45), tiles, stuff("peeling_painted_wall", 2.4, Color(0.62, 0.62, 0.50)), Color(0.8, 1.0, 0.6), 0.03)
		var steel := plain(Color(0.42, 0.43, 0.41), 0.4, 0.95)
		var rust := stuff("rusty_metal_03", 0.7, Color(0.55, 0.5, 0.45))
		# pipes along the back wall, and down to the tub
		for k in 3:
			rod(p(0.1, deep - 0.24, 2.55 - k * 0.13), p(wide - 0.1, deep - 0.24, 2.55 - k * 0.13), [0.055, 0.035, 0.035][k], rust)
		rod(p(0.9, deep - 0.24, 0.0), p(0.9, deep - 0.24, 2.5), 0.045, rust)
		rod(p(6.3, deep - 0.24, 0.9), p(6.3, deep - 0.24, 2.3), 0.03, rust)
		rod(p(0.24, 0.1, 2.4), p(0.24, deep - 0.1, 2.4), 0.05, rust)
		bath(1.75, 4.85, 0.0)
		cloth(Vector2(2.7, 4.3), Vector2(2.7, 5.5), 2.2, 0.25, Color(0.44, 0.43, 0.30))
		toilet(6.6, 2.4, -PI / 2)
		basin(5.0, deep - 0.4, 0.0, false)
		# the mirror, broken
		box(p(5.0, deep - 0.16, 1.6), Vector3(0.74, 0.96, 0.02), plain(Color(0.20, 0.21, 0.19), 0.3, 0.6))
		for k in 5:
			var shard := box(p(4.82 + (k % 2) * 0.33, deep - 0.18, 1.3 + k * 0.15), Vector3(0.30, 0.20, 0.006), plain(Color(0.72, 0.78, 0.74), 0.04, 1.0))
			shard.rotation = Vector3(randf_range(-0.05, 0.05), randf_range(-0.06, 0.06), randf_range(-0.3, 0.3))
		# the chair under the light, with straps
		put("SchoolChair_01", 3.75, 3.3, 0.25, 0.0)
		for s: float in [-0.2, 0.2]:
			box(p(3.75 + s, 3.36, 0.62), Vector3(0.05, 0.02, 0.30), plain(Color(0.20, 0.11, 0.06), 0.8))
		drop_in("rusted_hacksaw", 4.5, 2.5, 0.012, 0.9, 0.5)
		put("metal_toolbox", 5.6, 3.9, 0.5)
		put("metal_trash_can", 0.6, 3.6, 0.6)
		put("clipboard", 3.1, 2.35, 0.4, 0.012)
		put("Camera_01", 6.75, 4.7, -2.3, 1.45, 1.3)
		rod(p(6.75, 4.7, 0.0), p(6.75, 4.7, 1.46), 0.02, steel)
		# what hangs on the wall
		for k in 2:
			var sheet := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(0.62, 0.93)
			sheet.mesh = quad
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = load("res://look/anatomy_%d.jpg" % k)
			mat.roughness = 0.95
			sheet.material_override = mat
			sheet.position = p(3.35 + k * 0.78, deep - 0.145, 1.62 - k * 0.07)
			sheet.rotation.z = [0.03, -0.06][k]
			add_child(sheet)
		# a chain with a hook, it swings a little
		var at := Node3D.new()
		at.position = p(4.9, 3.1, tall)
		at.set_meta("moves", true)
		add_child(at)
		for k in 17:
			var link := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.016
			torus.outer_radius = 0.026
			torus.rings = 12
			torus.ring_segments = 6
			link.mesh = torus
			link.material_override = steel
			link.position.y = -0.05 - k * 0.062
			link.rotation = Vector3(PI / 2, 0, 0) if k % 2 else Vector3(PI / 2, PI / 2, 0)
			link.scale = Vector3(1, 1, 1.5)
			at.add_child(link)
		_chain.append(at)
		lamp("tube", 3.7, 3.2, 0, 1.5, Color(0.95, 1.0, 0.76), true)
		_kind("flicker", 8.0)
		lamp("tube", 6.2, 1.2, 0, 1.0, Color(0.80, 1.0, 0.62))
		_kind("dead", 5.0)
		shine(p(0.3, 1.2, 1.5), Color(1.0, 0.30, 0.10), 0.35, 4.0)
		var hums := [["buzz", p(3.7, 3.2, 2.7), -15.0], ["drops", p(1.75, 4.8, 0.4), -9.0], ["drone", p(3, 3, 1), -13.0]]
		for h: Array in hums:
			hum(h[0], h[1], h[2], 4.0, 30.0)

	func _process(delta: float) -> void:
		super(delta)
		for c in _chain:
			c.rotation.z = sin(_time * 1.35) * 0.035
			c.rotation.x = sin(_time * 1.1 + 1.0) * 0.02

	func stains() -> void:
		var b := Blood.here
		for s: Array in [[3.7, 2.9, 1.1], [4.4, 2.2, 0.5], [2.3, 4.0, 0.7], [5.3, 4.6, 0.4]]:
			late_stain(s[0], s[1], s[2])
		# somebody was pulled from the chair to the tub, and held on to the wall
		var way := [Vector2(3.6, 3.0), Vector2(3.1, 3.5), Vector2(2.7, 3.7), Vector2(2.2, 4.1)]
		for k in 3:
			b.smear(global_transform * p(way[k].x, way[k].y, 0.0), global_transform * p(way[k + 1].x, way[k + 1].y, 0.0), Vector3.UP, 0.34, 0.8)
		var front := global_basis * Vector3(0, 0, 1)
		for s: Array in [[2.05, 1.25, 0.6], [5.75, 1.45, 0.9], [3.0, 0.8, 0.4]]:
			var at := global_transform * p(s[0], deep - 0.14, s[1])
			b.mist(at, front, Vector3(0.4, 0.5, -1).normalized(), 0.45, s[2])
			b.pour(at, front, 18.0 * s[2], 0.10)
		for k in 4:
			b.hand(global_transform * p(2.4 + k * 0.17, deep - 0.14, 1.15 - k * 0.10), front, Vector3(0.25, 1, 0).normalized(), 1.0 if k % 2 else -1.0, 0.9 - k * 0.15)
		b.smear(global_transform * p(2.95, deep - 0.14, 0.85), global_transform * p(3.12, deep - 0.14, 0.25), front, 0.12, 0.6)
