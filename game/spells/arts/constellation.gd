class_name Constellation
extends SpellArt
## Constelación (Rayo): el tiempo va a rastras y delante aparece una constelación de verdad con las
## estrellas apagadas (`StarFigures`). Se dibuja con el ratón de un solo trazo, sin soltar el clic:
## cada estrella por la que pasa se enciende y la une a la anterior, empezando por la punta que se
## quiera. Al llegar a la última la figura está completa y sube al cielo, donde se construye con
## cientos de estrellas: cada una dispara su cañonazo y, al final, la figura entera (`StarCannon`).
## Si se deja a medias no hay cañón: los trazos hechos caen sobre el cristal y descargan un rayo
## cada uno.

const STAR_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
const STAR_SFX: AudioStream = preload("res://audio/sfx/sfx_star_place_01.ogg")
const CLOSE_SFX: AudioStream = preload("res://audio/sfx/sfx_star_close_01.ogg")
const FIRE_SFX: AudioStream = preload("res://audio/sfx/sfx_star_fire_01.ogg")
const MAX_STARS: int = StarFigures.MAX_POINTS
## Los pasos, según lo que lleves hecho.
# i18n
const GUIDE: Array[String] = [
	"MANTÉN EL CLIC Y SIGUE LA FIGURA",
	"SIN SOLTAR, HASTA LA ESTRELLA QUE BRILLA",
	"MANTÉN EL CLIC PARA SEGUIR DIBUJANDO",
	"LLEGA A LA ÚLTIMA Y DISPARA EL CIELO",
]
# i18n
const POINT_START: String = "EMPIEZA AQUÍ"
# i18n
const POINT_CLOSE: String = "TERMINA AQUÍ"
## La figura mientras se dibuja: a cuántos metros flota, su radio y lo que sube del centro (partes
## de esa distancia) y a cuántos radianes de una estrella basta con pasar.
const NEAR: float = 9.0
const SPAN: float = 0.43
const RAISE: float = 0.02
const CATCH: float = 0.075
## Con estrellas muy juntas (el cinturón de Orión), esta parte de lo que las separa.
const CATCH_NEAR: float = 0.6
## Segundos que tarda en volar hasta el cristal al soltarla.
const THROW_SEC: float = 0.32
## Un punto de tinta cada tantos radianes, y como mucho cuántos.
const INK_STEP: float = 0.012
const INK_MAX: int = 120
## Metros por delante de la superficie a los que flota cada estrella.
const LIFT: float = 1.4
## Segundos entre rayo y rayo de una figura a medias.
const STEP_SEC: float = 0.09
## Alcance de la figura y, sin nada delante, a cuántos metros queda en el aire.
const SKY_REACH: float = 320.0
const AIR_AT: float = 60.0
const FITS: Array[float] = [1.0, 0.8, 0.62, 0.48, 0.36, 0.25]
## Reparto del daño: la salva de las estrellas y el disparo grande. A medias, cada
## trazo vale como en la figura entera, pero sin remate.
const CARVE_SHARE: float = 0.6
const FINAL_SHARE: float = 0.4
## Golpes de cada tiro de la salva.
const CARVES: int = 2
## Desde este nivel (los de las bombas), el doble.
const CARVES_MORE_LEVEL: int = 13
## Lo que abarca la salva en el cristal: metros por unidad de la figura (nivel 1, nivel 15).
const SPREAD := Vector2(9.0, 30.0)


class Star:
	var at: Vector3
	## Donde flota mientras se dibuja.
	var near: Vector3
	## Punto de la superficie que tiene detrás.
	var ground: Vector3
	var normal: Vector3
	var collider: Object


