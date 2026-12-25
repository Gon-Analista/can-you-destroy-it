class_name Constellation
extends SpellArt
## Constelación (Rayo): el tiempo va a rastras y delante aparece una figura de estrellas apagadas
## (`StarFigures`). Se dibuja con el ratón de un solo trazo, sin soltar el clic: cada estrella por
## la que pasa se enciende y la une a la anterior, en el sentido que se quiera. Al volver a la
## primera la figura se cierra, sale volando hasta el cristal, el rayo la recorre de estrella en
## estrella y el cielo entero cae dentro: la misma figura, gigante, se enciende arriba, se ata a la
## tuya y se desploma. Si se deja a medias sólo descargan los trazos hechos.

const STAR_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
const STAR_SFX: AudioStream = preload("res://audio/sfx/sfx_star_place_01.ogg")
const CLOSE_SFX: AudioStream = preload("res://audio/sfx/sfx_star_close_01.ogg")
const COLLAPSE_SFX: AudioStream = preload("res://audio/sfx/sfx_star_collapse_01.ogg")
const FINAL_SFX: AudioStream = preload("res://audio/sfx/sfx_star_final_01.ogg")
const FIRE_SFX: AudioStream = preload("res://audio/sfx/sfx_star_fire_01.ogg")
const MAX_STARS: int = 9
## Los pasos, según lo que lleves hecho.
# i18n
const GUIDE: Array[String] = [
	"MANTÉN EL CLIC Y SIGUE LA FIGURA",
	"SIN SOLTAR, HASTA LA ESTRELLA QUE BRILLA",
	"MANTÉN EL CLIC PARA SEGUIR DIBUJANDO",
	"VUELVE A LA PRIMERA Y CAE EL CIELO",
]
# i18n
const POINT_START: String = "EMPIEZA AQUÍ"
# i18n
const POINT_CLOSE: String = "CIERRA AQUÍ"
## La figura mientras se dibuja: a cuántos metros flota, su radio y lo que sube del centro (partes
## de esa distancia) y a cuántos radianes de una estrella basta con pasar.
const NEAR: float = 9.0
const SPAN: float = 0.37
const RAISE: float = 0.02
const CATCH: float = 0.075
## Segundos que tarda en volar hasta el cristal al soltarla.
const THROW_SEC: float = 0.32
## Un punto de tinta cada tantos radianes, y como mucho cuántos.
const INK_STEP: float = 0.012
const INK_MAX: int = 120
## Metros por delante de la superficie a los que flota cada estrella.
const LIFT: float = 1.4
## Segundos entre estrella y estrella al descargar, y entre los rayos del cielo.
const STEP_SEC: float = 0.09
const SKY_STEP_SEC: float = 0.12
const SKY_HEIGHT: float = 90.0
## Alcance de la figura y, sin nada delante, a cuántos metros queda en el aire.
const SKY_REACH: float = 320.0
const AIR_AT: float = 60.0
const FITS: Array[float] = [1.0, 0.8, 0.62, 0.48, 0.36, 0.25]
## Reparto del daño: la línea entre estrellas y, sólo si se cierra, el cielo y el golpe final.
const LINE_SHARE: float = 0.4
const SKY_SHARE: float = 0.35
const FINAL_SHARE: float = 0.25
## La figura del cielo: cuánto por encima de la tuya, cuánto hacia el mago y su radio (partes de la
## distancia al mago: cabe entera en la pantalla de cerca y de lejos), el aumento con el que cae y
## lo que tarda en desplomarse.
const GREAT_UP: float = 0.21
const GREAT_NEAR: float = 0.22
const GREAT_SPAN: float = 0.27
const GREAT_LAND: float = 1.5
const GREAT_FALL_SEC: float = 0.6


class Star:
	var at: Vector3
	## Donde flota mientras se dibuja.
	var near: Vector3
	## Punto de la superficie que tiene detrás.
	var ground: Vector3
	var normal: Vector3
	var collider: Object


var closed: bool = false
## La figura entera, y las estrellas ya encendidas en el orden en que se han dibujado.
var _figure: Array[Star] = []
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
var _sky: Array[Star] = []
var _center: Star
var _great_quads: Array[MeshInstance3D] = []
var _great_threads: Array[MeshInstance3D] = []
var _beams: Array[MeshInstance3D] = []
## Centro y aumento de la figura del cielo (persiguen a la que se dibuja).
var _great_mid: Vector3
var _great_scale: float = 0.0
## 0..1: cuánto ha caído ya, y su encendido.
var _fall: float = 0.0
var _blaze: float = 0.0


func _ready() -> void:
	top_level = true
	for i: int in MAX_STARS:
		_quads.append(_star_quad(i))
		_great_quads.append(_star_quad(i + MAX_STARS))
		_threads.append(_thread_mesh())
		_great_threads.append(_thread_mesh())
		_beams.append(_thread_mesh())
		_unlit.append(_star_quad(i))
		_guides.append(_thread_mesh())
	_ink_mesh = _thread_mesh()
	_born.resize(MAX_STARS)
	set_process(false)


