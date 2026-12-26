class_name StarCannon
extends Node3D
## El Cañón Estelar: la minicinemática con la que acaba la Constelación. El dibujo sale disparado al
## cielo de verdad, a cientos de metros sobre el valle, y se construye con estrellas que llegan de
## todas partes, trazo a trazo. Entonces la constelación es una batería: cada estrella dispara un
## cañonazo que abre su sitio en el cristal. Después el cielo se apaga, todo se junta en un punto en
## silencio y sale el disparo grande: una columna con la galaxia dentro. El daño lo pone el Arte
## (`carved`, `landed`); esto lleva los tiempos.

## Se clava el punto `index` del recorrido.
signal carved(index: int)
## Llega el disparo grande.
signal landed

const STARS_SHADER: Shader = preload("res://spells/arts/art_stars.gdshader")
const GLOW_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
const BEAM_SHADER: Shader = preload("res://spells/arts/star_beam.gdshader")
const SPLASH_SHADER: Shader = preload("res://spells/arts/star_splash.gdshader")
const CIRCLE_SHADER: Shader = preload("res://fx/hd/hd_magic_circle.gdshader")
const RISE_SFX: AudioStream = preload("res://audio/sfx/sfx_star_collapse_01.ogg")
const NOTE_SFX: AudioStream = preload("res://audio/sfx/sfx_star_place_01.ogg")
const FULL_SFX: AudioStream = preload("res://audio/sfx/sfx_cannon_ready_01.ogg")
const SHOT_SFX: AudioStream = preload("res://audio/sfx/sfx_cannon_shot_01.ogg")
const HUSH_SFX: AudioStream = preload("res://audio/sfx/sfx_cannon_hush_01.ogg")
const FIRE_SFX: AudioStream = preload("res://audio/sfx/sfx_cannon_fire_01.ogg")
const SKY_LOOP: AudioStream = preload("res://audio/sfx/amb_cannon_sky_loop.ogg")
const MAX_POINTS: int = StarFigures.MAX_POINTS
const STARS: int = 700
const RINGS: int = 5
## Tiempos (s): subir, construirse, la salva, lo que vuela cada tiro, el silencio, la columna y
## deshacerse. El disparo grande tarda `HIT_SEC` en llegar.
const RISE_SEC: float = 0.8
const BUILD_SEC: float = 1.6
const SALVO_SEC: float = 1.7
const FLY_SEC: float = 0.34
const HUSH_SEC: float = 0.65
const BEAM_SEC: float = 1.5
const FADE_SEC: float = 1.2
const HIT_SEC: float = 0.07
const SALVO_AT: float = RISE_SEC + BUILD_SEC
const HUSH_AT: float = SALVO_AT + SALVO_SEC + FLY_SEC
const FIRE_AT: float = HUSH_AT + HUSH_SEC
const END_AT: float = FIRE_AT + BEAM_SEC
## Entre los golpes de un mismo tiro (s).
const CARVE_STEP: float = 0.05
## Luz de estrella: azul que en el centro es blanco. El oro queda para los sellos y los filos.
const STAR := Color(0.42, 0.6, 1.0)
const STAR_HOT := Color(0.93, 0.96, 1.0)
## La figura está en el cielo, nunca delante del cristal: su radio (parte de la distancia) y el
## hueco despejado que necesita (veces su radio). A qué distancia (m): la mayor desde la que se ve
## el blanco, para que los tiros no crucen el cristal por detrás.
const FARS: PackedFloat32Array = [300.0, 220.0, 160.0, 120.0, 90.0, 65.0, 45.0]
const CLEAR_TO: float = 420.0
const SPAN: float = 0.17
const CLEAR: float = 1.15
## Dónde se busca hueco: a cuánto a los lados del blanco y a qué altura (rad), y cuántos sitios.
const SKY_ASIDE: float = 1.2
const SKY_HIGH := Vector2(0.4, 1.35)
const SKY_COLS: int = 17
const SKY_ROWS: int = 13
## Lo que cabe en la pantalla desde su centro (rad): el centro de la figura, a un lado y por encima,
## y el blanco, a un lado y por debajo.
const VIEW_FIGURE := Vector2(0.5, 0.22)
const VIEW_TARGET := Vector2(0.45, 0.34)
## Aros del ánima: hueco entre ellos (parte del camino al blanco) y radio de cada uno (del de la
## figura). La columna se ve más ancha de lo que rompe.
const RING_STEP: float = 0.165
const RING_WIDE: Array[float] = [1.28, 0.62, 0.45, 0.32, 0.21]
const BEAM_SHOW: float = 4.6
## Ancho con el que sale de la figura (parte de su radio).
const BEAM_BORN: float = 0.3
## Franjas negras de cine (parte del alto de la pantalla).
const BARS: float = 0.045
## A qué altura de la pantalla va el nombre: encima del rótulo del Arte.
const NAME_Y: float = 0.77
## Con qué ganas sigue la mirada a la escena (por segundo).
const GAZE: float = 5.0

