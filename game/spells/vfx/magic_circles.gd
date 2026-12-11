class_name MagicCircles
extends Node3D
## Círculos mágicos con runas de los niveles 6 a 11 de los hechizos (capa de magia HD).
##
## - Hechizos que se cargan (Bola de Fuego, Choque Térmico): mientras cargas salen círculos de
##   las manos y vuelan hacia delante, por la línea hacia donde apuntas, hasta su sitio: cada uno
##   más lejos (`FP_DIST`), así se ven uno tras otro como un túnel que se aleja y no se tapan.
##   Giran en sentidos alternos. Con carga por etapas (`ChargeStages`) cada círculo sale al
##   completar su etapa: se dibuja en un instante, vuela a su sitio y se asienta con un destello,
##   y los que ya estaban laten; con la última (potencia completa) destellan todos, giran más
##   deprisa y sale una onda. Al lanzar, salen disparados hacia delante con el hechizo, destellan
##   y se abren. Si se cancela, se apagan encogiéndose.
## - Hechizos de toque (Chispa, Escarcha): al lanzar sale de la mano un círculo pequeño que gira
##   rápido, vuela unos metros hacia delante y se apaga (dos a nivel 8, tres a nivel 10).
## - Sellos sueltos (`stamp`): un círculo que se dibuja, destella y se apaga donde haga falta: de
##   ellos salen los ecos del Arcano, y tres rodean el pozo de la Gravedad.

const SHADER: Shader = preload("res://fx/hd/hd_magic_circle.gdshader")
const PILLAR_SHADER: Shader = preload("res://fx/hd/hd_pillar.gdshader")
## Columna de luz de los hechizos del cielo: ancho (m) respecto al círculo de abajo y lo que
## tarda en apagarse al soltar (s).
const PILLAR_WIDTH: float = 0.9
const PILLAR_RELEASE_SEC: float = 0.55
const POOL: int = 20
const MAX_CHARGE_CIRCLES: int = 6
## Círculos de carga de las manos: distancia (m) de cada uno a las manos, por la línea hacia el
## blanco, y su radio (m). Cada uno bastante más lejos y un 10 % más grande en pantalla que el
## anterior: se leen como un túnel de aros que se abre hacia el blanco, cada uno por fuera del
## anterior (antes salían todos pegados a las manos y se amontonaban delante de la cara). Sólo
## el primero lleva el dibujo entero; los demás son aros huecos.
## (2026-12-05) Los de fuera son aros finos de órbita y cada uno un 22 % más grande en pantalla:
## separados, se lee un sello limpio con sus órbitas y no un manojo de bandas de runas.
## (2026-12-11) El sexto, sólo en la Apoteosis (nivel 12).
const FP_DIST: PackedFloat32Array = [2.2, 3.6, 5.2, 7.0, 9.0, 11.2]
const FP_SIZE: PackedFloat32Array = [0.55, 1.1, 1.94, 3.18, 4.98, 7.4]
## Distancia de la que salen (las manos) y lo que tardan en volar a su sitio (s).
const FP_LAUNCH_DIST: float = 0.5
const FP_SLIDE_SEC: float = 0.24
## Metros que vuelan hacia delante al soltar (con el hechizo) y los de los círculos de toque.
const RELEASE_TRAVEL: float = 9.0
const MUZZLE_TRAVEL: float = 2.6
## Al encajar un círculo de etapa: tiempo en dibujarse, en asentarse y cuánto más grande llega.
const SNAP_SWEEP: float = 0.07
const SNAP_TIME: float = 0.2
const SNAP_OVERSHOOT: float = 0.25
## Destello del círculo que encaja, latido de los que ya estaban y destello de la potencia
## completa (moderados y menores en los círculos grandes: con el resplandor HDR, un círculo
## grande delante de la cámara se quema a blanco).
const SNAP_FLASH: float = 0.85
const STAGE_PULSE: float = 0.3
const FULL_FLASH: float = 0.5
## Opacidad del contorno de los círculos de carga por etapas (delante del orbe; ver el shader).
const CHARGE_INK: float = 0.85
## Cuánto tarda en apagarse un círculo cancelado (s).
const CANCEL_TIME: float = 0.28
## Onda de la potencia completa: tamaño respecto al primer círculo (sin su rebote), vida (s) y
## destello. Contenida: un círculo cercano a la cámara se hace enorme en pantalla.
const WAVE_SIZE: float = 1.3
const WAVE_LIFE: float = 0.34
const WAVE_FLASH: float = 0.3
## Hechizos del cielo: el círculo de abajo (radio, m) y su altura sobre el blanco; los demás suben
## hasta esta fracción de la altura de la caída.
const SKY_FIRST_SIZE: float = 3.2
## (2026-12-05, "más épicos") Los aros de en medio crecen más deprisa y el de arriba es un
## portal: el sello entero y mayor, de donde sale lo que cae.
const SKY_RING_STEP: float = 2.4
const SKY_PORTAL_K: float = 1.35
const SKY_FIRST_HEIGHT: float = 1.2
const SKY_COLUMN: float = 0.6
## (2026-12-11, "más espectaculares") Sellos satélite que orbitan por fuera del portal (más
## cuantos más aros, hasta 6; tamaño y órbita respecto al portal), un gran sello del cielo por
## encima del portal que gira despacio y los aros de en medio que ondulan arriba y abajo.
## (2026-12-11, "los de enfrente quedaron mal en comparación") Círculos de carga delante de las
## manos: los aros de fuera se inclinan y cabecean como un giroscopio (precesión), sellos
## satélite que orbitan el túnel por fuera del último aro (de 2 a 5, desde la mitad de la carga)
## y un gran sello al fondo, detrás del último, que gira despacio.
const FP_TILT: float = 0.2
const FP_SATELLITE_K: float = 0.22
const FP_SATELLITE_ORBIT: float = 1.08
const FP_SATELLITE_SPEED: float = 1.1
const FP_SEAL_K: float = 1.35
const FP_SEAL_BEHIND: float = 3.0
const SKY_SATELLITE_K: float = 0.2
const SKY_SATELLITE_ORBIT: float = 1.12
const SKY_SATELLITE_LOW: float = 0.78
const SKY_SATELLITE_SPEED: float = 0.7
const SKY_SEAL_K: float = 1.2
const SKY_SEAL_RISE: float = 7.0
const SKY_BOB: float = 0.35

