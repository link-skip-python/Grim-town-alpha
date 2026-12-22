class_name Body
extends Node
## The flesh of one person: finds exactly where a shot goes in and comes out, keeps the holes,
## shows what is inside, and lets limbs come off. Places are kept on the body at rest (see skin.gdshader).

const MAX_WOUNDS := 16
const GROUPS := {"pelvis": -1, "spine": -1, "chest": -1, "neck": 0, "head": 0,
	"upper_arm_L": 1, "forearm_L": 1, "hand_L": 1, "upper_arm_R": 2, "forearm_R": 2, "hand_R": 2,
	"thigh_L": 3, "shin_L": 3, "foot_L": 3, "thigh_R": 4, "shin_R": 4, "foot_R": 4}
## bone that breaks: [limb, the bone it leads to, how far along, the thickness of its stump bone]
const CUTS := {
	"neck": [0, "head", 0.55, 1.25],
	"upper_arm_L": [1, "forearm_L", 0.5, 0.95], "forearm_L": [1, "hand_L", 0.45, 0.75],
	"upper_arm_R": [2, "forearm_R", 0.5, 0.95], "forearm_R": [2, "hand_R", 0.45, 0.75],
	"thigh_L": [3, "shin_L", 0.48, 1.35], "shin_L": [3, "foot_L", 0.4, 1.1],
	"thigh_R": [4, "shin_R", 0.48, 1.35], "shin_R": [4, "foot_R", 0.4, 1.1],
}
## How much of a big hole in the head is also missing in each layer, and how bloody it is.
const BITES := {"flesh": 0.95, "skull": 0.80, "jaw": 0.66, "teeth": 0.55, "tongue": 0.5, "eyes": 0.7, "brain": 0.48}
const WET := {"flesh": 0.42, "skull": 0.33, "jaw": 0.33, "teeth": 0.24, "tongue": 0.36, "eyes": 0.28, "brain": 0.34}
const CUSTOM_FORMAT := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT \
	| Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT

static var _shapes := {}          # avatar name -> {surfaces, hit, rest}
static var _hair_shader: Shader
static var _inside := {}          # "insides_m" ... -> {part: Mesh}

var skeleton: Skeleton3D
var mesh: MeshInstance3D
var avatar: String
var bent: Array[Transform3D] = []       # where a modifier has put the bones this frame (in the skeleton)
var doll: Ragdoll                 # set while the body is limp
var cut := {}                     # limb -> bone that broke

var _wound_a := PackedVector4Array()
var _wound_b := PackedVector4Array()
var _flow := PackedVector4Array()       # down (at rest), seconds of bleeding
var _wound_bone: Array[int] = []
var _torn := PackedVector4Array()       # the cloth around it: torn in front, behind, burnt powder, how ragged
var _bruises := PackedVector4Array()    # where something blunt hit, and how wide
var _bruise_is := PackedVector4Array()  # seconds ago, how hard
var _close := 0.0                       # how close by the shot being handled was fired
var _since := 0.0
var _quickly := true
var _planes := PackedVector4Array()
var _blood := 0.0
var _soot := 0.0
var _char := 0.0
var _ember := 0.0
var _pours: Array[Pour] = []
var _shoes := 0.0
var _hands := 0.0                 # bloody from holding a wound
var _pale := 0.0
var _rot := 0.0
var _lives := 0
static var _rings := {}           # worked out once for everybody with the same body
static var _ends := {}
var _lies := Vector4.ZERO         # in a puddle: where, how much
var _extra: Array[Node] = []      # everything added to the body
var _organs: Array[ShaderMaterial] = []
var _head_inside: Node3D
var _head_open := false
var _torso_open := false
var waist := Vector4.ZERO         # torn in half: everything beyond this plane is gone, except the arms


func setup(body: Node3D, p_avatar: String) -> void:
	avatar = p_avatar
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	mesh = skeleton.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.layers = 2                 # blood on the ground does not stick to people
	_reset()
	_shape()
	_fresh()


func _reset() -> void:
	_wound_a.clear()
	_wound_b.clear()
	_flow.clear()
	_wound_bone.clear()
	_torn.clear()
	_bruises.clear()
	_bruise_is.clear()
	_planes.clear()
	for i in 5:
		_planes.append(Vector4(0, 0, 0, 1000))


## As good as new.
func heal() -> void:
	_lives += 1
	for node in _extra:
		if is_instance_valid(node):
			node.queue_free()
	_extra.clear()
	_pours.clear()
	_shoes = 0.0
	_hands = 0.0
	_pale = 0.0
	_rot = 0.0
	_lies = Vector4.ZERO
	_organs.clear()
	_head_inside = null
	_head_open = false
	_torso_open = false
	waist = Vector4.ZERO
	_blood = 0.0
	_soot = 0.0
	_char = 0.0
	_ember = 0.0
	cut.clear()
	_reset()
	_fresh()


static var _faces := {}           # people/faces.json: where the eyes and the mouth are
static var _heads := {}           # material of the avatar -> its moving version


const CLOTH := preload("res://look/cloth.gdshader")


## Has the skin that can show wounds and blood taken over?
func is_marked() -> bool:
	var m := mesh.get_surface_override_material(0) as ShaderMaterial
	return m != null and m.shader != CLOTH


## Nobody hurt: the clothes as they come, and a face that can move.
func _fresh() -> void:
	for s in mesh.mesh.get_surface_count():
		mesh.set_surface_override_material(s, null)
		var from := mesh.mesh.surface_get_material(s) as BaseMaterial3D
		if from == null or not (from.resource_name.ends_with("_head") or from.resource_name.ends_with("_opacity")) or not face_of():
			if from and from.resource_name.ends_with("_body") and not from.normal_enabled and from.albedo_texture:
				if not _heads.has(from):
					var cloth := ShaderMaterial.new()
					cloth.shader = CLOTH
					cloth.set_shader_parameter("albedo", from.albedo_texture)
					cloth.set_shader_parameter("tint", Vector3(from.albedo_color.r, from.albedo_color.g, from.albedo_color.b))
					cloth.set_shader_parameter("painted", from.vertex_color_use_as_albedo)
					_heads[from] = cloth
				mesh.set_surface_override_material(s, _heads[from])
			continue
		if not _heads.has(from):
			var m := ShaderMaterial.new()
			m.shader = load("res://gore/face.gdshader")
			if from.resource_name.ends_with("_opacity"):
				if _lash_shader == null:
					_lash_shader = Shader.new()
					_lash_shader.code = m.shader.code.replace("render_mode sss_mode_skin;", "#define CUTOUT")
				m.shader = _lash_shader
			m.set_shader_parameter("albedo", from.albedo_texture)
			_put_face(m, from)
			_heads[from] = m
		mesh.set_surface_override_material(s, _heads[from])


static var _lash_shader: Shader


## Where the eyes and the mouth are on this head, if it can move.
func face_of() -> Dictionary:
	if _faces.is_empty():
		_faces = JSON.parse_string(FileAccess.get_file_as_string("res://people/faces.json"))
	return _faces.get(avatar.get_slice("+", 0), {})


func _put_face(m: ShaderMaterial, from: Material) -> void:
	var at := face_of()
	if at and (from.resource_name.ends_with("_head") or from.resource_name.ends_with("_opacity")):
		m.set_shader_parameter("face", true)
		m.set_shader_parameter("eye_at", Vector3(at.eye[0], at.eye[1], at.eye[2]))
		m.set_shader_parameter("mouth_at", Vector3(at.mouth[0], at.mouth[1], at.mouth[2]))


# -- the shape of the body --------------------------------------------------------------------------

func _shape() -> Dictionary:
	if not _shapes.has(avatar):
		var surfaces := []
		var hit: Array[PackedVector3Array] = []
		hit.resize(skeleton.get_bone_count())
		var bone_of := PackedInt32Array()
		for i in mesh.skin.get_bind_count():
			var bone := mesh.skin.get_bind_bone(i)
			bone_of.append(bone if bone >= 0 else skeleton.find_bone(mesh.skin.get_bind_name(i)))
		for s in mesh.mesh.get_surface_count():
			var a := mesh.mesh.surface_get_arrays(s)
			var slots: PackedInt32Array = a[Mesh.ARRAY_BONES]       # the skin numbers bones its own way
			for i in slots.size():
				slots[i] = bone_of[slots[i]]
			a[Mesh.ARRAY_BONES] = slots
			var material := mesh.mesh.surface_get_material(s) as BaseMaterial3D
			var hair := material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			surfaces.append({"arrays": a, "hair": hair, "material": material})
			if hair:
				continue
			var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			for i in range(0, index.size(), 3):
				var v := index[i] * 4
				var best := v
				for k in range(v + 1, v + 4):
					if weights[k] > weights[best]:
						best = k
				var list := hit[bones[best]]
				list.append(verts[index[i]])
				list.append(verts[index[i + 1]])
				list.append(verts[index[i + 2]])
				hit[bones[best]] = list
		var meshes: Array[TriangleMesh] = []
		for faces in hit:
			var t := TriangleMesh.new()
			if not faces.is_empty():
				t.create_from_faces(faces)
			meshes.append(null if faces.is_empty() else t)
		_shapes[avatar] = {"surfaces": surfaces, "hit": meshes}
	return _shapes[avatar]