var arts: SpellArts
var def: ArtDef
var _t: float = -1.0
var _clock: float = 0.0
## La figura (unidades de su radio), de dónde sube cada estrella y el recorrido del haz.
var _shape: PackedVector2Array = PackedVector2Array()
var _sizes: PackedFloat32Array = PackedFloat32Array()
var _from: PackedVector3Array = PackedVector3Array()
var _path: PackedVector3Array = PackedVector3Array()
var _target: Vector3
var _at: Vector3
var _size: float = 10.0
## Hacia dónde tiene que acabar mirando el mago (dirección).
var _gaze: Vector3 = Vector3.FORWARD
var _width: float = 2.0
var _shine: float = 1.3
var _notes: int = 0
var _carved: int = 0
## Puntos del recorrido que abre cada estrella, tiros que han salido y que han llegado.
var _per: int = 1
var _shots: int = 0
var _hits: int = 0
var _fired: bool = false
var _rings_out: int = 0
var _nodes: Array[MeshInstance3D] = []
var _lines: Array[MeshInstance3D] = []
var _rings: Array[MeshInstance3D] = []
var _stars: MultiMeshInstance3D
var _orb: MeshInstance3D
var _hit: MeshInstance3D
var _beam: MeshInstance3D
## El tiro de cada estrella: su cabeza y la estela.
var _heads: Array[MeshInstance3D] = []
var _rays: Array[MeshInstance3D] = []
var _sparks: GPUParticles3D
var _bars: Array[ColorRect] = []
## El nombre de la constelación.
var _label: Label
var _loop: AudioStreamPlayer


func setup(spell_arts: SpellArts, art: ArtDef) -> void:
	arts = spell_arts
	def = art


func _ready() -> void:
	top_level = true
	for i: int in MAX_POINTS:
		_nodes.append(_glow(1.6, 4.0, 10))
		_lines.append(_ribbon(2, 9))
		_rays.append(_ribbon(2, 10))
		_heads.append(_glow(1.2, 6.0, 12))
	for i: int in RINGS:
		_rings.append(_ring(i))
	_stars = _star_field()
	_orb = _glow(0.9, 6.0, 12)
	_hit = HdFx.quad(SPLASH_SHADER, 2.0, 12)
	_hit.top_level = true
	_hit.extra_cull_margin = 200.0
	add_child(_hit)
	_beam = _ribbon(2, 11)
	SpellArt.mat(_beam).shader = BEAM_SHADER
	var cols := PackedColorArray([Color(2.4, 2.5, 2.8), Color(0.9, 1.3, 2.6), Color(0.3, 0.3, 1.2)])
	_sparks = HdFx.embers(150, 0.7, cols)
	_sparks.emitting = false
	add_child(_sparks)
	_loop = AudioStreamPlayer.new()
	_loop.bus = &"SFX"
	_loop.stream = SKY_LOOP
	add_child(_loop)
	var canvas := CanvasLayer.new()
	# Encima del valle, la magia y las manos, y debajo del HUD (como la pantalla partida).
	canvas.custom_viewport = get_tree().root
	add_child(canvas)
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 1.0
		bar.anchor_bottom = bar.anchor_top
		canvas.add_child(bar)
		_bars.append(bar)
	_label = Label.new()
	_label.add_theme_font_override(&"font", UiFonts.BOLD)
	_label.add_theme_color_override(&"font_color", def.hot)
	_label.add_theme_color_override(&"font_shadow_color", Color.BLACK)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.anchor_right = 1.0
	canvas.add_child(_label)
	_hide()
	set_process(false)


func _glow(rays: float, count: float, priority: int) -> MeshInstance3D:
	var q: MeshInstance3D = HdFx.quad(GLOW_SHADER, 1.0, priority)
	var m: ShaderMaterial = q.material_override
	m.set_shader_parameter(&"color", STAR)
	m.set_shader_parameter(&"rays", rays)
	m.set_shader_parameter(&"ray_count", count)
	m.set_shader_parameter(&"falloff", 3.2)
	m.set_shader_parameter(&"cover", 0.35)
	q.top_level = true
	add_child(q)
	return q


