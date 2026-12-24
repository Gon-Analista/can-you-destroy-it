class_name Constellation
extends SpellArt
## Constelación (Rayo): el tiempo va a rastras y cada clic clava una estrella en el cristal,
## unida a la anterior por un hilo de luz. Pinchar la primera cierra la figura. Al soltar, el
## rayo recorre los hilos de estrella en estrella y, si la cerraste, el cielo entero cae
## dentro de la figura.

const STAR_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
const STAR_SFX: AudioStream = preload("res://audio/sfx/sfx_star_place_01.ogg")
const CLOSE_SFX: AudioStream = preload("res://audio/sfx/sfx_star_close_01.ogg")
const FINAL_SFX: AudioStream = preload("res://audio/sfx/sfx_star_final_01.ogg")
const FIRE_SFX: AudioStream = preload("res://audio/sfx/sfx_star_fire_01.ogg")
const MAX_STARS: int = 12
## Metros por delante de la superficie a los que flota cada estrella.
const LIFT: float = 1.4
## Ángulo (rad) alrededor de la primera estrella en el que un clic cierra la figura.
const CLOSE_AT: float = 0.055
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


func _ready() -> void:
	top_level = true
	for i: int in MAX_STARS:
		var q: MeshInstance3D = HdFx.quad(STAR_SHADER, 1.0, 9)
		var m: ShaderMaterial = q.material_override
		m.set_shader_parameter(&"color", def.color)
		m.set_shader_parameter(&"rays", 1.6)
		m.set_shader_parameter(&"ray_count", 4.0)
		m.set_shader_parameter(&"falloff", 3.0)
		m.set_shader_parameter(&"cover", 0.35)
		m.set_shader_parameter(&"seed", float(i))
		q.top_level = true
		q.visible = false
		add_child(q)
		_quads.append(q)
		var t: MeshInstance3D = SpellArt.ribbon(2, 8)
		SpellArt.mat(t).set_shader_parameter(&"color", def.color)
		SpellArt.mat(t).set_shader_parameter(&"hot", def.hot)
		add_child(t)
		_threads.append(t)
	_born.resize(MAX_STARS)
	set_process(false)


func total() -> int:
	return mini(roundi(def.amount(level)), MAX_STARS)


func pips() -> Vector2i:
	return Vector2i(_stars.size(), total())


func begin() -> bool:
	if _firing >= 0.0:
		return false
	_stars.clear()
	_sky.clear()
	closed = false
	_done = false
	_clock = 0.0
	_hide()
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
	var forward: Vector3 = -arts.camera.global_basis.z
	if _stars.size() >= 3 and forward.angle_to(_stars[0].at - eye) < CLOSE_AT:
		_close()
		return
	if _stars.size() >= total():
		return
	var a: Dictionary = arts.aim()
	if a["collider"] == null:
		return
	var s := Star.new()
	s.normal = a["normal"]
	s.ground = a["position"]
	# Flota hacia el mago (no hacia fuera del cristal): queda justo donde se pinchó.
	s.at = s.ground + (eye - s.ground).normalized() * LIFT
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
		return
	# Con todas puestas y sin clic de más, también se cierra sola: basta con no dejar huecos.
	if not closed and _stars.size() >= total() and total() >= 3:
		closed = true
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
		AudioDirector.hush_before(bolts + 0.18, 1.0)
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
		s.collider = _stars[0].collider
		return
	s.at = r["position"]
	s.normal = r["normal"]
	s.collider = r["collider"]


func cancel() -> void:
	_stars.clear()
	_firing = -1.0
	_hide()
	set_process(false)


func _hide() -> void:
	for q: MeshInstance3D in _quads:
		q.visible = false
	for t: MeshInstance3D in _threads:
		t.visible = false


func _process(delta: float) -> void:
	_clock += HitStop.real(delta)
	if _firing >= 0.0:
		_firing += delta
		_discharge()
	if _stars.is_empty() and arts.active() != self:
		set_process(false)
		return
	_draw_figure()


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
		arts.strike(arts.make_hit(self, end.ground, end.normal, share, true), end.collider)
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
	# Sin cerrar, el final es un chispazo.
	var last: SpellHit = arts.make_hit(
		self, _center.at, _center.normal, FINAL_SHARE * (1.0 if closed else 0.3), not closed
	)
	arts.strike(last, _center.collider)
	if crystal and closed:
		crystal.flash(0.8)
	if closed:
		AudioDirector.play_sfx(FINAL_SFX, 1.0, 1.0, AudioDirector.VALLEY_BUS)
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


func _thread(i: int, from: Vector3, to: Vector3, eye: Vector3, energy: float) -> void:
	var t: MeshInstance3D = _threads[i]
	var pts := PackedVector3Array()
	for k: int in 9:
		pts.append(from.lerp(to, float(k) / 8.0))
	SpellArt.draw_ribbon(t, pts, eye.distance_to(from) * 0.011, eye, false)
	var m: ShaderMaterial = SpellArt.mat(t)
	m.set_shader_parameter(&"clock", _clock)
	m.set_shader_parameter(&"energy", energy)


func warm_up(at: Vector3) -> void:
	_quads[0].global_position = at
	_quads[0].visible = true
	_threads[0].visible = true
	_thread(0, at, at + Vector3.RIGHT, at + Vector3.BACK * 5.0, 1.0)
	get_tree().create_timer(0.4).timeout.connect(_hide)
