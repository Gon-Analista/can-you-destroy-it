class_name SpellCinema
extends CanvasLayer
## La "toma de cine" de los hechizos grandes, a pantalla completa (`spell_cinema.gdshader`),
## por encima del valle, la magia y las manos y por debajo del HUD:
##
## - **Carga**: mientras cargas un combinado, el valle se oscurece y se apaga hacia los bordes y
##   del orbe salen rayos de luz que crecen con cada etapa (el hechizo es el sol de la escena).
## - **Impacto** de un combinado: rayos que estallan desde el golpe y giran, onda de choque que
##   deforma la imagen y tinte del color del hechizo. Si sale cargado (`SpellHit.fx_scale`), antes
##   va el **fotograma de tinta**: una ráfaga como los golpes de anime (destello al rojo blanco,
##   tinta sobre papel con sombras macizas, líneas de velocidad y círculo de runas, e invertido),
##   con zoom de golpe, temblor, aberración cromática y un tirón de la cámara.
## - **Apoteosis** (nivel 12, `SpellHit.apotheosis`): la carga apaga casi todo el valle y sus rayos
##   son prismáticos; el golpe tiene seis fotogramas de tinta (uno del color del hechizo), un
##   círculo que crece en cada uno y rayos de arco iris que duran más.
##
## Con "reducir destellos" no hay fotograma de tinta y lo demás baja (`HdFx.flash_scale`). Todo
## va en tiempo real: sigue aunque el hit-stop congele el juego. Sin nada activo, la capa se
## esconde (cero coste).

const SHADER: Shader = preload("res://fx/hd/spell_cinema.gdshader")

## Duración de cada fotograma de tinta (s reales).
const INK_STEP: float = 0.055
## Fases de cada ráfaga de tinta (valores del parámetro `ink` del shader): 2 = destello, 1 = tinta
## sobre papel, -1 = invertido, 3 = papel del color del hechizo.
const INK_FULL: Array[int] = [2, 1, -1]
const INK_SHORT: Array[int] = [1]
const INK_APOTHEOSIS: Array[int] = [2, 1, -1, 3, -1, 1]
## El cañón del castillo: la más larga.
const INK_BLAST: Array[int] = [2, -1, 1, 3, -1, 2, 1, -1]
## Zoom de golpe al empezar la tinta (fracción) y lo que tarda en volver (s reales).
const PUNCH: float = 0.07
const PUNCH_APOTHEOSIS: float = 0.12
const PUNCH_SEC: float = 0.3
## Temblor de la imagen en cada fotograma de tinta (fracción de pantalla).
const JITTER: float = 0.005
## Aberración cromática del golpe (fracción de pantalla) y lo que dura (s reales).
const CHROMA: float = 0.007
const CHROMA_SEC: float = 0.45
## Un fotograma de tinta como mucho cada tanto (las lluvias y haces dan varios golpes).
const INK_COOLDOWN: float = 1.2
## `fx_scale` a partir del que un combinado se considera cargado (fotograma de tinta).
const INK_MIN_STRENGTH: float = 0.4
## Los combinados pesados (del cielo, del suelo, la Supernova) tienen tinta con poca carga; el
## Cañón Orbital, siempre.
const INK_HEAVY_STRENGTH: float = 0.12
const HEAVY: Array[int] = [
	SpellRecipe.Delivery.SKY,
	SpellRecipe.Delivery.GROUND,
	SpellRecipe.Delivery.NOVA,
	SpellRecipe.Delivery.MAGNET
]
## Fotograma corto (sólo el de papel) de golpes resonantes de una mano a nivel alto, como mucho
## cada tanto (s).
const SHORT_INK_COOLDOWN: float = 2.5
const SHORT_INK_LEVEL: int = 6
## Lo que dura cada parte del golpe (s reales).
const RAYS_SEC: float = 1.3
const SHOCK_SEC: float = 0.65
const WASH_SEC: float = 0.9

## Cámara del valle (para llevar el punto de impacto a la pantalla) y manos (`WizardHands`, para
## el orbe de la carga; sin tipo porque usa autoloads y los tests `--script` no lo compilarían).
var camera: Camera3D
var hands: CanvasLayer
## `SpellCaster` (sin tipo, como `hands`): para saber si la carga en curso es de Apoteosis.
var caster: Node
## De dónde salen los rayos de una carga que no va en las manos (fracción de pantalla; INF = manos).
var focus_uv := Vector2.INF
## Falso: no hace nada (capturas de antes/ahora con `--no-cinema`).
var enabled: bool = true