var _quads: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
## Estado por quad: 0 libre, 1 de carga, 2 soltándose (destello), 3 de toque, 4 sello (eco, pozo),
## 5 cancelado (se apaga).
var _state: PackedInt32Array = []
var _age: PackedFloat32Array = []
var _spin_speed: PackedFloat32Array = []
var _spin: PackedFloat32Array = []
var _base_scale: PackedFloat32Array = []
## Duración de cada sello (estado 4) y cuánto destella al cerrarse. En los de carga por etapas,
## la edad a la que encajó (-1 = aún no).
var _life: PackedFloat32Array = []
var _flash_peak: PackedFloat32Array = []
var _charge_ids: Array[int] = []
## Hechizos del cielo: cuántos de `_charge_ids` son los aros de la columna (el resto, satélites y
## el sello del suelo) y reloj de su órbita.
var _sky_rings: int = 0
## Círculos de carga delante de las manos: cuántos de `_charge_ids` son los aros (el resto,
## satélites y el sello del fondo).
var _fp_rings: int = 0
var _sky_t: float = 0.0
## Círculos pedidos para la carga actual (si el grupo se quedó sin quads, no se recrean cada
## fotograma: eso reiniciaría el encaje de las etapas y repetiría la onda final).
var _charge_count: int = 0
## Quad de la onda de la potencia completa de las manos (-1 = ninguna): sigue a las manos.
var _wave_id: int = -1
var _origin := Vector3.ZERO
var _dir := Vector3.FORWARD
## Los círculos de carga actuales son del cielo (no de las manos).
var _sky: bool = false
var _pillar: MeshInstance3D
var _pillar_mat: ShaderMaterial
## Edad del apagado de la columna al soltar (-1 = no se está apagando).
var _pillar_out: float = -1.0
var _pillar_peak: float = 0.0
## Última etapa completada de la carga actual y segundos desde entonces.
var _last_stage: int = 0
var _stage_age: float = 10.0


func _ready() -> void:
	top_level = true
	for i: int in POOL:
		var mi := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(2.0, 2.0)
		mi.mesh = quad
		mi.layers = MagicLayer.MAGIC_LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.render_priority = 3
		mat.set_shader_parameter("rune_seed", float(i) * 1.7 + 0.3)
		mi.material_override = mat
		mi.visible = false
		add_child(mi)
		_quads.append(mi)
		_mats.append(mat)
		_state.append(0)
		_age.append(0.0)
		_spin_speed.append(0.0)
		_spin.append(0.0)
		_base_scale.append(1.0)
		_life.append(1.0)
		_flash_peak.append(0.9)
	_pillar = MeshInstance3D.new()
	_pillar.name = "Pillar"
	var pq := QuadMesh.new()
	pq.size = Vector2.ONE
	_pillar.mesh = pq
	_pillar.layers = MagicLayer.MAGIC_LAYER
	_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pillar.extra_cull_margin = 40.0
	_pillar_mat = ShaderMaterial.new()
	_pillar_mat.shader = PILLAR_SHADER
	_pillar_mat.render_priority = 2
	_pillar.material_override = _pillar_mat
	_pillar.visible = false
	add_child(_pillar)


