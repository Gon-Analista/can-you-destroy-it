class_name StarCannon
extends Node3D
## El Cañón Estelar: la minicinemática con la que acaba la Constelación. El dibujo sale disparado al
## cielo de verdad, a cientos de metros sobre el valle; la mirada va detrás y la figura ocupa el
## firmamento entero: se construye con estrellas que llegan de todas partes, trazo a trazo. El cielo
## empieza a girar a su alrededor como una galaxia, baja del cielo un ánima de aros de runas y
## todas las estrellas disparan a la vez: el haz, ancho como una torre, graba la figura en el
## cristal. El daño lo pone el Arte (`carved`, `landed`); esto lleva los tiempos.

## El haz pasa por el punto `index` del recorrido.
signal carved(index: int)
## El disparo acaba: el golpe final.
signal landed

const STARS_SHADER: Shader = preload("res://spells/arts/art_stars.gdshader")
const GLOW_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
const BEAM_SHADER: Shader = preload("res://spells/arts/star_beam.gdshader")
const CIRCLE_SHADER: Shader = preload("res://fx/hd/hd_magic_circle.gdshader")
const RISE_SFX: AudioStream = preload("res://audio/sfx/sfx_star_collapse_01.ogg")
const NOTE_SFX: AudioStream = preload("res://audio/sfx/sfx_star_place_01.ogg")
const FULL_SFX: AudioStream = preload("res://audio/sfx/sfx_star_close_01.ogg")
const RING_SFX: AudioStream = preload("res://audio/sfx/sfx_charge_orbital_cannon_ring_04.ogg")
const FIRE_SFX: AudioStream = preload("res://audio/sfx/sfx_cannon_fire_01.ogg")
const CHARGE_SFX: AudioStream = preload("res://audio/sfx/sfx_cannon_charge_01.ogg")
const CHARGE_LOOP: AudioStream = preload("res://audio/sfx/amb_charge_orbital_cannon_loop.ogg")
const MAX_POINTS: int = StarFigures.MAX_POINTS
const STARS: int = 700
const RINGS: int = 5
## Tiempos (s): subir, construirse, cargar, disparar y deshacerse.
const RISE_SEC: float = 0.9
const BUILD_SEC: float = 1.9
const CHARGE_SEC: float = 1.3
const FIRE_SEC: float = 2.2
const FADE_SEC: float = 0.9
const FIRE_AT: float = RISE_SEC + BUILD_SEC + CHARGE_SEC
const END_AT: float = FIRE_AT + FIRE_SEC
## La figura en el cielo: metros sobre el mago, cuánto se acerca al blanco (parte de lo lejos que
## está, y tope en metros) y su radio (parte de la altura).
const HEIGHT: float = 240.0
const LEAN: float = 0.22
const LEAN_MAX: float = 60.0
const SPAN: float = 0.43
## Aros del ánima: hueco entre ellos (parte del camino al blanco) y radio de cada uno (del de la
## figura). El haz se ve más ancho de lo que graba.
const RING_STEP: float = 0.165
const RING_WIDE: Array[float] = [1.28, 0.62, 0.45, 0.32, 0.21]
const BEAM_SHOW: float = 7.0
## Franjas negras de cine (parte del alto de la pantalla).
const BARS: float = 0.09
## A qué altura de la pantalla va el nombre: encima del rótulo del Arte.
const NAME_Y: float = 0.77
## Con qué ganas sigue la mirada a la escena (por segundo).
const GAZE: float = 4.5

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
var _width: float = 2.0
var _shine: float = 1.3
var _notes: int = 0
var _carved: int = 0
var _rings_out: int = 0
var _tip: Vector3
var _nodes: Array[MeshInstance3D] = []
var _lines: Array[MeshInstance3D] = []
var _rings: Array[MeshInstance3D] = []
var _stars: MultiMeshInstance3D
var _orb: MeshInstance3D
var _hit: MeshInstance3D
var _beam: MeshInstance3D
var _aura: MeshInstance3D
## El disparo de cada estrella de la figura, que se junta con los demás en el ánima.
var _rays: Array[MeshInstance3D] = []
var _scar: MeshInstance3D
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
	for i: int in RINGS:
		_rings.append(_ring(i))
	_stars = _star_field()
	_orb = _glow(0.9, 6.0, 12)
	_hit = _glow(1.4, 8.0, 12)
	_aura = _ribbon(2, 8)
	_beam = _ribbon(2, 11)
	SpellArt.mat(_beam).shader = BEAM_SHADER
	_scar = _ribbon(1, 6)
	var cols := PackedColorArray([Color(2.6, 2.4, 1.6), Color(2.0, 1.4, 0.4), Color(0.4, 0.4, 1.4)])
	_sparks = HdFx.embers(150, 0.7, cols)
	_sparks.emitting = false
	add_child(_sparks)
	_loop = AudioStreamPlayer.new()
	_loop.bus = &"SFX"
	_loop.stream = CHARGE_LOOP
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
	m.set_shader_parameter(&"color", def.color)
	m.set_shader_parameter(&"rays", rays)
	m.set_shader_parameter(&"ray_count", count)
	m.set_shader_parameter(&"falloff", 3.2)
	m.set_shader_parameter(&"cover", 0.35)
	q.top_level = true
	add_child(q)
	return q


