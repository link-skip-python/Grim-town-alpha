class_name OwnBody
extends Node
## What you see of yourself when you look down: your own body without the head, and with arms only while your
## hands are empty (the weapon has its own). It moves with the skeleton that also throws your shadow.

const BACK := 0.19                 # the neck is this far behind the eyes

static var _meshes := {}           # avatar -> [body, arms]: ArrayMesh or null for every surface

var friend: Friend
var _shown: Array[MeshInstance3D] = []
var _model: Node3D
var _off := Vector2.ZERO
var _neck := -1


func _init(p_friend: Friend) -> void:
	friend = p_friend


func _ready() -> void:
	var body := friend.body
	_neck = body.skeleton.find_bone("neck")
	_model = friend.get_child(0)
	for part in _cut(body):
		var m := MeshInstance3D.new()
		m.mesh = part
		m.skin = body.mesh.skin
		m.layers = 2
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
		body.skeleton.add_child(m)
		m.skeleton = m.get_path_to(body.skeleton)
		_shown.append(m)


static func _cut(body: Body) -> Array:
	if _meshes.has(body.avatar):
		return _meshes[body.avatar]
	var out := [ArrayMesh.new(), ArrayMesh.new()]
	var sorted: Array = body._shape().surfaces
	var names: Array[int] = []                 # bone -> 0 body, 1 arms, 2 not shown
	for b in body.skeleton.get_bone_count():
		var n := body.skeleton.get_bone_name(b)
		names.append(2 if n in ["head", "neck"] or n.contains("eye") or n.contains("jaw") else 1 if n.contains("arm") or n.contains("hand") else 0)
	for s in body.mesh.mesh.get_surface_count():
		if sorted[s].hair:
			continue
		var a := body.mesh.mesh.surface_get_arrays(s)
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var bones: PackedInt32Array = sorted[s].arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var lists := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
		for i in range(0, index.size(), 3):
			var where := 0
			for k in 3:
				var v := index[i + k] * 4
				var best := v
				for j in range(v + 1, v + 4):
					if weights[j] > weights[best]:
						best = j
				where = maxi(where, names[bones[best]])
			for k in 3:
				lists[where].append(index[i + k])
		for part in 2:
			if lists[part].is_empty():
				continue
			var b := a.duplicate()
			b[Mesh.ARRAY_INDEX] = lists[part]
			out[part].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b, [], {}, Body.CUSTOM_FORMAT)
			out[part].surface_set_name(out[part].get_surface_count() - 1, str(s))
	_meshes[body.avatar] = out
	return out


## Called every frame by the friend: `lying` is seen from outside.
func show_me(lying: bool, delta: float) -> void:
	var hands: bool = friend.away and not friend.game.player.dragging
	_shown[0].visible = not lying
	_shown[1].visible = not lying and (hands or friend.gesture != Friend.NOTHING)
	if lying:
		_model.position = Vector3.ZERO
		return
	for m in _shown:
		if not m.visible:
			continue
		for s in m.mesh.get_surface_count():
			m.set_surface_override_material(s, friend.body.mesh.get_active_material(int(m.mesh.surface_get_name(s))))
	# whatever the legs do, the neck stays just behind the eyes
	var bent := friend.body.bent
	var skeleton := friend.body.skeleton
	var neck: Vector3 = (bent[_neck] if bent.size() > _neck else skeleton.get_bone_global_pose(_neck)).origin
	var off := (skeleton.global_basis * neck)
	var ahead := Vector3(-sin(friend.yaw), 0, -cos(friend.yaw))
	var side := Vector3(-ahead.z, 0, ahead.x)
	_off = _off.lerp(Vector2(clampf(off.dot(ahead), -0.2, 0.6), clampf(off.dot(side), -0.4, 0.4)), 1.0 - exp(-8.0 * delta))
	_model.position = friend.global_basis.inverse() * (ahead * -(BACK + _off.x) - side * _off.y)