func rest_of(bone: String) -> Vector3:
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin


## Where every bone is in the world right now.
func pose() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var place := skeleton.get_global_transform_interpolated()      # where they are drawn, not where physics has got to
	for b in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(b)
		var part: PhysicalBone3D = doll.get_node_or_null(NodePath(skeleton.get_bone_name(b))) if doll else null
		if part:
			out.append((part.global_transform * part.body_offset.affine_inverse()).orthonormalized())
			if parent >= 0:         # the physics joints give a little; bones do not
				out[b].origin = out[parent] * skeleton.get_bone_rest(b).origin
		elif doll and parent >= 0:
			out.append(out[parent] * skeleton.get_bone_rest(b))
		else:
			out.append(place * (bent[b] if bent else skeleton.get_bone_global_pose(b)))
	return out


## Called at the end of a modifier: shots have to find the bones where they are seen.
func keep_pose() -> void:
	bent.resize(skeleton.get_bone_count())
	for b in bent.size():
		bent[b] = skeleton.get_bone_global_pose(b)


## Every part of the body the ray goes through, nearest first. Each is a dictionary:
## distance, group (limb or -1 for the torso), bone_in, bone_out, a, b (at rest), from, to (in the world)
func trace(from: Vector3, dir: Vector3, reach: float) -> Array:
	var found := {}
	var now := pose()
	var shape := _shape()
	for b in skeleton.get_bone_count():
		var tri: TriangleMesh = shape.hit[b]
		if tri == null:
			continue
		var to_rest := skeleton.get_bone_global_rest(b) * now[b].affine_inverse()
		var start := to_rest * from
		var d := to_rest.basis * dir
		var gone := 0.0
		for i in 12:
			var hit := tri.intersect_ray(start + d * gone, d)
			if hit.is_empty():
				break
			var at: Vector3 = hit.position
			gone = (at - start).dot(d)
			if gone > reach:
				break
			if not _is_gone(at, b):
				var group: int = GROUPS[skeleton.get_bone_name(b)]
				var g: Dictionary = found.get_or_add(group, {"group": group, "distance": INF, "last": -INF})
				if gone < g.distance:
					g.merge({"distance": gone, "bone_in": b, "a": at, "na": (hit.normal as Vector3), "from": from + dir * gone}, true)
				if gone > g.last:
					g.merge({"last": gone, "bone_out": b, "b": at, "nb": (hit.normal as Vector3), "to": from + dir * gone}, true)
			gone += 0.0005
	var out := found.values()
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.distance < y.distance)
	return out


func _is_gone(at: Vector3, b: int) -> bool:
	var limb: int = GROUPS[skeleton.get_bone_name(b)]
	if waist != Vector4.ZERO and limb not in [0, 1, 2] and _beyond(at, waist):
		return true
	return limb >= 0 and _beyond(at, _planes[limb])


static func _beyond(at: Vector3, plane: Vector4) -> bool:
	return Vector3(plane.x, plane.y, plane.z).dot(at) > plane.w


## Where a place on the body at rest is now.
func place_of(bone: int, at: Vector3) -> Vector3:
	return pose()[bone] * skeleton.get_bone_global_rest(bone).affine_inverse() * at


# -- wounds -------------------------------------------------------------------------------------------

## A shot through the body, as found by trace().
func pierce(hit: Dictionary, size_in: float, size_out: float) -> void:
	if not Settings.wounds:
		splash(0.12)
		return
	var torso: bool = hit.group == -1
	_close = smoothstep(0.9, 0.15, float(hit.get("distance", 9.0))) if not hit.has("melee") else 0.0
	var head: bool = hit.group == 0 and size_out > 0.02
	if head:
		var face: Vector3 = hit.a - rest_of("head")
		if size_in > 0.011 and face.y < 0.065 and face.z > 0.0:           # through the jaw: that breaks open in front as well
			size_in = 0.036
	if hit.bone_in == hit.bone_out or torso or hit.group == 0:
		_add_wound(hit.a, size_in, hit.b, size_out, hit.bone_in)
		if hit.a.distance_to(hit.b) > 0.02:
			_tunnel(hit, size_in, size_out, head)
	else:                           # in and out on either side of a bent joint
		_add_wound(hit.a, size_in, hit.a, size_in, hit.bone_in)
		_add_wound(hit.b, size_out, hit.b, size_out, hit.bone_out)
	_close = 0.0
	if head:
		_show_head()
	var through: Vector3 = (hit.b - hit.a).normalized()
	if through == Vector3.ZERO:
		through = Vector3.BACK
	var bad := 2.0 if size_out > 0.03 else 1.0
	_pour(hit.bone_in, hit.a, -through, 0.7, 5.0 * bad, randf_range(0.7, 1.6))
	_pour(hit.bone_out, hit.b, through, bad, 6.0 * bad, randf_range(0.3, 0.9))
	_update()


## A cut along `line` (in the world) where something sharp went in: half as long, half as wide and as deep as this.
func gash(hit: Dictionary, half: float, wide: float, deep: float, strength := 1.0, rip := 0.003, ragged := 0.3) -> void:
	if not Settings.wounds:
		splash(0.10)
		return
	var b: int = hit.bone_in
	var rest := skeleton.get_bone_global_rest(b).basis * pose()[b].basis.inverse()
	var inward: Vector3 = (hit.b - hit.a).normalized() if hit.a.distance_to(hit.b) > 0.005 else Vector3.ZERO
	var normal: Vector3 = (hit.get("na", -inward) as Vector3).normalized()
	if normal == Vector3.ZERO:
		normal = Vector3.BACK
	if inward != Vector3.ZERO and normal.dot(inward) > 0.0:
		normal = -normal
	var line: Vector3 = rest * (hit.line as Vector3)
	line = (line - normal * line.dot(normal)).normalized()
	if line == Vector3.ZERO:
		line = normal.cross(Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.UP).normalized()
	var skin: TriangleMesh = _shape().hit[b]
	var ends: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		var long := half
		var at: Vector3 = hit.a
		for i in 6:                              # not past the edge of an arm
			var on := skin.intersect_ray(hit.a + line * long * side + normal * 0.04, -normal)
			if on and absf(((on.position as Vector3) - (hit.a as Vector3)).dot(normal)) < maxf(wide * 1.4, 0.006):
				at = on.position
				break
			long *= 0.7
		ends.append(at)
	_add_wound(ends[0], wide, ends[1], wide, b, Vector4(rip, rip, 0.0, -ragged))
	var life := _lives
	Gore.here.soon(func() -> void:
		if life == _lives:
			_trench(b, ends[0], ends[1], normal, wide, deep))
	_pour(b, hit.a, normal, strength, 5.0 + 3.0 * strength, randf_range(0.2, 0.8))
	_update()


## What you see inside such a cut.
func _trench(b: int, from: Vector3, to: Vector3, normal: Vector3, wide: float, deep: float) -> void:
	var bone := skeleton.get_bone_name(b)
	var along := (to - from).normalized()
	if along == Vector3.ZERO:
		along = normal.cross(Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.UP).normalized()
	var across := along.cross(normal).normalized()
	var skin: TriangleMesh = _shape().hit[b]
	from -= along * wide * 1.3
	to += along * wide * 1.3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const LONG := 13
	const ROUND := 11
	for i in LONG:
		var t := i / (LONG - 1.0) * 2.0 - 1.0
		var open := sqrt(maxf(0.0, 1.0 - t * t))
		var base := from.lerp(to, (t + 1.0) / 2.0)
		for k in ROUND:
			var u := k / (ROUND - 1.0) * 2.0 - 1.0
			var rough := 1.0 + (Flesh.noise(base + across * u * 0.01, 260.0) - 0.5) * 0.35
			var at := base + across * u * (wide * 1.45 * maxf(open, 0.12)) * rough
			var on := skin.intersect_ray(at + normal * 0.04, -normal)
			if on and absf(((on.position as Vector3) - at).dot(normal)) < 0.03:
				at = on.position
			var d := deep * open * pow(1.0 - absf(u), 0.6) * rough
			var lips := 0.0007 * smoothstep(0.6, 0.9, absf(u)) * open
			at += normal * (lips - d)
			var color := Flesh.at(self, at, maxf(d, 0.0006), bone).lerp(Color(0.34, 0.03, 0.025, 1.0), 0.25 + 0.5 * smoothstep(0.001, 0.014, d))
			color *= 1.0 - 0.7 * smoothstep(0.004, 0.030, d)
			st.set_color(Color(color.r, color.g, color.b, 1.0))
			st.add_vertex(at)
	for i in LONG - 1:
		for k in ROUND - 1:
			var v := i * ROUND + k
			for n: int in [v, v + 1, v + ROUND, v + 1, v + ROUND + 1, v + ROUND]:
				st.add_index(n)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var wet := Gore.wet(0.85)
	wet.set_shader_parameter("both", true)
	m.material_override = wet
	m.layers = 2
	_attach(bone).add_child(m)