func _ribbon(mode: int, priority: int) -> MeshInstance3D:
	var t: MeshInstance3D = SpellArt.ribbon(mode, priority)
	SpellArt.mat(t).set_shader_parameter(&"color", def.color)
	SpellArt.mat(t).set_shader_parameter(&"hot", def.hot)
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
	m.set_shader_parameter(&"hot", def.hot)
	mi.material_override = m
	mi.layers = MagicLayer.MAGIC_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
	mi.top_level = true
	add_child(mi)
	return mi


func is_busy() -> bool:
	return _t >= 0.0


## Segundos desde que sube hasta el golpe final (para el silencio de antes).
static func lead() -> float:
	return END_AT


## `shape`: la figura en el orden del trazo; `sizes`: lo grande que es cada estrella; `from`: dónde
## está ahora cada una; `path`: por dónde pasa el haz en el cristal; `width`: ancho del haz (m).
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
	_rings_out = 0
	_place()
	_scatter_stars()
	SpellArt.mat(_scar).set_shader_parameter(&"fade", 1.0)
	AudioDirector.play_sfx(RISE_SFX, -3.0)
	_loop.volume_db = -30.0
	_loop.play()
	set_process(true)


## En lo alto del cielo, entre el mago y el blanco, para que el haz le pase por encima y caiga por
## la cara que mira. Si la punta del cristal se cruza, más hacia el mago.
func _place() -> void:
	var eye: Vector3 = arts.camera.global_position
	var flat: Vector3 = (_target - eye) * Vector3(1.0, 0.0, 1.0)
	var ahead: Vector3 = flat.limit_length(LEAN_MAX / LEAN) * LEAN
	for k: float in [1.0, 0.6, 0.25, 0.0]:
		_at = eye + ahead * k + Vector3.UP * HEIGHT
		if arts.cast_ray(eye, _at).is_empty():
			break
	_size = HEIGHT * SPAN


## Reparte las estrellas por los trazos, en su orden; unas pocas quedan sueltas alrededor.
func _scatter_stars() -> void:
	var n: int = _shape.size() - 1
	var whole: float = 0.0
	for i: int in n:
		whole += _shape[i].distance_to(_shape[i + 1])
	# En una figura corta van más apretadas: brillan menos para no hacer una mancha.
	_shine = 1.3 * clampf(whole / 7.0, 0.45, 1.0)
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
	for mi: GeometryInstance3D in _nodes + _lines + _rays + _rings:
		mi.visible = false
	for mi: GeometryInstance3D in [_stars, _orb, _hit, _beam, _aura, _scar]:
		mi.visible = false
	for bar: ColorRect in _bars:
		bar.visible = false
	_label.visible = false


func _process(delta: float) -> void:
	_clock += HitStop.real(delta)
	_t += delta
	var gather: float = clampf((_t - RISE_SEC * 0.6) / (BUILD_SEC + RISE_SEC * 0.4), 0.0, 1.0)
	var charge: float = clampf((_t - RISE_SEC - BUILD_SEC) / CHARGE_SEC, 0.0, 1.0)
	var fire: float = clampf((_t - FIRE_AT) / FIRE_SEC, 0.0, 1.0)
	var gone: float = clampf((_t - END_AT) / FADE_SEC, 0.0, 1.0)
	_sing(gather, charge)
	if _t >= FIRE_AT and _carved == 0:
		_loop.stop()  # la carga y el rayo traen su propio zumbido
		AudioDirector.play_sfx(FIRE_SFX, 1.0)
		arts.shake(1.0)
		arts.stage.flare(0.7)
		if arts.camera is CameraRig:
			(arts.camera as CameraRig).punch_fov(-7.0)
	while (
		_carved < _path.size() and _t >= FIRE_AT + FIRE_SEC * float(_carved) / float(_path.size())
	):
		_carved += 1
		carved.emit(_carved - 1)
	if _t >= END_AT and _t - delta < END_AT:
		_loop.stop()
		landed.emit()
	var pose: Transform3D = _pose(charge)
	_draw_figure(pose, gather, charge, gone)
	_draw_rings(pose, gather, charge, gone)
	_draw_beam(charge, fire, gone)
	_draw_rays(pose, charge, gone)
	arts.stage.whirl(_at, smoothstep(0.0, 1.0, (gather + charge) * 0.5) * (1.0 - gone))
	_direct(delta, charge, gone)
	if gone >= 1.0:
		stop()


