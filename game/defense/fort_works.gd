class_name FortWorks
extends Node3D
## La obra a la vista: al construir o mejorar algo, un sello se dibuja en el suelo, las piedras
## suben del patio en espiral y se van encajando y, con la última, todo se asienta de golpe con un
## fogonazo, polvo y chispas. Lo que se levanta (torreta, runa, puerta o torre) anima sus piezas con
## el mismo reloj (`SEC`, `LAND`). Un solo juego de efectos: si se compra otra cosa, se muda allí.

const CIRCLE: Shader = preload("res://fx/hd/hd_magic_circle.gdshader")
const BEAM: Shader = preload("res://defense/beacon.gdshader")
const TICK_SFX: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_hit_rock_01.ogg"),
	preload("res://audio/sfx/sfx_hit_rock_02.ogg"),
	preload("res://audio/sfx/sfx_hit_rock_03.ogg"),
]
const RISE_SFX: AudioStream = preload("res://audio/sfx/sfx_mana_column_01.ogg")
const LAND_SFX: AudioStream = preload("res://audio/sfx/sfx_stone_titan_impact_02.ogg")
## Lo que dura la obra y el momento (0..1) en que todo se asienta.
const SEC: float = 1.7
const LAND: float = 0.72
const BLOCKS: int = 26
const TICKS: int = 5
const C_STONE := Color("#a897b4")

var _t: float = -1.0
var _radius: float = 1.5
var _height: float = 2.0
var _landed: bool = false
var _haze: float = 1.0
var _ticks: int = 0
var _seal: MeshInstance3D
var _seal_mat: ShaderMaterial
var _beam: MeshInstance3D
var _beam_mat: ShaderMaterial
var _blocks: MultiMeshInstance3D
var _motes: GPUParticles3D
var _sparks: GPUParticles3D
var _light: OmniLight3D
var _seeds: Array[Vector4] = []
var _horde: Horde