func _ribbon(mode: int, priority: int) -> MeshInstance3D:
	var t: MeshInstance3D = SpellArt.ribbon(mode, priority)
	SpellArt.mat(t).set_shader_parameter(&"color", STAR)
	SpellArt.mat(t).set_shader_parameter(&"hot", STAR_HOT)
	add_child(t)
	return t


## Aro de runas del ánima; el primero, entero, es el sello de detrás de la figura.
func _ring(i: int) -> MeshInstance3D:
	var q: MeshInstance3D = HdFx.quad(CIRCLE_SHADER, 2.0, 8)
	var m: ShaderMaterial = q.material_override
	m.set_shader_parameter(&"color", def.color)
	m.set_shader_parameter(&"color_hot", def.hot)
	m.set_shader_parameter(&"rune_seed", 3.0 + float(i))
	m.set_shader_parameter(&"hollow", 1.0)
	m.set_shader_parameter(&"thin", 1.0 if i % 2 == 1 else 0.0)
	m.set_shader_parameter(&"rune_count", 24.0)
	q.top_level = true
	q.extra_cull_margin = 200.0
	add_child(q)
	return q


func _star_field() -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	mm.mesh = q
	mm.instance_count = STARS
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = STARS_SHADER
	m.render_priority = 9
	m.set_shader_parameter(&"color", def.color)
	m.set_shader_parameter(&"hot", STAR_HOT)
	mi.material_override = m
	mi.layers = MagicLayer.MAGIC_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
	mi.top_level = true
	add_child(mi)
	return mi


func is_busy() -> bool:
	return _t >= 0.0


## Segundos desde que sube hasta el disparo grande (para el silencio de antes).
static func lead() -> float:
	return FIRE_AT + HIT_SEC


## `shape`: la figura en el orden del trazo; `sizes`: lo grande que es cada estrella; `from`: dónde
## está ahora cada una; `path`: puntos del cristal que rompe (los de cada estrella, seguidos);
## `width`: ancho de la columna (m).
func launch(
	shape: PackedVector2Array,
	sizes: PackedFloat32Array,
	from: PackedVector3Array,
	path: PackedVector3Array,
	target: Vector3,
	width: float
) -> void:
	_shape = shape
	_sizes = sizes
	_from = from
	_path = path
	_target = target
	_width = width
	_t = 0.0
	_notes = 0
	_carved = 0
	_shots = 0
	_hits = 0
	_fired = false
	_per = maxi(floori(float(path.size() - 1) / float(maxi(shape.size() - 1, 1))), 1)
	_rings_out = 0
	_place()
	_scatter_stars()
	AudioDirector.play_sfx(RISE_SFX, -6.0)
	_loop.volume_db = -30.0
	_loop.play()
	set_process(true)


## Busca en el cielo el hueco despejado para el que menos haya que mover la mirada: ahí va la
## figura. La mirada se corrige lo justo para que quepan ella y el blanco.
func _place() -> void:
	var eye: Vector3 = arts.camera.global_position
	var ahead: Vector3 = -arts.camera.global_basis.z
	var to: Vector3 = (_target - eye).normalized()
	var now := Vector2(atan2(-ahead.x, -ahead.z), asin(clampf(ahead.y, -1.0, 1.0)))
	var low := Vector2(atan2(-to.x, -to.z), asin(clampf(to.y, -1.0, 1.0)))
	var best: float = INF
	var up := Vector3.UP
	for row: int in SKY_ROWS:
		for col: int in SKY_COLS:
			var sky := Vector2(
				low.x + SKY_ASIDE * (float(col) / float(SKY_COLS - 1) * 2.0 - 1.0),
				lerpf(SKY_HIGH.x, SKY_HIGH.y, float(row) / float(SKY_ROWS - 1))
			)
			var look: Vector2 = _look(now, sky, low)
			var turn: float = ahead.angle_to(_way(look.x, look.y))
			# Lo que se saldría de la pantalla aun mirando ahí cuesta mucho más.
			var out: Vector2 = _outside(look, sky, VIEW_FIGURE) + _outside(look, low, VIEW_TARGET)
			var cost: float = turn + 2.5 * (out.x + out.y)
			if cost >= best:
				continue
			cost += 3.0 * _hidden(eye, _way(sky.x, sky.y))
			if cost < best:
				best = cost
				_gaze = _way(look.x, look.y)
				up = _way(sky.x, sky.y)
	var far: float = FARS[FARS.size() - 1]
	for d: float in FARS:
		var from: Vector3 = eye + up * d
		var ray: Dictionary = arts.cast_ray(from, from.lerp(_target, 0.97))
		if ray.is_empty():
			far = d
			break
	# Debajo de una peña no hay cielo: entonces, por delante de ella.
	var roof: Dictionary = arts.cast_ray(eye, eye + up * far)
	if not roof.is_empty():
		var over: Vector3 = roof["position"]
		far = eye.distance_to(over) * 0.85
	_at = eye + up * far
	_size = far * SPAN