## Mientras se carga un hechizo combinado: `count` círculos (1..5) que aparecen con la carga `k`,
## de `origin` (las manos) hacia `aim`. Con `stages` > 0 aparecen por etapas (ver
## `ChargeStages`): cada uno encaja de golpe al completar la suya.
## `palette` (opcional): un color por círculo (la Gran Convergencia, uno por elemento).
func charging(
	k: float,
	count: int,
	origin: Vector3,
	aim: Vector3,
	col: Color,
	hot: Color,
	stages: int = 0,
	palette: PackedColorArray = PackedColorArray()
) -> void:
	count = clampi(count, 0, MAX_CHARGE_CIRCLES)
	if _sky:
		_release_charge(false)
		_sky = false
	_origin = origin
	_dir = (aim - origin).normalized() if aim.distance_to(origin) > 0.01 else _dir
	if _charge_count != count or _charge_ids.is_empty():
		_release_charge(false)
		_charge_count = count
		_new_charge()
		for c: int in count:
			var i: int = _free()
			if i < 0:
				break
			_charge_ids.append(i)
			_state[i] = 1
			_age[i] = 0.0
			_life[i] = -1.0
			_spin[i] = randf() * TAU
			_spin_speed[i] = (0.8 + c * 0.25) * (1.0 if c % 2 == 0 else -1.0)
			_base_scale[i] = FP_SIZE[c]
			# Tonos alternos para distinguir cada anillo (o el de la paleta).
			var ring_col: Color = col if c % 2 == 0 else col.lerp(hot, 0.45)
			if not palette.is_empty():
				ring_col = palette[c % palette.size()]
			_mats[i].set_shader_parameter("color", ring_col)
			_mats[i].set_shader_parameter("color_hot", hot)
			_mats[i].set_shader_parameter("ink_alpha", CHARGE_INK if stages > 0 else 0.55)
			_mats[i].set_shader_parameter("rune_count", 10.0 + c * 3.0)
			_mats[i].set_shader_parameter("hollow", 1.0 if c > 0 else 0.0)
			_mats[i].set_shader_parameter("thin", 1.0 if c > 0 else 0.0)
		_fp_rings = _charge_ids.size()
		if count >= 2:
			_add_fp_extras(count, col, hot, stages)
	var reached: int = _track_stage(k, stages)
	var full: float = 1.0 if stages > 0 and reached >= stages else 0.0
	if _wave_id >= 0:
		# La onda va con las manos (si no, el temblor de la cámara la deja atrás, descentrada).
		_quads[_wave_id].set_meta(&"pos", _origin + _dir * FP_DIST[0])
		_quads[_wave_id].set_meta(&"dir", _dir)
	var aim_dir: Vector3 = _dir
	for c: int in mini(_fp_rings, _charge_ids.size()):
		var i: int = _charge_ids[c]
		var pulse: float = 1.0 + sin(Time.get_ticks_msec() * 0.006 + c) * 0.03 * k
		_dir = _tilted(aim_dir, c, k)
		if stages > 0:
			# Por etapas: sale de las manos al completar la suya y vuela a su sitio.
			var need: int = ChargeStages.stage_of_circle(c, count, stages)
			var snap_scale: float = _staged(i, c, need, stages, reached)
			var dir_sign: float = 1.0 if c % 2 == 0 else -1.0
			_spin_speed[i] = (0.8 + c * 0.25) * dir_sign * (1.0 + full * 1.2)
			_mats[i].set_shader_parameter("intensity", 0.8 + float(reached) / stages * 0.2)
			var fly: float = _slide(
				clampf((_age[i] - maxf(_life[i], 0.0)) / FP_SLIDE_SEC, 0.0, 1.0)
			)
			_place_fp(i, c, fly, _base_scale[i] * snap_scale * pulse)
			continue
		# Carga continua: cada círculo sale cuando la carga pasa su umbral y vuela a su sitio.
		var start: float = float(c) / float(maxi(count, 1)) * 0.85
		var a: float = clampf((k - start) / 0.18, 0.0, 1.0)
		_mats[i].set_shader_parameter("appear", a)
		_mats[i].set_shader_parameter("intensity", 0.8 + k * 0.5)
		_mats[i].set_shader_parameter("fade", 1.0)
		_mats[i].set_shader_parameter("flash", 0.0)
		_quads[i].visible = a > 0.0
		_place_fp(i, c, _slide(a), _base_scale[i] * (0.7 + 0.3 * a) * pulse)
	_dir = aim_dir
	_place_fp_extras(k, stages, reached, count)


## Dirección a la que mira el aro `c`: el primero, de frente; los de fuera, inclinados `FP_TILT`
## (más con la carga) hacia un lado que gira (precesión), cada uno a su ritmo y en sentidos
## alternos: se ven como aros de un giroscopio y no como dianas planas.
func _tilted(aim_dir: Vector3, c: int, k: float) -> Vector3:
	if c == 0:
		return aim_dir
	var up: Vector3 = Vector3.UP if absf(aim_dir.y) < 0.95 else Vector3.RIGHT
	var x: Vector3 = up.cross(aim_dir).normalized()
	var y: Vector3 = aim_dir.cross(x).normalized()
	var ph: float = _sky_t * (0.9 + 0.25 * c) * (1.0 if c % 2 == 0 else -1.0) + c * 1.7
	var tilt: float = FP_TILT * (0.4 + 0.6 * k)
	return (aim_dir + (x * cos(ph) + y * sin(ph)) * tilt).normalized()


