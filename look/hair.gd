class_name HairLook
extends Node3D
## Real strands of hair on the few people nearest to you (TressFX for Godot by Ismail Ivanov, MIT). The strands are made
## by tools/grow_hair.py from the hair that is painted on each head, so colour and hairstyle stay the same; further off
## you see the painted hair only. Without the add-on nothing happens.

const MOST := 4                     # people with strands at once
const NEAR := 6.0                   # m: there they are gone, they thin out from half way
const KEEP := 8                     # hairstyles kept ready: making one costs a moment

var game: Node
var on := {}                        # who -> Strands
var _idle: Array[Strands] = []
var _look_again := 0.0
var _shader: Shader


## One head of hair: the add-on's node, and the bone it sits on.
class Strands:
	var avatar := ""
	var hair: Node3D
	var mat: ShaderMaterial
	var bone: BoneAttachment3D
	var rest: Transform3D


static func here() -> bool:
	return ClassDB.class_exists(&"TressFXHair") and RenderingServer.get_rendering_device() != null


func _process(delta: float) -> void:
	_look_again -= delta
	if _look_again <= 0.0:
		_look_again = 0.2
		_choose()
	var wind := _wind()
	for who: Node in on.keys():
		var s: Strands = on[who]
		if not is_instance_valid(who) or not is_instance_valid(s.bone) or not fit(who.body):
			_rest(who)
			continue
		s.hair.global_transform = s.bone.get_global_transform_interpolated() * s.rest
		s.hair.set(&"wind_magnitude", wind)
		var red: float = who.body._blood
		s.mat.set_shader_parameter("base_color", Color.WHITE.lerp(Color(0.5, 0.06, 0.05), clampf(red * 0.8, 0.0, 0.8)))


## A head with its hair still on: not blown open, cut off or burned.
static func fit(body: Body) -> bool:
	return not body._head_open and not body.cut.has(0) and body._char < 0.1 and body.mesh.is_visible_in_tree()


## The nearest people you can see get the strands.
func _choose() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not Settings.hair or not here():
		for who: Node in on.keys():
			_rest(who)
		return
	var near := []
	for who: Npc in game.people:
		if who.pooled or not who.is_visible_in_tree() or not fit(who.body):
			continue
		var head := _head_of(who.body)
		var far := head.distance_to(cam.global_position)
		if far < NEAR * (1.15 if on.has(who) else 1.0) and cam.is_position_in_frustum(head):
			near.append([far * (0.8 if on.has(who) else 1.0), who])       # whoever has it keeps it a bit longer
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	near = near.slice(0, MOST).map(func(n: Array) -> Npc: return n[1])
	for who: Node in on.keys():
		if not is_instance_valid(who) or not who in near:
			_rest(who)
	for who: Npc in near:
		if not on.has(who) and _give(who):
			break                                 # one at a time


static func _head_of(body: Body) -> Vector3:
	var limp: Node3D = body.doll.get_node_or_null(^"head") if body.doll else null
	if limp:                                      # fallen: not where the skeleton thinks it is
		return limp.global_position
	return body.skeleton.get_global_transform_interpolated() * body.skeleton.get_bone_global_pose(body.skeleton.find_bone("head")).origin


## True when it had to be made.
func _give(who: Npc) -> bool:
	var avatar := who.body.avatar.get_slice("+", 0)
	var s: Strands = null
	for i in _idle.size():
		if _idle[i].avatar == avatar:
			s = _idle.pop_at(i)
			break
	var made := s == null
	if made:
		s = _make(avatar, who.body)
		if s == null:
			return false
	var skeleton := who.body.skeleton
	var head := skeleton.find_bone("head")
	s.bone = BoneAttachment3D.new()
	skeleton.add_child(s.bone)
	s.bone.bone_name = "head"
	s.rest = skeleton.get_bone_global_rest(head).affine_inverse()
	s.hair.global_transform = skeleton.get_global_transform_interpolated() * skeleton.get_bone_global_pose(head) * s.rest
	s.hair.visible = true
	s.hair.call(&"reset_positions")
	on[who] = s
	return made


func _make(avatar: String, body: Body) -> Strands:
	var file := "res://people/hair/%s.tfx" % avatar
	if not FileAccess.file_exists(file):
		return null                                # a hat, a scarf, or bald
	while _idle.size() + on.size() >= KEEP and not _idle.is_empty():
		(_idle.pop_front() as Strands).hair.queue_free()
	var s := Strands.new()
	s.avatar = avatar
	s.mat = ShaderMaterial.new()
	if _shader == null:
		var own: Shader = load("res://addons/tressfx/shaders/tressfx_strand.gdshader")
		_shader = Shader.new()                     # the sky does not shine on every hair, or black hair turns grey
		_shader.code = own.code.replace("ALBEDO = v_color;", "ALBEDO = v_color;\n\tSPECULAR = 0.08;\n\tROUGHNESS = 0.9;")
	s.mat.shader = _shader
	for m in body.mesh.mesh.get_surface_count():
		var from := body.mesh.mesh.surface_get_material(m) as BaseMaterial3D
		if from and from.resource_name.ends_with("_head"):
			s.mat.set_shader_parameter("base_albedo", from.albedo_texture)
	var looks := {"fiber_radius": 0.00035, "fiber_ratio": 0.3, "k_diffuse": 0.8, "k_spec1": 0.01, "spec_exp1": 40.0,
		"k_spec2": 0.15, "spec_exp2": 14.0, "root_shadow": 0.3, "color_variation": 0.3, "tip_fade": 0.3}
	for key: String in looks:
		s.mat.set_shader_parameter(key, looks[key])
	s.hair = ClassDB.instantiate(&"TressFXHair")
	var long := avatar.contains("Female")
	var moves := {"num_follow_hairs": 4, "follow_radius": 0.0022, "tip_separation": 0.6, "material": s.mat, "cast_hair_shadows": false,
		"lod_enabled": true, "lod_start_distance": NEAR * 0.4, "lod_end_distance": NEAR, "lod_percent": 0.25, "lod_width_multiplier": 2.5,
		"local_stiffness": 0.6 if long else 0.85, "global_stiffness": 0.5 if long else 0.75, "global_range": 0.75 if long else 0.95,
		"vsp_coeff": 0.7, "damping": 0.15, "gravity": 0.25 if long else 0.1, "length_iterations": 3, "wind_direction": Vector3(0.8, 0.05, 0.6)}
	for key: String in moves:
		s.hair.set(key, moves[key])
	s.hair.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF       # it already sits where the head is drawn
	s.hair.set(&"tfx_path", file)
	add_child(s.hair)
	return s


func _rest(who: Variant) -> void:
	var s: Strands = on[who]
	on.erase(who)
	if is_instance_valid(s.bone):
		s.bone.queue_free()
	s.hair.visible = false
	_idle.append(s)


## Gusts outdoors, more in the rain; nothing indoors.
func _wind() -> float:
	if game.player == null or game.player.weapon == null:
		return 0.0
	var out: float = 1.0 - game.player.weapon._ears.indoors()
	var t := Time.get_ticks_msec() / 1000.0
	var gust := 0.5 + 0.5 * sin(t * 0.7) * sin(t * 0.31 + 1.0)
	return out * gust * (0.6 + (3.0 * game.weather.amount if game.weather else 0.0))