## `torn`: how far the clothes come apart there. Left out, it follows from the size of the holes.
func _add_wound(a: Vector3, ra: float, b: Vector3, rb: float, bone: int, torn := Vector4.ZERO) -> void:
	if _wound_a.size() >= MAX_WOUNDS:     # forget the oldest small one
		for i in _wound_a.size():
			if maxf(_wound_a[i].w, _wound_b[i].w) < 0.03:
				_wound_a.remove_at(i)
				_wound_b.remove_at(i)
				_flow.remove_at(i)
				_wound_bone.remove_at(i)
				_torn.remove_at(i)
				break
		if _wound_a.size() >= MAX_WOUNDS:
			return
	_wound_a.append(Vector4(a.x, a.y, a.z, ra))
	_wound_b.append(Vector4(b.x, b.y, b.z, rb))
	_flow.append(Vector4(0, -1, 0, 0))
	_wound_bone.append(bone)
	if torn == Vector4.ZERO and ra > 0.0:
		torn = Vector4(0.002 + ra * 0.45 + 0.012 * _close, 0.002 + rb * 0.65, _close, clampf(rb * 40.0 + _close, 0.35, 1.0))
	_torn.append(torn)
	_quickly = true


## Something blunt: no hole, but the skin goes red, swells and turns blue.
func bruise(hit: Dictionary, wide: float, hard: float) -> void:
	if not Settings.wounds:
		return
	var at: Vector3 = hit.a
	for i in _bruises.size():                 # the same place again
		var b := _bruises[i]
		if Vector3(b.x, b.y, b.z).distance_to(at) < b.w * 0.5:
			_bruises[i].w = minf(b.w * 1.12, 0.10)
			_bruise_is[i].y = minf(_bruise_is[i].y + hard * 0.4, 1.0)
			_update()
			return
	if _bruises.size() >= 8:
		_bruises.remove_at(0)
		_bruise_is.remove_at(0)
	_bruises.append(Vector4(at.x, at.y, at.z, wide))
	_bruise_is.append(Vector4(0.0, hard, 0.0, 0.0))
	_quickly = true
	_update()


## Blood runs out at a place on the body at rest, towards `out`.
func _pour(bone: int, at: Vector3, out: Vector3, strength: float, seconds: float, soaks := 0.0) -> void:
	if not Settings.blood:
		return
	if out.length_squared() < 0.0001:         # it only grazed: in and out at the same place
		out = Vector3.BACK
	var pour := Pour.new()
	var near := _skin_bones(at, bone)
	var first := _attach(skeleton.get_bone_name(near[0]))
	first.add_child(pour)
	pour.position = at
	pour.basis = Basis.looking_at(out, Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT)
	if near[2] > 0.05:              # the skin there bends along with two bones
		pour.also(_attach(skeleton.get_bone_name(near[1])), near[2])
	pour.body = self
	pour.bone = bone
	# the neck, thighs and upper arms have an artery; the head a little, and the belly only leaks
	var name_ := skeleton.get_bone_name(bone)
	pour.heart = 1.0 if name_ == "neck" or name_.begins_with("thigh") or name_.begins_with("upper_arm") else 0.4 if name_ == "head" else 0.12
	if name_ in ["pelvis", "spine", "chest"]:          # first the shirt fills up
		pour.soaks = soaks
	pour.start(strength, seconds + pour.soaks)
	_pours.append(pour)


## [bone, second bone, weight of the second] that carry the skin at a place on the body at rest.
func _skin_bones(at: Vector3, bone: int) -> Array:
	var best := INF
	var out := [bone, bone, 0.0]
	for surface: Dictionary in _shape().surfaces:
		if surface.hair:
			continue
		var verts: PackedVector3Array = surface.arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = surface.arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = surface.arrays[Mesh.ARRAY_WEIGHTS]
		for v in range(0, verts.size(), 2):
			var far := verts[v].distance_squared_to(at)
			if far < best:
				best = far
				var order := [0, 1, 2, 3]
				order.sort_custom(func(x: int, y: int) -> bool: return weights[v * 4 + x] > weights[v * 4 + y])
				var a := weights[v * 4 + order[0]]
				var b := weights[v * 4 + order[1]]
				out = [bones[v * 4 + order[0]], bones[v * 4 + order[1]], b / maxf(a + b, 0.001)]
	return out if best < 0.0025 else [bone, bone, 0.0]          # inside the body: no skin near


## Is a place on the body at rest still there?
func still_there(at: Vector3, bone: int, own: float) -> bool:
	if _is_gone(at, bone):
		return false
	for i in _wound_a.size():        # somewhere in a much bigger hole
		if _wound_a[i].w > 0.05 and own < 1.8 and Vector3(_wound_a[i].x, _wound_a[i].y, _wound_a[i].z).distance_to(at) < _wound_a[i].w * 0.95:
			return false
	return true


## Where a limb breaks, in the world.
func cut_at(bone: String, now: Array[Transform3D]) -> Vector3:
	var base := rest_of(bone)
	var b := skeleton.find_bone(bone)
	return now[b] * (skeleton.get_bone_global_rest(b).affine_inverse() * (base + (rest_of(CUTS[bone][1]) - base) * float(CUTS[bone][2])))


## Fresh wounds keep bleeding: stains spread, and blood runs down whichever way is down now.
func _process(delta: float) -> void:
	_since += delta
	if _since < (0.05 if _quickly else 0.5):
		return
	delta = _since
	_since = 0.0
	var fresh := false
	var quick := false
	for f in _flow:
		fresh = fresh or f.w < 110.0
		quick = quick or f.w < 16.0
	for b in _bruise_is:
		fresh = fresh or b.x < 70.0
		quick = quick or b.x < 2.0
	_quickly = quick
	if not fresh or not is_marked():
		return
	var now := pose()
	for i in _flow.size():
		var f := _flow[i]
		var want := now[_wound_bone[i]].basis.inverse() * Vector3.DOWN
		var down := Vector3(f.x, f.y, f.z).lerp(want, 1.0 - exp(-1.5 * delta)) if f.w > 0.0 else want
		down = down.normalized() if down.length() > 0.01 else want
		_flow[i] = Vector4(down.x, down.y, down.z, f.w + delta)
	for i in _bruise_is.size():
		_bruise_is[i].x += delta
	var copy := _flow.duplicate()
	var sore := _bruise_is.duplicate()
	for s in mesh.mesh.get_surface_count():
		var m: ShaderMaterial = mesh.get_surface_override_material(s)
		if copy:
			m.set_shader_parameter("flow", copy)
		if sore:
			m.set_shader_parameter("bruise_is", sore)


func splash(amount: float) -> void:
	_blood = minf(_blood + amount, 0.6)
	_update()


## Dead, and walking about: grey-green and filthy (zombies.gd).
func rot(amount: float) -> void:
	_rot = amount
	if not is_marked():
		_update()
	for s in mesh.mesh.get_surface_count():
		_set_rot(mesh.get_surface_override_material(s))


func _set_rot(m: ShaderMaterial) -> void:
	m.set_shader_parameter("rot", _rot)
	var at := face_of()
	if at:
		m.set_shader_parameter("rot_eye", Vector3(at.eye[0], at.eye[1], at.eye[2]) if _rot > 0.0 else Vector3.ZERO)
		m.set_shader_parameter("rot_mouth", Vector3(at.mouth[0], at.mouth[1], at.mouth[2]) if _rot > 0.0 else Vector3.ZERO)


## The colour goes out of the skin.
func pale(amount: float) -> void:
	if absf(amount - _pale) < 0.02:
		return
	_pale = amount
	if not is_marked():
		_update()
	for s in mesh.mesh.get_surface_count():
		mesh.get_surface_override_material(s).set_shader_parameter("pale", _pale)


## Their own hands on the wound.
func red_hands(amount: float) -> void:
	_hands = minf(_hands + amount, 0.74)
	_update()


## Clothes that lie in blood soak it up.
func lie_in(at: Vector3, amount: float) -> void:
	_lies = Vector4(at.x, at.y, at.z, maxf(_lies.w, amount))
	_update()


## Out of the nose ("nose") or the mouth ("mouth"): it runs over the skin.
func leak(where: String) -> void:
	if cut.has(0) or not Settings.blood:
		return
	var head := rest_of("head")
	var bone := skeleton.find_bone("head")
	for side: float in ([-1.0, 1.0] if where == "nose" else [0.7]):
		var from := head + (Vector3(side * 0.007, 0.047, 0.2) if where == "nose" else Vector3(side * 0.022, 0.018, 0.2))
		var tri: TriangleMesh = _shape().hit[bone]
		var hit := tri.intersect_ray(from, Vector3.FORWARD)
		if hit:
			_add_wound(hit.position, -0.003 if where == "nose" else -0.005, hit.position, -0.003, bone)
	_update()


## They stepped in blood.
func red_shoes(amount: float) -> void:
	_shoes = minf(_shoes + amount, 1.0)
	_update()