## A dónde mirar (giro y altura) para ver a la vez la figura y el blanco, moviéndose lo menos
## posible.
static func _look(now: Vector2, sky: Vector2, low: Vector2) -> Vector2:
	var out := Vector2.ZERO
	for k: int in 2:
		var a: float = sky[k] - VIEW_FIGURE[k]
		var b: float = low[k] + VIEW_TARGET[k]
		if k == 0:
			a = maxf(a, low.x - VIEW_TARGET.x)
			b = minf(b, sky.x + VIEW_FIGURE.x)
		var from: float = low[k] + angle_difference(low[k], now[k])
		out[k] = clampf(from, a, b) if a <= b else lerpf(b, a, 0.65)
	return out


## Cuánto se sale `at` de lo que se ve (`half`) mirando a `look`.
static func _outside(look: Vector2, at: Vector2, half: Vector2) -> Vector2:
	return ((at - look).abs() - half - Vector2.ONE * 0.001).max(Vector2.ZERO)


## Qué parte de la figura taparía el cristal si estuviera hacia `sky` (0..1).
func _hidden(eye: Vector3, sky: Vector3) -> float:
	var side: Vector3 = sky.cross(Vector3.UP).normalized()
	var over: Vector3 = side.cross(sky)
	var hits: int = 0
	for i: int in 9:
		var off := (
			Vector2.from_angle(TAU * float(i) / 8.0) * SPAN * CLEAR if i < 8 else Vector2.ZERO
		)
		var way: Vector3 = (sky + side * off.x + over * off.y).normalized()
		if not arts.cast_ray(eye, eye + way * CLEAR_TO).is_empty():
			hits += 1
	return float(hits) / 9.0


static func _way(yaw: float, pitch: float) -> Vector3:
	return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))


## Reparte las estrellas por los trazos, en su orden; unas pocas quedan sueltas alrededor.
func _scatter_stars() -> void:
	var n: int = _shape.size() - 1
	var whole: float = 0.0
	for i: int in n:
		whole += _shape[i].distance_to(_shape[i + 1])
	# En una figura corta van más apretadas: brillan menos para no hacer una mancha.
	_shine = 0.6 * clampf(whole / 7.0, 0.45, 1.0)
	for i: int in STARS:
		# Las mismas por metro en todos los trazos: si no, los cortos serían una mancha.
		var u: float = float(i) / float(STARS) * whole
		var leg: int = 0
		while leg < n - 1 and u > _shape[leg].distance_to(_shape[leg + 1]):
			u -= _shape[leg].distance_to(_shape[leg + 1])
			leg += 1
		var p: Vector2 = _shape[leg].lerp(_shape[leg + 1], randf())
		var lone: bool = i % 7 == 0
		p += (
			Vector2.from_angle(randf() * TAU) * (randf_range(0.1, 0.5) if lone else randf() * 0.045)
		)
		var home := Vector3(p.x, p.y, randf_range(-0.06, 0.06))
		_stars.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, home))
		var big: float = randf_range(0.5, 1.0) if lone else pow(randf(), 2.5) * 1.5 + 0.55
		var turn: float = (float(leg) + randf()) / float(n)
		_stars.multimesh.set_instance_custom_data(
			i, Color(turn, big, randf_range(0.3, 1.0), randf())
		)


## Nombre (sin traducir) que se lee mientras se construye.
func caption(text: String) -> void:
	_label.text = tr(text)


func stop() -> void:
	_t = -1.0
	_loop.stop()
	_sparks.emitting = false
	FireGlow.clear(self)
	_hide()
	set_process(false)


func _hide() -> void:
	for mi: GeometryInstance3D in _nodes + _lines + _rays + _heads + _rings:
		mi.visible = false
	for mi: GeometryInstance3D in [_stars, _orb, _hit, _beam]:
		mi.visible = false
	for bar: ColorRect in _bars:
		bar.visible = false
	_label.visible = false