## Satélites y sello del fondo de la carga delante de las manos (se suman a `_charge_ids` tras
## los aros: se lanzan y se cancelan con ellos).
func _add_fp_extras(count: int, col: Color, hot: Color, stages: int) -> void:
	var sats: int = clampi(count, 2, 5)
	for j: int in sats + 1:
		var i: int = _free()
		if i < 0:
			return
		var seal: bool = j == sats
		_charge_ids.append(i)
		_state[i] = 1
		_age[i] = 0.0
		_life[i] = -1.0
		_spin[i] = randf() * TAU
		_spin_speed[i] = 0.25 if seal else (2.2 if j % 2 == 0 else -2.2)
		_base_scale[i] = 1.0
		_mats[i].set_shader_parameter("color", col.lerp(hot, 0.2) if seal else col.lerp(hot, 0.6))
		_mats[i].set_shader_parameter("color_hot", hot)
		_mats[i].set_shader_parameter("ink_alpha", CHARGE_INK if stages > 0 else 0.55)
		_mats[i].set_shader_parameter("rune_count", 28.0 if seal else 8.0)
		# El sello del fondo, hueco (banda de runas): no tapa la mirilla.
		_mats[i].set_shader_parameter("hollow", 1.0 if seal else 0.0)
		_mats[i].set_shader_parameter("thin", 0.0)
		_mats[i].set_shader_parameter("flash", 0.0)
		_mats[i].set_shader_parameter("fade", 1.0)


## Aros de carga visibles (sin satélites, sellos ni ondas): para los tests.
func visible_rings() -> int:
	var n: int = 0
	var rings: int = _sky_rings if _sky else _fp_rings
	for c: int in mini(rings, _charge_ids.size()):
		if _quads[_charge_ids[c]].visible:
			n += 1
	return n


## Satélites que orbitan el túnel por fuera del último aro (inclinados hacia fuera, para verse en
## perspectiva) y el gran sello del fondo. El sello sale con la carga; los satélites desde la
## mitad (con etapas, a la mitad de ellas) y a la potencia completa giran el doble.
func _place_fp_extras(k: float, stages: int, reached: int, count: int) -> void:
	var extras: int = _charge_ids.size() - _fp_rings
	if extras <= 0:
		return
	var sats: int = extras - 1
	var last: int = clampi(count - 1, 0, FP_DIST.size() - 1)
	var full: bool = stages > 0 and reached >= stages
	var sat_k: float = clampf((k - 0.45) / 0.25, 0.0, 1.0)
	if stages > 0:
		sat_k = 1.0 if reached * 2 >= stages else 0.0
		sat_k = minf(sat_k, clampf(k * 4.0, 0.0, 1.0))
	var aim_dir: Vector3 = _dir
	var up: Vector3 = Vector3.UP if absf(aim_dir.y) < 0.95 else Vector3.RIGHT
	var x: Vector3 = up.cross(aim_dir).normalized()
	var y: Vector3 = aim_dir.cross(x).normalized()
	var center: Vector3 = _origin + aim_dir * FP_DIST[last]
	var ring: float = FP_SIZE[last]
	var spin: float = _sky_t * FP_SATELLITE_SPEED * (2.0 if full else 1.0)
	for j: int in extras:
		var i: int = _charge_ids[_fp_rings + j]
		if j == sats:
			var a: float = clampf(k * 1.4, 0.0, 1.0)
			_mats[i].set_shader_parameter("appear", a)
			_mats[i].set_shader_parameter("intensity", 0.55 + 0.5 * k)
			_quads[i].visible = a > 0.0
			_dir = aim_dir
			_place(i, center + aim_dir * FP_SEAL_BEHIND, ring * FP_SEAL_K * (0.85 + 0.15 * a))
			continue
		var ang: float = spin + TAU * float(j) / float(maxi(sats, 1))
		var radial: Vector3 = x * cos(ang) + y * sin(ang)
		var at: Vector3 = center + radial * ring * FP_SATELLITE_ORBIT
		_mats[i].set_shader_parameter("appear", sat_k)
		_mats[i].set_shader_parameter("intensity", 0.9 + (0.5 if full else 0.0))
		_quads[i].visible = sat_k > 0.0
		_dir = (aim_dir + radial * 0.9).normalized()
		_place(i, at, ring * FP_SATELLITE_K * (0.5 + 0.5 * sat_k))
	_dir = aim_dir


## Círculo de carga `c` de las manos (quad `i`) camino de su sitio (`fly` 0..1, ya suavizado):
## sale pequeño de las manos y crece hasta su tamaño al llegar.
func _place_fp(i: int, c: int, fly: float, s: float) -> void:
	var d: float = lerpf(FP_LAUNCH_DIST, FP_DIST[c], fly)
	_place(i, _origin + _dir * d, s * lerpf(0.25, 1.0, fly))


## Suaviza el vuelo de un círculo (sale rápido y frena al llegar).
static func _slide(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)


