class_name ManaPylon
extends Node3D
## El Pilón de Maná (GDD 4.2): columna de vidrio y bronce donde se entrega lo recogido.
## Se entrega dando de comer al Tragón (CrystalGlutton): le lanzas los cristales con F, los digiere
## y su maná llega por un tubo y cae dentro del vidrio con una gota (cada una una nota más alta de
## la pentatónica): el líquido sube, la superficie se agita, el cristal
## de la cima brilla y el zumbido crece.
## El nivel que se ve es la raíz del progreso real (ver `display_fill`): así los primeros
## minutos ya se notan y las marcas del 10 %, 25 %, 50 %, 75 % y 100 % quedan repartidas.

const GLASS_SHADER: Shader = preload("res://pylon/pylon_glass.gdshader")
const SHELL_SHADER: Shader = preload("res://pylon/pylon_glass_shell.gdshader")
const TOON_SHADER: Shader = preload("res://fx/toon.gdshader")
const SHARD_SHADER: Shader = preload("res://crystal/shard.gdshader")
## Modelos de Blender del Pilón (`tools/blender/machines.py`).
const MODEL: PackedScene = preload("res://pylon/models/pylon.glb")
const DROP_SFX: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_mana_drop_01.ogg"),
	preload("res://audio/sfx/sfx_mana_drop_02.ogg"),
	preload("res://audio/sfx/sfx_mana_drop_03.ogg"),
]
const HUM_SFX: AudioStream = preload("res://audio/sfx/amb_pylon_hum_loop.ogg")
const MILESTONE_SFX: AudioStream = preload("res://audio/sfx/sfx_pylon_milestone_01.ogg")
const MARKS: PackedFloat32Array = [0.1, 0.25, 0.5, 0.75, 1.0]
## Pentatónica de La en semitonos: cada gota seguida sube una nota (como la racha del cristal).
const DROP_LADDER: PackedInt32Array = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]
const GLASS_RADIUS: float = 1.0
const GLASS_HEIGHT: float = 5.0
const GLASS_BASE: float = 0.85
## Por donde cae el maná del tubo (el tubo está en `tools/blender/glutton.py`).
const POUR_AT := Vector3(0.66, 3.3, -0.16)

var _glass_mat: ShaderMaterial
var _shown_fill: float = 0.0
var _wave: float = 0.0
var _pulse: float = 0.0
var _crown_crystal: MeshInstance3D
var _crown_mat: ShaderMaterial
var _mark_rings: Array[MeshInstance3D] = []
var _mark_lit_mat: StandardMaterial3D
var _light: OmniLight3D
var _hum: AudioStreamPlayer3D
var _drop_player: AudioStreamPlayer3D
var _drop_random: AudioStreamRandomizer
var _accent: AudioStreamPlayer
var _splash: GPUParticles3D
var _glutton: CrystalGlutton
var _chain: int = 0
var _chain_timer: float = 0.0
var _t: float = 0.0
var _last_ratio: float = 0.0
var _night: float = 0.0
var _drop_gap: float = 0.0
## Chorro de maná que cae del tubo dentro del vidrio.
var _pour: MeshInstance3D
var _pour_t: float = 0.0
## Rama del Pilón: rayos al cristal (Resonancia del Pilón) y celebración de los hitos.
var _resonance: PylonResonance


func _ready() -> void:
	add_to_group(&"mana_pylon")
	add_to_group(&"night_listeners")
	_build_body()
	_build_glass()
	_build_crown()
	_build_pour()
	_glutton = CrystalGlutton.new()
	_glutton.name = "Glutton"
	_glutton.pylon = self
	_glutton.position = WorldLayout.GLUTTON_LOCAL
	_glutton.rotation.y = deg_to_rad(WorldLayout.GLUTTON_YAW_DEG)
	add_child(_glutton)
	_resonance = PylonResonance.new()
	_resonance.name = "Resonance"
	_resonance.pylon = self
	add_child(_resonance)
	_build_fx()
	_build_audio()
	Events.pylon_changed.connect(_on_pylon_changed)
	_last_ratio = GameState.progression.pylon_ratio()
	_shown_fill = display_fill(_last_ratio)
	_apply_fill()
	_update_marks(_last_ratio)


