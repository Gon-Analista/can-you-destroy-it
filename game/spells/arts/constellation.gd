class_name Constellation
extends SpellArt
## Constelación (Rayo): el tiempo va a rastras y cada clic clava una estrella en el cristal (o en
## el aire, si no hay nada delante), unida a la anterior por un hilo de luz. Pinchar la primera, o
## poner la última, cierra la figura; el HUD va diciendo el paso siguiente (`guide`). Entonces el
## rayo recorre los hilos de estrella en estrella y, si la cerraste, el cielo entero cae
## dentro de la figura. Se hace de noche y la figura que dibujas aparece también, gigante, entre las
## estrellas del cielo: al cerrarla se enciende, se ata a la tuya y se desploma sobre el cristal.

const STAR_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
const STAR_SFX: AudioStream = preload("res://audio/sfx/sfx_star_place_01.ogg")
const CLOSE_SFX: AudioStream = preload("res://audio/sfx/sfx_star_close_01.ogg")
const COLLAPSE_SFX: AudioStream = preload("res://audio/sfx/sfx_star_collapse_01.ogg")
const FINAL_SFX: AudioStream = preload("res://audio/sfx/sfx_star_final_01.ogg")
const FIRE_SFX: AudioStream = preload("res://audio/sfx/sfx_star_fire_01.ogg")
const MAX_STARS: int = 12
## Los pasos, según lo que lleves hecho.
# i18n
const GUIDE: Array[String] = [
	"APUNTA Y HAZ CLIC: PONES UNA ESTRELLA",
	"MIRA A OTRO LADO Y HAZ CLIC: PONES OTRA",
	"UNA MÁS Y YA PUEDES CERRAR LA FIGURA",
	"PINCHA LA PRIMERA: SE CIERRA Y CAE EL CIELO",
	"¡CLIC! AQUÍ SE CIERRA",
]
## Metros por delante de la superficie a los que flota cada estrella.
const LIFT: float = 1.4
## Ángulo (rad) alrededor de la primera estrella en el que un clic cierra la figura.
const CLOSE_AT: float = 0.08
## Segundos entre estrella y estrella al descargar, y entre los rayos del cielo.
const STEP_SEC: float = 0.09
const SKY_STEP_SEC: float = 0.12
const SKY_HEIGHT: float = 90.0
## Rayos del cielo de una figura cerrada: dos y uno más cada tantos niveles.
const SKY_BASE: int = 2
const SKY_EVERY: int = 3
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
	## Punto de la superficie que tiene detrás.
	var ground: Vector3
	var normal: Vector3
	var collider: Object


var closed: bool = false
var _stars: Array[Star] = []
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
	return mini(roundi(def.amount(level)), MAX_STARS)


func pips() -> Vector2i:
	return Vector2i(_stars.size(), total())


func guide() -> String:
	if _aims_first():
		return GUIDE[4]
	return GUIDE[mini(_stars.size(), 3)]


## La primera estrella, en cuanto se puede cerrar la figura en ella.
func pointer() -> Vector3:
	return _stars[0].at if _stars.size() >= 3 and not closed else Vector3.INF


## Se está mirando a la primera estrella y ya se puede cerrar.
func _aims_first() -> bool:
	if _stars.size() < 3:
		return false
	var to: Vector3 = _stars[0].at - arts.camera.global_position
	return (-arts.camera.global_basis.z).angle_to(to) < CLOSE_AT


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
	var up: Vector3 = arts.aim()["position"]
	arts.stage.enter(self, ArtStage.Backdrop.NIGHT, up + Vector3.UP * 25.0, 0.6)
	set_process(true)
	return true


func input(event: InputEvent) -> bool:
	if event.is_action_pressed(&"cast_left"):
		place()
		return true
	if event.is_action_pressed(&"cast_right"):
		_done = true
		return true
	return event.is_action(&"cast_left") or event.is_action(&"cast_right")