func _star_quad(i: int) -> MeshInstance3D:
	var q: MeshInstance3D = HdFx.quad(STAR_SHADER, 1.0, 9)
	var m: ShaderMaterial = q.material_override
	m.set_shader_parameter(&"color", def.color)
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
	SpellArt.mat(t).set_shader_parameter(&"color", def.color)
	SpellArt.mat(t).set_shader_parameter(&"hot", def.hot)
	add_child(t)
	return t


func total() -> int:
	return _figure.size()


func pips() -> Vector2i:
	return Vector2i(_stars.size(), total())


func needs_view() -> bool:
	return true


func cursor_uv() -> Vector2:
	return _cursor


func guide() -> String:
	if _stars.is_empty():
		return GUIDE[0]
	if not _held:
		return GUIDE[2]
	return GUIDE[3] if _stars.size() == total() else GUIDE[1]


## La estrella que toca.
func pointer() -> Vector3:
	return _figure[_goal(1 if _way == 0 else _way)].near if not _done else Vector3.INF


func pointer_text() -> String:
	if _stars.is_empty():
		return POINT_START
	return POINT_CLOSE if _stars.size() == total() else ""


## Índice de la siguiente estrella del trazo yendo en el sentido `way`.
func _goal(way: int) -> int:
	return posmod(_stars.size() * way, total())


func begin() -> bool:
	if _firing >= 0.0:
		return false
	_stars.clear()
	_sky.clear()
	closed = false
	_done = false
	_clock = 0.0
	_great_scale = 0.0
	_fall = 0.0
	_blaze = 0.0
	_hide()
	_way = 0
	_held = false
	_ink.clear()
	_kind = StarFigures.pick(level, _kind)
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
		if at.angle_to(to) > CATCH:
			continue
		if _stars.size() == total():
			_close()
			return
		if not _stars.is_empty():
			_way = way
		_light(_figure[i])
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
		_center.normal += s.normal
	_center.normal = _center.normal.normalized()
	_drop(_center)
	_sky.clear()
	if closed:
		for i: int in roundi(def.amount(level)):
			_sky.append(_inside(i))
	_firing = 0.0
	_next = 0
	AudioDirector.play_sfx(FIRE_SFX, 0.0, 1.0, AudioDirector.VALLEY_BUS)
	if closed:
		var bolts: float = STEP_SEC * float(_stars.size()) + SKY_STEP_SEC * float(_sky.size())
		AudioDirector.hush_before(THROW_SEC + bolts + 0.18 + GREAT_FALL_SEC, 1.0)
	arts.shake(0.4)


## Un punto cualquiera dentro de la figura (abanico de triángulos desde el centro).
func _inside(i: int) -> Star:
	var n: int = _stars.size()
	var a: Vector3 = _stars[i % n].at
	var b: Vector3 = _stars[(i + 1) % n].at
	var u: float = randf_range(0.25, 0.8)
	var s := Star.new()
	s.at = _center.at.lerp(a.lerp(b, randf()), u)
	s.normal = _center.normal
	_drop(s)
	return s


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
	_hide()
	set_process(false)


func _hide() -> void:
	for mi: MeshInstance3D in (
		_quads + _threads + _great_quads + _great_threads + _beams + _unlit + _guides
	):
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
	if _firing >= 0.0:
		_draw_great(dt)