var _rect: ColorRect
var _mat: ShaderMaterial
var _clock: float = 0.0

var _focus: float = 0.0
var _focus_target: float = 0.0
var _charge_color: Color = Color(1.0, 0.85, 0.6)
var _charging: bool = false
var _full_pulse: float = 0.0

## Edad de cada parte del golpe en curso (-1 = apagada).
var _impact_age: float = -1.0
var _impact_k: float = 0.0
var _impact_uv: Vector2 = Vector2(0.5, 0.5)
var _impact_color: Color = Color.WHITE
var _ink_age: float = -1.0
## Tinte del golpe en curso (los de una mano, casi nada).
var _wash_mul: float = 1.0
## Un combinado acaba de salir de las manos: su primer golpe es el grande aunque sea menor (el
## primer tic de un haz).
var _cast_pending: bool = false
## Último golpe pequeño (de una mano o tic de un haz), para no encadenar destellos.
var _last_small: float = -10.0
## Fases de la ráfaga de tinta en curso y la que se está dibujando.
var _ink_seq: Array[int] = []
var _ink_idx: int = 0
var _last_ink: float = -10.0
## La última tinta fue un fotograma corto (una ráfaga entera puede pisarla).
var _last_short: bool = false
var _ink_radius: float = 0.3
## Zoom de golpe y aberración que quedan (0..1, bajan solos).
var _punch: float = 0.0
var _punch_max: float = PUNCH
var _chroma: float = 0.0
## Apoteosis: la carga en curso (rayos prismáticos) y lo que queda del golpe prismático (0..1).
var _charge_prism: bool = false
var _prism: float = 0.0
var _prism_life: float = 1.0


func _ready() -> void:
	layer = 1
	_rect = ColorRect.new()
	_rect.name = "Cinema"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect.material = _mat
	add_child(_rect)
	_rect.visible = false
	var events: Node = get_node_or_null(^"/root/Events")
	if events:
		events.connect(&"spell_impacted", _on_impacted)
		events.connect(&"spell_charge_stage", _on_charge_stage)
		events.connect(&"spell_combine_started", _on_combine_started)
		events.connect(&"spell_cast", _on_cast)
		events.connect(&"geode_broken", _on_geode_broken)
		events.connect(&"crystal_layer_changed", _on_layer_changed)


## Golpe en la pantalla: `uv` (0..1), `strength` 0..1 (lo cargado) e `ink` para el fotograma de
## tinta. Lo usan los impactos y el laboratorio.
func play_impact(
	uv: Vector2,
	color: Color,
	strength: float,
	ink: bool,
	wash_mul: float = 1.0,
	short_ink: bool = false,
	apotheosis: bool = false
) -> void:
	_wash_mul = wash_mul
	_impact_age = 0.0
	_impact_uv = uv
	_impact_color = color
	_impact_k = clampf(strength, 0.0, 1.0)
	if apotheosis:
		_impact_k = 1.0
		_prism = 1.0
		_prism_life = RAYS_SEC * 1.8
	# La aberración crece con el golpe (los de una mano, casi nada).
	_chroma = maxf(_chroma, _impact_k * _impact_k)
	var wait: float = SHORT_INK_COOLDOWN if short_ink else INK_COOLDOWN
	# Una ráfaga entera gana a un fotograma corto reciente (el cambio de capa que provoca el
	# mismo golpe); la Apoteosis no espera nunca.
	var free: bool = _clock - _last_ink >= wait or apotheosis or (_last_short and not short_ink)
	if ink and HdFx.flash_scale >= 0.99 and free:
		_last_ink = _clock
		_last_short = short_ink
		_ink_age = 0.0
		_ink_idx = 0
		_ink_seq = INK_APOTHEOSIS if apotheosis else (INK_SHORT if short_ink else INK_FULL)
		_ink_radius = lerpf(0.26, 0.4, _impact_k)
		_mat.set_shader_parameter("ring_center", uv)
		_ink_frame()
		var paper: Color = Color("#fff6e6").lerp(color, 0.12)
		var dark: Color = Color("#140c1f").lerp(color.darkened(0.85), 0.3)
		_mat.set_shader_parameter("ink_paper", paper)
		_mat.set_shader_parameter("ink_dark", dark)
		_mat.set_shader_parameter("ink_hot", color.lerp(Color.WHITE, 0.2))
		_mat.set_shader_parameter("speed_lines", 0.0 if short_ink else 1.0)
		_punch_max = PUNCH_APOTHEOSIS if apotheosis else PUNCH * (0.5 if short_ink else 1.0)
		_punch = 1.0
		_kick_camera(apotheosis, short_ink)
	_mat.set_shader_parameter("wash_color", color)
	_wake()


