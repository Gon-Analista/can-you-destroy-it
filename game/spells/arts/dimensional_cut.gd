class_name DimensionalCut
extends SpellArt
## Corte Dimensional (Arcano): el tiempo se para y el ratón pasa a ser una hoja. Mantén el clic y
## arrastra para abrir cortes en el aire, de la forma que quieras; se quedan flotando delante de
## ti. Al terminar (todos hechos, la tecla, clic derecho o el tiempo) el mundo arranca y los
## cortes salen uno detrás de otro, creciendo, hasta partir el cristal por donde los dibujaste.
## Cada uno deja abierta una grieta al vacío; con el último, la pantalla entera se parte por tus
## trazos un instante y todo estalla a la vez.

const DRAW_SFX: AudioStream = preload("res://audio/sfx/sfx_cut_draw_01.ogg")
const LAUNCH_SFX: AudioStream = preload("res://audio/sfx/sfx_cut_launch_01.ogg")
## La pantalla se parte: tajo y vacío que aspira `HOLD_SEC` s, hasta el estallido.
const SPLIT_SFX: AudioStream = preload("res://audio/sfx/sfx_cut_split_01.ogg")
## Todo estalla a la vez: el mundo se parte en dos.
const RIFT_SFX: AudioStream = preload("res://audio/sfx/sfx_cut_rift_01.ogg")
const HIT_SFX: AudioStream = preload("res://audio/sfx/sfx_cut_hit_01.ogg")
const MAX_CUTS: int = 10
## Distancia (m) a la que flotan los cortes recién hechos y hasta dónde llegan al salir.
const FLOAT_AT: float = 9.0
const REACH: float = 260.0
## Un punto nuevo cada tantos radianes de trazo, y lo más largo y corto que puede ser un corte.
const STEP: float = 0.022
const MAX_LEN: float = 1.05
const MIN_LEN: float = 0.09
## Golpes repartidos a lo largo de cada corte y profundidad (m) del de dentro.
const SAMPLES: int = 7
const INNER: float = 4.0
## Segundos entre un corte y el siguiente al salir; velocidad inicial (m/s) y aceleración.
const STAGGER: float = 0.13
const SPEED: float = 26.0
const ACCEL: float = 330.0
const SCAR_SEC: float = 3.4
## La grieta al vacío: medio ancho (m) a nivel 1 y a nivel 15, y lo que se hincha al estallar.
const RIFT := Vector2(1.5, 3.4)
const RIFT_BURST: float = 1.7
## Segundos reales que la pantalla sigue partida, y cuánto se separan las mitades y se abre la
## rendija (altos de pantalla).
const HOLD_SEC: float = 0.62
const HOLD_SLIDE: float = 0.032
const HOLD_GAP: float = 0.007
## Tope de espera a que lleguen todos (los que no dan en nada tardan en irse).
const LAND_MAX: float = 0.95


class Cut:
	var dirs: PackedVector3Array = PackedVector3Array()
	var length: float = 0.0
	var eye: Vector3
	var mesh: MeshInstance3D
	var scar: MeshInstance3D
	## -1 dibujándose, 0 flotando, 1 en vuelo, 2 cicatriz.
	var state: int = -1
	var age: float = 0.0
	var delay: float = 0.0
	var radius: float = FLOAT_AT
	var share: float = 1.0
	## Distancia al blanco de cada punto (INF: no hay nada), y su golpe.
	var stop: PackedFloat32Array = PackedFloat32Array()
	var marks: Array[Dictionary] = []
	var landed: int = 0
	## La raja que dejó en el cristal (puntos globales).
	var path: PackedVector3Array = PackedVector3Array()

	func in_use() -> bool:
		return mesh.visible or scar.visible


var _cuts: Array[Cut] = []
var _drawing: Cut
var _made: Array[Cut] = []
var _cursor: Vector2 = Vector2(0.5, 0.5)
var _clock: float = 0.0
var _done: bool = false
## Segundos desde que salieron (-1: no hay ninguno en vuelo) y los reales de la pantalla partida.
var _flight: float = -1.0
var _hold: float = -1.0
## El golpe grande: espera a que se parta la pantalla.
var _last_hit: SpellHit
var _last_target: Object
## Segundos desde el estallido final (las grietas se hinchan y se cierran).
var _burst_age: float = -1.0


