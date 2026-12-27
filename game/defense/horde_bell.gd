class_name HordeBell
extends Node3D
## La campana de la horda: cuelga de una luna de piedra, a un lado del campo. Cada hechizo que le da
## es una campanada y cada campanada llama a una oleada más (`DayDirector.call_wave`): se acumulan
## mientras siga sonando y, cuando calla, salen todas juntas. Vale para acabar antes el día o para
## amontonarlas delante del cañón; a cambio, sueltan más maná.

const PARTS: PackedScene = preload("res://defense/models/warworks.glb")
const CIRCLE: Shader = preload("res://fx/hd/hd_magic_circle.gdshader")
const TOLL_SFX: AudioStream = preload("res://audio/sfx/sfx_bells_peal_01.ogg")
const DEEP_SFX: AudioStream = preload("res://audio/sfx/sfx_resonant_hit_01.ogg")
const DULL_SFX: AudioStream = preload("res://audio/sfx/sfx_crystal_hit_02.ogg")
const GO_SFX: AudioStream = preload("res://audio/sfx/sfx_convergence_release_01.ogg")
const C_CALM := Color("#7cf0ff")
const C_ANGRY := Color("#ff6ad0")
## Hasta dónde (m) de su centro cuenta un golpe, lo que abulta y lo que cuelga.
const EAR: float = 3.6
const BODY_R: float = 2.1
const DROP: float = 2.5
const YAW: float = 0.42
const HINT_SEC: float = 8.0

## Campanadas de hoy (para los tests y el parte).
var tolls: int = 0

var _fort: Fortress
var _director: DayDirector
var _pivot: Node3D
var _clapper: MeshInstance3D
var _runes: StandardMaterial3D
var _seal: ShaderMaterial
var _light: OmniLight3D
var _sparks: GPUParticles3D
var _angle: float = 0.0
var _vel: float = 0.0
var _flash: float = 0.0
var _heat: float = 0.0
var _cool: float = 0.0
var _hinted: float = -INF
var _t: float = 0.0


func setup(fort: Fortress) -> void:
	_fort = fort
	position = FortLayout.BELL
	rotation.y = YAW
	ModelKit.add(self, PARTS, &"BellFrame", fort.toon)
	_runes = StandardMaterial3D.new()
	_runes.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ModelKit.add(self, PARTS, &"BellRunes", _runes)
	_pivot = Node3D.new()
	_pivot.position.y = FortLayout.BELL_HANG
	add_child(_pivot)
	ModelKit.add(_pivot, PARTS, &"Bell", fort.toon)
	_clapper = ModelKit.add(_pivot, PARTS, &"Clapper", fort.glow)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta(&"mother_crystal", fort.target)
	body.position.y = FortLayout.BELL_HANG - DROP
	var c := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = BODY_R
	c.shape = ball
	body.add_child(c)
	add_child(body)
	var seal: MeshInstance3D = HdFx.quad(CIRCLE, 6.4, 1)
	seal.layers = 1
	seal.rotation.x = -PI * 0.5
	seal.position.y = 1.62
	_seal = seal.material_override as ShaderMaterial
	_seal.set_shader_parameter("rune_seed", 44.0)
	_seal.set_shader_parameter("ink_alpha", 0.3)
	add_child(seal)
	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, FortLayout.BELL_HANG - DROP, 2.6)
	_light.omni_range = 13.0
	_light.shadow_enabled = false
	add_child(_light)
	_sparks = HdFx.sparks(46, 11.0, 0.16, PackedColorArray([Color(1.8, 2.2, 2.4), C_CALM]))
	_sparks.position.y = FortLayout.BELL_HANG - DROP
	add_child(_sparks)
	fort.target.struck.connect(_on_struck)
	_paint()


func bind(director: DayDirector) -> void:
	_director = director
	director.unleashed.connect(_on_unleashed)


## Donde hay que apuntar (para el HUD, la lección y los bots).
func heart() -> Vector3:
	return FortLayout.BELL + Vector3.UP * (FortLayout.BELL_HANG - DROP)


## Quedan oleadas que llamar.
func answers() -> bool:
	return _director != null and _director.left() > 0


func _on_struck(hit: SpellHit) -> void:
	if hit.warmup or hit.minor or not hit.by_player:
		return
	if hit.position.distance_to(heart()) < EAR:
		toll(hit.direction)


## Una campanada. `from`: hacia dónde iba el golpe. True si ha llamado a una oleada.
func toll(from: Vector3 = Vector3.BACK) -> bool:
	if _cool > 0.0:
		return false
	_cool = _fort.cfg.toll_sec
	tolls += 1
	var side: float = signf((from * global_basis).x)
	_vel += 3.4 * (side if side != 0.0 else 1.0)
	_flash = 1.0
	_sparks.restart()
	var heard: bool = answers() and _director.call_wave()
	if not heard:
		AudioDirector.play_sfx(DULL_SFX, -4.0, 0.5)
		if _director != null and _director.running and _t - _hinted > HINT_SEC:
			_hinted = _t
			Events.hint.emit(tr("YA NO QUEDAN OLEADAS QUE LLAMAR"), DefenseHud.C_GOLD)
		return false
	# Cada campanada, un poco más aguda: se oye cómo se amontonan.
	var stack: int = _director.pending
	AudioDirector.play_sfx(TOLL_SFX, 0.0, 0.5 + 0.06 * float(stack))
	AudioDirector.play_sfx(DEEP_SFX, -3.0, 0.55 + 0.05 * float(stack))
	ScreenDistortion.shock(heart(), 13.0 + 3.0 * float(stack), 0.6, 0.8)
	return true


func _on_unleashed(count: int) -> void:
	_vel += 5.0
	_flash = 1.0
	AudioDirector.play_sfx(GO_SFX, -1.0, 0.75)
	ScreenDistortion.shock(heart(), 26.0, 0.9, 1.0)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam is CameraRig:
		(cam as CameraRig).add_trauma(0.25 + 0.12 * float(count))


func _process(delta: float) -> void:
	_t += delta
	_cool = maxf(0.0, _cool - delta)
	_flash = maxf(0.0, _flash - delta * 1.7)
	# Péndulo con rozamiento; el badajo va a contrapié.
	var step: float = minf(delta, 0.05)
	_vel += (-_angle * 9.0 - _vel * 0.9) * step
	_angle = clampf(_angle + _vel * step, -0.8, 0.8)
	_pivot.rotation.z = _angle
	_clapper.rotation.z = clampf(-_vel * 0.16, -0.36, 0.36)
	_paint()


func _paint() -> void:
	var stack: int = _director.pending if _director else 0
	_heat = move_toward(_heat, minf(float(stack) / 3.0, 1.0), 0.03)
	var alive: float = 1.0 if answers() or stack > 0 else 0.25
	var beat: float = 0.5 + 0.5 * sin(_t * lerpf(1.8, 9.0, _heat))
	var col: Color = C_CALM.lerp(C_ANGRY, _heat)
	_runes.albedo_color = col * (alive * (0.8 + 0.5 * beat) + _flash * 2.0)
	_light.light_color = col
	_light.light_energy = alive * (0.6 + 0.5 * beat) + _flash * 5.0 + _heat * 1.5
	_seal.set_shader_parameter("color", col)
	_seal.set_shader_parameter("color_hot", Color.WHITE)
	_seal.set_shader_parameter("spin", _t * lerpf(0.3, 1.6, _heat))
	_seal.set_shader_parameter("flash", _flash * 0.8)
	_seal.set_shader_parameter("intensity", alive * 0.8)