func burn(amount: float) -> void:
	_soot = minf(_soot + amount, 0.9)
	_update()


## On fire: a little blacker each time. The embers die when it is out.
func char_skin(amount: float, ember := 1.0) -> void:
	_char = minf(_char + amount, 1.0) if Settings.wounds else 0.0
	_ember = ember
	if not is_marked():
		_update()
		return
	for s in mesh.mesh.get_surface_count():
		var m: ShaderMaterial = mesh.get_surface_override_material(s)
		m.set_shader_parameter("charred", _char)
		m.set_shader_parameter("ember", _ember)


## Buckshot: many small holes that do not come out on the other side.
func pepper(at: PackedVector3Array, bones: PackedInt32Array) -> void:
	if not Settings.wounds:
		return
	for i in at.size():
		var size := randf_range(0.006, 0.010)
		_add_wound(at[i], size, at[i], size, bones[i])
	_update()


## The wet walls of a bullet hole: a torn lip around it, then every layer it went through (see Flesh).
## Each end hangs on the bone there, and they meet inside.
func _tunnel(hit: Dictionary, size_in: float, size_out: float, head := false) -> void:
	var a: Vector3 = hit.a
	var b: Vector3 = hit.b
	var middle := a.lerp(b, 0.5)
	var brain := head and size_out > 0.02
	var life := _lives
	for work: Callable in [_hole.bind(hit.bone_in, a, middle, hit.get("na", a - b), size_in, lerpf(size_in, size_out, 0.5), brain, false),
			_hole.bind(hit.bone_out, b, middle, hit.get("nb", b - a), size_out, lerpf(size_in, size_out, 0.5), brain, true)]:
		Gore.here.soon(func() -> void:
			if life == _lives and still_there(a, hit.bone_in, 1.0) and still_there(b, hit.bone_out, 1.0):
				work.call())


func _hole(bone_: int, a: Vector3, end: Vector3, normal: Vector3, size: float, size_end: float, brain: bool, exit: bool) -> void:
	var bone := skeleton.get_bone_name(bone_)
	var along := (end - a).normalized()
	if normal.dot(along) > 0.0:
		normal = -normal
	normal = normal.normalized()
	var slant := minf(normal.dot(along), -0.35)
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(along)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 36
	var deep := a.distance_to(end)
	# [how deep, how wide]: the skin curls up around the hole, out of a wound that it leaves
	var curl := 0.0016 if exit else 0.0005
	var skin: TriangleMesh = _shape().hit[bone_]
	var rows := [[0.0003, 1.34], [-curl, 1.16], [-curl * 0.8, 1.05], [0.0006, 0.98], [0.0018, 0.95]]
	var fat := Flesh.fat_depth(bone)
	for share: float in [0.35, 0.7, 1.0]:
		rows.append([0.0016 + fat * share, 1.02 - 0.10 * share])
	var d := fat + 0.004
	while d < deep:
		rows.append([d, lerpf(0.80, 0.62 if not brain else 1.0, minf(d / 0.02, 1.0))])
		d += 0.0025 if d < 0.016 else 0.006
	rows.append([deep, 0.62 if not brain else 1.0])
	var kinds: Array[String] = []
	var flaps := randf() * TAU
	for row: Array in rows:
		var depth: float = row[0]
		var t := clampf(depth / maxf(deep, 0.001), 0.0, 1.0)
		var kind := _matter(a + along * depth) if brain and depth > 0.004 else "meat"
		kinds.append(kind)
		var wide: float = lerpf(size, size_end, t) * row[1]
		if kind == "brain" and wide > 0.03:
			wide *= BITES.brain
		for k in SIDES:
			var angle := TAU * k / SIDES
			var out := side * cos(angle) + up * sin(angle)
			var tear := (Flesh.noise(Vector3(cos(angle), sin(angle), 0) * 1.5 + a * 40.0, 1.0) - 0.5) * 0.8 + (Flesh.noise(Vector3(cos(angle), sin(angle), 0) * 4.5 + a * 70.0, 1.0) - 0.5) * 0.45        # torn the same all the way
			var radius := wide * (1.0 + tear * (0.5 if exit else 0.28)) + (Flesh.noise(a + along * depth + out * wide, 330.0) - 0.5) * minf(0.006, wide * 0.35) * smoothstep(0.0, 0.004, depth)
			if depth < 0.0 and row[1] < 1.3:          # a few flaps stand up higher
				depth = row[0] * (1.0 + 1.1 * maxf(0.0, sin(angle * 3.0 + flaps)))
			# near the skin the rings lie along the skin, deeper inside across the hole
			var lean := out - along * (out.dot(normal) / slant) * (1.0 - smoothstep(0.004, 0.02, depth))
			var at := a + lean * radius + along * depth
			if depth < 0.001:                           # the rim lies on the skin, whichever way that bends
				var on := skin.intersect_ray(a + lean * radius - along * 0.03, along)
				if on and (on.position as Vector3).distance_to(a) < radius * 3.0 + 0.01:
					at = on.position + along * depth
				else:
					at = a + lean * radius * 0.6 + along * 0.004
			var color := Flesh.at(self, at, maxf(depth, 0.0) if depth > 0.0004 else 0.0, bone)
			if depth <= 0.0:
				color = Color(0.50, 0.20, 0.17, 0.55).lerp(Color(0.30, 0.06, 0.05, 0.9), Flesh.noise(at, 500.0))       # scraped and bruised
			if not brain:                               # it fills with blood, and no light gets far down
				color = color.lerp(Color(0.34, 0.03, 0.025, 1.0), 0.30 + 0.55 * smoothstep(0.001, 0.016, depth))
				color = Color(color.r, color.g, color.b, 1.0) * (1.0 - 0.8 * smoothstep(0.003, 0.028, depth))
				color.a = 1.0
			if kind == "brain":
				color = Color(0.80, 0.50, 0.45).lerp(Color(0.50, 0.12, 0.11), randf() * 0.8)
			st.set_color(color)
			st.add_vertex(at)
	for r in rows.size() - 1:
		if kinds[r] != kinds[r + 1] or kinds[r] in ["bone", "mouth"]:     # there the skull, the teeth and the tongue show
			continue
		for k in SIDES:
			var i := r * SIDES + k
			var j := r * SIDES + (k + 1) % SIDES
			for v: int in [i, j, i + SIDES, j, j + SIDES, i + SIDES]:
				st.add_index(v)
	st.generate_normals()
	var tube := MeshInstance3D.new()
	tube.mesh = st.commit()
	var wet := Gore.wet(0.5 if brain else 0.9)
	wet.set_shader_parameter("both", true)
	if brain:
		wet.set_shader_parameter("shine", 0.15)
	tube.material_override = wet
	_attach(bone).add_child(tube)
	tube.layers = 2