func _ready() -> void:
	top_level = true
	# Dos tandas: los de antes pueden seguir enfriándose en el cristal.
	for i: int in MAX_CUTS * 2:
		var c := Cut.new()
		c.mesh = SpellArt.ribbon(0, 9)
		c.scar = SpellArt.ribbon(1, 5)
		add_child(c.mesh)
		add_child(c.scar)
		for mi: MeshInstance3D in [c.mesh, c.scar]:
			SpellArt.mat(mi).set_shader_parameter(&"color", def.color)
			SpellArt.mat(mi).set_shader_parameter(&"hot", def.hot)
			SpellArt.mat(mi).set_shader_parameter(&"seed", float(i) * 1.7)
		_cuts.append(c)
	set_process(false)


func total() -> int:
	return mini(roundi(def.amount(level)), MAX_CUTS)


func pips() -> Vector2i:
	return Vector2i(_made.size() + (1 if _drawing else 0), total())


func cursor_uv() -> Vector2:
	return _cursor


func begin() -> bool:
	if _flight >= 0.0 or _hold >= 0.0:
		return false  # los de antes aún no han estallado
	_cursor = Vector2(0.5, 0.5)
	_made.clear()
	_drawing = null
	_done = false
	_burst_age = -1.0
	var look: Vector3 = arts.camera.global_position - arts.camera.global_basis.z * 50.0
	arts.stage.enter(self, ArtStage.Backdrop.VOID, look, 0.5)
	set_process(true)
	return true


func input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		_move((event as InputEventMouseMotion).relative)
		return true
	if event.is_action_pressed(&"cast_left"):
		start_cut()
		return true
	if event.is_action_released(&"cast_left"):
		end_cut()
		return true
	if event.is_action_pressed(&"cast_right"):
		_done = true
		return true
	return event.is_action(&"cast_right")


## El cursor recorre la pantalla; en los bordes empuja la mirada.
func _move(relative: Vector2) -> void:
	var size: Vector2 = arts.camera.get_viewport().get_visible_rect().size
	var to: Vector2 = _cursor + relative * Settings.mouse_sensitivity * 1.1 / size
	var inside: Vector2 = to.clamp(Vector2(0.06, 0.08), Vector2(0.94, 0.92))
	_cursor = inside
	var over: Vector2 = (to - inside) * size
	if over.length_squared() > 0.01:
		var player: Node = get_tree().get_first_node_in_group(&"player")
		if player and player.has_method(&"look"):
			player.call(&"look", over)
	_extend()


## Coloca el cursor (0..1) sin ratón: demos, capturas y tests.
func point(uv: Vector2) -> void:
	_cursor = uv
	_extend()


func _cursor_dir() -> Vector3:
	var size: Vector2 = arts.camera.get_viewport().get_visible_rect().size
	return arts.camera.project_ray_normal(_cursor * size)


func start_cut() -> void:
	if _drawing or _made.size() >= total():
		return
	for c: Cut in _cuts:
		if c.in_use():
			continue
		_drawing = c
		c.state = -1
		c.age = 0.0
		c.length = 0.0
		c.radius = FLOAT_AT
		c.eye = arts.camera.global_position
		c.dirs = PackedVector3Array([_cursor_dir()])
		c.mesh.visible = true
		SpellArt.mat(c.mesh).set_shader_parameter(&"fade", 1.0)
		SpellArt.mat(c.mesh).set_shader_parameter(&"energy", 1.3)
		AudioDirector.play_sfx(DRAW_SFX, -6.0, 0.95 + 0.07 * float(_made.size()))
		return


## Añade al trazo lo que haya andado el cursor, en pasos iguales.
func _extend() -> void:
	if _drawing == null:
		return
	var to: Vector3 = _cursor_dir()
	var last: Vector3 = _drawing.dirs[_drawing.dirs.size() - 1]
	var gap: float = last.angle_to(to)
	while gap >= STEP and _drawing.length < MAX_LEN:
		last = last.slerp(to, STEP / gap).normalized()
		_drawing.dirs.append(last)
		_drawing.length += STEP
		gap = last.angle_to(to)
	if _drawing.length >= MAX_LEN:
		end_cut()


