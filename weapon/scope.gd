class_name Scope
extends Node3D
## The glass at the back of a scope: a second, narrow camera shows what is far away, while you look through it.

const AT := Vector3(-0.268, 0.1515, 0)
const ZOOM := 5.5                       # degrees from top to bottom

var _view := SubViewport.new()
var _cam := Camera3D.new()
var _glass := MeshInstance3D.new()
var _mat := ShaderMaterial.new()
var _weapon: Weapon
var _drift := Vector2.ZERO
var _breath := 1.0                      # how long you can keep it still
var _held := 0.0
var _time := 0.0


func setup(weapon: Weapon) -> void:
	_weapon = weapon
	_view.size = Vector2i(640, 640)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.msaa_3d = Viewport.MSAA_2X
	_view.positional_shadow_atlas_size = 0
	_view.audio_listener_enable_3d = false
	add_child(_view)
	_view.add_child(_cam)
	_cam.fov = ZOOM
	_cam.near = 0.8
	_cam.cull_mask = 0xFFFFF & ~(4 | 8)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.0445, 0.0445)
	_glass.mesh = quad
	_mat.shader = preload("res://weapon/scope.gdshader")
	_mat.set_shader_parameter("seen", _view.get_texture())
	_glass.material_override = _mat
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glass.layers = 4
	add_child(_glass)
	_glass.position = AT + Vector3(-0.0025, 0, 0)
	_glass.basis = Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)       # towards the eye


## Where it points, with the sway.
func ahead() -> Vector3:
	var cam := _weapon.player.camera
	return (cam.global_basis * Basis.from_euler(Vector3(_drift.y, _drift.x, 0)) * Vector3.FORWARD).normalized()


func show_through(aim: float, delta: float) -> void:
	var on := aim > 0.35
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	_mat.set_shader_parameter("open", smoothstep(0.35, 1.0, aim))
	if not on:
		_breath = minf(1.0, _breath + delta * 0.3)
		_held = 0.0
		return
	var holding := Input.is_physical_key_pressed(KEY_SHIFT) and _breath > 0.0
	_breath = clampf(_breath + delta * (-0.22 if holding else 0.12), 0.0, 1.0)
	_held = move_toward(_held, 1.0 if holding else 0.0, delta * 4.0)
	_time += delta * lerpf(1.0, 0.35, _held)
	var moving := Vector2(_weapon.player.velocity.x, _weapon.player.velocity.z).length()
	var much := lerpf(0.0042, 0.0005, _held) * (1.0 + moving * 1.2) * (0.55 if _weapon.player.low() else 1.0) * (1.0 + (0.6 if _breath < 0.15 and not holding else 0.0))
	_drift = Vector2(sin(_time * 0.9) + 0.4 * sin(_time * 2.3 + 1.0), sin(_time * 1.3 + 2.0) * 0.8 + 0.35 * sin(_time * 2.9)) * much
	_cam.global_transform = Transform3D(Basis.looking_at(ahead(), Vector3.UP if absf(ahead().y) < 0.98 else Vector3.RIGHT), _weapon.player.camera.global_position)
	_mat.set_shader_parameter("off", _drift * 14.0)