## Completa: se ha llegado a la última estrella.
var closed: bool = false
## Depuración (capturas): la que sale siempre; -1, la que toque por nivel.
var asked: int = -1
## Lo grande que se ve cada estrella y a cuántos radianes basta con pasar en esta figura.
var _sizes: PackedFloat32Array = PackedFloat32Array()
var _catch: float = CATCH
## La figura entera, y las estrellas ya encendidas en el orden en que se han dibujado.
var _figure: Array[Star] = []
var _points: Array[Vector2] = []
var _stars: Array[Star] = []
var _kind: int = -1
## Sentido en el que se recorre (0: aún no se sabe) y si se mantiene el clic.
var _way: int = 0
var _held: bool = false
var _pen: Vector3
## Trazo a mano desde la última estrella (direcciones desde el ojo).
var _ink: PackedVector3Array = PackedVector3Array()
var _ink_mesh: MeshInstance3D
var _unlit: Array[MeshInstance3D] = []
var _guides: Array[MeshInstance3D] = []
var _quads: Array[MeshInstance3D] = []
var _threads: Array[MeshInstance3D] = []
var _clock: float = 0.0
var _born: PackedFloat32Array = PackedFloat32Array()
var _done: bool = false
var _firing: float = -1.0
var _next: int = 0
## Por dónde pasa el haz.
var _path: Array[Star] = []
var _center: Star
var _cannon: StarCannon


func _ready() -> void:
	top_level = true
	for i: int in MAX_STARS:
		_quads.append(_star_quad(i))
		_threads.append(_thread_mesh())
		_unlit.append(_star_quad(i))
		_guides.append(_thread_mesh())
	_ink_mesh = _thread_mesh()
	_born.resize(MAX_STARS)
	_cannon = StarCannon.new()
	_cannon.setup(arts, def)
	add_child(_cannon)
	_cannon.carved.connect(_carve)
	_cannon.landed.connect(_land)
	set_process(false)


func _star_quad(i: int) -> MeshInstance3D:
	var q: MeshInstance3D = HdFx.quad(STAR_SHADER, 1.0, 9)
	var m: ShaderMaterial = q.material_override
	m.set_shader_parameter(&"color", StarCannon.STAR)
	m.set_shader_parameter(&"rays", 1.7)
	m.set_shader_parameter(&"ray_count", 4.0)
	m.set_shader_parameter(&"falloff", 3.6)
	m.set_shader_parameter(&"cover", 0.35)
	m.set_shader_parameter(&"seed", float(i))
	q.top_level = true
	q.visible = false
	add_child(q)
	return q


func _thread_mesh() -> MeshInstance3D:
	var t: MeshInstance3D = SpellArt.ribbon(2, 8)
	SpellArt.mat(t).set_shader_parameter(&"color", StarCannon.STAR)
	SpellArt.mat(t).set_shader_parameter(&"hot", StarCannon.STAR_HOT)
	add_child(t)
	return t


func total() -> int:
	return _figure.size()


func pips() -> Vector2i:
	return Vector2i(_stars.size(), total())


func tone() -> Color:
	return StarCannon.STAR


func tone_hot() -> Color:
	return StarCannon.STAR_HOT


func needs_view() -> bool:
	return true


func cursor_uv() -> Vector2:
	return _cursor


func guide() -> String:
	if _stars.is_empty():
		return GUIDE[0]
	if not _held:
		return GUIDE[2]
	return GUIDE[3] if _stars.size() >= total() - 1 else GUIDE[1]


## La estrella que toca.
func pointer() -> Vector3:
	return _figure[_goal(1 if _way == 0 else _way)].near if not _done else Vector3.INF


func pointer_text() -> String:
	if _stars.is_empty():
		return POINT_START
	return POINT_CLOSE if _stars.size() >= total() - 1 else ""


## El nombre de la constelación.
func subject() -> String:
	return StarFigures.NAMES[_kind] if _kind >= 0 else ""


## Índice en la figura de la estrella `i` del trazo yendo en el sentido `way`.
func _index(i: int, way: int) -> int:
	return clampi(i if way > 0 else total() - 1 - i, 0, total() - 1)


## La siguiente estrella del trazo.
func _goal(way: int) -> int:
	return _index(_stars.size(), way)