## Un disparo que lo tapa todo (el cañón del castillo): la ráfaga de tinta más larga, siempre.
func play_blast(uv: Vector2, color: Color) -> void:
	play_impact(uv, color, 1.0, true, 1.0, false, true)
	if _ink_age >= 0.0:
		_ink_seq = INK_BLAST


## Dónde se ve en la pantalla el punto `at` (fracción).
func screen_uv(at: Vector3) -> Vector2:
	return _screen_uv(at)


## Cada fotograma de la ráfaga cambia el azar de las runas y las líneas, el círculo crece y la
## imagen tiembla (como dibujos distintos, no uno quieto).
func _ink_frame() -> void:
	_mat.set_shader_parameter("ring_seed", randf() * 100.0)
	_mat.set_shader_parameter("ring_radius", _ink_radius * (1.0 + 0.08 * float(_ink_idx)))
	var shake: float = _shake_scale()
	var j := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * JITTER * shake
	_mat.set_shader_parameter("jitter", j if _ink_idx > 0 else Vector2.ZERO)


## El golpe también se siente en la cámara: tirón y zoom de campo de visión (con la sacudida de
## Opciones; sin tipo porque `CameraRig` usa autoloads).
func _kick_camera(apotheosis: bool, short_ink: bool) -> void:
	if camera == null or not camera.has_method(&"punch_fov"):
		return
	var s: float = 1.6 if apotheosis else (0.45 if short_ink else 1.0)
	camera.call(&"punch_fov", -5.0 * s)
	camera.call(&"add_trauma", 0.3 * s)


## Intensidad de la sacudida de Opciones (accesibilidad); 1 si no hay autoload (tests).
func _shake_scale() -> float:
	var settings: Node = get_node_or_null(^"/root/Settings")
	return float(settings.get(&"screen_shake")) if settings else 1.0


## Empieza una carga (o la sigue): `level` 0..1 de lo cargado.
func set_charge(level: float, color: Color) -> void:
	_charging = level >= 0.0
	_charge_color = color
	_focus_target = clampf(level, 0.0, 1.0) if _charging else 0.0
	_wake()


func is_active() -> bool:
	return _rect.visible


func _wake() -> void:
	if not enabled:
		return
	_rect.visible = true
	set_process(true)


func _on_combine_started(recipe: SpellRecipe) -> void:
	if recipe:
		_charge_color = recipe.circle_color
	_charge_prism = (
		caster != null
		and recipe != null
		and int(caster.call(&"charge_level", recipe)) >= ElementDef.APOTHEOSIS_LEVEL
	)


func _on_charge_stage(stage: int, total: int) -> void:
	if stage < 0:
		set_charge(-1.0, _charge_color)
		_charge_prism = false
		return
	var f: float = float(stage) / float(maxi(total, 1)) if total > 0 else 0.0
	set_charge(0.25 + 0.6 * f, _charge_color)
	if total > 0 and stage >= total:
		_full_pulse = 1.0


## Al soltar un combinado (`side` 2 = las dos manos): onda y rayos desde el orbe.
func _on_cast(_tier: SpellTier, side: int) -> void:
	if side < 2:
		return
	_cast_pending = true
	if _impact_age >= 0.0 and _impact_age < 0.3:
		return
	var uv := Vector2(0.5, 0.75)
	if hands:
		var vs: Vector2 = hands.get_viewport().get_visible_rect().size
		uv = (hands.call(&"palm_screen_position", 2) as Vector2) / vs
	play_impact(uv, _charge_color, 0.2 + 0.4 * _focus, false, 0.4)


