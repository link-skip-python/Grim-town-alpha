class_name Flies
extends MultiMeshInstance3D
## A few flies around somebody who has been dead for a while.

const MOST := 8                   # swarms at the same time

static var _all: Array[Flies] = []
static var _look: ShaderMaterial

var who: Npc
var _life := 0
var _buzz: AudioStreamPlayer3D


static func on(person: Npc) -> void:
	_all = _all.filter(func(f: Variant) -> bool: return is_instance_valid(f))
	if _all.size() >= MOST or _all.any(func(f: Flies) -> bool: return f.who == person):
		return
	var out := Flies.new()
	out.who = person
	out._life = person._life
	_all.append(out)
	Gore.here.add_child(out)


func _ready() -> void:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = preload("res://gore/flies.gdshader")
	var body := SphereMesh.new()
	body.radius = 0.0030
	body.height = 0.0085
	body.radial_segments = 6
	body.rings = 3
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = body
	multimesh.instance_count = randi_range(6, 11)
	for i in multimesh.instance_count:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	multimesh.custom_aabb = AABB(Vector3(-1, -0.5, -1), Vector3(2, 1.6, 2))
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 14.0
	_buzz = AudioStreamPlayer3D.new()
	_buzz.stream = load("res://sounds/flies.wav")
	_buzz.volume_db = -15.0
	_buzz.unit_size = 1.3
	_buzz.max_distance = 9.0
	_buzz.pitch_scale = randf_range(0.9, 1.15)
	_buzz.finished.connect(_buzz.play)
	add_child(_buzz)
	_buzz.play(randf() * 4.0)


func _process(_delta: float) -> void:
	if not is_instance_valid(who) or who._life != _life or who.body.doll == null or who.alight:
		queue_free()
		return
	global_position = global_position.lerp(who.middle_of() + Vector3(0, 0.12, 0), 0.2) if global_position else who.middle_of()