func begin() -> bool:
	if _firing >= 0.0 or _cannon.is_busy():
		return false
	_stars.clear()
	closed = false
	_done = false
	_clock = 0.0
	_hide()
	_way = 0
	_held = false
	_ink.clear()
	_kind = asked if asked >= 0 else StarFigures.pick(level, _kind)
	_sizes = StarFigures.sizes(_kind)
	_lay_out(StarFigures.points(_kind))
	var up: Vector3 = arts.aim()["position"]
	arts.stage.enter(self, ArtStage.Backdrop.NIGHT, up + Vector3.UP * 25.0, 0.6)
	set_process(true)
	return true


## Coloca la figura delante del mago, y cada estrella donde caerá: sobre lo que tiene detrás, con la
## figura encogida lo justo para que quepa entera en el cristal (si lo hay).
func _lay_out(points: Array[Vector2]) -> void:
	var cam: Camera3D = arts.camera
	var eye: Vector3 = cam.global_position
	_figure.clear()
	_points = points
	var fit: float = _fit(points)
	for p: Vector2 in points:
		var s := Star.new()
		s.near = eye + _toward(p) * NEAR
		var dir: Vector3 = _toward(p * fit)
		var r: Dictionary = arts.cast_ray(eye, eye + dir.normalized() * SKY_REACH)
		if r.is_empty():
			s.at = eye + dir * AIR_AT
			r = arts.landing(s.at)  # en el aire: el rayo cae a lo que tiene debajo
		else:
			# Flota hacia el mago (no hacia fuera del cristal): queda justo donde se ve.
			s.at = r["position"]
			s.at += (eye - s.at).normalized() * LIFT
		s.ground = r["position"]
		s.normal = r["normal"]
		s.collider = r["collider"]
		_figure.append(s)
	_catch = CATCH
	for i: int in points.size():
		for j: int in i:
			var apart: float = _toward(points[i]).angle_to(_toward(points[j]))
			if apart > 0.001:
				_catch = minf(_catch, apart * CATCH_NEAR)
	# El cursor sale ya en la primera: basta con apretar.
	_cursor = star_uv(0)
	_pen = _cursor_dir()


## Dirección desde el ojo (a un metro de fondo) de un punto de la figura.
func _toward(p: Vector2) -> Vector3:
	return arts.camera.global_basis * Vector3(p.x * SPAN, p.y * SPAN + RAISE, -1.0)


## El mayor tamaño con el que todas las estrellas dan en el cristal (1 si con ninguno).
func _fit(points: Array[Vector2]) -> float:
	var eye: Vector3 = arts.camera.global_position
	for k: float in FITS:
		var all: bool = true
		for p: Vector2 in points:
			var way: Vector3 = _toward(p * k).normalized()
			all = all and SpellArts.on_crystal(arts.cast_ray(eye, eye + way * SKY_REACH))
			if not all:
				break
		if all:
			return k
	return 1.0


## Dónde se ve en la pantalla (0..1) la estrella `i` de la figura: demos y tests.
func star_uv(i: int) -> Vector2:
	var cam: Camera3D = arts.camera
	var size: Vector2 = cam.get_viewport().get_visible_rect().size
	return cam.unproject_position(_figure[i % total()].near) / size


func input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		_slide_cursor((event as InputEventMouseMotion).relative)
		_draw_to()
		return true
	if event.is_action_pressed(&"cast_left"):
		press(true)
		return true
	if event.is_action_released(&"cast_left"):
		press(false)
		return true
	if event.is_action_pressed(&"cast_right"):
		_done = true
		return true
	return event.is_action(&"cast_right")


## Aprieta o suelta el clic.
func press(on: bool) -> void:
	_held = on
	_ink.clear()
	_pen = _cursor_dir()
	_draw_to()


## Coloca el cursor (0..1) sin ratón: demos, capturas y tests.
func point(uv: Vector2) -> void:
	_cursor = uv
	_draw_to()


