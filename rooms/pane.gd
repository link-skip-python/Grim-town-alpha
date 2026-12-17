class_name Pane
extends MeshInstance3D
## A window that bursts when something goes through it. Lies in its own XY plane.

const LAYER := 256              # stops people, not bullets

static var _glass: StandardMaterial3D
static var _shard: ArrayMesh
static var _heap_look: StandardMaterial3D

var size := Vector2.ONE
var whole := true
var _harm := 0.0              # at 1 it falls apart
var _hits := PackedVector4Array()
var _stains := PackedVector4Array()
var _look: ShaderMaterial
var _body: StaticBody3D


func _init(wide: float, high: float) -> void:
	size = Vector2(wide, high)
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.albedo_color = Color(0.62, 0.72, 0.70, 0.10)
		_glass.roughness = 0.04
		_glass.metallic_specular = 0.7
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new()
	quad.size = size
	mesh = quad
	material_override = _glass
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body = StaticBody3D.new()
	_body.collision_layer = LAYER
	_body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, high, 0.03)
	shape.shape = box
	_body.add_child(shape)
	add_child(_body)


## Does this line (in the world) go through it?
func crossed(from: Vector3, to: Vector3) -> bool:
	if not whole:
		return false
	var a := global_transform.affine_inverse() * from
	var b := global_transform.affine_inverse() * to
	if a.z * b.z > 0.0 or absf(a.z - b.z) < 1e-6:
		return false
	var p := a.lerp(b, a.z / (a.z - b.z))
	return absf(p.x) < size.x / 2 and absf(p.y) < size.y / 2


## A bullet goes through here: first it only cracks.
func hit(from: Vector3, to: Vector3) -> void:
	if not whole:
		return
	var inv := global_transform.affine_inverse()
	var a := inv * from
	var b := inv * to
	var at := a.lerp(b, a.z / (a.z - b.z))
	_harm += randf_range(0.30, 0.52) / clampf(sqrt(size.x * size.y), 0.6, 1.5)
	if _harm >= 1.0:
		burst(to - from)
		return
	if _hits.size() < 4:
		_hits.append(Vector4(at.x, at.y, randf(), clampf(minf(size.x, size.y) * 0.8, 0.25, 0.9)))
		_show()
	Gore.here.sound("sounds/glass_crack_%d.wav" % (randi() % 3), global_transform * Vector3(at.x, at.y, 0), 0.0, randf_range(0.9, 1.15))


## Blood flies against it from here.
func stain(at: Vector3, wide: float) -> void:
	if not whole or not Settings.blood:
		return
	var here := global_transform.affine_inverse() * at
	if _stains.size() >= 6:
		_stains.remove_at(0)
	_stains.append(Vector4(here.x, here.y, wide, Time.get_ticks_msec() / 1000.0))
	_show()
	get_tree().create_timer(14.0).timeout.connect(set_process.bind(false))
	set_process(true)


func _ready() -> void:
	set_process(false)


func _process(_delta: float) -> void:
	if _look:
		_look.set_shader_parameter("now", Time.get_ticks_msec() / 1000.0)


func _show() -> void:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = preload("res://look/glass.gdshader")
		_look.set_shader_parameter("size", size)
		material_override = _look
	_look.set_shader_parameter("now", Time.get_ticks_msec() / 1000.0)
	_look.set_shader_parameter("hit_count", _hits.size())
	_look.set_shader_parameter("stain_count", _stains.size())
	if _hits:
		_look.set_shader_parameter("hits", _hits)
	if _stains:
		_look.set_shader_parameter("stains", _stains)


func burst(push: Vector3) -> void:
	if not whole:
		return
	whole = false
	material_override = _glass
	_body.queue_free()
	Gore.here.sound("sounds/glass.wav", global_position, 3.0, randf_range(0.88, 1.12))
	if _shard == null:
		_shard = _make_shard()
	var fly := CPUParticles3D.new()
	fly.one_shot = true
	fly.amount = clampi(int(size.x * size.y * 46.0), 24, 160)
	fly.lifetime = 1.1
	fly.explosiveness = 1.0
	fly.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fly.emission_box_extents = Vector3(size.x / 2, size.y / 2, 0.01)
	fly.direction = global_basis.inverse() * (push.normalized() + Vector3(0, 0.1, 0))
	fly.spread = 38.0
	fly.initial_velocity_min = 0.2
	fly.initial_velocity_max = 3.2
	fly.gravity = Vector3(0, -9.8, 0)
	fly.particle_flag_rotate_y = true
	fly.angle_max = 360.0
	fly.angular_velocity_min = -500.0
	fly.angular_velocity_max = 500.0
	fly.scale_amount_min = 0.35
	fly.scale_amount_max = 1.6
	fly.mesh = _shard
	fly.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fly)
	fly.emitting = true
	get_tree().create_timer(1.6).timeout.connect(fly.queue_free)
	mesh = _jagged()
	get_tree().create_timer(0.55).timeout.connect(_heap.bind(push.normalized()))


## What stays in the frame.
func _jagged() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := size / 2
	var edge := [[Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(0, 1)], [Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-1, 0)],
		[Vector2(half.x, half.y), Vector2(-half.x, half.y), Vector2(0, -1)], [Vector2(-half.x, half.y), Vector2(-half.x, -half.y), Vector2(1, 0)]]
	for side: Array in edge:
		var a: Vector2 = side[0]
		var b: Vector2 = side[1]
		var along := a
		while along.distance_to(a) < a.distance_to(b) - 0.02:
			var next := along.move_toward(b, randf_range(0.05, 0.22))
			if randf() < 0.72:
				var tip: Vector2 = along.lerp(next, randf_range(0.1, 0.9)) + side[2] * (0.03 + 0.22 * pow(randf(), 2.5))
				for p: Vector2 in [along, next, tip]:
					tool.set_normal(Vector3.BACK)
					tool.add_vertex(Vector3(p.x, p.y, 0))
			along = next
	return tool.commit()


func _heap(push: Vector3) -> void:
	var low := global_position - Vector3(0, size.y / 2, 0)
	if _heap_look == null:
		_heap_look = _glass.duplicate()
		_heap_look.albedo_color = Color.WHITE
		_heap_look.vertex_color_use_as_albedo = true
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = _shard
	many.instance_count = int(size.x * 26.0)
	var red := clampf(_stains.size() * 0.22, 0.0, 0.7)
	var flat := push * Vector3(1, 0, 1)
	for i in many.instance_count:
		var at := low + global_basis.x * randf_range(-0.5, 0.5) * size.x + flat * absf(randfn(0.35, 0.45)) + global_basis.z * randfn(0, 0.12)
		at.y = Town.height_at(at) + 0.004
		many.set_instance_color(i, Color(0.10, 0.004, 0.003, 0.85) if randf() < red else Color(0.75, 0.85, 0.83, 0.35))
		many.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(randfn(0, 0.12), randf() * TAU, randfn(0, 0.12))).scaled(Vector3.ONE * randf_range(0.3, 1.5)), at))
	var m := MultiMeshInstance3D.new()
	m.multimesh = many
	m.material_override = _heap_look
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 25.0
	m.top_level = true
	add_child(m)
	m.global_transform = Transform3D.IDENTITY


static func _make_shard() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for p: Vector3 in [Vector3(-0.03, 0, -0.02), Vector3(0.035, 0, -0.012), Vector3(0.004, 0, 0.045)]:
		tool.add_vertex(p)
	var m: StandardMaterial3D = _glass.duplicate()
	m.albedo_color = Color(0.75, 0.85, 0.83, 0.5)
	tool.set_material(m)
	return tool.commit()