func set_night(k: float) -> void:
	_night = k


## Altura visible del maná (0..1) para un progreso real (0..1): raíz cuadrada, con un charco
## mínimo para que el Pilón nunca se vea vacío del todo.
static func display_fill(ratio: float) -> float:
	return lerpf(0.02, 1.0, sqrt(clampf(ratio, 0.0, 1.0)))


## Si un progreso real (0..1) ya llega a la marca `i` (con margen para el redondeo).
static func mark_reached(ratio: float, i: int) -> bool:
	return ratio + 1e-6 >= MARKS[i]


## Marcas ya alcanzadas (0..5) con un progreso real: lo que ha cambiado en el valle.
static func marks_reached(ratio: float) -> int:
	var n: int = 0
	for i: int in MARKS.size():
		if mark_reached(ratio, i):
			n += 1
	return n


## El cristal flotante de la cima (de donde sale el rayo de la Resonancia del Pilón).
func crown_position() -> Vector3:
	return _crown_crystal.global_position


## Rama del Pilón (rayos e hitos).
func resonance() -> PylonResonance:
	return _resonance


## Late y brilla (al cargar o disparar el rayo, en los hitos).
func pulse(amount: float) -> void:
	_pulse = maxf(_pulse, amount)
	_wave = minf(1.0, _wave + amount * 0.1)


## Punto por el que entran los fragmentos (la boca, sobre el vidrio).
func mouth_position() -> Vector3:
	return global_position + Vector3.UP * (GLASS_BASE + GLASS_HEIGHT + 0.6)


func _process(delta: float) -> void:
	_t += delta
	_drop_gap = maxf(0.0, _drop_gap - delta)
	var target: float = display_fill(GameState.progression.pylon_ratio())
	_shown_fill = lerpf(_shown_fill, target, 1.0 - exp(-delta * 3.0))
	_wave = maxf(0.0, _wave - delta * 1.5)
	_pulse = maxf(0.0, _pulse - delta * 3.0)
	_apply_fill()
	_update_pour(delta)
	# El cristal de la cima flota, gira y late con cada entrega.
	_crown_crystal.position.y = GLASS_BASE + GLASS_HEIGHT + 1.55 + sin(_t * 1.3) * 0.12
	_crown_crystal.rotation.y = floor(_t * 12.0) / 12.0 * 0.6
	_crown_crystal.scale = Vector3.ONE * (1.0 + _pulse * 0.25)
	# De noche el Pilón alumbra el valle (GDD 4.2).
	_light.light_energy = (0.8 + _shown_fill * 2.5 + _pulse * 3.0) * (1.0 + _night * 1.5)
	_light.omni_range = lerpf(9.0, 22.0, _night)
	_chain_timer = maxf(0.0, _chain_timer - delta)
	if _chain_timer <= 0.0:
		_chain = 0
	# El zumbido crece con el maná y con lo que estás entregando ahora mismo.
	_hum.volume_db = lerpf(-22.0, -8.0, _shown_fill) + _pulse * 4.0
	_hum.pitch_scale = 1.0 + _pulse * 0.03


## El Tragón: se come los cristales y le manda su maná.
func glutton() -> CrystalGlutton:
	return _glutton


## Pantalla de carga: el Tragón se come un fragmento de cada tamaño (sin entregar nada).
func warm_up() -> void:
	_glutton.warm_up()
	pour()
	_splash.restart()


## Empieza a caer maná del tubo del Tragón (se ve el chorro dentro del vidrio un momento).
func pour() -> void:
	_pour_t = 0.35