## El trazo llega al cursor: enciende las estrellas por las que haya pasado.
func _draw_to() -> void:
	var from: Vector3 = _pen
	var to: Vector3 = _cursor_dir()
	_pen = to
	if not _held or _done:
		return
	# Un gesto rápido salta de lado a lado entre dos fotogramas: se mira todo el tramo.
	var steps: int = maxi(ceili(from.angle_to(to) / INK_STEP), 1)
	for i: int in steps:
		var at: Vector3 = from.slerp(to, float(i + 1) / float(steps)).normalized()
		if not _stars.is_empty():
			_ink.append(at)
			if _ink.size() > INK_MAX:
				_ink.remove_at(0)
		_touch(at)
		if _done:
			return


func _touch(at: Vector3) -> void:
	var ways: Array[int] = [_way]
	if _way == 0:
		ways = [1, -1]
	for way: int in ways:
		var i: int = _goal(way)
		var to: Vector3 = _figure[i].near - arts.camera.global_position
		if at.angle_to(to) > _catch:
			continue
		_way = way
		_light(_figure[i])
		if _stars.size() == total():
			_close()
		return


## Enciende una estrella y deja recto el trazo que llega hasta ella.
func _light(s: Star) -> void:
	_stars.append(s)
	_ink.clear()
	var idx: int = _stars.size() - 1
	_born[idx] = _clock
	# Notas de una escala: la figura suena como una melodía que sube.
	var notes: Array[float] = [1.0, 1.125, 1.25, 1.5, 1.667]
	@warning_ignore("integer_division")
	var octave: float = pow(2.0, float(idx / notes.size()))
	AudioDirector.play_sfx(STAR_SFX, -5.0, 0.75 * notes[idx % notes.size()] * octave)
	arts.shake(0.05)
	if arts.hands:
		arts.hands.play_cast(idx % 2)


func _close() -> void:
	closed = true
	_done = true
	_ink.clear()
	AudioDirector.play_sfx(CLOSE_SFX, -2.0)
	arts.shake(0.25)


func channel(_dt: float) -> bool:
	return not _done


func release() -> void:
	_held = false
	_ink.clear()
	if _stars.is_empty():
		_hide()
		arts.stage.leave(self)
		return
	_center = Star.new()
	for s: Star in _stars:
		_center.at += s.at / float(_stars.size())
	_drop(_center)
	arts.shake(0.4)
	if closed:
		_launch()
		return
	_firing = 0.0
	_next = 0
	AudioDirector.play_sfx(FIRE_SFX, -4.0, 1.2, AudioDirector.VALLEY_BUS)


## La figura cerrada sube al cielo: desde aquí manda el cañón, que apunta solo a la parte más grande
## que quede de cristal a la vista. Sin cristal, a donde se dibujó.
func _launch() -> void:
	var n: int = _stars.size()
	var shape := PackedVector2Array()
	var sizes := PackedFloat32Array()
	var from := PackedVector3Array()
	var ground := PackedVector3Array()
	_path.clear()
	var spread: float = lerpf(SPREAD.x, SPREAD.y, float(level - 1) / 14.0)
	var found: Dictionary = CrystalSeeker.biggest(arts, spread * 1.3)
	if not found.is_empty():
		_center.at = found["position"]
		_center.normal = found["normal"]
		_center.collider = found["collider"]
	var carves: int = CARVES if level < CARVES_MORE_LEVEL else CARVES * 2
	for i: int in n:
		var star: int = _index(i, _way)
		shape.append(_points[star])
		sizes.append(_sizes[star])
		from.append(_stars[i].near)
	for i: int in n:
		# Del último punto no sale trazo: sólo él.
		for k: int in carves if i < n - 1 else 1:
			var p: Vector2 = shape[i].lerp(shape[mini(i + 1, n - 1)], float(k) / float(carves))
			var s: Star = _mark(p * spread)
			_path.append(s)
			ground.append(s.at)
	_stars.clear()
	_hide()
	AudioDirector.hush_before(StarCannon.lead(), 1.0)
	_cannon.launch(shape, sizes, from, ground, _center.at, def.amount(level))
	_cannon.caption(subject())


