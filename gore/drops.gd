class_name Drops
extends MultiMeshInstance3D
## Blood in the air. The graphics card works out the flight (drop.gdshader); here it is only worked
## out once where and when each drop lands, and the stain is made at that moment.

const MOST := 3000
const FALL := Vector3(0, -9.8, 0)

static var here: Drops

var now := 1.0
var _next := 0
var _landings := {}             # sixtieth of a second -> what lands then
var _tick := 0
var _look := ShaderMaterial.new()
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	here = self
	name = "Drops"
	_look.shader = preload("res://gore/drop.gdshader")
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := 11
	const SIDES := 6
	for r in RINGS + 1:
		for k in SIDES + 1:
			tool.set_uv(Vector2(float(r) / RINGS, float(k) / SIDES))
			tool.set_color(Color.WHITE)
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(k, r, 0) * 0.001)
	for r in RINGS:
		for k in SIDES:
			var i := r * (SIDES + 1) + k
			for v: int in [i, i + 1, i + SIDES + 1, i + 1, i + SIDES + 2, i + SIDES + 1]:
				tool.add_index(v)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = tool.commit()
	multimesh.instance_count = MOST
	multimesh.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 40, 120))
	multimesh.physics_interpolation_quality = MultiMesh.INTERP_QUALITY_FAST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = 2
	_ray.collision_mask = Ragdoll.WORLD
	clear()


func clear() -> void:
	_landings.clear()
	for i in MOST:
		multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(-99, 0, 0), Vector3.ZERO), Vector3.ZERO))


func _process(delta: float) -> void:
	now += delta
	_look.set_shader_parameter("now", now)
	var until := int(now * 60.0)
	while _tick < until:
		_tick += 1
		if _landings.has(_tick):
			for what: Callable in _landings[_tick]:
				what.call()
			_landings.erase(_tick)


## One thread of blood: `size` is its radius, `span` how long it took to come out.
func fling(at: Vector3, speed: Vector3, size: float, life: float, span := 0.006, beads := 0.0, more_speed := Vector3.ZERO, more_place := Vector3.ZERO) -> void:
	var i := _next
	_next = (_next + 1) % MOST
	multimesh.set_instance_transform(i, Transform3D(Basis(speed, Vector3(now - span, life, size), Vector3(span, randf(), beads)), at))
	multimesh.set_instance_custom_data(i, Color(more_speed.x, more_speed.y, more_speed.z))
	multimesh.set_instance_color(i, Color(more_place.x, more_place.y, more_place.z))


## Where something thrown from here lands: [seconds, place, normal, speed], or nothing.
func flight(at: Vector3, speed: Vector3, longest := 1.5) -> Array:
	var space := get_world_3d().direct_space_state
	var from := at
	var t := 0.0
	# started in the ground, or right on it: a body that lies on the wound
	_ray.from = at + Vector3.UP * 0.2
	_ray.to = at + Vector3.DOWN * 0.012
	var hit := space.intersect_ray(_ray)
	if hit and hit.normal.y > 0.5:
		return [0.0, hit.position, hit.normal, Vector3.DOWN * 0.5]
	var step := clampf(0.6 / maxf(speed.length(), 1.0), 0.07, 0.14)
	while t < longest:
		t += step
		var to := at + speed * t + FALL * 0.5 * t * t
		_ray.from = from
		_ray.to = to
		hit = space.intersect_ray(_ray)
		if hit:
			var share := from.distance_to(hit.position) / maxf(from.distance_to(to), 0.0001)
			var when := t - step * (1.0 - share)
			return [when, hit.position, hit.normal, speed + FALL * when]
		from = to
	return []


func later(seconds: float, what: Callable) -> void:
	var when := maxi(int((now + seconds) * 60.0), _tick + 1)
	if not _landings.has(when):
		_landings[when] = []
	_landings[when].append(what)


## A drop that flies and leaves its stain. `size`: radius in the air.
func toss(at: Vector3, speed: Vector3, size: float, span := 0.006, beads := 0.0, more_speed := Vector3.ZERO) -> void:
	var land := flight(at, speed)
	fling(at, speed, size, land[0] if land else 1.5, span, beads, more_speed)
	if land.is_empty():
		return
	var fast: float = land[3].length()
	var wide := size * (1.9 + 0.28 * minf(fast, 8.0)) * randf_range(0.85, 1.15)
	later(land[0], func() -> void: Blood.here.drop(land[1], land[2], land[3], wide, clampf(size * 130.0, 0.12, 0.6)))
	if beads > 0.0:                    # a thread leaves a row of drops
		for i in 3:
			var other := flight(at, speed + more_speed * (0.3 + 0.3 * i))
			if other:
				later(other[0] + span * 0.5, func() -> void: Blood.here.drop(other[1], other[2], other[3], wide * randf_range(0.5, 0.9), 0.25))