## Hechizos del cielo (Meteoro, Trueno, Lluvia): caen a plomo, así que sus círculos se apilan en
## horizontal (mirando hacia abajo) en la columna de encima del blanco: uno justo sobre el blanco
## (marca dónde caerá) y `count - 1` subiendo hasta `height` (cada vez más grandes). El hechizo los
## atraviesa todos al caer. Aparecen con la carga `k`, de abajo arriba; con `stages` > 0, el de
## abajo sale al empezar y los demás encajan en grupos, uno por etapa.
func charging_sky(
	k: float, count: int, target: Vector3, height: float, col: Color, hot: Color, stages: int = 0
) -> void:
	count = clampi(count, 1, POOL - 2)
	if _charge_count != count or _charge_ids.is_empty() or not _sky:
		_release_charge(false)
		_sky = true
		_charge_count = count
		_new_charge()
		for c: int in count:
			var i: int = _free()
			if i < 0:
				break
			_charge_ids.append(i)
			_state[i] = 1
			_age[i] = 0.0
			_life[i] = -1.0
			_spin[i] = randf() * TAU
			_spin_speed[i] = (0.35 + c * 0.12) * (1.0 if c % 2 == 0 else -1.0)
			var portal: bool = c > 0 and c == count - 1
			_base_scale[i] = SKY_FIRST_SIZE if c == 0 else SKY_FIRST_SIZE + 1.0 + c * SKY_RING_STEP
			if portal:
				_base_scale[i] *= SKY_PORTAL_K
			_mats[i].set_shader_parameter("color", col if c % 2 == 0 else col.lerp(hot, 0.45))
			_mats[i].set_shader_parameter("color_hot", hot)
			_mats[i].set_shader_parameter("ink_alpha", CHARGE_INK if stages > 0 else 0.55)
			_mats[i].set_shader_parameter("rune_count", 16.0 + c * 4.0)
			var ring: bool = c > 0 and not portal
			_mats[i].set_shader_parameter("hollow", 1.0 if ring else 0.0)
			_mats[i].set_shader_parameter("thin", 1.0 if ring else 0.0)
		_sky_rings = _charge_ids.size()
		_add_sky_extras(count, col, hot, stages)
		_pillar_mat.set_shader_parameter("color", col)
		_pillar_mat.set_shader_parameter("color_hot", hot)
		_pillar_mat.set_shader_parameter("seed", randf() * 10.0)
	var reached: int = _track_stage(k, stages)
	var full: float = 1.0 if stages > 0 and reached >= stages else 0.0
	# Todos de cara hacia abajo: anillos horizontales apilados en la columna de la caída.
	_dir = Vector3.DOWN
	var top: float = maxf(height * SKY_COLUMN, SKY_FIRST_HEIGHT + 4.0)
	for c: int in mini(_sky_rings, _charge_ids.size()):
		var i: int = _charge_ids[c]
		var s: float
		if stages > 0:
			var need: int = 0 if c == 0 else ChargeStages.stage_of_circle(c - 1, count - 1, stages)
			var snap_scale: float = _staged(i, c, need, stages, reached)
			var dir_sign: float = 1.0 if c % 2 == 0 else -1.0
			_spin_speed[i] = (0.35 + c * 0.12) * dir_sign * (1.0 + full * 1.5)
			_mats[i].set_shader_parameter("intensity", 0.9 + float(reached) / stages * 0.45)
			s = _base_scale[i] * snap_scale
		else:
			var start: float = float(c) / float(maxi(count, 1)) * 0.8
			var a: float = clampf((k - start) / 0.2, 0.0, 1.0)
			_mats[i].set_shader_parameter("appear", a)
			_mats[i].set_shader_parameter("intensity", 0.85 + k * 0.5)
			_mats[i].set_shader_parameter("fade", 1.0)
			_mats[i].set_shader_parameter("flash", 0.0)
			_quads[i].visible = a > 0.0
			s = _base_scale[i] * (0.6 + 0.4 * a)
		var h: float = SKY_FIRST_HEIGHT
		if c > 0:
			h += (top - SKY_FIRST_HEIGHT) * float(c) / float(maxi(count - 1, 1))
			# Los aros de en medio ondulan como si respiraran (el de abajo marca el blanco, quieto).
			h += sin(_sky_t * 2.2 + float(c) * 1.3) * SKY_BOB * k
		_place(i, target + Vector3.UP * h, s)
	_place_sky_extras(k, stages, reached, target, top, count)
	# Columna de luz del blanco al portal: crece con la carga y quema al completarla.
	_pillar_out = -1.0
	_pillar.visible = true
	_pillar.global_position = target + Vector3.UP * (top * 0.5)
	_pillar.scale = Vector3(SKY_FIRST_SIZE * PILLAR_WIDTH * (0.6 + 0.4 * k), top + 3.0, 1.0)
	_pillar_peak = (0.2 + 0.7 * k) * (1.0 + full * 0.5) * HdFx.flash_scale
	_pillar_mat.set_shader_parameter("intensity", _pillar_peak)
	_pillar_mat.set_shader_parameter("flash", 0.0)


## Satélites y gran sello del suelo de los hechizos del cielo (se suman a `_charge_ids` tras los
## aros: se lanzan y se cancelan con ellos).
func _add_sky_extras(count: int, col: Color, hot: Color, stages: int) -> void:
	var sats: int = 3 + clampi(count - 3, 0, 3)
	for j: int in sats + 1:
		var i: int = _free()
		if i < 0:
			return
		var seal: bool = j == sats
		_charge_ids.append(i)
		_state[i] = 1
		_age[i] = 0.0
		_life[i] = -1.0
		_spin[i] = randf() * TAU
		_spin_speed[i] = 0.15 if seal else (1.6 if j % 2 == 0 else -1.6)
		_base_scale[i] = 1.0
		_mats[i].set_shader_parameter("color", col.lerp(hot, 0.3) if seal else col.lerp(hot, 0.6))
		_mats[i].set_shader_parameter("color_hot", hot)
		_mats[i].set_shader_parameter("ink_alpha", CHARGE_INK if stages > 0 else 0.55)
		_mats[i].set_shader_parameter("rune_count", 30.0 if seal else 8.0)
		_mats[i].set_shader_parameter("hollow", 0.0)
		_mats[i].set_shader_parameter("thin", 0.0)
		_mats[i].set_shader_parameter("flash", 0.0)
		_mats[i].set_shader_parameter("fade", 1.0)