func _on_impacted(hit: SpellHit) -> void:
	if hit.warmup or hit.echo or not hit.by_player:
		return
	if hit.recipe == null:
		_on_single_hit(hit)
		return
	if hit.minor and not _cast_pending:
		# Tics de haz, gotas de lluvia: un pulso pequeño de vez en cuando.
		if _clock - _last_small >= 0.5:
			_last_small = _clock
			_small_pulse(hit, hit.recipe.circle_color, 0.25, 0.4)
		return
	_cast_pending = false
	# Lo cargado: 0 sin cargar, 1 con el premio de la carga a tope en nivel alto (fx ~1,8).
	var s: float = clampf((hit.fx_scale - 1.0) / 0.8, 0.0, 1.0)
	var color: Color = hit.recipe.circle_color
	var uv := Vector2(0.5, 0.45)
	var seen: bool = false
	if camera and camera.is_inside_tree() and not camera.is_position_behind(hit.position):
		var size: Vector2 = camera.get_viewport().get_visible_rect().size
		uv = camera.unproject_position(hit.position) / size
		seen = uv.x > -0.2 and uv.x < 1.2 and uv.y > -0.2 and uv.y < 1.2
	var k: float = (0.35 + 0.65 * s) * (1.0 if seen else 0.5)
	var need: float = INK_MIN_STRENGTH
	if hit.recipe.orbital:
		need = 0.0
		k = maxf(k, 0.85)
	elif hit.recipe.delivery in HEAVY:
		need = INK_HEAVY_STRENGTH
	if hit.apotheosis:
		# Apoteosis: siempre la ráfaga larga si se ve, aunque salga sin cargar.
		play_impact(uv, color, maxf(k, 0.9), seen, 1.0, false, seen)
		return
	play_impact(uv, color, k, seen and s >= need)


## Una geoda reventada: fotograma de tinta dorado.
func _on_geode_broken(at: Vector3) -> void:
	play_impact(_screen_uv(at), Color("#ffd27a"), 0.7, true)


## Se entra en una capa nueva del cristal: un fotograma corto del color de la capa.
func _on_layer_changed(layer: Resource, index: int) -> void:
	if index <= 0 or layer == null:
		return
	var col: Color = layer.get(&"col_light") if layer.get(&"col_light") != null else Color.WHITE
	play_impact(Vector2(0.5, 0.45), col, 0.5, true, 0.6, true)


func _screen_uv(at: Vector3) -> Vector2:
	if camera == null or not camera.is_inside_tree() or camera.is_position_behind(at):
		return Vector2(0.5, 0.45)
	return camera.unproject_position(at) / camera.get_viewport().get_visible_rect().size


## Golpe de una mano: onda y rayos pequeños que crecen con el nivel (más el resonante), sin tinta
## y casi sin tinte; como mucho uno cada 0,2 s (se disparan muy seguido).
func _on_single_hit(hit: SpellHit) -> void:
	if hit.minor or _clock - _last_small < 0.2 or _impact_age >= 0.0 and _impact_k > 0.45:
		return
	_last_small = _clock
	var k: float = (
		0.1
		+ 0.022 * float(clampi(hit.level, 1, ElementDef.MAX_LEVEL))
		+ (0.2 if hit.resonant else 0.0)
	)
	var col: Color = hit.tier.color_glow if hit.tier else Color.WHITE
	if hit.resonant and hit.apotheosis:
		# Resonante en la Apoteosis: la ráfaga entera (destello, tinta e invertido).
		play_impact(_screen_uv(hit.position), col, maxf(k, 0.6), true, 0.4)
		return
	if hit.resonant and hit.level >= SHORT_INK_LEVEL:
		# Resonante a nivel alto: un fotograma corto de tinta (sin el invertido).
		play_impact(_screen_uv(hit.position), col, k, true, 0.25, true)
		return
	_small_pulse(hit, col, k, 0.25)


func _small_pulse(hit: SpellHit, color: Color, k: float, wash_mul: float) -> void:
	if camera == null or not camera.is_inside_tree() or camera.is_position_behind(hit.position):
		return
	var size: Vector2 = camera.get_viewport().get_visible_rect().size
	var uv: Vector2 = camera.unproject_position(hit.position) / size
	if uv.x < -0.1 or uv.x > 1.1 or uv.y < -0.1 or uv.y > 1.1:
		return
	play_impact(uv, color, k, false, wash_mul)