func _process(delta: float) -> void:
	_clock += HitStop.real(delta)
	_t += delta
	var gather: float = clampf((_t - RISE_SEC * 0.6) / (BUILD_SEC + RISE_SEC * 0.3), 0.0, 1.0)
	var aimed: float = clampf((_t - SALVO_AT + 0.35) / 0.9, 0.0, 1.0)
	var hush: float = clampf((_t - HUSH_AT) / HUSH_SEC, 0.0, 1.0)
	var gone: float = clampf((_t - END_AT) / FADE_SEC, 0.0, 1.0)
	_sing(gather, aimed)
	_shoot()
	var pose: Transform3D = _pose(aimed)
	_draw_figure(pose, gather, hush, gone)
	_draw_rings(pose, gather, hush, gone)
	_draw_salvo(pose)
	_draw_beam(hush, gone)
	# La salva oscurece el valle, el silencio lo apaga y el disparo lo enciende de golpe.
	var dark: float = 0.45 * aimed + 0.55 * smoothstep(0.0, 0.7, hush)
	arts.stage.dim(dark * (1.0 - smoothstep(END_AT - 0.6, END_AT + 0.3, _t)))
	arts.stage.whirl(_at, smoothstep(0.0, 1.0, (gather + aimed) * 0.5) * (1.0 - gone))
	_direct(delta, gone)
	if gone >= 1.0:
		stop()


## Cuándo dispara la estrella `i` (s desde que sube): cada vez más seguidas.
func _shot_at(i: int) -> float:
	return SALVO_AT + SALVO_SEC * pow(float(i) / float(maxi(_shape.size() - 1, 1)), 0.8)


## Dónde cae el tiro de la estrella `i`.
func _shot_to(i: int) -> Vector3:
	return _path[mini(i * _per, _path.size() - 1)]


## La salva y el disparo grande: ruido, sacudidas y los golpes del Arte a su tiempo.
func _shoot() -> void:
	var n: int = _shape.size()
	var eye: Vector3 = arts.camera.global_position
	while _shots < n and _t >= _shot_at(_shots):
		# Cada tiro, algo más agudo: la salva sube hasta el silencio.
		var up: float = float(_shots) / float(n)
		AudioDirector.play_sfx(SHOT_SFX, -4.0 + 2.0 * up, 0.86 + 0.24 * up)
		arts.shake(0.12)
		arts.stage.flare(0.16)
		_shots += 1
	while _hits < n and _t >= _shot_at(_hits) + FLY_SEC:
		var at: Vector3 = _shot_to(_hits)
		ScreenDistortion.shock(at, 16.0 + _width * 3.0, 0.55, 0.5)
		arts.stage.chip(at, (eye - at).normalized(), 4, 0.8 + _width * 0.35)
		arts.shake(0.28)
		_hits += 1
	while _carved < _path.size():
		var star: int = mini(floori(float(_carved) / float(_per)), n - 1)
		var due: float = _shot_at(star) + FLY_SEC + CARVE_STEP * float(_carved - star * _per)
		if _t < due:
			break
		_carved += 1
		carved.emit(_carved - 1)
	if _t >= FIRE_AT and not _fired:
		_fired = true
		_loop.stop()
		AudioDirector.play_sfx(FIRE_SFX, 1.0)
		arts.shake(1.0)
		arts.stage.flare(1.0)
		if arts.camera is CameraRig:
			(arts.camera as CameraRig).punch_fov(6.0)
	if _t >= FIRE_AT + HIT_SEC and _t - get_process_delta_time() < FIRE_AT + HIT_SEC:
		landed.emit()


## Una nota por trazo construido; completa, los sellos se abren y la batería queda lista.
func _sing(gather: float, aimed: float) -> void:
	var n: int = _shape.size() - 1
	while _notes < n and gather >= (float(_notes) + 0.9) / float(n):
		var scale_up: Array[float] = [1.0, 1.125, 1.25, 1.5, 1.667, 2.0, 2.25, 2.5, 3.0]
		AudioDirector.play_sfx(NOTE_SFX, -4.0, 0.5 * scale_up[_notes % scale_up.size()])
		arts.shake(0.05)
		_notes += 1
	if _rings_out == 0 and aimed > 0.0:
		_rings_out = 1
		AudioDirector.play_sfx(FULL_SFX, -2.0)
		arts.shake(0.15)
	if _rings_out == 1 and _t >= HUSH_AT:
		_rings_out = 2
		AudioDirector.play_sfx(HUSH_SFX, -1.0)
	if _loop.playing:
		var quiet: float = 40.0 * smoothstep(HUSH_AT, HUSH_AT + 0.4, _t)
		_loop.volume_db = lerpf(-22.0, -6.0, clampf(_t / SALVO_AT, 0.0, 1.0)) - quiet