## Coloca los satélites (orbitan por fuera del portal, la mitad a su altura y la otra mitad algo
## más abajo, en sentidos contrarios) y el gran sello del cielo (por encima del portal, más ancho
## y girando despacio). Todo va en lo alto: lo de alrededor del blanco se hundía en el cristal.
## Aparecen con la carga (el sello desde el principio, los satélites desde la mitad; con etapas,
## a la mitad de ellas) y a la potencia completa giran el doble.
func _place_sky_extras(
	k: float, stages: int, reached: int, target: Vector3, top: float, count: int
) -> void:
	var extras: int = _charge_ids.size() - _sky_rings
	if extras <= 0:
		return
	var sats: int = extras - 1
	var full: bool = stages > 0 and reached >= stages
	var sat_k: float = clampf((k - 0.45) / 0.25, 0.0, 1.0)
	if stages > 0:
		sat_k = 1.0 if reached * 2 >= stages else 0.0
		sat_k = minf(sat_k, clampf(k * 4.0, 0.0, 1.0))
	var portal: float = (SKY_FIRST_SIZE + 1.0 + float(count - 1) * SKY_RING_STEP) * SKY_PORTAL_K
	var spin: float = _sky_t * SKY_SATELLITE_SPEED * (2.0 if full else 1.0)
	for j: int in extras:
		var i: int = _charge_ids[_sky_rings + j]
		if j == sats:
			var a: float = clampf(k * 1.6, 0.0, 1.0)
			_mats[i].set_shader_parameter("appear", a)
			_mats[i].set_shader_parameter("intensity", 0.7 + 0.6 * k)
			_quads[i].visible = a > 0.0
			var seal_at: Vector3 = target + Vector3.UP * (top + SKY_SEAL_RISE)
			_dir = Vector3.DOWN
			_place(i, seal_at, portal * SKY_SEAL_K * (0.85 + 0.15 * a))
			continue
		var upper: bool = j % 2 == 0
		var turn: float = spin if upper else -spin * 1.3
		var ang: float = turn + TAU * float(floori(j / 2.0)) / float(maxi(ceili(sats / 2.0), 1))
		ang += 0.0 if upper else PI / float(maxi(ceili(sats / 2.0), 1))
		var h: float = top if upper else top * SKY_SATELLITE_LOW
		var r: float = portal * (SKY_SATELLITE_ORBIT if upper else SKY_SATELLITE_ORBIT * 0.8)
		var bob: float = sin(_sky_t * 3.0 + float(j)) * 0.6
		var at: Vector3 = target + Vector3(cos(ang) * r, h + bob, sin(ang) * r)
		_mats[i].set_shader_parameter("appear", sat_k)
		_mats[i].set_shader_parameter("intensity", 0.9 + (0.5 if full else 0.0))
		_quads[i].visible = sat_k > 0.0
		# Inclinados hacia fuera: se leen como sellos y no como rayas vistos desde el suelo.
		var out := Vector3(cos(ang), 0.0, sin(ang))
		_dir = (Vector3.DOWN + out * 1.2).normalized()
		_place(i, at, portal * SKY_SATELLITE_K * (0.5 + 0.5 * sat_k))
	_dir = Vector3.DOWN


## Al lanzar el combinado: los círculos destellan y se abren mientras el hechizo los cruza.
func release() -> void:
	_release_charge(true)


## Cancelado (se abre un menú o el libro a media carga): se apagan encogiéndose.
func cancel() -> void:
	_wave_id = -1
	_pillar.visible = false
	_pillar_out = -1.0
	for i: int in _charge_ids:
		if _quads[i].visible:
			_state[i] = 5
			_age[i] = 0.0
			_base_scale[i] = _quads[i].scale.x
		else:
			_free_quad(i)
	_charge_ids.clear()


## Círculos de toque al lanzar con una mano.
func muzzle(origin: Vector3, aim: Vector3, count: int, col: Color, hot: Color) -> void:
	var dir: Vector3 = (aim - origin).normalized()
	for c: int in count:
		var i: int = _free()
		if i < 0:
			return
		_state[i] = 3
		_age[i] = -c * 0.05
		_spin[i] = randf() * TAU
		_spin_speed[i] = (7.0 + c * 2.0) * (1.0 if c % 2 == 0 else -1.0)
		_base_scale[i] = 0.12 + c * 0.07
		_mats[i].set_shader_parameter("color", col)
		_mats[i].set_shader_parameter("color_hot", hot)
		_mats[i].set_shader_parameter("ink_alpha", 0.55)
		_mats[i].set_shader_parameter("rune_count", 12.0)
		_mats[i].set_shader_parameter("appear", 1.0)
		_mats[i].set_shader_parameter("flash", 0.6)
		_mats[i].set_shader_parameter("intensity", 1.1)
		_quads[i].set_meta(&"pos", origin + dir * (0.25 + c * 0.35))
		_quads[i].set_meta(&"dir", dir)
		_quads[i].visible = false


