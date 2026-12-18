class_name SoundArrows
extends Control
## For playing without sound or hard of hearing: arrows round the middle of the screen point to loud sounds,
## red for shots, orange for explosions, white for screams. An option, off at first.

const SHOW := 1.6                     # seconds an arrow stays
const REACH := 60.0                   # farther away it is not shown

static var here: SoundArrows
var _seen: Array[Dictionary] = []     # {at, color, t}


func _ready() -> void:
	here = self
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func heard(at: Vector3, color: Color) -> void:
	if here == null or not Settings.sound_arrows:
		return
	var cam := here.get_viewport().get_camera_3d()
	if cam == null:
		return
	var far := cam.global_position.distance_to(at)
	if far < 3.0 or far > REACH:      # your own gun, or too far to matter
		return
	for s: Dictionary in here._seen:  # the same place again: that arrow starts over
		if s.at.distance_to(at) < 2.0 and s.color == color:
			s.t = 0.0
			return
	here._seen.append({"at": at, "color": color, "t": 0.0})


func _process(delta: float) -> void:
	for s: Dictionary in _seen:
		s.t += delta
	_seen = _seen.filter(func(s: Dictionary) -> bool: return s.t < SHOW)
	queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _seen.is_empty():
		return
	var middle := size / 2.0
	var ring := minf(size.x, size.y) * 0.2
	for s: Dictionary in _seen:
		var local: Vector3 = cam.global_basis.inverse() * (s.at - cam.global_position)
		var a := atan2(local.x, -local.z)                  # 0 ahead, PI/2 to the right
		var dir := Vector2(sin(a), -cos(a))
		var tip := middle + dir * (ring + 26.0)
		var base := middle + dir * ring
		var side := Vector2(-dir.y, dir.x) * 13.0
		var c: Color = s.color
		c.a = 0.85 * (1.0 - smoothstep(SHOW * 0.5, SHOW, s.t)) * clampf(1.2 - s.at.distance_to(cam.global_position) / REACH, 0.35, 1.0)
		draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), c)
