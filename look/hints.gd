class_name Hints
extends PanelContainer
## Shows a key the first time you can use it. Each one only ever once.

const EVERY := 3.0          # quiet between two hints
const FOR := 7.0

var game: Node
var _text := Label.new()
var _left := 0.0
var _rest := 2.0
var _seen: PackedStringArray
var _time := 0.0
var _walked := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	_seen = Settings.hints_seen.split(",", false)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.03, 0.02, 0.02, 0.72)
	box.border_color = Color(0.62, 0.05, 0.04)
	box.border_width_left = 4
	box.content_margin_left = 20
	box.content_margin_right = 24
	box.content_margin_top = 10
	box.content_margin_bottom = 10
	add_theme_stylebox_override("panel", box)
	_text.add_theme_font_size_override("font_size", 25)
	add_child(_text)
	set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
	offset_left = 40


## [name, can it be used now, what it says]. The first that fits is shown.
func _list() -> Array:
	var gun: Weapon = game.player.weapon
	var bare := gun.away
	var blade: bool = gun.current in Weapon.BLADES
	return [
		["walk", _time > 1.0, "W A S D   walk     Shift   run"],
		["weapons", _time > 9.0, "Hold Q   choose a weapon"],
		["aim", not bare and not blade and gun.current != Weapon.GRENADE, "Right mouse   aim     Left mouse   shoot"],
		["hit", not bare and blade, "Left mouse   hit"],
		["reload", not bare and not blade and gun.ammo[gun.current] < gun.magazine(gun.current) * 0.4, "R   reload"],
		["use", (game._hint.text as String).begins_with("E"), "E   say hi, open doors and use things"],
		["drag", game._corpse, "F   drag a body, and hide it in a bin or a cupboard"],
		["hurt", game.me != null and game.me.health < 60 and game.me.state != Npc.State.DEAD, "You're hurt. Get away from them and you heal by yourself."],
		["silencer", not bare and gun.current == Weapon.PISTOL and _walked > 25.0, "X   screw on the silencer: fewer people hear you"],
		["light", Town.kind in ["night", "subway", "factory"] and _time > 14.0, "L   torch"],
		["jump", _walked > 60.0, "Space   jump, or climb over benches and counters"],
		["crouch", _walked > 120.0, "C   crouch: nobody sees you behind a wall"],
		["away", not bare and _time > 60.0, "Press Q   put your weapon away"],
		["help", _time > 90.0, "F1   all the keys     F2   report a bug"],
	]


func _process(delta: float) -> void:
	_time += delta
	_walked += Vector2(game.player.velocity.x, game.player.velocity.z).length() * delta
	_left -= delta
	modulate.a = move_toward(modulate.a, 1.0 if _left > 0.0 and Settings.hints else 0.0, delta * 4.0)
	if _left > 0.0 or not Settings.hints or Stream.viewers > 0:
		return
	_rest -= delta
	if _rest > 0.0 or Engine.get_process_frames() % 10:
		return
	for item: Array in _list():
		if item[1] and not item[0] in _seen:
			_seen.append(item[0])
			Settings.hints_seen = ",".join(_seen)
			Settings.save()
			_text.text = item[2]
			reset_size()
			_left = FOR
			_rest = EVERY
			return