## Una nota por trazo construido y un golpe seco por aro que sale.
func _sing(gather: float, charge: float) -> void:
	if charge > 0.0 and _rings_out == 0:
		AudioDirector.play_sfx(CHARGE_SFX, -1.0)
	var n: int = _shape.size() - 1
	while _notes < n and gather >= (float(_notes) + 0.9) / float(n):
		var scale_up: Array[float] = [1.0, 1.125, 1.25, 1.5, 1.667, 2.0, 2.25, 2.5, 3.0]
		AudioDirector.play_sfx(NOTE_SFX, -2.0, 0.75 * scale_up[_notes % scale_up.size()])
		arts.shake(0.12)
		_notes += 1
		if _notes == n:
			AudioDirector.play_sfx(FULL_SFX, 0.0)
	while _rings_out < RINGS - 1 and charge > float(_rings_out) * 0.18:
		_rings_out += 1
		AudioDirector.play_sfx(RING_SFX, -9.0, 0.85 + 0.12 * float(_rings_out))
		arts.shake(0.2)
	if _loop.playing:
		_loop.volume_db = lerpf(-20.0, -2.0, clampf(_t / FIRE_AT, 0.0, 1.0))
		_loop.pitch_scale = 0.8 + 0.3 * gather + 0.7 * charge


## La figura mira al mago mientras se construye y se vuelve hacia el cristal para apuntar.
func _pose(charge: float) -> Transform3D:
	var eye: Vector3 = arts.camera.global_position
	var seen: Basis = _facing((eye - _at).normalized())
	var aimed: Basis = _facing((_target - _at).normalized())
	var k: float = smoothstep(0.0, 0.7, charge)
	var turn := Basis(seen.get_rotation_quaternion().slerp(aimed.get_rotation_quaternion(), k))
	turn = turn * Basis(Vector3.BACK, _clock * 0.05 + charge * charge * 1.5)
	return Transform3D(turn.scaled_local(Vector3.ONE * _size), _at)


static func _facing(back: Vector3) -> Basis:
	var right: Vector3 = Vector3.UP.cross(back)
	right = right.normalized() if right.length_squared() > 1e-4 else Vector3.RIGHT
	return Basis(right, back.cross(right).normalized(), back)


func _draw_figure(pose: Transform3D, gather: float, charge: float, gone: float) -> void:
	var eye: Vector3 = arts.camera.global_position
	var n: int = _shape.size()
	var spots := PackedVector3Array()
	var rise: float = smoothstep(0.0, 1.0, clampf(_t / RISE_SEC, 0.0, 1.0))
	for i: int in n:
		var spot: Vector3 = pose * Vector3(_shape[i].x, _shape[i].y, 0.0)
		spots.append(_from[i].lerp(spot, rise) + Vector3.UP * sin(rise * PI) * _size * 0.35)
	var glow: float = (1.0 + 0.5 * charge) * (1.0 - gone) * HdFx.flash_scale
	for i: int in n:
		var lit: float = clampf(gather * float(n - 1) - float(i), 0.0, 1.0)
		if i == n - 1:
			lit = clampf(gather * float(n - 1) - float(n - 2), 0.0, 1.0)  # se enciende con el último trazo
		var pop: float = exp(-pow((lit - 1.0) * 5.0, 2.0)) * (1.0 - smoothstep(0.98, 1.0, gather))
		_nodes[i].visible = gone < 1.0
		_nodes[i].global_position = spots[i]
		_nodes[i].scale = (
			Vector3.ONE
			* eye.distance_to(spots[i])
			* (0.1 + 0.05 * lit + 0.08 * pop)
			* maxf(_sizes[i], 0.001)
		)
		(_nodes[i].material_override as ShaderMaterial).set_shader_parameter(
			&"intensity", (1.2 + 1.2 * lit) * glow
		)
		# Mientras sube es el dibujo de la mano; arriba se vuelve a trazar, ya de estrellas.
		_lines[i].visible = gone < 1.0 and i < n - 1
		if i == n - 1:
			break
		var to: Vector3 = spots[i + 1]
		var pts := PackedVector3Array()
		for k: int in 9:
			pts.append(spots[i].lerp(to, float(k) / 8.0))
		SpellArt.draw_ribbon(_lines[i], pts, eye.distance_to(spots[i]) * 0.012, eye, false)
		var m: ShaderMaterial = SpellArt.mat(_lines[i])
		m.set_shader_parameter(&"clock", _clock)
		m.set_shader_parameter(&"energy", maxf(0.35 * (1.0 - rise * 0.4), lit) * glow)
	_stars.visible = true
	_stars.global_transform = pose
	var sm: ShaderMaterial = _stars.material_override
	sm.set_shader_parameter(&"gather", gather)
	sm.set_shader_parameter(&"suck", charge)
	sm.set_shader_parameter(&"scatter", gone)
	sm.set_shader_parameter(&"clock", _clock)
	sm.set_shader_parameter(&"energy", _shine * HdFx.flash_scale)
	sm.set_shader_parameter(&"center", _at)
	sm.set_shader_parameter(&"reach", _size * 3.2)