func end_cut() -> void:
	if _drawing == null:
		return
	var c: Cut = _drawing
	_drawing = null
	if c.length < MIN_LEN:
		c.mesh.visible = false
		return
	c.state = 0
	c.age = 0.0
	_made.append(c)
	arts.shake(0.12)


func channel(_dt: float) -> bool:
	return not _done and (_drawing != null or _made.size() < total())


## El tiempo arranca: cada corte busca lo que tiene delante y sale detrás del anterior.
func release() -> void:
	end_cut()
	if _made.is_empty():
		arts.stage.leave(self)
		return
	_flight = 0.0
	_last_hit = null
	# Cada corte vale por lo largo que es; con todos hechos y largos, el daño entero.
	for i: int in _made.size():
		var c: Cut = _made[i]
		c.state = 1
		c.age = 0.0
		c.delay = STAGGER * float(i)
		c.share = clampf(c.length / 0.5, 0.35, 1.0) / float(total())
		_find_targets(c)
	arts.shake(0.35)
	set_process(true)


func cancel() -> void:
	arts.stage.leave(self)
	_drawing = null
	for c: Cut in _made:
		c.mesh.visible = false
	for c: Cut in _cuts:
		if c.state < 1:
			c.mesh.visible = false
	_made.clear()


func _find_targets(c: Cut) -> void:
	var n: int = c.dirs.size()
	c.stop.resize(n)
	c.stop.fill(REACH)
	c.marks.clear()
	c.landed = 0
	var known: Array[int] = []
	for s: int in SAMPLES:
		var i: int = roundi(float(n - 1) * float(s) / float(SAMPLES - 1))
		var r: Dictionary = arts.cast_ray(c.eye, c.eye + c.dirs[i] * REACH)
		if not r.is_empty():
			var at: Vector3 = r["position"]
			c.stop[i] = c.eye.distance_to(at)
			r["index"] = i
			c.marks.append(r)
		known.append(i)
	# Entre dos muestras, la distancia se interpola (sin un rayo por punto).
	for s: int in known.size() - 1:
		for i: int in range(known[s], known[s + 1]):
			var k: float = float(i - known[s]) / float(maxi(known[s + 1] - known[s], 1))
			c.stop[i] = lerpf(c.stop[known[s]], c.stop[known[s + 1]], k)


func _process(delta: float) -> void:
	var dt: float = HitStop.real(delta)
	_clock += dt
	var busy: bool = arts.active() == self
	for c: Cut in _cuts:
		if not c.in_use():
			continue
		busy = true
		c.age += dt if c.state < 1 else delta
		_animate(c, delta)
	if _burst_age >= 0.0:
		_burst_age += delta
	if _flight >= 0.0:
		_flight += delta
		_wait_for_all()
	elif _hold >= 0.0:
		_hold += dt
		_split_screen()
	busy = busy or _flight >= 0.0 or _hold >= 0.0
	if not busy:
		set_process(false)


func _animate(c: Cut, delta: float) -> void:
	var m: ShaderMaterial = SpellArt.mat(c.mesh)
	m.set_shader_parameter(&"clock", _clock)
	match c.state:
		-1, 0:
			var pop: float = exp(-c.age * 7.0) if c.state == 0 else 0.0
			m.set_shader_parameter(&"energy", 1.0 + pop * 1.6)
			m.set_shader_parameter(&"gape", 0.42)
			_draw_blade(c, 0.3 + 0.22 * pop)
		1:
			if c.age < c.delay:
				_draw_blade(c, 0.3)
				return
			if c.radius == FLOAT_AT:
				AudioDirector.play_sfx(LAUNCH_SFX, -4.0, randf_range(0.92, 1.08))
				if arts.hands:
					arts.hands.play_cast(_made.find(c) % 2)
			var t: float = c.age - c.delay
			c.radius = FLOAT_AT + SPEED * t + 0.5 * ACCEL * t * t
			# De lejos la hoja se afina en pantalla pero nunca se pierde.
			_draw_blade(c, 0.4 + c.radius * 0.036)
			m.set_shader_parameter(&"energy", 1.5)
			_land(c)
			if c.radius >= REACH or (c.landed >= c.marks.size() and not c.marks.is_empty()):
				c.mesh.visible = false
				if not c.scar.visible:
					c.state = 0
		2:
			var k: float = clampf(c.age / SCAR_SEC, 0.0, 1.0)
			SpellArt.mat(c.scar).set_shader_parameter(&"fade", 1.0 - k)
			SpellArt.mat(c.scar).set_shader_parameter(&"clock", _clock)
			_draw_rift(c, k)
			if k >= 1.0:
				c.scar.visible = false
				c.mesh.visible = false
	if c.state == 1:
		ScreenDistortion.pinch(
			c.eye + c.dirs[c.dirs.size() >> 1] * c.radius, 3.0, 0.25 * delta * 60.0
		)