## La figura mira al mago mientras se construye y se vuelve hacia el cristal para apuntar.
func _pose(aim: float) -> Transform3D:
	var eye: Vector3 = arts.camera.global_position
	var seen: Basis = _facing((eye - _at).normalized())
	var aimed: Basis = _facing((_target - _at).normalized())
	# Sólo un poco: de canto no se reconocería.
	var k: float = smoothstep(0.0, 1.0, aim) * 0.16
	var turn := Basis(seen.get_rotation_quaternion().slerp(aimed.get_rotation_quaternion(), k))
	turn = turn * Basis(Vector3.BACK, _clock * 0.03 + aim * 0.08)
	return Transform3D(turn.scaled_local(Vector3.ONE * _size), _at)


static func _facing(back: Vector3) -> Basis:
	var right: Vector3 = Vector3.UP.cross(back)
	right = right.normalized() if right.length_squared() > 1e-4 else Vector3.RIGHT
	return Basis(right, back.cross(right).normalized(), back)


func _draw_figure(pose: Transform3D, gather: float, hush: float, gone: float) -> void:
	var eye: Vector3 = arts.camera.global_position
	var n: int = _shape.size()
	var spots := PackedVector3Array()
	var rise: float = smoothstep(0.0, 1.0, clampf(_t / RISE_SEC, 0.0, 1.0))
	for i: int in n:
		var spot: Vector3 = pose * Vector3(_shape[i].x, _shape[i].y, 0.0)
		spots.append(_from[i].lerp(spot, rise) + Vector3.UP * sin(rise * PI) * _size * 0.35)
	# En el silencio todo cae al centro y se apaga; el disparo se lo lleva.
	var left: float = 1.0 - smoothstep(0.55, 1.0, hush)
	for i: int in n:
		spots[i] = spots[i].lerp(_at, hush * hush)
	var glow: float = left * HdFx.flash_scale
	for i: int in n:
		var lit: float = clampf(gather * float(n - 1) - float(i), 0.0, 1.0)
		if i == n - 1:
			# Se enciende con el último trazo.
			lit = clampf(gather * float(n - 1) - float(n - 2), 0.0, 1.0)
		var pop: float = exp(-pow((lit - 1.0) * 5.0, 2.0)) * (1.0 - smoothstep(0.98, 1.0, gather))
		var since: float = _t - _shot_at(i)
		# El fogonazo de su cañonazo; después queda gastada.
		var bang: float = exp(-since * 7.0) if since >= 0.0 else 0.0
		var spent: float = 0.4 if since >= 0.0 else 1.0
		_nodes[i].visible = left > 0.0
		_nodes[i].global_position = spots[i]
		_nodes[i].scale = (
			Vector3.ONE
			* eye.distance_to(spots[i])
			* (0.09 + 0.04 * lit + 0.08 * pop + 0.12 * bang)
			* maxf(_sizes[i], 0.001)
		)
		(_nodes[i].material_override as ShaderMaterial).set_shader_parameter(
			&"intensity", (1.0 + 0.7 * lit + 1.4 * bang) * spent * glow
		)
		# Mientras sube es el dibujo de la mano; arriba se vuelve a trazar, ya de estrellas.
		_lines[i].visible = left > 0.0 and i < n - 1
		if i == n - 1:
			break
		var to: Vector3 = spots[i + 1]
		var pts := PackedVector3Array()
		for k: int in 9:
			pts.append(spots[i].lerp(to, float(k) / 8.0))
		SpellArt.draw_ribbon(_lines[i], pts, eye.distance_to(spots[i]) * 0.012, eye, false)
		var m: ShaderMaterial = SpellArt.mat(_lines[i])
		m.set_shader_parameter(&"clock", _clock)
		m.set_shader_parameter(&"energy", maxf(0.35 * (1.0 - rise * 0.4), 0.6 * lit) * glow)
	_stars.visible = _t < FIRE_AT or gone > 0.0
	_stars.global_transform = pose
	var sm: ShaderMaterial = _stars.material_override
	sm.set_shader_parameter(&"gather", gather)
	sm.set_shader_parameter(&"suck", hush)
	sm.set_shader_parameter(&"scatter", gone)
	sm.set_shader_parameter(&"clock", _clock)
	sm.set_shader_parameter(&"energy", _shine * HdFx.flash_scale)
	sm.set_shader_parameter(&"center", _at)
	sm.set_shader_parameter(&"reach", _size * 3.2)


