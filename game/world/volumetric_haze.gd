class_name VolumetricHaze
extends Node
## Niebla volumétrica del valle (decisión 2026-12-11): al amanecer y al atardecer el aire se
## llena de bruma, el sol bajo la atraviesa y el cristal, los árboles y la casucha le recortan
## rayos de luz; los hechizos (sus luces) la tiñen de su color al pasar.
##
## Calidad en Opciones (`Settings.fog_quality`), pensada para la Steam Deck:
## - Alta: rejilla de 64x64x64 con filtro y una bruma finísima todo el día (los hechizos dejan
##   halo también a mediodía).
## - Baja: rejilla de 40x40x40 sin filtro y sólo al amanecer y al atardecer; el resto del día la
##   niebla volumétrica está apagada (coste cero).
## - No: nunca.
## La rejilla no depende de la resolución de pantalla, así que el coste es fijo.

## Ventanas del día con bruma: [inicio, pico, fin] en `DayNight.time_of_day`.
const DAWN: Vector3 = Vector3(0.2, 0.265, 0.36)
const DUSK: Vector3 = Vector3(0.64, 0.745, 0.8)
const PEAK_DENSITY: float = 0.018
## Bruma de fondo con calidad Alta (fuera del amanecer y del atardecer).
const BASE_DENSITY_HIGH: float = 0.0012
## [lado de la rejilla, profundidad, filtro, alcance en m] por calidad (1 baja, 2 alta).
const QUALITY: Array[Array] = [[0, 0, false, 0.0], [40, 40, false, 110.0], [64, 64, true, 150.0]]

var _env: Environment
var _day: DayNight
var _quality: int = -1


func setup(env: Environment, day: DayNight) -> void:
	_env = env
	_day = day
	_env.volumetric_fog_anisotropy = 0.7
	_env.volumetric_fog_ambient_inject = 0.2
	_env.volumetric_fog_gi_inject = 0.0
	_env.volumetric_fog_sky_affect = 0.0
	_env.volumetric_fog_detail_spread = 2.0
	_env.volumetric_fog_temporal_reprojection_enabled = true
	_env.volumetric_fog_temporal_reprojection_amount = 0.85
	Settings.changed.connect(_apply_quality)
	_apply_quality()


func _apply_quality() -> void:
	var q: int = clampi(Settings.fog_quality, 0, 2)
	if OS.get_cmdline_user_args().has("--no-haze"):
		q = 0
	if q == _quality:
		return
	_quality = q
	var cfg: Array = QUALITY[q]
	if q > 0:
		RenderingServer.environment_set_volumetric_fog_volume_size(cfg[0], cfg[1])
		RenderingServer.environment_set_volumetric_fog_filter_active(cfg[2])
		_env.volumetric_fog_length = cfg[3]
	_update()


func _process(_delta: float) -> void:
	_update()


## 0..1: cuánta bruma toca a esta hora (campana suave en cada ventana).
static func strength_at(t: float) -> float:
	return maxf(_bell(t, DAWN), _bell(t, DUSK))


static func _bell(t: float, w: Vector3) -> float:
	if t <= w.x or t >= w.z:
		return 0.0
	if t < w.y:
		return smoothstep(w.x, w.y, t)
	return 1.0 - smoothstep(w.y, w.z, t)


func _update() -> void:
	if _env == null or _day == null:
		return
	var k: float = strength_at(_day.time_of_day)
	var base: float = BASE_DENSITY_HIGH if _quality == 2 else 0.0
	var density: float = 0.0 if _quality == 0 else maxf(base, PEAK_DENSITY * k)
	var on: bool = density > 0.0001
	if _env.volumetric_fog_enabled != on:
		_env.volumetric_fog_enabled = on
	if not on:
		return
	_env.volumetric_fog_density = density
	# Bruma del color del cielo de esa hora (rosa y naranja al amanecer, ámbar al atardecer).
	var tint: Color = _env.fog_light_color
	_env.volumetric_fog_albedo = Color(1, 1, 1).lerp(tint, 0.6)