## Dónde cae el tiro que va a `off` m del centro (a lo ancho y a lo alto, como lo ve el mago). Si
## ahí ya no hay cristal, más hacia el centro.
func _mark(off: Vector2) -> Star:
	var way: Vector3 = (_center.at - arts.camera.global_position).normalized()
	var right: Vector3 = way.cross(Vector3.UP).normalized()
	var up: Vector3 = right.cross(way)
	var s := Star.new()
	for k: float in [1.0, 0.75, 0.5, 0.25]:
		s.at = _center.at + (right * off.x + up * off.y) * k
		_drop(s)
		if SpellArts.is_crystal(s.collider):
			return s
	s.at = _center.at
	s.normal = _center.normal
	s.collider = _center.collider
	return s


## Un tiro de la salva se clava en un punto de la figura.
func _carve(index: int) -> void:
	var s: Star = _path[index]
	var share: float = CARVE_SHARE / float(_path.size())
	arts.strike(arts.make_hit(self, s.at, s.normal, share, true), s.collider)


func _land() -> void:
	arts.strike(
		arts.make_hit(self, _center.at, _center.normal, FINAL_SHARE, false), _center.collider
	)
	var crystal: MotherCrystal = arts.crystal()
	if crystal:
		crystal.flash(0.8)
	arts.stage.finale(self, _center.at, _center.normal)
	arts.stage.rain(self, _center.at, ArtStage.finale_radius(level) * 1.5, 2.6)
	arts.stage.leave(self, 2.6)


## Lleva un punto del aire a la superficie que tapa desde el mago.
func _drop(s: Star) -> void:
	var eye: Vector3 = arts.camera.global_position
	var r: Dictionary = arts.cast_ray(eye, eye + (s.at - eye).normalized() * SKY_REACH)
	if r.is_empty():
		r = arts.landing(s.at)
	s.at = r["position"]
	s.normal = r["normal"]
	s.collider = r["collider"]


func cancel() -> void:
	arts.stage.leave(self)
	_stars.clear()
	_firing = -1.0
	_cannon.stop()
	_hide()
	set_process(false)


func _hide() -> void:
	for mi: MeshInstance3D in _quads + _threads + _unlit + _guides:
		mi.visible = false
	_ink_mesh.visible = false


func _process(delta: float) -> void:
	var dt: float = HitStop.real(delta)
	_clock += dt
	if _firing >= 0.0:
		_firing += delta
		_discharge()
	if _stars.is_empty() and arts.active() != self:
		set_process(false)
		return
	_draw_guide()
	_draw_figure()


## Una figura a medias: un rayo por cada trazo hecho y se acabó.
func _discharge() -> void:
	var links: int = maxi(_stars.size() - 1, 1)
	var crystal: MotherCrystal = arts.crystal()
	while _next < links and _firing - THROW_SEC >= STEP_SEC * float(_next):
		var a: Star = _stars[_next]
		var b: Star = _stars[mini(_next + 1, _stars.size() - 1)]
		if crystal and a != b:
			crystal.draw_bolt(a.at, b.at, 0.5, StarCannon.STAR_HOT, 0.45)
			crystal.draw_bolt(a.at, b.at, 0.95, StarCannon.STAR, 0.3)
		var hit: SpellHit = arts.make_hit(
			self, b.ground, b.normal, CARVE_SHARE / float(total()), true
		)
		hit.fx_scale *= 0.5
		arts.strike(hit, b.collider)
		_next += 1
	if _next < links:
		return
	arts.stage.leave(self, 0.3)
	_firing = -1.0
	_stars.clear()
	_hide()