## The same for a side of the head that is gone: what is left of the brain is solid.
func _crater(bone: String, at: Vector3, size: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 48
	ball.rings = 24
	var a := ball.get_mesh_arrays()
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var place := PackedVector3Array()
	var keep: Array[bool] = []
	for v in verts:
		var rough := 1.0 + 0.10 * sin(v.x * 9.0 + at.z * 70.0) * sin(v.y * 11.0 + 1.0) * sin(v.z * 10.0 + at.x * 90.0) + randf_range(-0.015, 0.015)
		place.append(at + v * size * rough * BITES.brain * 1.04)
		keep.append(_matter(place[-1]) == "brain")
	for i in range(0, index.size(), 3):
		if keep[index[i]] and keep[index[i + 1]] and keep[index[i + 2]]:
			for k in 3:
				var v := index[i + k]
				st.set_color(Color(0.80, 0.50, 0.45).lerp(Color(0.50, 0.12, 0.11), randf() * 0.7))
				st.set_normal(-verts[v])
				st.add_vertex(place[v])
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var wet := Gore.wet(0.42)
	wet.set_shader_parameter("shine", 0.12)
	m.material_override = wet
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_attach(bone).add_child(m)


func _is_woman() -> bool:
	return rest_of("chest").y < 1.305


func through_brain(hit: Dictionary) -> bool:
	for i in 9:
		if _matter((hit.a as Vector3).lerp(hit.b, i / 8.0)) == "brain":
			return true
	return false


## What a place in the head is made of; sizes as in tools/make_head.py.
func _matter(at: Vector3) -> String:
	var p := at - rest_of("head")
	if _is_woman():
		p = (p - Vector3(0, -0.004, -0.003)) / 0.965
	var skull := p - Vector3(0, 0.128, 0.008)
	if (skull / Vector3(0.0655, 0.0655, 0.0855)).length() < 1.0:
		return "brain"
	if (skull / Vector3(0.076, 0.076, 0.096)).length() < 1.0:
		return "bone"
	if ((p - Vector3(0, 0.024, 0.066)) / Vector3(0.036, 0.028, 0.056)).length() < 1.0:
		return "mouth"
	return "meat"


## A node that moves with a bone, in which things are placed as on the body at rest.
func _attach(bone: String) -> Node3D:
	var holder := BoneAttachment3D.new()
	skeleton.add_child(holder)
	holder.bone_name = bone
	_extra.append(holder)
	var rest := Node3D.new()
	rest.transform = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse()
	holder.add_child(rest)
	return rest


func _update() -> void:
	for i in range(_pours.size() - 1, -1, -1):       # streams that are over, or whose place has gone
		if not is_instance_valid(_pours[i]) or _pours[i].check():
			_pours.remove_at(i)
	if not is_marked():
		for s: int in _shape().surfaces.size():
			var surface: Dictionary = _shape().surfaces[s]
			mesh.set_surface_override_material(s, _skin(surface))
	for s in mesh.mesh.get_surface_count():
		_set_wounds(mesh.get_surface_override_material(s))
	for m in _organs:
		_set_wounds(m)


func _skin(surface: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://gore/skin.gdshader")
	if surface.hair:
		if _hair_shader == null:
			_hair_shader = Shader.new()
			_hair_shader.code = m.shader.code.replace("cull_disabled", "cull_back")
		m.shader = _hair_shader
	m.set_shader_parameter("cutout", surface.hair)
	_put_face(m, surface.material)
	m.set_shader_parameter("skin", 0.28 if surface.material.resource_name.ends_with("_head") else 0.0)
	m.set_shader_parameter("albedo", surface.material.albedo_texture)
	var tint: Color = surface.material.albedo_color
	m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	var hand := _hand_on(surface)
	m.set_shader_parameter("under", hand[0])
	m.set_shader_parameter("under_tint", hand[1])
	return m


## Where on the texture the skin of a hand is, so that torn clothes show the right colour underneath.
func _hand_on(surface: Dictionary) -> Array:
	if surface.has("hand"):
		return surface.hand
	surface.hand = [Vector4.ZERO, Vector3.ONE]
	if surface.hair:
		return surface.hand
	var bone := skeleton.find_bone("hand_L")
	var want := rest_of("hand_L") + (rest_of("hand_L") - rest_of("forearm_L")).normalized() * 0.05
	var bones: PackedInt32Array = surface.arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = surface.arrays[Mesh.ARRAY_WEIGHTS]
	var verts: PackedVector3Array = surface.arrays[Mesh.ARRAY_VERTEX]
	var best := 0.06
	for v in verts.size():
		if bones[v * 4] == bone and weights[v * 4] > 0.6 and verts[v].distance_to(want) < best:
			best = verts[v].distance_to(want)
			var uv: Vector2 = surface.arrays[Mesh.ARRAY_TEX_UV][v]
			var tone: Color = surface.arrays[Mesh.ARRAY_COLOR][v] if surface.arrays[Mesh.ARRAY_COLOR] else Color.WHITE
			surface.hand = [Vector4(uv.x, uv.y, 1.0, 0.0), Vector3(tone.r, tone.g, tone.b)]
	return surface.hand


func _set_wounds(m: ShaderMaterial) -> void:
	m.set_shader_parameter("wound_count", _wound_a.size())
	if not _wound_a.is_empty():
		m.set_shader_parameter("wound_a", _wound_a.duplicate())
		m.set_shader_parameter("wound_b", _wound_b.duplicate())
	m.set_shader_parameter("waist", waist)
	_set_rot(m)
	m.set_shader_parameter("cuts", _planes.duplicate())     # arrays are shared, and these change
	if not m in _organs:
		if not _flow.is_empty():
			m.set_shader_parameter("flow", _flow.duplicate())
			m.set_shader_parameter("torn", _torn.duplicate())
		m.set_shader_parameter("bruise_count", _bruises.size())
		if not _bruises.is_empty():
			m.set_shader_parameter("bruises", _bruises.duplicate())
			m.set_shader_parameter("bruise_is", _bruise_is.duplicate())
		if _head_open:                     # the avatar's own mouth gives way to the real one
			var woman := _is_woman()
			var mouth := rest_of("head") + (Vector3(0, 0.0185, 0.0455) if woman else Vector3(0, 0.0235, 0.050))
			m.set_shader_parameter("mouth", Vector4(mouth.x, mouth.y, mouth.z, 0.965 if woman else 1.0))
		m.set_shader_parameter("blood", _blood)
		m.set_shader_parameter("soot", _soot)
		m.set_shader_parameter("charred", _char)
		m.set_shader_parameter("ember", _ember)
		m.set_shader_parameter("show_blood", Settings.blood)
		m.set_shader_parameter("shoes", _shoes)
		m.set_shader_parameter("lies", _lies)
		for side: String in ["L", "R"]:
			var palm := rest_of("hand_" + side)
			palm += (palm - rest_of("forearm_" + side)).normalized() * 0.07
			m.set_shader_parameter("palm_" + side.to_lower(), Vector4(palm.x, palm.y, palm.z, _hands))


# -- insides --------------------------------------------------------------------------------------------

static func parts(file: String) -> Dictionary:
	if not _inside.has(file):
		var out := {}
		var scene: Node = load("res://gore/%s.glb" % file).instantiate()
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			out[String(m.name)] = m.mesh
		scene.free()
		_inside[file] = out
	return _inside[file]


func _organ(holder: Node3D, part: String, bite: float, blood: float, file := "insides") -> void:
	var m := MeshInstance3D.new()
	var model := file + ("_f" if _is_woman() else "_m")
	m.mesh = parts(model)[part] if file == "head" else _fitted(model, part)
	var wet := Gore.wet(blood)
	wet.set_shader_parameter("bite", bite)
	m.material_override = wet
	m.layers = 2
	_organs.append(wet)
	holder.add_child(m)


## Work out the inside of the body in quiet moments, so that it is there when it is needed.
func get_ready() -> void:
	var model := "insides" + ("_f" if _is_woman() else "_m")
	for part: String in ["ribs", "spine_top", "lungs", "heart", "spine_low", "belly", "pelvis"]:
		Gore.here.idle(_fitted.bind(model, part))


## Organs and ribs, made to fit inside this body: nothing comes closer to the skin than it should.
func _fitted(model: String, part: String) -> Mesh:
	var key := avatar + part
	if _inside.has(key):
		return _inside[key]
	const TURNS := 32
	const RINGS := 24
	if not _inside.has(avatar):
		var far := PackedFloat32Array()           # from the middle to the skin, all around and from 0.80 to 1.60 m
		var torso: Array = ["pelvis", "spine", "chest", "neck", "upper_arm_L", "upper_arm_R"].map(func(b: String) -> TriangleMesh: return _shape().hit[skeleton.find_bone(b)])
		for r in RINGS:
			for k in TURNS:
				var from := Vector3(0, 0.80 + 0.80 * r / (RINGS - 1), -0.01)
				var dir := Vector3(cos(TAU * k / TURNS), 0, sin(TAU * k / TURNS))
				var near := 0.40
				for t: int in torso.size():
					var hit: Dictionary = torso[t].intersect_ray(from, dir) if torso[t] else {}
					if hit and (t < 4 or r > 19):
						near = minf(near, from.distance_to(hit.position))
				far.append(near)
		_inside[avatar] = far
	var skin: PackedFloat32Array = _inside[avatar]
	var gap := 0.013 if part == "ribs" else 0.021
	var old: Mesh = parts(model)[part]
	var new := ArrayMesh.new()
	for s in old.get_surface_count():
		var a := old.surface_get_arrays(s)
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for v in verts.size():
			var p := verts[v]
			var flat := Vector2(p.x, p.z + 0.01)
			var out := flat.length()
			if out < 0.03:
				continue
			var r := clampf((p.y - 0.80) / 0.80 * (RINGS - 1), 0.0, RINGS - 1.001)
			var k := fposmod(flat.angle() / TAU, 1.0) * TURNS
			var r0 := int(r)
			var k0 := int(k) % TURNS
			var k1 := (k0 + 1) % TURNS
			var room := lerpf(lerpf(skin[r0 * TURNS + k0], skin[r0 * TURNS + k1], k - int(k)), lerpf(skin[(r0 + 1) * TURNS + k0], skin[(r0 + 1) * TURNS + k1], k - int(k)), r - r0) - gap
			if out > room * 0.8:                     # pressed flatter and flatter, never through it
				var most := maxf(room, 0.02)
				out = most * (1.0 - 0.2 * exp(-(out - most * 0.8) / (most * 0.2)))
				flat = flat.normalized() * out
				verts[v] = Vector3(flat.x, p.y, flat.y - 0.01)
		a[Mesh.ARRAY_VERTEX] = verts
		new.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_inside[key] = new
	return new


func _show_head() -> void:
	if _head_inside or not Settings.brains:
		return
	_head_inside = _attach("head")
	# the models are made around the head bone
	_head_inside.transform = Transform3D.IDENTITY
	_head_open = true
	for part: String in BITES:
		_organ(_head_inside, part, BITES[part], WET[part], "head")
	_organs[-BITES.size()].set_shader_parameter("near", 0.04)         # muscle: not where the skin is whole
	for m: MeshInstance3D in _head_inside.get_children():     # wounds are placed on the whole body
		(m.material_override as ShaderMaterial).set_shader_parameter("offset", rest_of("head"))
		(m.material_override as ShaderMaterial).set_shader_parameter("shine", 0.25)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Blow a side of the head away: something came from `from`.
func open_head(from: Vector3) -> void:
	var plan := plan_head(from)
	if plan:
		break_head(plan[0], plan[1])


## Where the head would break, and towards where, on the body at rest. Empty when it can not.
func plan_head(from: Vector3) -> Array:
	if cut.has(0):
		return []
	var bone := skeleton.find_bone("head")
	var inside := skeleton.get_bone_global_rest(bone).affine_inverse() * (rest_of("head") + Vector3(0, randf_range(0.03, 0.15), 0.02))
	var target := pose()[bone] * inside
	var dir := (target - from).normalized()
	for hit: Dictionary in trace(target - dir, dir, 2.0):
		if hit.group == 0:
			return [hit.a, (hit.a - hit.b).normalized()]
	return []


func break_head(at: Vector3, out: Vector3) -> void:
	if _head_open or not Settings.brains or cut.has(0):
		return
	var bone := skeleton.find_bone("head")
	_add_wound(at, 0.066, at, 0.066, bone)
	_crater("head", at, 0.066)
	_pour(bone, at - out * 0.05, out, 2.0, 9.0)
	_show_head()
	_update()


## Blow the torso open where something came from `from`: ribs and organs show.
func open_torso(from: Vector3) -> void:
	var plan := plan_torso(from)
	break_torso(plan[0], plan[1])


func plan_torso(from: Vector3) -> Array:
	var now := pose()
	var chest := skeleton.find_bone("chest")
	var aim := rest_of("chest").lerp(rest_of("spine"), randf_range(0.1, 0.65))
	var target := now[chest] * (skeleton.get_bone_global_rest(chest).affine_inverse() * aim)
	var dir := (target - from).normalized()
	var at := aim + Vector3(0, 0, 0.12)
	for hit: Dictionary in trace(target - dir * 1.0, dir, 2.0):
		if hit.group == -1:
			at = hit.a
	return [at, at + Vector3(randf_range(-0.05, 0.05), -0.11, 0.0)]


func break_torso(at: Vector3, second: Vector3) -> void:
	if _torso_open:
		return
	_torso_open = true
	_add_wound(at, 0.105, at, 0.105, skeleton.find_bone("chest"))
	_pour(skeleton.find_bone("chest"), at - Vector3(0, 0.03, signf(at.z) * 0.05), Vector3(0, 0, signf(at.z)), 3.0, 9.0)
	_add_wound(second, 0.085, second, 0.085, skeleton.find_bone("spine"))
	var upper := _attach("chest")
	var first := _organs.size()
	_organ(upper, "ribs", 0.60, 0.34)
	_organ(upper, "spine_top", 0.0, 0.4)
	_organ(upper, "lungs", 0.12, 0.4)
	_organ(upper, "heart", 0.0, 0.36)
	var lower := _attach("spine")
	_organ(lower, "spine_low", 0.0, 0.4)
	_organ(lower, "belly", 0.1, 0.4)
	_organ(_attach("pelvis"), "pelvis", 0.0, 0.4)
	for i in range(first, _organs.size()):          # only where the body is open: they do not bend along with it
		_organs[i].set_shader_parameter("near", 0.035)
	_guts(lower, second + Vector3(0, 0, -0.03), 2, skeleton.global_basis * Vector3(0, 0.3, 1.2))
	_update()


## A few strips of torn clothing around a place where something came off.
func _rags(holder: Node3D, ring: Dictionary, count: int) -> void:
	var a: Array = _shape().surfaces[0].arrays
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var cloth: Texture2D = _shape().surfaces[0].material.albedo_texture
	for i in count:
		var k := randi() % 36
		var dir: Vector3 = ring.side * cos(TAU * k / 36) + ring.up * sin(TAU * k / 36)
		var at: Vector3 = ring.center + dir * ring.radii[k] * 1.01
		var best := 0
		for v in range(0, verts.size(), 3):
			if verts[v].distance_squared_to(at) < verts[best].distance_squared_to(at):
				best = v
		_extra.append(Strand.rag(Gore.here, holder, at, randf_range(0.06, 0.16), cloth, uvs[best]))


## A zombie's clothes hang in strips (zombies.gd): from the chest and belly, and from the arms.
func zombie_rags() -> void:
	var a: Array = _shape().surfaces[0].arrays
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var cloth: Texture2D = _shape().surfaces[0].material.albedo_texture
	for spot: Array in [["chest", Vector3(0.05, -0.06, 0.12)], ["spine", Vector3(-0.07, -0.10, 0.12)], ["spine", Vector3(0.10, -0.14, -0.08)],
			["upper_arm_L", Vector3(0, -0.18, 0.03)], ["upper_arm_R", Vector3(0, -0.18, -0.03)]]:
		if randf() < 0.35 or Strand._awake > Strand.MAX_AWAKE:
			continue
		var want: Vector3 = rest_of(spot[0]) + spot[1]
		var best := 0
		for v in range(0, verts.size(), 5):
			if verts[v].distance_squared_to(want) < verts[best].distance_squared_to(want):
				best = v
		_extra.append(Strand.rag(Gore.here, _attach(spot[0]), verts[best], randf_range(0.10, 0.22), cloth, uvs[best]))


## What was added to parts that are gone now.
func _drop_extras(bones: Array) -> void:
	for node in _extra:
		if is_instance_valid(node) and node is BoneAttachment3D and node.bone_name in bones:
			node.queue_free()


func _guts(holder: Node3D, at: Vector3, count: int, push: Vector3, other: Node3D = null) -> void:
	if Strand._awake > Strand.MAX_AWAKE:
		count = 1
	for i in count:
		var from := at + Vector3(randf_range(-0.06, 0.06), randf_range(-0.01, 0.02), randf_range(-0.03, 0.05))
		_extra.append(Strand.gut(Gore.here, holder, from, randf_range(0.45, 1.3), push * randf_range(0.5, 1.2), other if i % 2 == 0 else null, from))


# -- torn in half ------------------------------------------------------------------------------------------

## [height at rest, tilt] of a tear through the belly.
func plan_waist() -> Vector4:
	var n := Vector3(randf_range(-0.22, 0.22), -1, randf_range(-0.15, 0.15)).normalized()
	var at := rest_of("spine").lerp(rest_of("chest"), randf_range(0.0, 0.35))
	return Vector4(n.x, n.y, n.z, n.dot(at))


## Torn apart at the waist. This body keeps the upper part; the legs are returned as a body of their own.
func halve(plane: Vector4, velocity: Vector3, now: Array[Transform3D]) -> Half:
	if waist != Vector4.ZERO or not Settings.limbs:
		return null
	var half := Half.of(self, plane, now, velocity)
	waist = plane
	_drop_extras(["pelvis", "thigh_L", "thigh_R", "shin_L", "shin_R", "foot_L", "foot_R"])
	if doll:
		doll.keep_only(["spine", "chest", "head", "upper_arm_L", "upper_arm_R", "forearm_L", "forearm_R"])
	var n := Vector3(plane.x, plane.y, plane.z)
	var at := rest_of("spine") + n * (plane.w - n.dot(rest_of("spine")))
	var ring := _cross_section(-1, at, n)
	var holder := _attach("spine")
	_cap(holder, at, n, ring, 2.6)
	_rags(holder, ring, 5)
	var low := half.body._attach("pelvis")
	_guts(holder, ring.center, 4, (velocity + Vector3.UP).limit_length(3.0), low)
	half.body._guts(low, ring.center + Vector3(0, 0.02, 0), 2, (velocity + Vector3.UP * 2.0).limit_length(3.0))
	_pour(skeleton.find_bone("spine"), ring.center, n, 3.0, 12.0)
	_blood = maxf(_blood, 0.3)
	_update()
	return half


func take_lower(from: Body, plane: Vector4) -> void:
	_wound_a = from._wound_a.duplicate()
	_wound_b = from._wound_b.duplicate()
	_flow = from._flow.duplicate()
	_wound_bone = from._wound_bone.duplicate()
	_soot = from._soot
	_char = from._char
	_blood = maxf(from._blood, 0.3)
	for limb in 5:
		_planes[limb] = from._planes[limb] if limb > 2 else Vector4(0, 0, 0, -1)
	waist = -plane
	var n := -Vector3(plane.x, plane.y, plane.z)
	var at := rest_of("spine") + n * (-plane.w - n.dot(rest_of("spine")))
	var ring := _cross_section(-1, at, n)
	var holder := _attach("pelvis")
	_cap(holder, at, n, ring, 2.6)
	_rags(holder, ring, 4)
	for limb in [3, 4]:
		if from.cut.has(limb):
			var bone: String = from.cut[limb]
			cut[limb] = bone
			var p := _planes[limb]
			var out := Vector3(p.x, p.y, p.z)
			var start := rest_of(bone)
			var end := start + (rest_of(CUTS[bone][1]) - start) * float(CUTS[bone][2])
			_cap(_attach(bone), end, out, _cross_section(limb, end, out), CUTS[bone][3])
	_pour(skeleton.find_bone("pelvis"), ring.center, n, 2.5, 10.0)
	_update()


# -- heads and bones ---------------------------------------------------------------------------------------

## What a shot does to a head, different every time: 0 a hole, 1 the crown comes off, 2 a side of the face is
## gone, 3 nothing is left of it.
func burst(how: int, hit: Dictionary) -> void:
	if cut.has(0) or not Settings.brains:
		return
	var head := rest_of("head")
	var bone := skeleton.find_bone("head")
	match how:
		1:
			var at := head + Vector3(randf_range(-0.02, 0.02), 0.175, randf_range(-0.02, 0.03))
			_add_wound(at, 0.07, at, 0.07, bone)
			_crater("head", at, 0.07)
			_pour(bone, at - Vector3(0, 0.055, 0), Vector3(0, 0.5, 1).normalized(), 2.0, 9.0)
		2:
			var at: Vector3 = hit.b.lerp(head + Vector3(signf(hit.b.x) * 0.05, 0.07, 0.07), 0.6)
			_add_wound(at, 0.058, at, 0.058, bone)
			_crater("head", at, 0.058)
		3:
			var now := pose()
			var place := now[bone] * Vector3(0, 0.1, 0)
			var piece := sever("neck", Vector3.ZERO, now)
			if piece:
				piece.queue_free()
			for side: float in [-1.0, 1.0]:
				Gore.here.eye(place + now[bone].basis * Vector3(side * 0.03, 0, 0.07), now[bone].basis * Vector3(side * 0.6, 0.6, 1.0) * randf_range(1.5, 4.0))
			Gore.here.chunks("skull", 12, place, Vector3.UP, 4.0, 1.0)
			Gore.here.chunks("brain", 16, place, Vector3.UP * 0.6, 4.5, 1.0)
			Gore.here.chunks("meat", 5, place, Vector3.UP * 0.4, 3.0, 1.0, 0.8)
			Gore.here.spray(place, Vector3.UP, 2.5, 5.0)
			return
	_show_head()
	_update()


## A splintered end that sticks out of the skin at a place on the body at rest.
func bone_end(bone: String, at: Vector3, out: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = parts("bits").bone
	var y := (out + Vector3(randfn(0, 0.3), randfn(0, 0.5), randfn(0, 0.3))).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.8 else Vector3.RIGHT).normalized()
	m.transform = Transform3D(Basis(x, y, x.cross(y)).scaled_local(Vector3(0.75, randf_range(1.0, 1.8), 0.75)), at - y * 0.012)
	m.material_override = Gore.wet(0.26)
	m.layers = 2
	_attach(bone).add_child(m)


# -- limbs coming off --------------------------------------------------------------------------------------

## Tear the body apart at `bone`; what was beyond it becomes a loose piece flying at `velocity`.
## Give the `now` from pose() when taking off several at once.
func sever(bone: String, velocity: Vector3, now: Array[Transform3D] = pose()) -> RigidBody3D:
	var limb: int = CUTS[bone][0]
	var base := rest_of(bone)
	var axis := rest_of(CUTS[bone][1]) - base
	var n := axis.normalized()
	var at := base + axis * float(CUTS[bone][2])
	var plane := Vector4(n.x, n.y, n.z, n.dot(at))
	if _beyond(at - n * 0.03, _planes[limb]):
		return null                 # that has gone already
	var ring := _cross_section(limb, at, n)
	var piece := _loose(bone, limb, plane, now)
	if piece == null:
		return null
	_planes[limb] = plane
	cut[limb] = bone
	_cap(_attach(bone), at, n, ring, CUTS[bone][3])
	var b := skeleton.find_bone(bone)
	_pour(b, ring.center, n, 2.2, 8.0)
	var rest := Node3D.new()
	rest.transform = piece.global_transform.affine_inverse() * now[b] * skeleton.get_bone_global_rest(b).affine_inverse()
	piece.add_child(rest)
	_cap(rest, at, -n, ring, CUTS[bone][3])
	if limb != 0:
		_rags(_attach(bone), ring, 3)
		_rags(rest, ring, 2)
	if limb == 0 and _head_inside:
		var inside := _head_inside
		_head_inside = null
		inside.reparent(piece, false)
		var h := skeleton.find_bone("head")
		inside.transform = piece.global_transform.affine_inverse() * now[h]
	if limb == 0:                   # holes through the head go with it
		_drop_extras(["head"])
	piece.linear_velocity = velocity
	piece.angular_velocity = Vector3(randfn(0, 7), randfn(0, 7), randfn(0, 7))
	if doll:
		doll.lose(bone)
	_update()
	return piece


## The part of the skin beyond the plane, frozen in its pose, as a body of its own.
func _loose(bone: String, limb: int, plane: Vector4, now: Array[Transform3D]) -> RigidBody3D:
	var b := skeleton.find_bone(bone)
	var place := now[b]
	var chain: Array[Vector3] = []          # the joints of the limb, from the cut outwards
	var n := Vector3(plane.x, plane.y, plane.z)
	var rest_b := skeleton.get_bone_global_rest(b)
	var axis := rest_of(CUTS[bone][1]) - rest_b.origin
	chain.append(place * (axis * float(CUTS[bone][2])))
	for next: String in {"neck": [], "upper_arm": ["forearm", "hand"], "forearm": ["hand"], "thigh": ["shin", "foot"], "shin": ["foot"]}[bone.trim_suffix("_L").trim_suffix("_R")]:
		chain.append(now[skeleton.find_bone(next + bone.right(2))].origin)
	var last := now[skeleton.find_bone("head" if limb == 0 else ("hand" if limb < 3 else "foot") + bone.right(2))]
	chain.append(last * [Vector3(0, 0.13, 0.01), Vector3(0, -0.12, 0), Vector3(0, -0.12, 0), Vector3(0, -0.06, 0.12), Vector3(0, -0.06, 0.12)][limb])
	place.origin = (chain[0] + chain[-1]) / 2
	var back := place.affine_inverse()

	var skin: Array[Transform3D] = []
	for i in skeleton.get_bone_count():
		skin.append(back * now[i] * skeleton.get_bone_global_rest(i).affine_inverse())
	var out := ArrayMesh.new()
	var materials: Array[Material] = []
	for s: int in _shape().surfaces.size():
		var surface: Dictionary = _shape().surfaces[s]
		var a: Array = surface.arrays
		var custom: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0 if limb == 0 else Mesh.ARRAY_CUSTOM1]
		var lane := 3 if limb == 0 else limb - 1
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var c0: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
		var c1: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var near := PackedByteArray()
		near.resize(verts.size())
		for i in verts.size():
			near[i] = 1 if custom[i * 4 + lane] > 0.3 and n.dot(verts[i]) > plane.w - 0.03 else 0
		var remap := {}
		var v2 := PackedVector3Array()
		var n2 := PackedVector3Array()
		var u2 := PackedVector2Array()
		var d0 := PackedFloat32Array()
		var colors = a[Mesh.ARRAY_COLOR]
		var t2 := PackedColorArray()
		var d1 := PackedFloat32Array()
		var i2 := PackedInt32Array()
		for t in range(0, index.size(), 3):
			if near[index[t]] + near[index[t + 1]] + near[index[t + 2]] < 3:
				continue
			for k in 3:
				var i := index[t + k]
				if not remap.has(i):
					remap[i] = v2.size()
					var p := Vector3.ZERO
					var q := Vector3.ZERO
					for w in range(i * 4, i * 4 + 4):
						if weights[w] > 0.0:
							p += skin[bones[w]] * verts[i] * weights[w]
							q += skin[bones[w]].basis * normals[i] * weights[w]
					v2.append(p)
					n2.append(q.normalized())
					u2.append(uvs[i])
					if colors:
						t2.append(colors[i])
					for w in 4:
						d0.append(c0[i * 4 + w])
						d1.append(c1[i * 4 + w])
				i2.append(remap[i])
		if i2.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v2
		arrays[Mesh.ARRAY_NORMAL] = n2
		arrays[Mesh.ARRAY_TEX_UV] = u2
		arrays[Mesh.ARRAY_CUSTOM0] = d0
		if colors:
			arrays[Mesh.ARRAY_COLOR] = t2
		arrays[Mesh.ARRAY_CUSTOM1] = d1
		arrays[Mesh.ARRAY_INDEX] = i2
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, CUSTOM_FORMAT)
		var m := _skin(surface)
		_set_wounds(m)                      # with what it lost before
		m.set_shader_parameter("keep", plane)
		m.set_shader_parameter("blood", maxf(_blood, 0.45))
		materials.append(m)
	if out.get_surface_count() == 0:
		return null

	var piece := RigidBody3D.new()
	piece.collision_layer = Gore.LAYER
	piece.collision_mask = Ragdoll.WORLD
	piece.mass = [5.0, 3.0, 3.0, 8.0, 8.0][limb]
	piece.continuous_cd = true
	piece.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	piece.angular_damp = 1.2
	piece.physics_material_override = Gore.soft()
	for i in chain.size() - 1:
		var from := back * chain[i]
		var to := back * chain[i + 1]
		var shape := CollisionShape3D.new()
		if limb == 0:
			var ball := SphereShape3D.new()
			ball.radius = 0.095
			shape.shape = ball
			shape.position = to
		else:
			var capsule := CapsuleShape3D.new()
			capsule.radius = 0.038 if limb < 3 else 0.055
			capsule.height = maxf(from.distance_to(to) + capsule.radius, capsule.radius * 2.0)
			shape.shape = capsule
			shape.position = (from + to) / 2
			var y := (to - from).normalized()
			var x := y.cross(Vector3.BACK if absf(y.z) < 0.8 else Vector3.RIGHT).normalized()
			shape.basis = Basis(x, y, x.cross(y))
		piece.add_child(shape)
	var view := MeshInstance3D.new()
	view.mesh = out
	view.layers = 2
	for i in materials.size():
		view.set_surface_override_material(i, materials[i])
	piece.add_child(view)
	Gore.here.add_child(piece)
	# once it has flown clear of the stump it bumps into bodies and other limbs
	piece.create_tween().tween_property(piece, "collision_mask", Ragdoll.WORLD | Ragdoll.LAYER | Gore.LAYER, 0.0).set_delay(0.3)
	piece.global_transform = place
	piece.reset_physics_interpolation()
	return piece


