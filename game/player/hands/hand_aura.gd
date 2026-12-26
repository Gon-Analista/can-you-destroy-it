class_name HandAura
extends Node3D
## Lo que le crece alrededor al hechizo de la mano con su nivel, siempre con sus propios colores
## (mejorar no cambia el color, lo hace más espectacular; el equipo, 2026-12-25). Capas que se
## suman: versiones pequeñas del hechizo que lo orbitan, aros de su elemento que lo rodean por
## delante y por detrás, el dibujo del elemento al fondo y, desde la Ascensión, ondas que laten.
## Es hija del `SpellOrb` de la mano (`SpellOrb.level`); lo que vuela no la lleva.

const SHADER: Shader = preload("res://player/hands/hand_aura.gdshader")
## Nivel en el que sale cada capa (empieza, ya entera).
const RING_LEVELS: Array[int] = [4, 8, 12]
const BACKDROP_AT := Vector2(5.0, 9.0)
const PULSE_AT := Vector2(10.0, 13.0)
## Un satélite a nivel 2 y uno más cada dos niveles.
const MAX_SATELLITES: int = 5
## Medio lado del dibujo (m) a nivel 1 y al máximo: a la distancia de las manos, unos 30 y 41 px de
## 640x360. Con 77 px molestaba y tapaba la vista (el equipo, 2026-12-26): la mejora se nota en
## el detalle, no en el tamaño.
const HALF_SIZE := Vector2(0.1, 0.135)
## Órbita de los satélites y su tamaño respecto a ese medio lado, y vueltas por segundo.
const ORBIT: float = 0.72
const SATELLITE_SIZE: float = 0.17
const ORBIT_SPEED := Vector2(0.28, 0.5)
const VIOLET_RIM_STYLE: int = 3

var _back: MeshInstance3D
var _front: MeshInstance3D
var _mats: Array[ShaderMaterial] = []
var _satellites: Array[MeshInstance3D] = []
## True si los satélites son mallas (hielo, piedra) y no fuego o energía.
var _solid: bool = false
var _half: float = 0.0
var _power: float = 0.0
var _t: float = 0.0


## 0 a nivel 1 y 1 al máximo.
static func power_of(level: int) -> float:
	return SpellRecipe.growth(level)


static func satellites_at(level: int) -> int:
	return clampi(floori(float(level) * 0.5), 0, MAX_SATELLITES)


static func rings_at(level: int) -> int:
	var n: int = 0
	for at: int in RING_LEVELS:
		n += 1 if level >= at else 0
	return n


func setup(def: SpellVisualDef, level: int) -> void:
	name = "HandAura"
	_power = power_of(level)
	_half = lerpf(HALF_SIZE.x, HALF_SIZE.y, _power)
	if def.model == SpellModel.Kind.FIREBALL or def.model == SpellModel.Kind.METEOR:
		# Las bolas de los combinados son más grandes que el aura: se quedaba escondida dentro.
		var ball: float = def.core_radius * def.body_scale * SpellModel.SIZE[def.model]
		_half = maxf(_half, ball * lerpf(1.6, 1.75, _power))
	var lv := float(level)
	_back = _quad(def, 2)
	_front = _quad(def, 7)
	_mats[1].set_shader_parameter("front", true)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("rings", float(rings_at(level)))
		m.set_shader_parameter("backdrop", smoothstep(BACKDROP_AT.x, BACKDROP_AT.y, lv))
		m.set_shader_parameter("pulse", smoothstep(PULSE_AT.x, PULSE_AT.y, lv))
	for i: int in satellites_at(level):
		_satellites.append(_satellite(def, i))


