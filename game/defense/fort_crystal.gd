class_name FortCrystal
extends Node3D
## El Corazón del castillo: el cristal que flota en la azotea de la torre y al que va toda la
## horda. De él sale el haz que sostiene el escudo. Según lo hieren se pone rojo, tiembla, gira más
## deprisa y suelta esquirlas; si se rompe, el día está perdido. El aguante lo lleva `Fortress`.

const HEART: PackedScene = preload("res://defense/models/heart.glb")
const SHARD: Shader = preload("res://crystal/shard.gdshader")
const GLASS: Shader = preload("res://defense/heart.gdshader")
const BEAM: Shader = preload("res://defense/beacon.gdshader")
const HIT_SFX: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_crystal_hit_02.ogg"),
	preload("res://audio/sfx/sfx_crystal_hit_05.ogg"),
	preload("res://audio/sfx/sfx_crystal_hit_08.ogg"),
]
const BREAK_SFX: AudioStream = preload("res://audio/sfx/sfx_core_crack_01.ogg")
const C_FULL := Color("#1596ff")
const C_LOW := Color("#ff4f5e")
## Lo que se agranda el modelo: tiene que verse por encima de las torres.
const BIG: float = 1.5
const SPLINTERS: int = 6
const SP_VEIN: StringName = &"vein_glow"

var _heart: MeshInstance3D
var _glass: ShaderMaterial
var _halos: Array[MeshInstance3D] = []
var _bits: Array[MeshInstance3D] = []
var _beam: MeshInstance3D
var _beam_mat: ShaderMaterial
var _light: OmniLight3D
var _sparks: GPUParticles3D
var _t: float = 0.0
var _spin: float = 0.0
var _flash: float = 0.0
var _health: float = 1.0
var _shielded: float = 1.0
var _broken: bool = false
var _last_sfx: float = -1.0


func setup(toon: ShaderMaterial) -> void:
	position = Vector3.UP * FortLayout.KEEP_H
	ModelKit.add(self, HEART, &"Altar", toon)
	var skin := ShaderMaterial.new()
	skin.shader = SHARD
	_glass = ShaderMaterial.new()
	_glass.shader = GLASS
	_heart = ModelKit.add(self, HEART, &"Heart", _glass)
	_heart.scale = Vector3.ONE * BIG
	for k: int in 2:
		_halos.append(ModelKit.add(self, HEART, StringName("Halo%d" % k), toon))
	for k: int in SPLINTERS:
		var bit: MeshInstance3D = ModelKit.add(
			self, HEART, StringName("Splinter%d" % (k % 3)), skin
		)
		bit.set_instance_shader_parameter(&"glint_seed", float(k) * 0.17)
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bits.append(bit)
	var tube := CylinderMesh.new()
	var tall: float = FortLayout.DOME_H - FortLayout.CRYSTAL.y - 3.0
	tube.top_radius = 0.75
	tube.bottom_radius = 0.4
	tube.height = tall
	tube.radial_segments = 16
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = BEAM
	# Más alto que el tubo: llega con luz hasta la cúpula.
	_beam_mat.set_shader_parameter("tall", tall * 1.7)
	_beam = MeshInstance3D.new()
	_beam.mesh = tube
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.position = _center() + Vector3.UP * (3.0 + tall * 0.5)
	add_child(_beam)
	_light = OmniLight3D.new()
	_light.omni_range = 15.0
	_light.shadow_enabled = false
	_light.position = _center()
	add_child(_light)
	_sparks = HdFx.sparks(40, 9.0, 0.2, PackedColorArray([Color(1.4, 1.8, 2.2), C_FULL]))
	_sparks.position = _center()
	add_child(_sparks)


static func _center() -> Vector3:
	return FortLayout.CRYSTAL - Vector3.UP * FortLayout.KEEP_H


## Entero otra vez (empieza una noche).
func restore() -> void:
	_broken = false
	_heart.visible = true
	set_health(1.0)


func set_health(k: float) -> void:
	_health = k


func set_shielded(on: bool, delta: float) -> void:
	_shielded = move_toward(_shielded, 1.0 if on else 0.0, delta * 1.6)


func color() -> Color:
	return C_LOW.lerp(C_FULL, smoothstep(0.15, 0.75, _health))


func hit() -> void:
	_flash = 1.0
	if _t - _last_sfx > 0.12:
		_last_sfx = _t
		var s: AudioStream = HIT_SFX[randi() % HIT_SFX.size()]
		AudioDirector.play_sfx(s, -3.0, randf_range(0.45, 0.55))
		_sparks.amount_ratio = 0.35
		_sparks.restart()


## Se ha perdido: estalla.
func shatter() -> void:
	_broken = true
	_heart.visible = false
	_sparks.amount_ratio = 1.0
	_sparks.restart()
	AudioDirector.play_sfx(BREAK_SFX, 2.0, 0.55)


## Un fogonazo (lo acaban de reforzar).
func shine() -> void:
	_flash = 1.6


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 3.2)
	var hurt: float = 1.0 - _health
	_spin += delta * (0.35 + hurt * 1.4)
	var c: Vector3 = _center()
	var shake := Vector3(sin(_t * 71.0), sin(_t * 57.0), sin(_t * 83.0)) * 0.12 * minf(_flash, 1.0)
	_heart.position = c + Vector3.UP * 0.22 * sin(_t * 1.1) + shake
	_heart.rotation.y = _spin
	var tone: Color = color()
	_glass.set_shader_parameter("tone", tone)
	_glass.set_shader_parameter("flash", clampf(_flash, 0.0, 1.0) * 0.8)
	for k: int in _halos.size():
		var s: float = 1.0 if k == 0 else -1.0
		_halos[k].position = c + Vector3.UP * 0.12 * sin(_t * 0.9 + float(k))
		_halos[k].basis = (
			Basis(Vector3.UP, _spin * s * 0.8)
			* Basis(Vector3.RIGHT, 0.42 * s + 0.12 * sin(_t * 0.6 + float(k) * 2.0))
			* Basis(Vector3.UP, _t * (0.7 + 0.3 * float(k)) * -s)
			* Basis.from_scale(Vector3.ONE * BIG * 0.92)
		)
	for k: int in _bits.size():
		var a: float = TAU * float(k) / float(SPLINTERS) - _t * 0.55
		var r: float = (3.1 + 0.4 * sin(_t * 0.8 + float(k) * 1.7)) * (3.0 if _broken else 1.0)
		_bits[k].position = (
			c + Vector3(cos(a) * r, 0.9 * sin(_t * 0.7 + float(k) * 2.1), sin(a) * r)
		)
		_bits[k].rotation = Vector3(_t * 0.6, a, 0.5)
		_bits[k].set_instance_shader_parameter(SP_VEIN, tone)
	_beam.visible = _shielded > 0.01 and not _broken
	_beam_mat.set_shader_parameter("tint", tone.lerp(Color.WHITE, 0.25))
	_beam_mat.set_shader_parameter("power", _shielded * (0.85 + 0.15 * sin(_t * 3.0) + _flash))
	_light.light_color = tone
	_light.light_energy = 0.0 if _broken else 1.3 + 0.2 * sin(_t * 2.0) + _flash * 2.0
