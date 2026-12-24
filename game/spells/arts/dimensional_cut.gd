class_name DimensionalCut
extends SpellArt
## Corte Dimensional (Arcano): el tiempo se para y el ratón pasa a ser una hoja. Mantén el clic y
## arrastra para abrir cortes en el aire, de la forma que quieras; se quedan flotando delante de
## ti. Al terminar (todos hechos, la tecla, clic derecho o el tiempo) el mundo arranca y los
## cortes salen uno detrás de otro, creciendo, hasta partir el cristal por donde los dibujaste.

const DRAW_SFX: AudioStream = preload("res://audio/sfx/sfx_cut_draw_01.ogg")
const LAUNCH_SFX: AudioStream = preload("res://audio/sfx/sfx_cut_launch_01.ogg")
## El del último corte: el mundo se parte en dos.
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
const SCAR_SEC: float = 3.2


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

	func in_use() -> bool:
		return mesh.visible or scar.visible


var _cuts: Array[Cut] = []
var _drawing: Cut
var _made: Array[Cut] = []
var _cursor: Vector2 = Vector2(0.5, 0.5)
var _clock: float = 0.0
var _done: bool = false


func _ready() -> void:
	top_level = true
	# Dos tandas: los de antes pueden seguir enfriándose en el cristal.
	for i: int in MAX_CUTS * 2:
		var c := Cut.new()
		c.mesh = SpellArt.ribbon(0, 8)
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
	_cursor = Vector2(0.5, 0.5)
	_made.clear()
	_drawing = null
	_done = false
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
		return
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
	if not busy:
		set_process(false)


func _animate(c: Cut, delta: float) -> void:
	var m: ShaderMaterial = SpellArt.mat(c.mesh)
	m.set_shader_parameter(&"clock", _clock)
	match c.state:
		-1, 0:
			var pop: float = exp(-c.age * 7.0) if c.state == 0 else 0.0
			m.set_shader_parameter(&"energy", 1.0 + pop * 1.6)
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
			_draw_blade(c, 0.3 + c.radius * 0.024)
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
			if k >= 1.0:
				c.scar.visible = false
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
			if not last:
				hit.fx_scale *= 0.6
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
		if _made.is_empty() or c == _made[_made.size() - 1]:
			AudioDirector.play_sfx(RIFT_SFX, 1.0, 1.0, AudioDirector.VALLEY_BUS)
		else:
			var pitch: float = randf_range(0.94, 1.04)
			AudioDirector.play_sfx(HIT_SFX, -3.0, pitch, AudioDirector.VALLEY_BUS)
		arts.shake(0.4)
	if c.landed >= c.marks.size() and c.landed > 1:
		_leave_scar(c)


## La línea al rojo que queda en el cristal por donde pasó el corte.
func _leave_scar(c: Cut) -> void:
	var pts := PackedVector3Array()
	for i: int in c.dirs.size():
		if c.stop[i] < REACH * 0.9:
			pts.append(c.eye + c.dirs[i] * (c.stop[i] - 1.2))
	if pts.size() < 2:
		return
	SpellArt.draw_ribbon(c.scar, pts, 0.9 + 0.09 * float(level), arts.camera.global_position)
	SpellArt.mat(c.scar).set_shader_parameter(&"energy", 1.1)
	c.scar.visible = true
	c.state = 2
	c.age = 0.0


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