## Sello suelto (ecos del Arcano, pozo de Gravedad): un círculo de `size` m en `pos`, de cara a
## lo largo de `dir`, que se dibuja barriendo, destella (hasta `flash`), gira a `spin_speed` y
## dura `life` s. Los sellos grandes y cerca de la cámara destellan menos (con el resplandor HDR
## se vuelven un disco blanco). Devuelve su índice (o -1 si no queda ninguno libre).
func stamp(
	pos: Vector3,
	dir: Vector3,
	size: float,
	col: Color,
	hot: Color,
	life: float = 0.7,
	spin_speed: float = 3.0,
	flash: float = 0.9
) -> int:
	var i: int = _free()
	if i < 0:
		return -1
	_state[i] = 4
	_age[i] = 0.0
	_life[i] = life
	_flash_peak[i] = flash
	_spin[i] = randf() * TAU
	_spin_speed[i] = spin_speed
	_base_scale[i] = size
	_mats[i].set_shader_parameter("color", col)
	_mats[i].set_shader_parameter("color_hot", hot)
	_mats[i].set_shader_parameter("ink_alpha", 0.55)
	_mats[i].set_shader_parameter("rune_count", clampf(12.0 + size * 2.0, 12.0, 28.0))
	_mats[i].set_shader_parameter("appear", 0.0)
	_mats[i].set_shader_parameter("flash", 0.0)
	_mats[i].set_shader_parameter("fade", 1.0)
	_mats[i].set_shader_parameter("intensity", 1.2)
	_quads[i].set_meta(&"pos", pos)
	_quads[i].set_meta(&"dir", dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD)
	_quads[i].visible = true
	_animate_stamp(i)
	return i


func _process(delta: float) -> void:
	_stage_age += delta
	_sky_t += delta
	if _pillar_out >= 0.0:
		# Al soltar, la columna se estrecha con un destello y se apaga mientras cae el hechizo.
		_pillar_out += delta
		var pt: float = _pillar_out / PILLAR_RELEASE_SEC
		_pillar_mat.set_shader_parameter("flash", maxf(0.0, 1.0 - pt * 2.0))
		_pillar_mat.set_shader_parameter("intensity", _pillar_peak * (1.6 - 1.6 * pt))
		if pt >= 1.0:
			_pillar_out = -1.0
			_pillar.visible = false
	for i: int in POOL:
		if _state[i] == 0:
			continue
		_age[i] += delta
		_spin[i] += _spin_speed[i] * delta
		_mats[i].set_shader_parameter("spin", _spin[i])
		match _state[i]:
			2:
				# Destello y apertura mientras salen disparados con el hechizo: 0,45 s.
				var t: float = _age[i] / 0.45
				_mats[i].set_shader_parameter("flash", maxf(0.0, 1.0 - t * 1.5))
				_mats[i].set_shader_parameter("fade", clampf(1.0 - t, 0.0, 1.0))
				_dir = _quads[i].get_meta(&"dir")
				var from: Vector3 = _quads[i].get_meta(&"pos")
				var go: float = _slide(t)
				_place(i, from + _dir * go * RELEASE_TRAVEL, _base_scale[i] * (1.0 + t * 0.8))
				if t >= 1.0:
					_free_quad(i)
			3:
				if _age[i] < 0.0:
					continue
				var t: float = _age[i] / 0.38
				_quads[i].visible = true
				_mats[i].set_shader_parameter("fade", clampf(1.0 - t, 0.0, 1.0))
				_mats[i].set_shader_parameter("flash", maxf(0.0, 0.6 - t))
				var pos: Vector3 = _quads[i].get_meta(&"pos")
				var dir: Vector3 = _quads[i].get_meta(&"dir")
				_dir = dir
				_place(i, pos + dir * _slide(t) * MUZZLE_TRAVEL, _base_scale[i] * (0.6 + t * 2.2))
				if t >= 1.0:
					_free_quad(i)
			4:
				_animate_stamp(i)
			5:
				var t: float = _age[i] / CANCEL_TIME
				_mats[i].set_shader_parameter("fade", clampf(1.0 - t, 0.0, 1.0))
				_mats[i].set_shader_parameter("flash", 0.0)
				_quads[i].scale = Vector3.ONE * _base_scale[i] * maxf(0.05, 1.0 - t * 0.45)
				if t >= 1.0:
					_free_quad(i)


