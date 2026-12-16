class_name Mess
extends RefCounted
## The blood that somebody leaves where they crawl, slide or lie, and that ends up on themselves.
## Everybody's own PC works it out from what it sees.

var who: Npc
var _last := Vector3.INF
var _crept := 0.0
var _side := 1.0
var _wait := randf() * 0.3
var _held := 0.0


func _init(person: Npc) -> void:
	who = person


func tick(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	var body := who.body
	if not Settings.blood or body._wound_a.is_empty() and body.cut.is_empty() and body.waist == Vector4.ZERO:
		_last = Vector3.INF
		_wait = 0.3
		return
	var crawls: bool = who._low.want
	_wait = 0.08 if crawls or body.doll else 0.25
	if who._low.holding and _held < 1.0:         # the hands on the wound
		_held += 0.25
		body.red_hands(0.22)
	elif not who._low.holding:
		_held = 0.0
	if not crawls and not body.doll:
		_last = Vector3.INF
		return
	var hips: Vector3 = body.doll.get_node("pelvis").global_position if body.doll else body.pose()[0].origin
	var ground: float = Town.height_at(hips)
	if hips.y > ground + 0.38:
		_last = Vector3.INF
		return
	var at := Vector3(hips.x, ground, hips.z)
	if _last == Vector3.INF or _last.distance_to(at) > 1.0:
		_last = at
		return
	var go := at - _last
	if go.length() < 0.07:
		return
	var much := clampf(0.22 + 0.06 * body._wound_a.size() + 0.35 * float(body.waist != Vector4.ZERO or not body.cut.is_empty()), 0.0, 0.85)
	Blood.here.smear(_last, at, Vector3.UP, 0.26 + 0.08 * much, much)
	if much > 0.5 or randf() < 0.4:          # new blood into the streak
		Blood.here.pour(at + Vector3(randfn(0, 0.05), 0, randfn(0, 0.05)), Vector3.UP, randf_range(0.4, 1.4) * much)
	_last = at
	if not crawls:
		return
	_crept += go.length()
	if _crept > 0.34:
		_crept = 0.0
		_side = -_side
		body.red_hands(0.12)
		var bones := body.pose()
		var bone := "hand_L" if _side < 0.0 else "hand_R"
		if body.cut.has(Body.CUTS["forearm_" + bone.right(1)][0]):
			return
		var palm := bones[body.skeleton.find_bone(bone)].origin
		palm.y = Town.height_at(palm)
		Blood.here.hand(palm + go.normalized() * 0.05, Vector3.UP, go, _side, clampf(0.35 + much * 0.5, 0.0, 1.0))


## After they died: clothes soak up what they lie in, and it runs out of the mouth.
func settle() -> void:
	var body := who.body
	if body.doll == null or not Settings.blood:
		return
	for part: String in ["chest", "pelvis", "head"]:
		var node: Node3D = body.doll.get_node_or_null(part)
		if node == null or part == "head" and body.cut.has(0):
			continue
		var at := node.global_position
		if at.y < Town.height_at(at) + 0.4 and Blood.here.depth_at(at) > 0.25:
			body.lie_in(Vector3(at.x, Town.height_at(at), at.z), clampf(body._lies.w + 0.3, 0.0, 1.0))
			return