## The outline of the limb where a plane cuts it: {center, radii} (36 directions).
func _cross_section(limb: int, at: Vector3, n: Vector3) -> Dictionary:
	var key := [mesh.mesh, limb, at.snapped(Vector3.ONE * 0.001), n.snapped(Vector3.ONE * 0.01)]
	if not _rings.has(key):
		_rings[key] = _cross(limb, at, n)
	return _rings[key]


func _cross(limb: int, at: Vector3, n: Vector3) -> Dictionary:
	var points := PackedVector3Array()
	if limb < 0:
		return _ring(_waist_points(at, n), at, n)
	for surface: Dictionary in _shape().surfaces:
		if surface.hair:
			continue
		var a: Array = surface.arrays
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var custom: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0 if limb == 0 else Mesh.ARRAY_CUSTOM1]
		var lane := 3 if limb == 0 else limb - 1
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, index.size(), 3):
			for k in 3:
				var i := index[t + k]
				var j := index[t + (k + 1) % 3]
				var di := n.dot(verts[i] - at)
				var dj := n.dot(verts[j] - at)
				if di * dj < 0.0 and custom[i * 4 + lane] > 0.3:
					points.append(verts[i].lerp(verts[j], di / (di - dj)))
	return _ring(points, at, n)


## Where the plane cuts through the torso, but not the arms that hang beside it.
func _waist_points(at: Vector3, n: Vector3) -> PackedVector3Array:
	var points := PackedVector3Array()
	var a: Array = _shape().surfaces[0].arrays
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var limbs: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, index.size(), 3):
		for k in 3:
			var i := index[t + k]
			var j := index[t + (k + 1) % 3]
			var di := n.dot(verts[i] - at)
			var dj := n.dot(verts[j] - at)
			if di * dj < 0.0 and limbs[i * 4] + limbs[i * 4 + 1] < 0.1:
				points.append(verts[i].lerp(verts[j], di / (di - dj)))
	return points


