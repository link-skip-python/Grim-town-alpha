class_name Casings
extends Node3D
## Spent casings out in the world: they fly from the gun, bounce a couple of times on the ground and stay there
## (the newest 150). No physics bodies, so many cost nothing.

const KEEP := 150

static var here: Casings
var _flying: Array[Dictionary] = []          # {node, v, floor, bounces, spin}
var _lying: Array[MeshInstance3D] = []
var _meshes := {}


func _ready() -> void:
	here = self


func _mesh(big: bool, long: float) -> Mesh:
	var key := "%s%.3f" % [big, long]
	if not _meshes.has(key):
		var tube := CylinderMesh.new()
		tube.top_radius = 0.0095 if big else 0.0045
		tube.bottom_radius = tube.top_radius
		tube.height = long
		tube.radial_segments = 8
		tube.rings = 1
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.45, 0.03, 0.02) if big else Color(0.72, 0.52, 0.22)
		mat.metallic = 0.0 if big else 0.9
		mat.roughness = 0.35
		tube.material = mat
		_meshes[key] = tube
	return _meshes[key]


## One casing leaves the gun at `at`, thrown to `side`.
func throw(at: Vector3, side: Vector3, big: bool, long: float) -> void:
	var n := MeshInstance3D.new()
	n.mesh = _mesh(big, long)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	n.global_position = at
	var v := side * randf_range(1.0, 1.5) + Vector3.UP * randf_range(1.0, 1.6)
	var land := at + Vector3(v.x, 0, v.z) * 0.45
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(land + Vector3.UP * 0.5, land + Vector3.DOWN * 3.0, Ragdoll.WORLD))
	var ground: float = (hit.position as Vector3).y if hit else at.y - 1.4
	_flying.append({"node": n, "v": v, "floor": ground + tube_r(big), "bounces": 0, "spin": Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20)), "big": big})


static func tube_r(big: bool) -> float:
	return 0.0095 if big else 0.0045


func _physics_process(delta: float) -> void:
	for f: Dictionary in _flying.duplicate():
		var n: MeshInstance3D = f.node
		if not is_instance_valid(n):
			_flying.erase(f)
			continue
		f.v += Vector3.DOWN * 9.8 * delta
		n.global_position += f.v * delta
		n.rotation += f.spin * delta
		if n.global_position.y <= f.floor and f.v.y < 0.0:
			n.global_position.y = f.floor
			f.bounces += 1
			if f.bounces == 2 and Gore.here:
				Gore.here.sound("weapon/%s.wav" % ("shell_drop" if f.big else "casing"), n.global_position, -16.0 if not f.big else -12.0, randf_range(0.9, 1.2), &"Steps", 2.0)
			if f.bounces >= 3 or absf(f.v.y) < 0.4:
				n.rotation = Vector3(PI / 2, randf() * TAU, 0)     # lying on its side
				_flying.erase(f)
				_lying.append(n)
				while _lying.size() > KEEP:
					_lying.pop_front().queue_free()
				continue
			f.v = Vector3(f.v.x * 0.3, -f.v.y * 0.35, f.v.z * 0.3)
			f.spin *= 0.6