## El sello detrás de la figura y los aros del ánima, que en el silencio salen hacia el blanco,
## cada vez menores.
func _draw_rings(pose: Transform3D, gather: float, charge: float, gone: float) -> void:
	var path: Vector3 = _target - _at
	var axis: Vector3 = path.normalized()
	for i: int in RINGS:
		var out: float = smoothstep(0.0, 0.4, charge - float(i - 1) * 0.18) if i > 0 else gather
		_rings[i].visible = out > 0.0 and gone < 1.0
		if not _rings[i].visible:
			continue
		var wide: float = RING_WIDE[i]
		var kick: float = exp(-maxf(_t - FIRE_AT, 0.0) * 5.0) if _t >= FIRE_AT else 0.0
		var ahead: float = (
			(float(i) * out - kick * 0.6) * RING_STEP * path.length() if i > 0 else 0.0
		)
		var turn: Basis = pose.basis.orthonormalized() if i == 0 else _facing(-axis)
		var grown: float = _size * wide * (1.0 + 0.5 * gone + 0.3 * kick)
		_rings[i].global_transform = Transform3D(
			turn.scaled_local(Vector3.ONE * grown), _at + axis * ahead
		)
		var m: ShaderMaterial = _rings[i].material_override
		m.set_shader_parameter(&"appear", out)
		m.set_shader_parameter(&"spin", _clock * (0.4 + 0.5 * float(i)) * (-1.0 if i % 2 else 1.0))
		m.set_shader_parameter(&"flash", 0.5 * kick)
		m.set_shader_parameter(&"fade", 1.0 - gone)
		m.set_shader_parameter(&"intensity", (0.7 if i == 0 else 0.95) * HdFx.flash_scale)


## El punto en que se junta todo, la columna que cae de él y el fogonazo en el cristal.
func _draw_beam(hush: float, gone: float) -> void:
	var eye: Vector3 = arts.camera.global_position
	var flash: float = HdFx.flash_scale
	var since: float = _t - FIRE_AT
	var firing: bool = since >= 0.0 and _t < END_AT
	var kick: float = exp(-since * 5.0) if since >= 0.0 else 0.0
	_orb.visible = hush > 0.0 and gone < 1.0
	_orb.global_position = _at
	# Se encoge hasta casi nada, y revienta.
	var tight: float = lerpf(0.55, 0.07, smoothstep(0.0, 0.9, hush)) if since < 0.0 else 0.25
	_orb.scale = Vector3.ONE * _size * (tight + 2.2 * kick) * (1.0 - gone)
	(_orb.material_override as ShaderMaterial).set_shader_parameter(&"intensity", 2.4 * flash)
	_beam.visible = firing
	_hit.visible = firing
	if not firing:
		_sparks.emitting = false
		return
	# Un cañonazo, no un foco: entra de golpe, mucho más ancho, y se va cerrando.
	var open: float = smoothstep(0.0, HIT_SEC, since) * (1.0 + 0.55 * kick)
	open *= 1.0 - smoothstep(BEAM_SEC * 0.45, BEAM_SEC, since)
	var half: float = _width * BEAM_SHOW * open
	var reach: float = smoothstep(0.0, HIT_SEC, since)
	var pts := PackedVector3Array()
	for k: int in 33:
		# Se mete en el cristal: la punta, redonda, no queda a la vista.
		pts.append(_at.lerp(_target, float(k) / 32.0 * reach * 1.04))
	SpellArt.draw_ribbon(_beam, pts, half, eye, false, _size * BEAM_BORN * open / maxf(half, 0.01))
	SpellArt.mat(_beam).set_shader_parameter(&"clock", _clock)
	SpellArt.mat(_beam).set_shader_parameter(&"burst", kick * flash)
	SpellArt.mat(_beam).set_shader_parameter(&"tall", _at.distance_to(_target) / 200.0)
	SpellArt.mat(_beam).set_shader_parameter(&"energy", lerpf(0.75, 1.0, flash))
	FireGlow.put(self, _target + (eye - _target).normalized() * 12.0, 190.0, STAR, minf(open, 1.0))
	_hit.global_position = _target
	_hit.scale = Vector3.ONE * half * (2.3 + 0.9 * kick)
	var hm: ShaderMaterial = _hit.material_override
	hm.set_shader_parameter(&"clock", _clock)
	hm.set_shader_parameter(&"energy", minf(open, 1.0) * lerpf(0.7, 1.0, flash))
	hm.set_shader_parameter(&"wave", clampf(since / 0.7, 0.0, 1.0))
	hm.set_shader_parameter(&"burst", kick * flash)
	_sparks.global_position = _hit.global_position
	if not _sparks.emitting:
		_sparks.restart()
		_sparks.emitting = true