## El sello detrás de la figura y los aros del ánima, que salen hacia el blanco cada vez menores.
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
			(float(i) * out - kick * 0.35) * RING_STEP * path.length() if i > 0 else 0.0
		)
		var turn: Basis = pose.basis.orthonormalized() if i == 0 else _facing(-axis)
		var grown: float = _size * wide * (1.0 + 0.5 * gone + 0.12 * kick)
		_rings[i].global_transform = Transform3D(
			turn.scaled_local(Vector3.ONE * grown), _at + axis * ahead
		)
		var m: ShaderMaterial = _rings[i].material_override
		m.set_shader_parameter(&"appear", out)
		m.set_shader_parameter(&"spin", _clock * (0.4 + 0.5 * float(i)) * (-1.0 if i % 2 else 1.0))
		m.set_shader_parameter(&"flash", 0.5 * kick)
		m.set_shader_parameter(&"fade", 1.0 - gone)
		m.set_shader_parameter(&"intensity", (0.7 if i == 0 else 0.95) * HdFx.flash_scale)


## La carga del centro, el haz que recorre la figura en el cristal y la línea al rojo que deja.
func _draw_beam(charge: float, fire: float, gone: float) -> void:
	var eye: Vector3 = arts.camera.global_position
	var flash: float = HdFx.flash_scale
	var firing: bool = _t >= FIRE_AT and _t < END_AT + 0.25
	_orb.visible = charge > 0.0 and gone < 1.0
	_orb.global_position = _at
	var beat: float = 1.0 + 0.12 * sin(_clock * 34.0)
	_orb.scale = Vector3.ONE * _size * (0.15 + 1.3 * charge * charge) * beat * (1.0 - gone)
	(_orb.material_override as ShaderMaterial).set_shader_parameter(&"intensity", 2.2 * flash)
	_beam.visible = firing
	_aura.visible = firing
	_hit.visible = firing
	_scar.visible = _t >= FIRE_AT and gone < 1.0
	if not _scar.visible:
		FireGlow.put(
			self, _target + Vector3.UP * 30.0, 160.0, def.color, 0.5 * charge * (1.0 - gone)
		)
		return
	var n: int = _path.size()
	var u: float = fire * float(n - 1)
	var i: int = mini(int(u), n - 1)
	_tip = _path[i].lerp(_path[mini(i + 1, n - 1)], clampf(u - float(i), 0.0, 1.0))
	if fire >= 1.0:
		_tip = _target
	var loop := PackedVector3Array()
	for k: int in n:
		var p: Vector3 = _path[k]
		loop.append(p + (eye - p).normalized() * 0.8)
	SpellArt.draw_ribbon(_scar, loop, 0.35 * _width + eye.distance_to(_target) * 0.004, eye, false)
	var sm: ShaderMaterial = SpellArt.mat(_scar)
	sm.set_shader_parameter(&"clock", _clock)
	sm.set_shader_parameter(&"drawn", fire)
	sm.set_shader_parameter(&"fade", 1.0 - gone)
	if not firing:
		_sparks.emitting = false
		return
	var open: float = smoothstep(0.0, 0.07, _t - FIRE_AT)
	open *= 1.0 - smoothstep(END_AT, END_AT + 0.25, _t)
	open *= 1.0 + 0.5 * exp(-(_t - FIRE_AT) * 7.0) + 0.05 * sin(_clock * 47.0)
	# Al final se hincha: el último empujón antes del estallido.
	open *= 1.0 + 0.6 * smoothstep(END_AT - 0.4, END_AT, _t)
	var half: float = _width * BEAM_SHOW * open
	var pts := PackedVector3Array()
	for k: int in 17:
		pts.append(_at.lerp(_tip, float(k) / 16.0))
	SpellArt.draw_ribbon(_beam, pts, half, eye, false)
	SpellArt.mat(_beam).set_shader_parameter(&"clock", _clock)
	SpellArt.mat(_beam).set_shader_parameter(&"energy", lerpf(0.65, 0.82, flash))
	SpellArt.draw_ribbon(_aura, pts, half * 1.9, eye, false)
	SpellArt.mat(_aura).set_shader_parameter(&"clock", _clock)
	SpellArt.mat(_aura).set_shader_parameter(&"energy", 0.14 * flash)
	FireGlow.put(
		self, _tip + (eye - _tip).normalized() * 12.0, 170.0, def.color, minf(0.55 * open, 0.7)
	)
	# Hacia el ojo no se mueve en pantalla, y así la cara del cristal no lo corta.
	_hit.global_position = _tip.move_toward(eye, minf(half * 2.0, _tip.distance_to(eye) * 0.6))
	_hit.scale = Vector3.ONE * half * 2.2 * beat
	(_hit.material_override as ShaderMaterial).set_shader_parameter(&"intensity", 1.2 * flash)
	_sparks.global_position = _hit.global_position
	if not _sparks.emitting:
		_sparks.restart()
		_sparks.emitting = true