func _ring(points: PackedVector3Array, at: Vector3, n: Vector3) -> Dictionary:
	var side := n.cross(Vector3.BACK if absf(n.z) < 0.8 else Vector3.RIGHT).normalized()
	var up := n.cross(side)
	var low := Vector2(INF, INF)
	var high := -low
	for p in points:
		var q := Vector2((p - at).dot(side), (p - at).dot(up))
		low = low.min(q)
		high = high.max(q)
	var mid := (low + high) / 2 if not points.is_empty() else Vector2.ZERO
	var center := at + side * mid.x + up * mid.y
	var radii := PackedFloat32Array()
	radii.resize(36)
	for p in points:
		var q := Vector2((p - center).dot(side), (p - center).dot(up))
		var k := posmod(roundi(q.angle() / TAU * 36), 36)
		radii[k] = maxf(radii[k], q.length())
	for k in 36:                        # directions without a point take their neighbours'
		for step in range(1, 19):
			if radii[k] > 0.0:
				break
			radii[k] = -maxf(absf(radii[(k + step) % 36]), absf(radii[posmod(k - step, 36)]))
			if radii[k] < 0.0:
				break
	for k in 36:
		radii[k] = absf(radii[k]) if radii[k] != 0.0 else 0.05
	return {"center": center, "radii": radii, "side": side, "up": up}