## Los tiros de la salva: una estrella con estela que cruza el cielo y revienta en el cristal.
func _draw_salvo(pose: Transform3D) -> void:
	var eye: Vector3 = arts.camera.global_position
	var flash: float = HdFx.flash_scale
	for i: int in _shape.size():
		var since: float = _t - _shot_at(i)
		var after: float = maxf(since - FLY_SEC, 0.0) / 0.35
		var on: bool = since >= 0.0 and after < 1.0
		_rays[i].visible = on
		_heads[i].visible = on
		if not on:
			continue
		var from: Vector3 = pose * Vector3(_shape[i].x, _shape[i].y, 0.0)
		var to: Vector3 = _shot_to(i)
		var k: float = clampf(since / FLY_SEC, 0.0, 1.0)
		k *= k  # cae cada vez más deprisa
		var tail: float = maxf(k - 0.55, after * after)
		var pts := PackedVector3Array()
		for j: int in 9:
			pts.append(from.lerp(to, lerpf(tail, k, float(j) / 8.0)))
		var wide: float = (1.6 + _width * 0.55) * _sized(i) * (1.0 - after)
		SpellArt.draw_ribbon(_rays[i], pts, wide * 1.6, eye, true, 0.4)
		var m: ShaderMaterial = SpellArt.mat(_rays[i])
		m.set_shader_parameter(&"clock", _clock * 3.0)
		m.set_shader_parameter(&"energy", 1.7 * flash)
		var at: Vector3 = from.lerp(to, k)
		_heads[i].global_position = at.move_toward(eye, minf(wide * 3.0, at.distance_to(eye) * 0.5))
		var burst: float = 2.6 if k < 1.0 else 5.0 + 9.0 * sqrt(after)
		_heads[i].scale = Vector3.ONE * (1.6 + _width * 0.55) * _sized(i) * burst
		(_heads[i].material_override as ShaderMaterial).set_shader_parameter(
			&"intensity", 2.4 * pow(1.0 - after, 2.0) * flash
		)
		if k >= 1.0:
			FireGlow.put(self, to + (eye - to).normalized() * 8.0, 90.0, STAR, 0.7 * (1.0 - after))


## Lo gordo que es el tiro de la estrella `i`, según su brillo.
func _sized(i: int) -> float:
	return clampf(0.6 + 0.5 * _sizes[i], 0.7, 1.4)


## La puesta en escena: franjas de cine, el nombre y la mirada.
func _direct(delta: float, gone: float) -> void:
	var bars: float = smoothstep(0.0, 0.4, _t) * (1.0 - smoothstep(0.0, 0.5, gone))
	var tall: float = get_tree().root.get_visible_rect().size.y * BARS * bars
	_bars[0].offset_bottom = tall
	_bars[1].offset_top = -tall
	for bar: ColorRect in _bars:
		bar.visible = tall > 0.5
	# Letra de píxel: siempre en múltiplos de su tamaño.
	var high: float = get_tree().root.get_visible_rect().size.y
	var letter: int = maxi(roundi(high / 360.0 * 2.0), 1) * UiFonts.SMALL
	_label.add_theme_font_size_override(&"font_size", letter)
	_label.offset_top = high * NAME_Y
	var shown: float = smoothstep(RISE_SEC, RISE_SEC + 0.6, _t)
	_label.modulate.a = shown * (1.0 - smoothstep(SALVO_AT - 0.1, SALVO_AT + 0.3, _t))
	_label.visible = _label.modulate.a > 0.0
	if _t > FIRE_AT:
		arts.shake(delta * 1.0 * (1.0 - gone))
	# Sólo al principio, y lo justo: después la mirada es de quien juega.
	if _t > SALVO_AT:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player and (-arts.camera.global_basis.z).angle_to(_gaze) > 0.01:
		var eye: Vector3 = arts.camera.global_position
		player.turn_to(eye + _gaze * 50.0, 1.0 - exp(-delta * GAZE * smoothstep(0.0, 0.5, _t)))


func warm_up(at: Vector3) -> void:
	for mi: GeometryInstance3D in [_nodes[0], _rings[0], _rings[1], _orb, _hit]:
		mi.global_position = at
		mi.visible = true
	_stars.global_transform = Transform3D(Basis.IDENTITY, at)
	_stars.visible = true
	for mi: MeshInstance3D in [_beam, _lines[0]]:
		var pts := PackedVector3Array([at, at + Vector3.RIGHT])
		SpellArt.draw_ribbon(mi, pts, 0.3, at + Vector3.BACK * 5.0)
		mi.visible = true
	get_tree().create_timer(0.4).timeout.connect(
		func() -> void:
			if not is_busy():
				_hide()
	)