func _update_pour(delta: float) -> void:
	_pour_t = maxf(0.0, _pour_t - delta)
	var low: float = GLASS_BASE + GLASS_HEIGHT * _shown_fill
	var tall: float = POUR_AT.y - low
	_pour.visible = _pour_t > 0.0 and tall > 0.05
	if not _pour.visible:
		return
	var thick: float = smoothstep(0.0, 0.15, _pour_t) * (0.9 + 0.2 * sin(_t * 31.0))
	_pour.position = Vector3(POUR_AT.x, low + tall * 0.5, POUR_AT.z)
	_pour.scale = Vector3(thick, tall, thick)


## Entra en el Pilón el maná de un cristal digerido.
func receive_mana(type: ShardType) -> void:
	# El maná (con la Pureza) se calcula en un solo sitio: GameState.shard_value. El Pilón suma
	# el valor del fragmento sin Pureza (la esencia que perdió el cristal).
	GameState.deliver(GameState.shard_value(type), type.value)
	_wave = minf(1.0, _wave + 0.35)
	_pulse = 1.0
	_splash.restart()
	var step: int = DROP_LADDER[mini(_chain, DROP_LADDER.size() - 1)]
	_chain += 1
	_chain_timer = 0.6
	# Con el Tragón a tope llegan muchas gotas: una nota cada poco, no un muro de sonido.
	if _drop_gap <= 0.0:
		_drop_gap = 0.09
		_drop_player.pitch_scale = pow(2.0, float(step) / 12.0) * type.pickup_pitch / 1.0
		_drop_player.play()


## Las marcas se celebran en PylonResonance (Events.pylon_milestone); aquí suena la campana y se
## enciende el anillo tallado.
func _on_pylon_changed(_progress: int, ratio: float) -> void:
	for i: int in MARKS.size():
		if not mark_reached(_last_ratio, i) and mark_reached(ratio, i):
			_accent.stream = MILESTONE_SFX
			_accent.play()
	_last_ratio = ratio
	_update_marks(ratio)


func _apply_fill() -> void:
	_glass_mat.set_shader_parameter("fill", _shown_fill)
	_glass_mat.set_shader_parameter("wave", _wave)
	_glass_mat.set_shader_parameter("pulse", _pulse)


func _update_marks(ratio: float) -> void:
	for i: int in MARKS.size():
		if mark_reached(ratio, i):
			_mark_rings[i].material_override = _mark_lit_mat


func _toon() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON_SHADER
	m.set_shader_parameter("rim", 0.3)
	m.set_shader_parameter("gloss_map", 1.0)
	return m


func _build_body() -> void:
	# Peana, costillas de bronce que abrazan el vidrio y corona con garras.
	ModelKit.add(self, MODEL, &"PylonBody", _toon())
	var top: float = GLASS_BASE + GLASS_HEIGHT
	# Colisión: el jugador no atraviesa el Pilón.
	var sb := StaticBody3D.new()
	sb.name = "Collision"
	sb.collision_layer = 1
	sb.collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = 1.5
	shape.height = top + 0.5
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = shape.height * 0.5
	sb.add_child(col)
	add_child(sb)
	# Marcas talladas: anillos que se encienden al alcanzarlas.
	var mark_mat := _toon()
	_mark_lit_mat = StandardMaterial3D.new()
	_mark_lit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark_lit_mat.albedo_color = Color(1.6, 1.3, 0.6)
	for m: float in MARKS:
		var y: float = GLASS_BASE + GLASS_HEIGHT * display_fill(m)
		var ring: MeshInstance3D = ModelKit.add(self, MODEL, &"PylonMark", mark_mat, Vector3.UP * y)
		_mark_rings.append(ring)