## The raw end of a limb: skin, fat, bundles of muscle, the broken bone and some shreds. `out` points away from it.
func _cap(holder: Node3D, _at: Vector3, out: Vector3, ring: Dictionary, bone_size: float) -> void:
	var bone := String((holder.get_parent() as BoneAttachment3D).bone_name) if holder.get_parent() is BoneAttachment3D else ""
	if bone.is_empty():                      # a loose piece: the limb it came from
		for name_: String in CUTS:
			if absf((rest_of(name_) + (rest_of(CUTS[name_][1]) - rest_of(name_)) * float(CUTS[name_][2])).distance_to(_at)) < 0.002:
				bone = name_
	var face := MeshInstance3D.new()
	var key := [mesh.mesh, bone, _at.snapped(Vector3.ONE * 0.001), out.snapped(Vector3.ONE * 0.01)]
	var id := face.get_instance_id()
	Gore.here.soon(func() -> void:
		if is_instance_id_valid(id):
			if not _ends.has(key):
				_ends[key] = _cut_face(bone, out, ring)
			(instance_from_id(id) as MeshInstance3D).mesh = _ends[key])
	var average := 0.0
	for r: float in ring.radii:
		average += r / 36.0
	var center: Vector3 = ring.center
	var bits := parts("bits")
	var y := out
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.8 else Vector3.RIGHT).normalized()
	var things := [[face, Transform3D.IDENTITY, 0.56],
		[bits.bone, Transform3D(Basis(x, y, x.cross(y)).scaled_local(Vector3(bone_size, randf_range(0.8, 1.5), bone_size)), center), 0.30]]
	for i in 4:
		var angle := randf() * TAU
		var dir: Vector3 = ring.side * cos(angle) + ring.up * sin(angle)
		var turn := Basis(x, y, x.cross(y)) * Basis(Vector3.UP, randf() * TAU)
		things.append([bits["meat_%d" % i], Transform3D(turn.scaled_local(Vector3(0.45, randf_range(0.6, 1.3), 0.45) * average / 0.06), center + dir * average * randf_range(0.35, 0.8)), 0.42])
	for thing: Array in things:
		var m: MeshInstance3D = thing[0] if thing[0] is MeshInstance3D else MeshInstance3D.new()
		if thing[0] is Mesh:
			m.mesh = thing[0]
		m.transform = thing[1]
		m.layers = 2
		m.material_override = Gore.wet(thing[2])
		holder.add_child(m)


func _cut_face(bone: String, out: Vector3, ring: Dictionary) -> Mesh:
	const SIDES := 72
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center: Vector3 = ring.center
	var rows := [1.0, 1.0, 0.985, 0.96, 0.93, 0.90, 0.86, 0.80, 0.73, 0.66, 0.58, 0.50, 0.42, 0.34, 0.26, 0.18, 0.10]
	for r in rows.size():
		var share: float = rows[r]
		for k in SIDES:
			var angle := TAU * k / SIDES
			var dir: Vector3 = ring.side * cos(angle) + ring.up * sin(angle)
			var radius := lerpf(ring.radii[k / 2], ring.radii[(k / 2 + 1) % 36], 0.5 * (k % 2))
			var p := center + dir * radius * share
			var depth := radius * (1.0 - share)
			var color := Flesh.at(self, p, depth if r > 1 else 0.0, bone)
			if r <= 1:
				color = Color(0.45, 0.14, 0.12, 0.7)
			# every bundle is torn at its own length
			var lump := (Flesh.noise(p, 62.0) - 0.5) * 0.024 + (Flesh.noise(p, 240.0) - 0.5) * 0.009
			var high := -0.014 if r == 0 else lump * smoothstep(0.0, 0.25, 1.0 - share) - 0.004
			st.set_color(color)
			st.add_vertex(p + out * high)
	st.set_color(Flesh.MARROW)
	st.add_vertex(center - out * 0.008)
	var flip := out.dot(ring.side.cross(ring.up)) < 0.0
	for r in rows.size():
		for k in SIDES:
			var i := r * SIDES + k
			var j := r * SIDES + (k + 1) % SIDES
			var tris := [i, j, i + SIDES, j, j + SIDES, i + SIDES] if r < rows.size() - 1 else [i, j, rows.size() * SIDES]
			if flip:
				tris.reverse()
			for v: int in tris:
				st.add_index(v)
	st.generate_normals()
	return st.commit()