func _process(delta: float) -> void:
	# Tiempo real sin la escala del hit-stop (y fiel al fotograma fijo de --write-movie).
	var dt: float = minf(delta / maxf(Engine.time_scale, 0.001), 0.1)
	_clock += dt
	var flash: float = HdFx.flash_scale
	# Carga: el foco sube despacio y baja rápido al soltar.
	var rate: float = 3.0 if _focus_target > _focus else 7.0
	_focus = move_toward(_focus, _focus_target, dt * rate)
	_full_pulse = maxf(0.0, _full_pulse - dt * 2.5)
	var rays: float = 0.0
	var rays_center := Vector2(0.5, 0.8)
	var rays_color: Color = _charge_color
	var rays_len: float = 0.35 + 0.35 * _focus
	if _focus > 0.001:
		if focus_uv != Vector2.INF:
			rays_center = focus_uv
		elif hands:
			var vs: Vector2 = hands.get_viewport().get_visible_rect().size
			rays_center = (hands.call(&"palm_screen_position", 2) as Vector2) / vs
		rays = (_focus * (1.0 if _charge_prism else 0.8) + _full_pulse * 0.7) * flash
	var shock_r: float = 0.0
	var shock_s: float = 0.0
	var wash: float = 0.0
	if _impact_age >= 0.0:
		_impact_age += dt
		var a: float = _impact_age
		var k: float = _impact_k
		# Rayos del golpe: estallan, giran y se apagan; ganan a los de la carga.
		# Los pequeños (una mano) duran menos y apenas iluminan.
		var life: float = maxf(RAYS_SEC * (0.35 + 0.65 * k), _prism_life * _prism)
		var rk: float = (
			smoothstep(0.0, 0.06, a) * pow(maxf(0.0, 1.0 - a / life), 1.6) * (0.15 + 1.35 * k)
		)
		if rk * flash > rays:
			rays = rk * flash
			rays_center = _impact_uv
			rays_color = _impact_color.lerp(Color.WHITE, 0.35)
			rays_len = 0.45 + 0.5 * k + 0.35 * _prism
		var sf: float = clampf(a / SHOCK_SEC, 0.0, 1.0)
		shock_r = (1.0 - pow(1.0 - sf, 2.2)) * (0.6 + 0.6 * k)
		shock_s = (1.0 - sf) * (0.15 + 1.15 * k)
		wash = pow(maxf(0.0, 1.0 - a / WASH_SEC), 2.0) * (0.18 + 0.3 * k) * flash * _wash_mul
		if a > maxf(maxf(RAYS_SEC, WASH_SEC), _prism_life * _prism):
			_impact_age = -1.0
			_prism = 0.0
	# Ráfaga de tinta: cada fase dura INK_STEP y se dibuja al menos un fotograma (a pocos fps no se
	# salta ninguna).
	var ink: float = 0.0
	if _ink_age >= 0.0:
		if _ink_age >= INK_STEP:
			_ink_idx += 1
			_ink_age = 0.0
			if _ink_idx < _ink_seq.size():
				_ink_frame()
		if _ink_idx >= _ink_seq.size():
			_ink_age = -1.0
		else:
			ink = float(_ink_seq[_ink_idx])
			_ink_age += dt
	_punch = maxf(0.0, _punch - dt / PUNCH_SEC)
	_chroma = maxf(0.0, _chroma - dt / CHROMA_SEC)
	var prism: float = 1.0 if _charge_prism and _focus > 0.001 else 0.0
	if _impact_age >= 0.0:
		prism = maxf(prism, _prism * clampf(1.0 - _impact_age / maxf(_prism_life, 0.01), 0.0, 1.0))
	_mat.set_shader_parameter("punch", _punch_max * pow(_punch, 2.0) * _shake_scale())
	_mat.set_shader_parameter("chroma", CHROMA * _chroma * flash)
	_mat.set_shader_parameter("prism", prism * flash)
	_mat.set_shader_parameter("hands_shown", 1.0 if hands and hands.visible else 0.0)
	if ink == 0.0:
		_mat.set_shader_parameter("jitter", Vector2.ZERO)
	_mat.set_shader_parameter("focus", _focus * (1.0 if _charge_prism else 0.85))
	_mat.set_shader_parameter("focus_center", rays_center if _focus > 0.001 else Vector2(0.5, 0.5))
	_mat.set_shader_parameter("rays", rays)
	_mat.set_shader_parameter("rays_center", rays_center)
	_mat.set_shader_parameter("rays_color", rays_color)
	_mat.set_shader_parameter("rays_length", rays_len)
	_mat.set_shader_parameter("rays_spin", _clock * 0.9)
	_mat.set_shader_parameter("shock_center", _impact_uv)
	_mat.set_shader_parameter("shock_radius", shock_r)
	_mat.set_shader_parameter("shock_strength", shock_s)
	_mat.set_shader_parameter("wash", wash)
	_mat.set_shader_parameter("ink", ink)
	var idle: bool = (
		_focus <= 0.001
		and _focus_target <= 0.0
		and _impact_age < 0.0
		and _ink_age < 0.0
		and _punch <= 0.0
		and _chroma <= 0.0
	)
	if idle:
		_rect.visible = false
		set_process(false)