func _quad(def: SpellVisualDef, priority: int) -> MeshInstance3D:
	var q: MeshInstance3D = HdFx.quad(SHADER, 1.0, priority)
	var m: ShaderMaterial = q.material_override
	var ramp: Gradient = def.core_ramp
	# El fuego, un punto más frío: rojo, no naranja.
	var mid: Color = _capped(ramp.sample(0.58 if def.style == 0 else 0.42), 1.0)
	var deep: Color = _capped(ramp.sample(0.75), 0.9)
	if def.style == VIOLET_RIM_STYLE:
		# El borde del rayo es violeta: en grande dejaría de leerse como un rayo amarillo.
		mid = _capped(def.light_color, 1.0)
		mid.b *= 0.5
		deep = mid.darkened(0.5)
	m.set_shader_parameter("style", def.style)
	m.set_shader_parameter("deep", _rgb(deep))
	m.set_shader_parameter("mid", _rgb(mid))
	m.set_shader_parameter(
		"hot", _rgb(_capped(ramp.sample(0.22 if def.style == 0 else 0.14), 1.15))
	)
	m.set_shader_parameter("seed", float(def.seed) * 0.37)
	add_child(q)
	_mats.append(m)
	return q


func _satellite(def: SpellVisualDef, i: int) -> MeshInstance3D:
	var s: MeshInstance3D
	match def.style:
		2:
			s = SpellModel.ice(&"ice_shard")
			var m: ShaderMaterial = s.material_override
			m.set_shader_parameter("ramp", HdFx.smooth_ramp(def.core_ramp))
			m.set_shader_parameter("intensity", def.body_intensity)
			_solid = true
		4:
			s = SpellModel.boulder(0.8, &"stone")
			_solid = true
		_:
			s = HdFx.quad(HdFx.FIRE_SHADER, 1.0, 4)
			var m: ShaderMaterial = s.material_override
			m.set_shader_parameter("ramp", HdFx.smooth_ramp(def.core_ramp))
			m.set_shader_parameter("style", def.style)
			# Varios núcleos encendidos a la vez se fundían en una mancha blanca.
			m.set_shader_parameter(
				"intensity", def.body_intensity * (1.0 if def.style == 0 else 0.6)
			)
	(s.material_override as ShaderMaterial).set_shader_parameter("seed", float(def.seed + i) * 1.37)
	add_child(s)
	return s


## La energía del color, limitada a `top` sin cambiarle el tono (en HDR florecería a blanco).
static func _capped(c: Color, top: float) -> Color:
	var k: float = minf(1.0, top / maxf(maxf(c.r, c.g), maxf(c.b, 0.001)))
	return Color(c.r * k, c.g * k, c.b * k)


static func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


## `charge`: lo cargada que está la mano (0..1). `burst`: 0, y de 0 a 1 mientras estalla al soltar.
func update(charge: float, burst: float, delta: float) -> void:
	_t += delta * TAU * lerpf(ORBIT_SPEED.x, ORBIT_SPEED.y, _power)
	var shown: float = smoothstep(0.3, 0.95, charge) * (1.0 - burst)
	visible = shown > 0.01
	if not visible:
		return
	var size: float = _half * lerpf(0.55, 1.0, shown) * (1.0 + burst * 1.4)
	_back.scale = Vector3.ONE * size * 2.0
	_front.scale = _back.scale
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("fade", shown)
	for i: int in _satellites.size():
		var s: MeshInstance3D = _satellites[i]
		var a: float = _t + TAU * float(i) / float(_satellites.size())
		# Órbita inclinada; se alternan dos planos para que no parezcan un collar.
		var plane: float = 0.35 if i % 2 == 0 else -0.45
		var at := Vector3(cos(a), sin(a) * 0.32, sin(a) * -0.5).rotated(Vector3.BACK, plane)
		s.position = at * size * ORBIT * (1.0 + 0.06 * sin(_t * 1.7 + float(i)))
		var mat: ShaderMaterial = s.material_override
		mat.render_priority = 4 if at.z < 0.0 else 7
		var small: float = size * SATELLITE_SIZE * shown
		if _solid:
			s.basis = Basis.from_euler(Vector3(_t * 0.9 + i, _t * 1.3, float(i))) * small
		else:
			s.scale = Vector3.ONE * small * 4.4
			mat.set_shader_parameter("fade", shown)