func _draw_blade(c: Cut, half: float) -> void:
	var pts := PackedVector3Array()
	for i: int in c.dirs.size():
		var r: float = c.radius
		if c.state == 1:
			r = minf(r, c.stop[i] - 0.3)
		pts.append(c.eye + c.dirs[i] * r)
	SpellArt.draw_ribbon(c.mesh, pts, half, arts.camera.global_position)


## Los puntos a los que ya ha llegado la hoja: en cada uno se arranca cristal, en la
## superficie y por dentro. Sólo el del medio es un golpe con todo su efecto (el del último
## corte, con su toma de cine): siete estallidos por corte tapaban la raja.
func _land(c: Cut) -> void:
	var crystal: MotherCrystal = arts.crystal()
	var before: int = c.landed
	var each: float = c.share / float(SAMPLES)
	for mark: Dictionary in c.marks:
		if mark.has("done"):
			continue
		var i: int = mark["index"]
		if c.radius < c.stop[i]:
			continue
		mark["done"] = true
		c.landed += 1
		var at: Vector3 = mark["position"]
		var n: Vector3 = mark["normal"]
		var target: Object = mark["collider"]
		var solid: bool = SpellArts.is_crystal(target)
		if c.landed == (c.marks.size() + 1) >> 1:
			var last: bool = _made.is_empty() or c == _made[_made.size() - 1]
			var hit: SpellHit = arts.make_hit(self, at, n, each, not last)
			hit.direction = c.dirs[i]
			if last:
				# El grande no cae al llegar: cae cuando se parte la pantalla (`_shatter`).
				_last_hit = hit
				_last_target = target
			else:
				hit.fx_scale *= 0.3
				arts.strike(hit, target)
		elif crystal and solid:
			arts.dig(self, at, n, each * 0.68)
			crystal.draw_bolt(
				at, at + n * 0.5 + Vector3.UP * randf_range(2.0, 6.0), 0.2, def.hot, 0.25
			)
		if crystal and solid:
			arts.dig(self, at + c.dirs[i] * INNER, -c.dirs[i], each * 0.32)
			crystal.add_crack(at, 2.4)
	if before == 0 and c.landed > 0:
		AudioDirector.play_sfx(HIT_SFX, -3.0, randf_range(0.94, 1.04), AudioDirector.VALLEY_BUS)
		arts.shake(0.4)
	if c.landed >= c.marks.size() and c.landed > 1:
		_leave_scar(c)


## La línea al rojo que queda en el cristal por donde pasó el corte.
func _leave_scar(c: Cut) -> void:
	c.path.clear()
	for i: int in c.dirs.size():
		if c.stop[i] < REACH * 0.9:
			c.path.append(c.eye + c.dirs[i] * (c.stop[i] - 2.5))
	if c.path.size() < 2:
		return
	SpellArt.mat(c.scar).set_shader_parameter(&"energy", 1.1)
	c.scar.visible = true
	c.mesh.visible = true
	c.state = 2
	c.age = 0.0
	_draw_rift(c, 0.0)


## La grieta abierta en el cristal: se abre de golpe, respira, se hincha con el estallido y se
## cierra.
func _draw_rift(c: Cut, k: float) -> void:
	var wide: float = lerpf(RIFT.x, RIFT.y, float(level - 1) / 14.0)
	wide *= smoothstep(0.0, 0.16, c.age) * (1.0 + 0.08 * sin(_clock * 11.0 + c.delay * 30.0))
	if _burst_age >= 0.0:
		wide *= lerpf(RIFT_BURST, 1.0, smoothstep(0.0, 0.7, _burst_age))
	wide *= 1.0 - smoothstep(0.45, 0.95, k)
	var eye: Vector3 = arts.camera.global_position
	SpellArt.draw_ribbon(c.mesh, c.path, maxf(wide, 0.02), eye)
	SpellArt.draw_ribbon(c.scar, c.path, maxf(wide * 0.35, 0.3), eye)
	SpellArt.mat(c.mesh).set_shader_parameter(&"energy", 0.9)
	SpellArt.mat(c.mesh).set_shader_parameter(&"gape", 0.72)


