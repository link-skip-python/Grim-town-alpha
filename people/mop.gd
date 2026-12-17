class_name Mop
extends Node3D
## A mop in the right hand: it reaches from the hand to the floor in front of the feet and follows the hand about.

var body: Body
var of: Node3D
var _stick := MeshInstance3D.new()
var _head := MeshInstance3D.new()


func _ready() -> void:
	top_level = true
	var rod := CylinderMesh.new()
	rod.top_radius = 0.013
	rod.bottom_radius = 0.013
	rod.height = 1.35
	rod.radial_segments = 8
	_stick.mesh = rod
	_stick.material_override = Room.plain(Color(0.42, 0.28, 0.15), 0.6, 0.0, true)
	_stick.position.y = 0.72
	add_child(_stick)
	var fringe := CylinderMesh.new()
	fringe.top_radius = 0.035
	fringe.bottom_radius = 0.15
	fringe.height = 0.13
	fringe.radial_segments = 14
	_head.mesh = fringe
	_head.material_override = Room.plain(Color(0.66, 0.62, 0.56), 0.95, 0.0, true)
	add_child(_head)


func _process(_delta: float) -> void:
	var s := body.skeleton
	var hand := s.global_transform * (s.get_bone_global_pose(s.find_bone("hand_R")) * Vector3(0, -0.07, 0.02))
	var ahead := -of.global_basis.z.normalized()
	var off := (hand - of.global_position) * Vector3(1, 0, 1)
	var down := of.global_position + off * 1.5 + ahead * 0.38
	down.y = of.global_position.y + 0.02
	var up := (hand - down).normalized()
	global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), down)
	_head.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up.lerp(Vector3.UP, 0.6).normalized())), down + Vector3.UP * 0.06)