## Lo que falta por dibujar: líneas tenues y estrellas apagadas, con la que toca latiendo.
func _draw_guide() -> void:
	var on: bool = arts.active() == self and not _done
	var eye: Vector3 = arts.camera.global_position
	var n: int = total()
	var next: int = _goal(1 if _way == 0 else _way)
	var beat: float = 0.5 + 0.5 * sin(_clock * 7.0)
	for i: int in n:
		var s: Star = _figure[i]
		var to: Star = _figure[mini(i + 1, n - 1)]
		_guides[i].visible = on and i < n - 1
		_unlit[i].visible = on and (i == next or s not in _stars)
		if not on:
			continue
		var hot: bool = not _stars.is_empty() and (_stars[-1] == s or _stars[-1] == to)
		hot = hot and (_figure[next] == s or _figure[next] == to)
		_line(_guides[i], s.near, to.near, eye, 0.3 + 0.35 * beat if hot else 0.2, 0.005)
		var size: float = 0.13 + 0.07 * beat if i == next else 0.06 * _sizes[i]
		_unlit[i].global_position = s.near
		_unlit[i].scale = Vector3.ONE * NEAR * maxf(size, 0.001)
		(_unlit[i].material_override as ShaderMaterial).set_shader_parameter(
			&"intensity", 1.6 if i == next else 0.7
		)
	# La tinta: de la última estrella al cursor, tal y como va la mano.
	_ink_mesh.visible = on and _held and not _stars.is_empty() and _ink.size() >= 2
	if not _ink_mesh.visible:
		return
	var pts := PackedVector3Array([_stars[-1].near])
	for d: Vector3 in _ink:
		pts.append(eye + d * NEAR)
	SpellArt.draw_ribbon(_ink_mesh, pts, NEAR * 0.009, eye, false)
	SpellArt.mat(_ink_mesh).set_shader_parameter(&"clock", _clock)
	SpellArt.mat(_ink_mesh).set_shader_parameter(&"energy", 1.2)


## Dónde está ahora una estrella encendida: flotando delante o camino del cristal.
func _spot(s: Star) -> Vector3:
	var k: float = clampf(_firing / THROW_SEC, 0.0, 1.0)
	return s.near.lerp(s.at, k * k)


func _draw_figure() -> void:
	var eye: Vector3 = arts.camera.global_position
	var burn: float = 1.0 if _firing < 0.0 else 1.6
	for i: int in _stars.size():
		var s: Star = _stars[i]
		var pop: float = exp(-(_clock - _born[i]) * 6.0)
		var q: MeshInstance3D = _quads[i]
		# Tamaño fijo en pantalla: a 100 m se ven igual que a 20.
		var at: Vector3 = _spot(s)
		var far: float = eye.distance_to(at)
		q.visible = true
		q.global_position = at
		var big: float = maxf(_sizes[_index(i, _way)], 0.001)
		q.scale = (
			Vector3.ONE * far * (0.115 + 0.12 * pop) * (1.0 + 0.1 * sin(_clock * 7.0 + i)) * big
		)
		(q.material_override as ShaderMaterial).set_shader_parameter(
			&"intensity", (2.0 + 2.0 * pop) * burn
		)
		var j: int = i + 1
		var link: bool = j < _stars.size()
		_threads[i].visible = link
		if link:
			_thread(i, at, _spot(_stars[j]), eye, burn)


func _thread(i: int, from: Vector3, to: Vector3, eye: Vector3, energy: float) -> void:
	_line(_threads[i], from, to, eye, energy, 0.011)


## Hilo recto de medio ancho `thick` (por metro de distancia al ojo).
func _line(
	t: MeshInstance3D, from: Vector3, to: Vector3, eye: Vector3, energy: float, thick: float
) -> void:
	var pts := PackedVector3Array()
	for k: int in 9:
		pts.append(from.lerp(to, float(k) / 8.0))
	SpellArt.draw_ribbon(t, pts, eye.distance_to(from) * thick, eye, false)
	var m: ShaderMaterial = SpellArt.mat(t)
	m.set_shader_parameter(&"clock", _clock)
	m.set_shader_parameter(&"energy", energy)


func warm_up(at: Vector3) -> void:
	_cannon.warm_up(at)
	_quads[0].global_position = at
	_quads[0].visible = true
	_threads[0].visible = true
	_thread(0, at, at + Vector3.RIGHT, at + Vector3.BACK * 5.0, 1.0)
	get_tree().create_timer(0.4).timeout.connect(_hide)