func _build_glass() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = GLASS_RADIUS
	mesh.bottom_radius = GLASS_RADIUS
	mesh.height = GLASS_HEIGHT
	mesh.radial_segments = 16
	mesh.rings = 1
	mesh.cap_top = false
	mesh.cap_bottom = false
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	glass.mesh = mesh
	# El cilindro de Godot va centrado: el shader suma media altura para medir desde la base.
	var holder := Node3D.new()
	holder.position.y = GLASS_BASE + GLASS_HEIGHT * 0.5
	add_child(holder)
	holder.add_child(glass)
	_glass_mat = ShaderMaterial.new()
	_glass_mat.shader = GLASS_SHADER
	_glass_mat.set_shader_parameter("height", GLASS_HEIGHT)
	glass.material_override = _glass_mat
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.scale = Vector3(0.92, 1.0, 0.92)
	# Vidrio exterior transparente.
	var shell := MeshInstance3D.new()
	shell.name = "Shell"
	shell.mesh = mesh
	var shell_mat := ShaderMaterial.new()
	shell_mat.shader = SHELL_SHADER
	shell.material_override = shell_mat
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(shell)


func _build_crown() -> void:
	_crown_mat = ShaderMaterial.new()
	_crown_mat.shader = SHARD_SHADER
	_crown_crystal = ModelKit.add(self, MODEL, &"PylonCrown", _crown_mat)
	_crown_crystal.name = "CrownCrystal"
	_crown_crystal.set_instance_shader_parameter("spawn_flash", 0.0)
	_light = OmniLight3D.new()
	_light.name = "Light"
	_light.light_color = Color("#c79bff")
	_light.omni_range = 9.0
	_light.shadow_enabled = false
	_light.position.y = GLASS_BASE + GLASS_HEIGHT + 1.4
	add_child(_light)


func _build_pour() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.08
	mesh.bottom_radius = 0.13
	mesh.height = 1.0
	mesh.radial_segments = 10
	mesh.rings = 1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.25, 0.62, 1.1)
	_pour = MeshInstance3D.new()
	_pour.name = "Pour"
	_pour.mesh = mesh
	_pour.material_override = mat
	_pour.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pour.visible = false
	add_child(_pour)


func _build_fx() -> void:
	_splash = GPUParticles3D.new()
	_splash.name = "Splash"
	_splash.one_shot = true
	_splash.emitting = false
	_splash.amount = 14
	_splash.lifetime = 0.7
	_splash.explosiveness = 0.9
	_splash.fixed_fps = 24
	_splash.local_coords = false
	_splash.position = Vector3.UP * (GLASS_BASE + GLASS_HEIGHT + 0.5)
	_splash.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.3
	pm.direction = Vector3.UP
	pm.spread = 50.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 4.0
	pm.gravity = Vector3(0, -7.0, 0)
	var colors := Gradient.new()
	colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colors.offsets = PackedFloat32Array([0.0, 0.35, 0.7])
	colors.colors = PackedColorArray([Color("#c9f6ff"), Color("#ff7ad9"), Color("#c79bff")])
	var ctex := GradientTexture1D.new()
	ctex.gradient = colors
	pm.color_initial_ramp = ctex
	_splash.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = PixelTextures.star()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	q.material = m
	_splash.draw_pass_1 = q
	add_child(_splash)


func _build_audio() -> void:
	_hum = AudioStreamPlayer3D.new()
	_hum.name = "Hum"
	_hum.bus = &"Ambience"
	_hum.stream = HUM_SFX  # bucle activado en la importación
	_hum.unit_size = 6.0
	_hum.position.y = 3.0
	_hum.autoplay = true
	add_child(_hum)
	_drop_random = SoundTakes.pool(DROP_SFX, 1.0)
	_drop_player = AudioStreamPlayer3D.new()
	_drop_player.bus = &"SFX"
	_drop_player.stream = _drop_random
	_drop_player.unit_size = 14.0
	_drop_player.max_polyphony = 2
	_drop_player.volume_db = -8.0
	_drop_player.position.y = GLASS_BASE + GLASS_HEIGHT
	add_child(_drop_player)
	_accent = AudioStreamPlayer.new()
	_accent.bus = &"SFX"
	add_child(_accent)