## El rayo recorre la figura; después (si está cerrada) cae el cielo y, al final, el golpe grande.
func _discharge() -> void:
	var links: int = _stars.size() if closed else maxi(_stars.size() - 1, 1)
	var crystal: MotherCrystal = arts.crystal()
	var since: float = _firing - THROW_SEC
	while _next < links and since >= STEP_SEC * float(_next):
		var a: Star = _stars[_next]
		var b: Star = _stars[(_next + 1) % _stars.size()]
		if crystal and a != b:
			crystal.draw_bolt(a.at, b.at, 0.5, def.hot, 0.45)
			crystal.draw_bolt(a.at, b.at, 0.95, def.color, 0.3)
		var share: float = LINE_SHARE / float(maxi(total(), 1))
		var end: Star = b if _next < links - 1 or not closed else a
		var hit: SpellHit = arts.make_hit(self, end.ground, end.normal, share, true)
		hit.fx_scale *= 0.5
		arts.strike(hit, end.collider)
		_next += 1
	var t: float = since - STEP_SEC * float(links) - 0.18
	var i: int = _next - links
	while i >= 0 and i < _sky.size() and t >= SKY_STEP_SEC * float(i):
		var s: Star = _sky[i]
		var from: Vector3 = s.at + Vector3(randf_range(-9, 9), SKY_HEIGHT, randf_range(-9, 9))
		if crystal:
			crystal.sky_bolt(from, s.at, def.hot, 1.0 + 0.09 * float(level))
		arts.strike(
			arts.make_hit(self, s.at, s.normal, SKY_SHARE / float(_sky.size()), true), s.collider
		)
		_next += 1
		i += 1
	if _next < links + _sky.size() or t < SKY_STEP_SEC * float(_sky.size()):
		return
	if closed:
		# La figura del cielo se desploma: el golpe final es ella al llegar.
		if _fall == 0.0:
			AudioDirector.play_sfx(COLLAPSE_SFX, 0.0)
		_fall = clampf((t - SKY_STEP_SEC * float(_sky.size())) / GREAT_FALL_SEC, 0.0, 1.0)
		if _fall < 1.0:
			return
	# Sin cerrar, el final es un chispazo.
	var last: SpellHit = arts.make_hit(
		self, _center.at, _center.normal, FINAL_SHARE * (1.0 if closed else 0.3), not closed
	)
	arts.strike(last, _center.collider)
	if crystal and closed:
		crystal.flash(0.8)
	if closed:
		AudioDirector.play_sfx(FINAL_SFX, 1.0, 1.0, AudioDirector.VALLEY_BUS)
		arts.stage.finale(self, _center.at, _center.normal)
		arts.stage.rain(self, _center.at, ArtStage.finale_radius(level) * 1.5, 2.6)
		arts.stage.leave(self, 2.6)
	else:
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
		var to: Star = _figure[(i + 1) % n]
		_guides[i].visible = on
		_unlit[i].visible = on and (i == next or s not in _stars)
		if not on:
			continue
		var hot: bool = not _stars.is_empty() and (_stars[-1] == s or _stars[-1] == to)
		hot = hot and (_figure[next] == s or _figure[next] == to)
		_line(_guides[i], s.near, to.near, eye, 0.3 + 0.35 * beat if hot else 0.2, 0.005)
		var size: float = 0.13 + 0.07 * beat if i == next else 0.06
		_unlit[i].global_position = s.near
		_unlit[i].scale = Vector3.ONE * NEAR * size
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
		q.scale = (Vector3.ONE * far * (0.115 + 0.12 * pop) * (1.0 + 0.1 * sin(_clock * 7.0 + i)))
		(q.material_override as ShaderMaterial).set_shader_parameter(
			&"intensity", (2.0 + 2.0 * pop) * burn
		)
		var j: int = i + 1
		var link: bool = j < _stars.size() or (closed and i == _stars.size() - 1)
		_threads[i].visible = link
		if link:
			_thread(i, at, _spot(_stars[j % _stars.size()]), eye, burn)


## La figura gigante entre las estrellas: se enciende al soltar la tuya, atada a
## la de abajo por un haz desde cada estrella, y al final cayendo sobre ella.
func _draw_great(dt: float) -> void:
	var n: int = _stars.size()
	if n == 0:
		return
	var eye: Vector3 = arts.camera.global_position
	var mid := Vector3.ZERO
	for s: Star in _stars:
		mid += s.at / float(n)
	var span: float = 3.0
	for s: Star in _stars:
		span = maxf(span, s.at.distance_to(mid))
	var near: Vector3 = (eye - mid) * Vector3(1.0, 0.0, 1.0)
	var far: float = eye.distance_to(mid)
	var goal: Vector3 = mid + Vector3.UP * GREAT_UP * far + near.normalized() * GREAT_NEAR * far
	var follow: float = 1.0 - exp(-dt * 7.0)
	_great_mid = goal if _great_scale <= 0.0 else _great_mid.lerp(goal, follow)
	_great_scale = lerpf(_great_scale, clampf(GREAT_SPAN * far / span, 1.3, 6.0), follow)
	_blaze = move_toward(_blaze, 1.0 if _firing >= 0.0 else 0.0, dt * 3.0)
	var drop: float = pow(_fall, 2.6)
	var at: Vector3 = _great_mid.lerp(mid, drop)
	var big: float = lerpf(_great_scale, GREAT_LAND, drop)
	var turn := Basis(near.normalized(), _fall * 1.2)
	var glow: float = lerpf(0.35, 1.4, _blaze) + 0.8 * _fall
	var spots := PackedVector3Array()
	for s: Star in _stars:
		spots.append(at + turn * (s.at - mid) * big)
	for i: int in n:
		var age: float = _clock - _born[i]
		var born: float = smoothstep(0.1, 0.5, age)
		var q: MeshInstance3D = _great_quads[i]
		q.visible = born > 0.0
		q.global_position = spots[i]
		q.scale = (
			Vector3.ONE * eye.distance_to(spots[i]) * lerpf(0.12, 0.22, _blaze) * maxf(born, 0.01)
		)
		(q.material_override as ShaderMaterial).set_shader_parameter(&"intensity", 2.0 * glow)
		var link: bool = i + 1 < n or closed
		_great_threads[i].visible = link and n > 1
		if _great_threads[i].visible:
			_line(_great_threads[i], spots[i], spots[(i + 1) % n], eye, glow, 0.016)
		_beams[i].visible = _blaze > 0.0 and closed and _fall < 0.9
		if _beams[i].visible:
			_line(_beams[i], spots[i], _stars[i].at, eye, _blaze * 0.6, 0.008)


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
	_quads[0].global_position = at
	_quads[0].visible = true
	_threads[0].visible = true
	_thread(0, at, at + Vector3.RIGHT, at + Vector3.BACK * 5.0, 1.0)
	get_tree().create_timer(0.4).timeout.connect(_hide)