## Han llegado todos (o ya no van a llegar): el mundo se para y se parte la pantalla.
func _wait_for_all() -> void:
	var late: float = STAGGER * float(_made.size() - 1) + LAND_MAX
	var any: bool = false
	for c: Cut in _made:
		any = any or c.landed > 0
		if c.state == 1 and c.landed < c.marks.size() and _flight < late:
			return
	if _flight < STAGGER * float(_made.size()):
		return
	_flight = -1.0
	if not any:
		arts.stage.leave(self)
		return
	_hold = 0.0
	AudioDirector.play_sfx(SPLIT_SFX, 1.0)
	if arts.active() == null:
		HitStop.set_world(0.02)


## La imagen se separa por cada trazo, con dos fogonazos de tinta: al partirse y al estallar.
func _split_screen() -> void:
	var k: float = clampf(_hold / HOLD_SEC, 0.0, 1.0)
	if k >= 1.0:
		_hold = -1.0
		arts.stage.split(PackedVector4Array(), 0.0, 0.0, 0.0, def.color)
		_shatter()
		return
	var lines := PackedVector4Array()
	var cam: Camera3D = arts.camera
	var size: Vector2 = cam.get_viewport().get_visible_rect().size
	for c: Cut in _made:
		var a: Vector3 = c.eye + c.dirs[0] * 40.0
		var b: Vector3 = c.eye + c.dirs[c.dirs.size() - 1] * 40.0
		if cam.is_position_behind(a) or cam.is_position_behind(b):
			continue
		var p: Vector2 = cam.unproject_position(a) / size
		var q: Vector2 = cam.unproject_position(b) / size
		if p.distance_squared_to(q) > 1e-5:
			lines.append(Vector4(p.x, p.y, q.x - p.x, q.y - p.y))
	var open: float = 1.0 - pow(1.0 - minf(k * 2.2, 1.0), 4.0)
	var ink: float = 1.0 if k < 0.14 or k > 0.88 else 0.0
	arts.stage.split(lines, HOLD_SLIDE * (open + 0.25 * k), HOLD_GAP * open, ink, def.color)


## Todo estalla a la vez: el golpe grande, las grietas y el remate.
func _shatter() -> void:
	if arts.active() == null:
		HitStop.set_world(1.0)
	_burst_age = 0.0
	AudioDirector.play_sfx(RIFT_SFX, 1.0, 1.0, AudioDirector.VALLEY_BUS)
	var at := Vector3.ZERO
	var normal := Vector3.ZERO
	var n: int = 0
	for c: Cut in _made:
		c.age = minf(c.age, SCAR_SEC * 0.3)
		for mark: Dictionary in c.marks:
			var p: Vector3 = mark["position"]
			var face: Vector3 = mark["normal"]
			at += p
			normal += face
			n += 1
	at /= float(maxi(n, 1))
	normal = normal.normalized() if normal.length_squared() > 0.01 else Vector3.UP
	if _last_hit:
		arts.strike(_last_hit, _last_target)
		_last_hit = null
	var full: float = float(_made.size()) / float(total())
	arts.stage.finale(self, at, normal, full)
	arts.stage.rain(self, at, ArtStage.finale_radius(level), 1.2)
	arts.stage.leave(self, 1.5)


func _exit_tree() -> void:
	if _hold >= 0.0:
		HitStop.set_world(1.0)


func warm_up(at: Vector3) -> void:
	var side := Vector3.RIGHT * 1.5
	for mi: MeshInstance3D in [_cuts[0].mesh, _cuts[0].scar]:
		SpellArt.draw_ribbon(
			mi, PackedVector3Array([at - side, at, at + side]), 0.4, at + Vector3.BACK * 5.0
		)
		mi.visible = true
	get_tree().create_timer(0.4).timeout.connect(
		func() -> void:
			_cuts[0].mesh.visible = false
			_cuts[0].scar.visible = false
	)