## Sello: se dibuja barriendo en 0,14 s, destella al cerrarse, gira y se apaga al final.
func _animate_stamp(i: int) -> void:
	var t: float = _age[i] / maxf(_life[i], 0.05)
	var a: float = clampf(_age[i] / 0.14, 0.0, 1.0)
	_mats[i].set_shader_parameter("appear", a)
	var flash: float = maxf(0.0, 1.0 - absf(_age[i] - 0.16) * 6.67) * _flash_peak[i]
	_mats[i].set_shader_parameter("flash", flash)
	_mats[i].set_shader_parameter("fade", clampf((1.0 - t) / 0.3, 0.0, 1.0))
	_dir = _quads[i].get_meta(&"dir")
	var pos: Vector3 = _quads[i].get_meta(&"pos")
	_place(i, pos, _base_scale[i] * (0.7 + 0.3 * a + t * 0.2))
	if t >= 1.0:
		_free_quad(i)


## Carga nueva: aún no hay etapas completadas.
func _new_charge() -> void:
	_last_stage = 0
	_stage_age = 10.0


## Etapa completada con la carga `k`; si acaba de cambiar, reinicia el latido. Con la última
## (potencia completa), una onda sale del primer círculo, junto al orbe.
func _track_stage(k: float, stages: int) -> int:
	var reached: int = ChargeStages.stage_at(k, stages)
	if reached != _last_stage:
		_last_stage = reached
		_stage_age = 0.0
		if stages > 0 and reached >= stages and not _charge_ids.is_empty():
			_full_wave.call_deferred(_charge_ids[0])
	return reached


## Potencia completa: un sello algo mayor que el primer círculo, que destella y se apaga (onda
## de energía alrededor del orbe).
func _full_wave(i: int) -> void:
	if _state[i] != 1 or not _quads[i].visible:
		return
	var mat: ShaderMaterial = _mats[i]
	var col: Color = mat.get_shader_parameter("color")
	var hot: Color = mat.get_shader_parameter("color_hot")
	var b: Basis = _quads[i].global_transform.basis
	var size: float = _base_scale[i] * WAVE_SIZE
	var w: int = stamp(
		_quads[i].global_position, -b.z.normalized(), size, col, hot, WAVE_LIFE, 0.0, WAVE_FLASH
	)
	if not _sky:
		_wave_id = w


## Círculo de carga `c` (quad `i`) con etapas: encaja (se dibuja en un instante, llega grande y
## se asienta con un destello) al completar su etapa `need` (0 = desde el principio). Pone sus
## parámetros y devuelve su escala relativa.
func _staged(i: int, c: int, need: int, stages: int, reached: int) -> float:
	if reached < need:
		_life[i] = -1.0
		_quads[i].visible = false
		return 0.7
	if _life[i] < 0.0:
		_life[i] = _age[i]
	var t: float = _age[i] - _life[i]
	var settle: float = maxf(0.0, 1.0 - t / SNAP_TIME)
	var s: float = 1.0 + SNAP_OVERSHOOT * settle * settle
	# El que encaja destella; los que ya estaban laten con cada etapa nueva.
	var damp: float = 1.0 / (1.0 + 0.6 * c)
	var flash: float = maxf(0.0, 1.0 - t * 4.5) * SNAP_FLASH * damp
	flash = maxf(flash, maxf(0.0, 1.0 - _stage_age * 5.0) * STAGE_PULSE * damp)
	if reached >= stages:
		# Potencia completa: destellan todos a la vez y quedan un poco más grandes y vivos.
		flash = maxf(flash, maxf(0.0, 1.0 - _stage_age * 3.0) * FULL_FLASH * damp)
		flash = maxf(flash, (0.04 + 0.04 * sin(_age[i] * 9.0)) * damp)
		s *= 1.04 + 0.1 * maxf(0.0, 1.0 - _stage_age * 4.0)
	_mats[i].set_shader_parameter("appear", clampf(t / SNAP_SWEEP, 0.0, 1.0))
	_mats[i].set_shader_parameter("fade", 1.0)
	_mats[i].set_shader_parameter("flash", flash)
	_quads[i].visible = true
	return s


## Pone el quad `i` en `pos`, de cara a lo largo de `_dir` (se ve casi de frente desde la cámara).
func _place(i: int, pos: Vector3, s: float) -> void:
	var z: Vector3 = -_dir
	var up: Vector3 = Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
	var x: Vector3 = up.cross(z).normalized()
	var y: Vector3 = z.cross(x).normalized()
	_quads[i].global_transform = Transform3D(Basis(x, y, z).scaled(Vector3.ONE * s), pos)


func _release_charge(burst: bool) -> void:
	_wave_id = -1
	if _pillar.visible:
		if burst and _sky:
			_pillar_out = 0.0
		else:
			_pillar.visible = false
	for i: int in _charge_ids:
		if burst and _quads[i].visible:
			_state[i] = 2
			_age[i] = 0.0
			_base_scale[i] = _quads[i].scale.x
			_quads[i].set_meta(&"pos", _quads[i].global_position)
			_quads[i].set_meta(&"dir", Vector3.DOWN if _sky else _dir)
		else:
			_free_quad(i)
	_charge_ids.clear()


func _free() -> int:
	for i: int in POOL:
		if _state[i] == 0:
			return i
	return -1


func _free_quad(i: int) -> void:
	if i == _wave_id:
		_wave_id = -1
	_state[i] = 0
	_quads[i].visible = false
	_mats[i].set_shader_parameter("hollow", 0.0)
	_mats[i].set_shader_parameter("thin", 0.0)
