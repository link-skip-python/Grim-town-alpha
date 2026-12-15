class_name NetTrack
## Where something was at which time, as told over the network. Asked for a moment ago, so that there is
## always something to glide between.

const BEHIND := 0.1

var place := Vector3.ZERO
var yaw := 0.0
var data := {}

var _known: Array[Array] = []         # [time, place, yaw, data], oldest first


func add(time: float, p_place: Vector3, p_yaw: float, p_data: Dictionary) -> void:
	if _known and time <= _known[-1][0]:
		return
	_known.append([time, p_place, p_yaw, p_data])
	if _known.size() > 20:
		_known.pop_front()


func clear() -> void:
	_known.clear()


## Work out place, yaw and data for a time. False if nothing is known yet.
func at(time: float) -> bool:
	if _known.is_empty():
		return false
	while _known.size() > 2 and _known[1][0] <= time:
		_known.pop_front()
	var a: Array = _known[0]
	var b: Array = _known[-1] if _known.size() == 1 else _known[1]
	var t := 1.0 if b[0] <= a[0] else clampf((time - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	if a[1].distance_to(b[1]) > 4.0:         # put somewhere else, not walked there
		t = 1.0
	place = a[1].lerp(b[1], t)
	yaw = lerp_angle(a[2], b[2], t)
	data = b[3] if t > 0.5 else a[3]
	return true
