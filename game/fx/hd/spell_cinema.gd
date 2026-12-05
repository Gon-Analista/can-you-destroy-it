class_name SpellCinema
extends CanvasLayer
## La "toma de cine" de los hechizos grandes, a pantalla completa (`spell_cinema.gdshader`),
## por encima del valle, la magia y las manos y por debajo del HUD:
##
## - **Carga**: mientras cargas un combinado, el valle se oscurece y se apaga hacia los bordes y
##   del orbe salen rayos de luz que crecen con cada etapa (el hechizo es el sol de la escena).
## - **Impacto** de un combinado: rayos que estallan desde el golpe y giran, onda de choque que
##   deforma la imagen y tinte del color del hechizo. Si sale cargado (`SpellHit.fx_scale`), antes
##   va el **fotograma de tinta**: dos fotogramas a tinta y papel con un círculo de runas, el
##   segundo invertido, como los golpes de anime.
##
## Con "reducir destellos" no hay fotograma de tinta y lo demás baja (`HdFx.flash_scale`). Todo
## va en tiempo real: sigue aunque el hit-stop congele el juego. Sin nada activo, la capa se
## esconde (cero coste).

const SHADER: Shader = preload("res://fx/hd/spell_cinema.gdshader")

## Duración de cada fotograma de tinta (s reales): el primero normal, el segundo invertido.
const INK_STEP: float = 0.045
## Un fotograma de tinta como mucho cada tanto (las lluvias y haces dan varios golpes).
const INK_COOLDOWN: float = 1.2
## `fx_scale` a partir del que un combinado se considera cargado (fotograma de tinta).
const INK_MIN_STRENGTH: float = 0.4
## Los combinados pesados (del cielo, del suelo, la Supernova) tienen tinta con poca carga; el
## Cañón Orbital, siempre.
const INK_HEAVY_STRENGTH: float = 0.12
const HEAVY: Array[int] = [
	SpellRecipe.Delivery.SKY, SpellRecipe.Delivery.GROUND, SpellRecipe.Delivery.NOVA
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
## 0 = papel, 1 = invertido.
var _ink_phase: int = 0
## Fotograma corto: sólo el de papel, sin el invertido.
var _ink_short: bool = false
var _last_ink: float = -10.0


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
	short_ink: bool = false
) -> void:
	_wash_mul = wash_mul
	_impact_age = 0.0
	_impact_uv = uv
	_impact_color = color
	_impact_k = clampf(strength, 0.0, 1.0)
	var wait: float = SHORT_INK_COOLDOWN if short_ink else INK_COOLDOWN
	if ink and HdFx.flash_scale >= 0.99 and _clock - _last_ink >= wait:
		_last_ink = _clock
		_ink_age = 0.0
		_ink_phase = 0
		_ink_short = short_ink
		_mat.set_shader_parameter("ring_seed", randf() * 100.0)
		_mat.set_shader_parameter("ring_center", uv)
		_mat.set_shader_parameter("ring_radius", lerpf(0.26, 0.4, _impact_k))
		var paper: Color = Color("#fff6e6").lerp(color, 0.12)
		var dark: Color = Color("#140c1f").lerp(color.darkened(0.85), 0.3)
		_mat.set_shader_parameter("ink_paper", paper)
		_mat.set_shader_parameter("ink_dark", dark)
	_mat.set_shader_parameter("wash_color", color)
	_wake()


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


func _on_charge_stage(stage: int, total: int) -> void:
	if stage < 0:
		set_charge(-1.0, _charge_color)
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
	var k: float = 0.1 + 0.022 * float(clampi(hit.level, 1, 11)) + (0.2 if hit.resonant else 0.0)
	var col: Color = hit.tier.color_glow if hit.tier else Color.WHITE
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
		if hands:
			var vs: Vector2 = hands.get_viewport().get_visible_rect().size
			rays_center = (hands.call(&"palm_screen_position", 2) as Vector2) / vs
		rays = (_focus * 0.8 + _full_pulse * 0.7) * flash
	var shock_r: float = 0.0
	var shock_s: float = 0.0
	var wash: float = 0.0
	if _impact_age >= 0.0:
		_impact_age += dt
		var a: float = _impact_age
		var k: float = _impact_k
		# Rayos del golpe: estallan, giran y se apagan; ganan a los de la carga.
		# Los pequeños (una mano) duran menos y apenas iluminan.
		var life: float = RAYS_SEC * (0.35 + 0.65 * k)
		var rk: float = (
			smoothstep(0.0, 0.06, a) * pow(maxf(0.0, 1.0 - a / life), 1.6) * (0.15 + 1.35 * k)
		)
		if rk * flash > rays:
			rays = rk * flash
			rays_center = _impact_uv
			rays_color = _impact_color.lerp(Color.WHITE, 0.35)
			rays_len = 0.45 + 0.5 * k
		var sf: float = clampf(a / SHOCK_SEC, 0.0, 1.0)
		shock_r = (1.0 - pow(1.0 - sf, 2.2)) * (0.6 + 0.6 * k)
		shock_s = (1.0 - sf) * (0.15 + 1.15 * k)
		wash = pow(maxf(0.0, 1.0 - a / WASH_SEC), 2.0) * (0.18 + 0.3 * k) * flash * _wash_mul
		if a > maxf(RAYS_SEC, WASH_SEC):
			_impact_age = -1.0
	# Fotograma de tinta: papel y luego invertido, cada uno INK_STEP y al menos un fotograma
	# dibujado (a pocos fps no se salta ninguno).
	var ink: float = 0.0
	if _ink_age >= 0.0:
		if _ink_age >= INK_STEP and _ink_phase == 0:
			_ink_phase = 2 if _ink_short else 1
			_ink_age = INK_STEP if _ink_short else 0.0
		if _ink_age >= INK_STEP and _ink_phase >= 1:
			_ink_age = -1.0
		else:
			ink = 1.0 if _ink_phase == 0 else -1.0
			_ink_age += dt
	_mat.set_shader_parameter("focus", _focus * 0.85)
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
		_focus <= 0.001 and _focus_target <= 0.0 and _impact_age < 0.0 and _ink_age < 0.0
	)
	if idle:
		_rect.visible = false
		set_process(false)
