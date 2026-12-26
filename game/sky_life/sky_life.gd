class_name SkyLife
extends Node3D
## La vida del cielo: de vez en cuando lo cruza algo mágico (una ballena con un islote en el
## lomo, un dragón, mantas, un fénix, medusas de luna, un navío volador). Elige quién según la
## hora, sin repetir el último, y le busca un paso que se vea desde donde está el mago y que no
## atraviese el Cristal Madre. Pasa una cosa a la vez y no toca la partida: es sólo para mirar.
## Números en `data/sky_life/sky_life_config.tres`. Pruebas: `-- --sky-life=whale` (o `any`).

const CONFIG: SkyLifeConfig = preload("res://data/sky_life/sky_life_config.tres")
## Perfil del cristal (altura, radio), con sus puntas: ver `WorldLayout` y `CrystalClouds`.
const CRYSTAL_SHOULDER := Vector2(139.0, 46.0)
const CRYSTAL_TOP: float = 212.0
## Dentro de la casucha no se ve el cielo: no se gasta un paso.
const INDOORS_RADIUS: float = 5.0

var _day: DayNight
var _env: Environment
var _player: Node3D
var _visitors: Array[SkyVisitor] = []
var _current: SkyVisitor
var _last: StringName = &""
var _wait: float = 0.0
var _rng := RandomNumberGenerator.new()


static func instance() -> SkyLife:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group(&"sky_life") as SkyLife


func _ready() -> void:
	add_to_group(&"sky_life")
	_rng.randomize()
	_wait = _rng.randf_range(CONFIG.first_wait.x, CONFIG.first_wait.y)
	for d: SkyVisitorDef in CONFIG.visitors:
		var v := SkyVisitor.new()
		add_child(v)
		v.setup(d)
		_visitors.append(v)


func setup(player: Node3D, day: DayNight, env: Environment) -> void:
	_player = player
	_day = day
	_env = env
	if OS.is_debug_build():
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("--sky-life="):
				_summon_soon(StringName(a.get_slice("=", 1)))


func _process(delta: float) -> void:
	if _day == null:
		return
	if _current != null:
		_current.set_air(_env.fog_light_color, _day.night)
		# Con el Núcleo expuesto el valle contiene el aliento: el cielo se vacía.
		if _day.tension > 0.05 and not _current.is_leaving():
			_current.leave()
		if not _current.is_flying():
			_current = null
			_wait = _rng.randf_range(CONFIG.wait.x, CONFIG.wait.y)
		return
	if _day.tension > 0.05 or _indoors():
		return
	_wait -= delta
	if _wait <= 0.0:
		summon()


## Que pase algo ya. Sin `id`, lo que toque a esta hora. Devuelve quién.
func summon(id: StringName = &"") -> StringName:
	var next: SkyVisitor = _pick()
	for v: SkyVisitor in _visitors:
		if v.def.id == id:
			next = v
	if next == null:
		return &""
	if _current != null:
		_current.stop()
	_current = next
	_last = next.def.id
	next.set_air(_env.fog_light_color, _day.night)
	var path: Array[Vector3] = _choose_path(next)
	next.fly(path[0], path[1])
	return _last


func current() -> SkyVisitor:
	return _current


## Radio (m) que ocupa el Cristal Madre a la altura `h`.
static func crystal_radius(h: float) -> float:
	if h < CRYSTAL_SHOULDER.x:
		return lerpf(
			WorldLayout.CRYSTAL_FOOTPRINT, CRYSTAL_SHOULDER.y, maxf(h, 0.0) / CRYSTAL_SHOULDER.x
		)
	return CRYSTAL_SHOULDER.y * clampf(inverse_lerp(CRYSTAL_TOP, CRYSTAL_SHOULDER.x, h), 0.0, 1.0)


## Peso de `def` a la hora `t` (ver `DayNight.time_of_day`).
static func weight_at(def: SkyVisitorDef, t: float) -> float:
	var noon: float = 1.0 - absf(t - 0.5) * 2.0
	# El sol cruza el horizonte a las 0,25 y a las 0,75 (`noon` = 0,5).
	var dusk: float = 1.0 - clampf(absf(noon - 0.5) / 0.14, 0.0, 1.0)
	var rest: float = def.weight_day if noon > 0.5 else def.weight_night
	return lerpf(rest, def.weight_dusk, dusk)


func _pick() -> SkyVisitor:
	var total: float = 0.0
	for v: SkyVisitor in _visitors:
		total += _weight(v)
	var r: float = _rng.randf() * total
	for v: SkyVisitor in _visitors:
		var w: float = _weight(v)
		if w > 0.0 and r <= w:
			return v
		r -= w
	return null


func _weight(v: SkyVisitor) -> float:
	return 0.0 if v.def.id == _last else weight_at(v.def, _day.time_of_day)


## Por dónde pasa `v`: [punto más vistoso, rumbo].
func _choose_path(v: SkyVisitor) -> Array[Vector3]:
	var d: SkyVisitorDef = v.def
	var yaw: float = _rng.randf() * TAU
	if _rng.randf() < CONFIG.in_view_chance:
		var spread: float = deg_to_rad(CONFIG.in_view_deg)
		yaw = _player.global_rotation.y + _rng.randf_range(-spread, spread)
	var look: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, yaw)
	var center: Vector3 = (
		_player.global_position * Vector3(1.0, 0.0, 1.0)
		+ look * _rng.randf_range(d.distance.x, d.distance.y)
	)
	center.y = _rng.randf_range(d.height.x, d.height.y)
	# De lado a lado de la vista, algo en diagonal.
	var turn: float = PI * 0.5 + deg_to_rad(_rng.randf_range(-24.0, 24.0))
	var dir: Vector3 = look.rotated(Vector3.UP, turn * (1.0 if _rng.randf() < 0.5 else -1.0))
	# El punto del rumbo más cercano al eje del cristal: si roza, se aparta entero.
	var flat := Vector3(center.x, 0.0, center.z)
	var near: Vector3 = flat - dir * flat.dot(dir)
	var low: float = center.y - d.bob - d.spacing.y - d.scale
	var room: float = crystal_radius(low) + v.half_width() + CONFIG.crystal_margin
	var gap: float = near.length()
	if gap < room:
		var out: Vector3 = near / gap if gap > 0.5 else look
		center += out * (room - gap)
	return [center, dir]


func _indoors() -> bool:
	var hut := Vector2(WorldLayout.HUT.x, WorldLayout.HUT.z)
	var at := Vector2(_player.global_position.x, _player.global_position.z)
	return at.distance_to(hut) < INDOORS_RADIUS


## Para capturas y pruebas: que pase `id` en cuanto acabe la carga.
func _summon_soon(id: StringName) -> void:
	await get_tree().create_timer(1.0).timeout
	summon(id)


## Pantalla de carga: enseña uno de cada en `at` para que el primero no dé un tirón.
func warm_up(at: Vector3) -> void:
	for v: SkyVisitor in _visitors:
		v.warm_up(at)
	await get_tree().create_timer(0.4).timeout
	for v: SkyVisitor in _visitors:
		if v != _current:
			v.stop()