## Clava una estrella donde se mira, o cierra la figura si es sobre la primera.
func place() -> void:
	if _done or closed:
		return
	var eye: Vector3 = arts.camera.global_position
	if _aims_first():
		_close()
		return
	if _stars.size() >= total():
		return
	var a: Dictionary = arts.aim()
	var s := Star.new()
	s.at = a["position"]
	if a["collider"] == null:
		a = arts.landing(s.at)  # en el aire: el rayo cae a lo que tiene debajo
	else:
		# Flota hacia el mago (no hacia fuera del cristal): queda justo donde se pinchó.
		s.at += (eye - s.at).normalized() * LIFT
	s.normal = a["normal"]
	s.ground = a["position"]
	s.collider = a["collider"]
	_stars.append(s)
	_born[_stars.size() - 1] = _clock
	# Notas de una escala: la figura suena como una melodía que sube.
	var notes: Array[float] = [1.0, 1.125, 1.25, 1.5, 1.667]
	var idx: int = _stars.size() - 1
	@warning_ignore("integer_division")
	var octave: float = pow(2.0, float(idx / notes.size()))
	AudioDirector.play_sfx(STAR_SFX, -5.0, 0.75 * notes[idx % notes.size()] * octave)
	if arts.hands:
		arts.hands.play_cast(idx % 2)
	if _stars.size() >= total() and total() >= 3:
		_close()  # la última cierra sola


func _close() -> void:
	closed = true
	_done = true
	AudioDirector.play_sfx(CLOSE_SFX, -2.0)
	arts.shake(0.25)


func channel(_dt: float) -> bool:
	return not _done


func release() -> void:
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
		@warning_ignore("integer_division")
		for i: int in SKY_BASE + level / SKY_EVERY:
			_sky.append(_inside(i))
	_firing = 0.0
	_next = 0
	AudioDirector.play_sfx(FIRE_SFX, 0.0, 1.0, AudioDirector.VALLEY_BUS)
	if closed:
		var bolts: float = STEP_SEC * float(_stars.size()) + SKY_STEP_SEC * float(_sky.size())
		AudioDirector.hush_before(bolts + 0.18 + GREAT_FALL_SEC, 1.0)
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
	var r: Dictionary = arts.cast_ray(eye, eye + (s.at - eye).normalized() * 320.0)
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
	for mi: MeshInstance3D in _quads + _threads + _great_quads + _great_threads + _beams:
		mi.visible = false


func _process(delta: float) -> void:
	var dt: float = HitStop.real(delta)
	_clock += dt
	if _firing >= 0.0:
		_firing += delta
		_discharge()
	if _stars.is_empty() and arts.active() != self:
		set_process(false)
		return
	_draw_figure()
	_draw_great(dt)


## El rayo recorre la figura; después (si está cerrada) cae el cielo y, al final, el golpe grande.
func _discharge() -> void:
	var links: int = _stars.size() if closed else maxi(_stars.size() - 1, 1)
	var crystal: MotherCrystal = arts.crystal()
	while _next < links and _firing >= STEP_SEC * float(_next):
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
	var t: float = _firing - STEP_SEC * float(links) - 0.18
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


func _draw_figure() -> void:
	var eye: Vector3 = arts.camera.global_position
	var burn: float = 1.0 if _firing < 0.0 else 1.6
	for i: int in _stars.size():
		var s: Star = _stars[i]
		var pop: float = exp(-(_clock - _born[i]) * 6.0)
		var q: MeshInstance3D = _quads[i]
		# Tamaño fijo en pantalla: a 100 m se ven igual que a 20.
		var far: float = eye.distance_to(s.at)
		var first: float = 1.35 if i == 0 and _stars.size() >= 3 and not closed else 1.0
		q.visible = true
		q.global_position = s.at
		q.scale = (
			Vector3.ONE * far * (0.115 + 0.12 * pop) * first * (1.0 + 0.1 * sin(_clock * 7.0 + i))
		)
		(q.material_override as ShaderMaterial).set_shader_parameter(
			&"intensity", (2.0 + 2.0 * pop) * burn
		)
		var j: int = i + 1
		var link: bool = j < _stars.size() or (closed and i == _stars.size() - 1)
		_threads[i].visible = link
		if link:
			var to: Vector3 = _stars[j % _stars.size()].at
			_thread(i, s.at, to, eye, burn)
	# El hilo que aún no tiene final va de la última estrella a la mira.
	if arts.active() == self and not _stars.is_empty() and not _done and _stars.size() < total():
		var a: Dictionary = arts.aim()
		var last: int = _stars.size() - 1
		_threads[last].visible = true
		var aimed: Vector3 = a["position"]
		_thread(last, _stars[last].at, aimed, eye, 0.45)


## La figura gigante entre las estrellas: tenue mientras se dibuja, en llamas al soltarla, atada a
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
