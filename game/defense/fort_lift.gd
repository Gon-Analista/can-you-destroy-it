class_name FortLift
extends Node3D
## La runa de salto del patio: al pisarla, lanza al mago a la azotea del cristal. Así se llega a
## defenderlo sin gastar la noche en volar.

const CIRCLE: Shader = preload("res://fx/hd/hd_magic_circle.gdshader")
const BEAM: Shader = preload("res://defense/beacon.gdshader")
const JUMP_SFX: AudioStream = preload("res://audio/sfx/sfx_double_jump_01.ogg")
const C_RUNE := Color("#7cf0ff")
const RADIUS: float = 1.25
const BEAM_H: float = 7.0
## Lo que sube por encima de la azotea y a qué distancia del centro deja al mago.
const OVER: float = 1.6
const LAND_R: float = 5.0

var _mat: ShaderMaterial
var _beam_mat: ShaderMaterial
var _flash: float = 0.0
var _t: float = 0.0
## Mientras sube: se le lleva hacia dentro en cuanto pasa las almenas.
var _rider: Player
var _ride_t: float = 0.0


func _ready() -> void:
	var circle: MeshInstance3D = HdFx.quad(CIRCLE, RADIUS * 2.6, 1)
	circle.layers = 1
	circle.rotation.x = -PI * 0.5
	circle.position.y = 0.16
	_mat = circle.material_override as ShaderMaterial
	_mat.set_shader_parameter("color", C_RUNE)
	_mat.set_shader_parameter("color_hot", Color.WHITE)
	_mat.set_shader_parameter("rune_seed", 9.0)
	_mat.set_shader_parameter("ink_alpha", 0.4)
	add_child(circle)
	var tube := CylinderMesh.new()
	tube.top_radius = RADIUS * 0.8
	tube.bottom_radius = RADIUS * 0.8
	tube.height = BEAM_H
	tube.radial_segments = 16
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = BEAM
	_beam_mat.set_shader_parameter("tint", C_RUNE)
	_beam_mat.set_shader_parameter("tall", BEAM_H)
	var beam := MeshInstance3D.new()
	beam.mesh = tube
	beam.material_override = _beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position.y = BEAM_H * 0.5
	add_child(beam)


func _physics_process(delta: float) -> void:
	if _rider:
		_carry(delta)
		return
	var p: Player = get_tree().get_first_node_in_group(&"player") as Player
	if p == null or not p.is_on_floor():
		return
	var d: Vector3 = p.global_position - global_position
	if Vector2(d.x, d.z).length() < RADIUS and absf(d.y) < 0.8:
		launch(p)


func launch(p: Player) -> void:
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	_rider = p
	_ride_t = 0.0
	_flash = 1.0
	p.velocity = Vector3.UP * sqrt(2.0 * g * (FortLayout.KEEP_H + OVER))
	p.global_position.y += 0.1
	AudioDirector.play_sfx(JUMP_SFX, -1.0, 0.7)


func _carry(delta: float) -> void:
	_ride_t += delta
	var p: Vector3 = _rider.global_position
	if p.y > FortLayout.KEEP_H + 0.3:
		var flat := Vector3(p.x, 0.0, p.z)
		var to: Vector3 = flat.normalized() * LAND_R
		var next: Vector3 = flat.move_toward(to, delta * 9.0)
		_rider.global_position = Vector3(next.x, p.y, next.z)
	if _ride_t > 0.4 and (_rider.is_on_floor() or _rider.velocity.y < -6.0) or _ride_t > 4.0:
		_rider = null


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 2.0)
	_mat.set_shader_parameter("spin", _t * 0.5)
	_mat.set_shader_parameter("flash", _flash)
	_beam_mat.set_shader_parameter("power", 0.45 + 0.1 * sin(_t * 2.5) + _flash)