## Cada estrella de la figura dispara también: hilos de luz que se juntan en el segundo aro.
func _draw_rays(pose: Transform3D, charge: float, gone: float) -> void:
	var eye: Vector3 = arts.camera.global_position
	var meet: Vector3 = _at.lerp(_target, RING_STEP * 2.0)
	var firing: bool = _t >= FIRE_AT
	var on: float = smoothstep(0.35, 1.0, charge) * (1.0 - gone)
	for i: int in _shape.size():
		_rays[i].visible = on > 0.0
		if on <= 0.0:
			continue
		var from: Vector3 = pose * Vector3(_shape[i].x, _shape[i].y, 0.0)
		var pts := PackedVector3Array()
		for k: int in 7:
			pts.append(from.lerp(meet, float(k) / 6.0 * on))
		SpellArt.draw_ribbon(_rays[i], pts, _size * (0.075 if firing else 0.03), eye, false)
		var m: ShaderMaterial = SpellArt.mat(_rays[i])
		m.set_shader_parameter(&"clock", _clock * (3.0 if firing else 1.0))
		m.set_shader_parameter(&"energy", (1.2 if firing else 0.7) * on * HdFx.flash_scale)


## La puesta en escena: franjas de cine y la mirada, que sube con la figura y baja con el haz.
func _direct(delta: float, charge: float, gone: float) -> void:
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
	_label.modulate.a = shown * (1.0 - smoothstep(FIRE_AT - 0.3, FIRE_AT, _t))
	_label.visible = _label.modulate.a > 0.0
	if _t > FIRE_AT:
		arts.shake(delta * 2.4 * (1.0 - gone))
	if gone > 0.0:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return
	var look: Vector3 = _at
	if charge > 0.5:
		# De la boca del cañón al cristal: los dos a la vez en el encuadre.
		var eye: Vector3 = arts.camera.global_position
		var up: Vector3 = (_at - eye).normalized()
		look = eye + up.slerp((_target - eye).normalized(), 0.62 if _t > FIRE_AT else 0.3) * 50.0
	player.turn_to(look, 1.0 - exp(-delta * GAZE * smoothstep(0.0, 0.5, _t)))


func warm_up(at: Vector3) -> void:
	for mi: GeometryInstance3D in [_nodes[0], _rings[0], _rings[1], _orb, _hit]:
		mi.global_position = at
		mi.visible = true
	_stars.global_transform = Transform3D(Basis.IDENTITY, at)
	_stars.visible = true
	for mi: MeshInstance3D in [_beam, _scar, _lines[0]]:
		var pts := PackedVector3Array([at, at + Vector3.RIGHT])
		SpellArt.draw_ribbon(mi, pts, 0.3, at + Vector3.BACK * 5.0)
		mi.visible = true
	get_tree().create_timer(0.4).timeout.connect(
		func() -> void:
			if not is_busy():
				_hide()
	)