func setup(horde: Horde) -> void:
	_horde = horde
	_seal = HdFx.quad(CIRCLE, 2.0, 1)
	_seal.layers = 1
	_seal.rotation.x = -PI * 0.5
	_seal.position.y = 0.2
	_seal_mat = _seal.material_override as ShaderMaterial
	_seal_mat.set_shader_parameter("rune_seed", 21.0)
	_seal_mat.set_shader_parameter("ink_alpha", 0.3)
	add_child(_seal)
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 24
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	_beam = MeshInstance3D.new()
	_beam.mesh = tube
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = BEAM
	_beam_mat.set_shader_parameter("tall", 1.0)
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	# Sillares, como los de la muralla.
	var brick := BoxMesh.new()
	brick.size = Vector3(0.78, 0.42, 0.5)
	mm.mesh = brick
	mm.instance_count = BLOCKS
	_blocks = MultiMeshInstance3D.new()
	_blocks.multimesh = mm
	var stone := ShaderMaterial.new()
	stone.shader = Fortress.TOON
	stone.set_shader_parameter("use_vertex_color", false)
	stone.set_shader_parameter("albedo", C_STONE)
	stone.set_shader_parameter("rim", 0.3)
	_blocks.material_override = stone
	_blocks.custom_aabb = AABB(Vector3(-14, -2, -14), Vector3(28, 24, 28))
	add_child(_blocks)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i: int in BLOCKS:
		_seeds.append(Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var cols := PackedColorArray(
		[Color(2.2, 1.8, 1.1), Color(1.6, 1.0, 0.45), Color(0.8, 0.35, 0.1)]
	)
	_motes = HdFx.embers(40, 0.16, cols)
	_motes.emitting = false
	_motes.lifetime = 1.0
	add_child(_motes)
	_sparks = HdFx.sparks(44, 9.0, 0.06, cols)
	add_child(_sparks)
	_light = OmniLight3D.new()
	_light.shadow_enabled = false
	add_child(_light)
	visible = false


## Obra en `at`, de `radius` de ancho y `height` de alto. Sin `own_seal`, el sello
## ya lo pone la obra.
func play(at: Vector3, radius: float, height: float, color: Color, own_seal: bool = true) -> void:
	global_position = at
	_radius = radius
	_height = height
	_t = 0.0
	_landed = false
	_ticks = 0
	visible = true
	_seal.visible = own_seal
	# Una columna ancha tapa lo que hay dentro: cuanto más grande, más tenue.
	_haze = clampf(1.8 / radius, 0.16, 1.0)
	(_seal.mesh as QuadMesh).size = Vector2.ONE * radius * 3.4
	_seal_mat.set_shader_parameter("color", color)
	_seal_mat.set_shader_parameter("color_hot", color.lightened(0.6))
	_beam_mat.set_shader_parameter("tint", color)
	_light.light_color = color.lightened(0.2)
	_light.omni_range = 4.0 + radius * 3.0
	_light.position.y = height * 0.5
	var pm: ParticleProcessMaterial = _motes.process_material
	pm.emission_sphere_radius = radius
	pm.gravity = Vector3(0, 3.0, 0)
	_motes.emitting = true
	(_sparks.process_material as ParticleProcessMaterial).emission_sphere_radius = radius * 0.7
	_sparks.position.y = height * 0.3
	AudioDirector.play_sfx(RISE_SFX, -9.0, 1.25)
	_pose(0.0)


## Aún se está montando: el cartel de la siguiente mejora espera a que se asiente.
func busy() -> bool:
	return _t >= 0.0 and not _landed


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	var k: float = _t / SEC
	if _ticks < TICKS and k > 0.16 + LAND * 0.75 * float(_ticks) / float(TICKS):
		# Piedra a piedra, cada golpe un poco más agudo.
		AudioDirector.play_sfx(TICK_SFX[_ticks % 3], -11.0, 1.0 + 0.09 * float(_ticks))
		_ticks += 1
	if not _landed and k >= LAND:
		_land()
	if k >= 1.6:
		_t = -1.0
		visible = false
		return
	_pose(k)


func _land() -> void:
	_landed = true
	_motes.emitting = false
	_sparks.restart()
	AudioDirector.play_sfx(LAND_SFX, -6.0, clampf(1.5 - _radius * 0.08, 0.8, 1.4))
	ScreenDistortion.shock(global_position + Vector3.UP * 0.5, _radius * 3.0, 0.35, 0.5)
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		_horde.dust(
			global_position + Vector3(cos(a), 0.05, sin(a)) * _radius * 1.1, 0.5 + _radius * 0.18
		)
	var near: float = _horde.player_position().distance_to(global_position)
	if near < 22.0:
		_horde._shake(0.28 * (1.0 - near / 22.0))


func _pose(k: float) -> void:
	var after: float = maxf(0.0, k - LAND) / 0.6
	var glow: float = exp(-after * 4.0) if _landed else 0.0
	_seal_mat.set_shader_parameter("appear", smoothstep(0.0, 0.3, k))
	_seal_mat.set_shader_parameter("spin", k * 2.4)
	_seal_mat.set_shader_parameter("flash", glow)
	_seal_mat.set_shader_parameter("intensity", 0.85)
	_seal_mat.set_shader_parameter("fade", 1.0 - smoothstep(0.35, 1.2, after))
	# La columna sube con la obra y, al asentarse, se abre y se apaga.
	var tall: float = (_height * 1.5 + 2.0) * smoothstep(0.05, LAND, k) + glow * 2.0
	_beam.scale = Vector3(
		_radius * (1.05 + after * 0.5), maxf(tall, 0.01), _radius * (1.05 + after * 0.5)
	)
	_beam.position.y = tall * 0.5
	_beam_mat.set_shader_parameter(
		"power", (0.5 * smoothstep(0.0, 0.3, k) * (1.0 - after) + glow * 1.3) * _haze
	)
	_beam.visible = after < 1.0
	_light.light_energy = 1.4 * smoothstep(0.0, 0.3, k) * maxf(0.0, 1.0 - after) + glow * 4.0
	_blocks.visible = k < LAND + 0.06
	if _blocks.visible:
		for i: int in BLOCKS:
			_blocks.multimesh.set_instance_transform(i, _block(i, k))


## Cada piedra sale de lejos, sube girando alrededor y se mete en la obra, unas antes que otras.
func _block(i: int, k: float) -> Transform3D:
	var s: Vector4 = _seeds[i]
	var start: float = 0.02 + 0.3 * float(i) / float(BLOCKS)
	var u: float = clampf((k - start) / (LAND - 0.3), 0.0, 1.0)
	var ease_u: float = u * u * (3.0 - 2.0 * u)
	var a: float = TAU * s.x + ease_u * (3.2 + s.y * 1.6)
	var r: float = lerpf(_radius * (2.0 + s.z * 0.8), _radius * 0.7, ease_u)
	var top: float = _height * (0.12 + 0.8 * float(i) / float(BLOCKS))
	var y: float = lerpf(-0.2, top, ease_u) + sin(u * PI) * (0.5 + _height * 0.22)
	var size: float = (0.3 + 0.35 * s.w) * clampf(_radius * 0.45, 0.8, 2.6)
	size *= smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.9, 1.0, u))
	var spin := Basis.from_euler(Vector3(s.x * 6.0 + u * 7.0, s.y * 6.0 + u * 5.0, 0.0))
	return Transform3D(
		spin.scaled(Vector3.ONE * maxf(size, 0.001)), Vector3(cos(a) * r, y, sin(a) * r)
	)


## 0 antes de `from`, 1 en `to`, pasándose un poco al llegar: para encajar piezas.
static func snap(k: float, from: float, to: float) -> float:
	var u: float = clampf((k - from) / (to - from), 0.0, 1.0) - 1.0
	return 1.0 + 2.7 * u * u * u + 1.7 * u * u
