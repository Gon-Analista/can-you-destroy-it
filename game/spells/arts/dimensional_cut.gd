class_name DimensionalCut
extends SpellArt
## Corte Dimensional (Arcano): el tiempo se para y el ratón pasa a ser una hoja. Mantén el clic y
## arrastra para tirar tajos en el aire: cada giro del ratón cierra uno y empieza el siguiente, sin
## soltar (`_turn`). Se quedan flotando delante de ti, finos y rectos. Al
## terminar (todos hechos, la tecla, clic derecho o el tiempo) el mundo arranca y salen uno detrás
## de otro. Con el último la pantalla se parte un instante por tus trazos y vuelve el silencio: cada
## tajo ha dejado sólo una línea, y entonces lo cortado resbala por ella y se cae (FallingCrystal).
## No estalla nada: el daño es la pieza que arranca. Sin cristal delante, los tajos salen igual.

const DRAW_SFX: AudioStream = preload("res://audio/sfx/sfx_cut_draw_01.ogg")
const LAUNCH_SFX: AudioStream = preload("res://audio/sfx/sfx_cut_launch_01.ogg")
## La pantalla se parte: tajo y vacío que aspira `HOLD_SEC` s, hasta el silencio.
const SPLIT_SFX: AudioStream = preload("res://audio/sfx/sfx_cut_split_01.ogg")
## La pieza se suelta, y da contra el suelo.
const PART_SFX: AudioStream = preload("res://audio/sfx/sfx_facet_break_02.ogg")
const FALL_SFX: AudioStream = preload("res://audio/sfx/sfx_quake_01.ogg")
const BREAK_SFX: AudioStream = preload("res://audio/sfx/sfx_shard_break_03.ogg")
const HIT_SFX: AudioStream = preload("res://audio/sfx/sfx_cut_hit_01.ogg")
const MAX_CUTS: int = 10
## Distancia (m) a la que flotan los cortes recién hechos y hasta dónde llegan al salir.
const FLOAT_AT: float = 9.0
const REACH: float = 260.0
## Un punto nuevo cada tantos radianes de trazo, y lo más largo y corto que puede ser un corte.
const STEP: float = 0.022
const MAX_LEN: float = 1.05
const MIN_LEN: float = 0.09
## Rodeo (rad de más frente a ir en línea recta) con el que el trazo ha girado y empieza otro.
const TURN: float = 0.07
## Rayos repartidos a lo largo de cada corte para saber dónde da.
const SAMPLES: int = 9
## Medio ancho (m) de la hoja: flotando y, al volar, lo que gana por metro.
const BLADE: float = 0.11
const BLADE_FAR: float = 0.009
## Medio ancho (m) de la línea que deja: fijo y por metro de distancia (que se vea de lejos).
const LINE: float = 0.05
const LINE_FAR: float = 0.0022
## Metros que se separa la línea de la superficie, hacia el mago.
const LINE_OFF: float = 0.5
## Segundos entre un corte y el siguiente al salir; velocidad inicial (m/s) y aceleración.
const STAGGER: float = 0.13
const SPEED: float = 26.0
const ACCEL: float = 330.0
const SCAR_SEC: float = 1.4
## Parte de lo que vale una pieza que suelta en fragmentos al romperse.
const LOOT: float = 0.14
## Segundos reales que la pantalla sigue partida, y cuánto se separan las mitades y se abre la
## rendija (altos de pantalla).
const HOLD_SEC: float = 0.62
const HOLD_SLIDE: float = 0.013
const HOLD_GAP: float = 0.0012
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
	## La línea que dejó en el cristal (puntos globales).
	var path: PackedVector3Array = PackedVector3Array()

	func in_use() -> bool:
		return mesh.visible or scar.visible


var _cuts: Array[Cut] = []
var _drawing: Cut
var _made: Array[Cut] = []
var _clock: float = 0.0
var _done: bool = false
## Segundos desde que salieron (-1: no hay ninguno en vuelo) y los reales de la pantalla partida.
var _flight: float = -1.0
var _hold: float = -1.0
## Lo que se corta del cristal y cae.
var _falling: FallingCrystal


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
	_falling = FallingCrystal.new()
	_falling.name = "FallingCrystal"
	add_child(_falling)
	_falling.parted.connect(_on_parted)
	_falling.shattered.connect(_on_shattered)
	set_process(false)


func total() -> int:
	return mini(roundi(def.amount(level)), MAX_CUTS)


func pips() -> Vector2i:
	return Vector2i(_made.size() + (1 if _drawing else 0), total())


func cursor_uv() -> Vector2:
	return _cursor


func begin() -> bool:
	if _flight >= 0.0 or _hold >= 0.0:
		return false  # los de antes aún están saliendo
	_cursor = Vector2(0.5, 0.5)
	_made.clear()
	_drawing = null
	_done = false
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
	var over: Vector2 = _slide_cursor(relative)
	if over.length_squared() > 0.01:
		var player: Node = get_tree().get_first_node_in_group(&"player")
		if player and player.has_method(&"look"):
			player.call(&"look", over)
	_extend()


## Coloca el cursor (0..1) sin ratón: demos, capturas y tests.
func point(uv: Vector2) -> void:
	_cursor = uv
	_extend()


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
	_turn()
	if _drawing and _drawing.length >= MAX_LEN:
		end_cut()
		start_cut()  # sigue con el clic puesto: otro desde aquí


## Si el trazo ha doblado, el corte acaba en la esquina y lo que sigue ya es el siguiente.
func _turn() -> void:
	var dirs: PackedVector3Array = _drawing.dirs
	var last: int = dirs.size() - 1
	var corner: int = 0
	var longest: float = 0.0
	for i: int in range(1, last):
		var way: float = dirs[0].angle_to(dirs[i]) + dirs[i].angle_to(dirs[last])
		if way > longest:
			longest = way
			corner = i
	if longest - dirs[0].angle_to(dirs[last]) < TURN:
		return
	_drawing.dirs = dirs.slice(0, corner + 1)
	_drawing.length = dirs[0].angle_to(dirs[corner])
	end_cut()
	start_cut()
	if _drawing:
		_drawing.dirs = dirs.slice(corner)
		_drawing.length = STEP * float(last - corner)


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
	_straighten(c)
	_made.append(c)
	arts.shake(0.12)


## Al soltar, el trazo se tensa: una recta de la primera punta a la más lejana.
func _straighten(c: Cut) -> void:
	var from: Vector3 = c.dirs[0]
	var to: Vector3 = from
	for d: Vector3 in c.dirs:
		if from.angle_to(d) > from.angle_to(to):
			to = d
	c.length = maxf(from.angle_to(to), STEP)
	var n: int = maxi(ceili(c.length / STEP), 4)
	c.dirs.clear()
	for i: int in n + 1:
		c.dirs.append(from.slerp(to, float(i) / float(n)).normalized())


func channel(_dt: float) -> bool:
	return not _done and (_drawing != null or _made.size() < total())


## El tiempo arranca: cada corte busca lo que tiene delante y sale detrás del anterior.
func release() -> void:
	end_cut()
	if _made.is_empty():
		arts.stage.leave(self)
		return
	_flight = 0.0
	var crystal: MotherCrystal = arts.crystal()
	var slashes: Array[CrystalCleaver.Slash] = []
	# Cada corte vale por lo largo que es; con todos hechos y largos, el daño entero.
	for i: int in _made.size():
		var c: Cut = _made[i]
		c.state = 1
		c.age = 0.0
		c.delay = STAGGER * float(i)
		c.share = clampf(c.length / 0.5, 0.35, 1.0) / float(total())
		_find_targets(c)
		var s: CrystalCleaver.Slash = _slash_of(c, crystal)
		if s:
			slashes.append(s)
	if not slashes.is_empty():
		# Se va calculando mientras vuelan; se suelta cuando la pantalla vuelve a juntarse.
		_falling.cut(crystal, slashes)
	arts.shake(0.2)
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
			_draw_blade(c, BLADE * (1.0 + 1.6 * pop))
		1:
			if c.age < c.delay:
				_draw_blade(c, BLADE)
				return
			if c.radius == FLOAT_AT:
				AudioDirector.play_sfx(LAUNCH_SFX, -4.0, randf_range(0.92, 1.08))
				if arts.hands:
					arts.hands.play_cast(_made.find(c) % 2)
			var t: float = c.age - c.delay
			c.radius = FLOAT_AT + SPEED * t + 0.5 * ACCEL * t * t
			# De lejos la hoja se afina en pantalla pero nunca se pierde.
			_draw_blade(c, BLADE + c.radius * BLADE_FAR)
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
			_draw_line(c)
			if k >= 1.0:
				c.scar.visible = false
	if c.state == 1:
		ScreenDistortion.pinch(
			c.eye + c.dirs[c.dirs.size() >> 1] * c.radius, 2.0, 0.12 * delta * 60.0
		)


func _draw_blade(c: Cut, half: float) -> void:
	var pts := PackedVector3Array()
	for i: int in c.dirs.size():
		var r: float = c.radius
		if c.state == 1:
			r = minf(r, c.stop[i] - 0.3)
		pts.append(c.eye + c.dirs[i] * r)
	SpellArt.draw_ribbon(c.mesh, pts, half, arts.camera.global_position)


## El tajo que hace en el cristal un corte: su plano pasa por el ojo y el trazo, así que la cara que
## deja sigue justo la línea dibujada. null si no le da, o si ahí es demasiado duro para su nivel.
func _slash_of(c: Cut, crystal: MotherCrystal) -> CrystalCleaver.Slash:
	var at := PackedVector3Array()
	var face := Vector3.ZERO
	for mark: Dictionary in c.marks:
		var target: Object = mark["collider"]
		if SpellArts.is_crystal(target):
			var p: Vector3 = mark["position"]
			var n: Vector3 = mark["normal"]
			at.append(p)
			face += n
	if crystal == null or at.is_empty():
		return null
	var mid: Vector3 = at[at.size() >> 1]
	face = face.normalized() if face.length_squared() > 0.01 else -c.dirs[c.dirs.size() >> 1]
	if not crystal.cleaves():
		# Sin bloque que tirar (modo de defensa): el corte entero, repartido por donde pasa.
		for p: Vector3 in at:
			crystal.receive_hit(
				arts.make_hit(self, p, face, c.share / sqrt(float(at.size())), true)
			)
		return null
	var layer: int = crystal.layer_under(mid, face)
	if GameState.LAYERS[layer].bite(level) <= 0.0:
		# Rebota, y el cristal dice por qué.
		crystal.receive_hit(arts.make_hit(self, mid, face, c.share, true))
		return null
	var up: Vector3 = c.dirs[0].cross(c.dirs[c.dirs.size() - 1]).normalized()
	# Cae lo de arriba; en un tajo vertical, lo de fuera.
	var side: float = up.y
	if absf(side) < 0.2:
		side = up.dot((mid - crystal.global_position) * Vector3(1.0, 0.0, 1.0))
	if side < 0.0:
		up = -up
	var into: Vector3 = c.dirs[c.dirs.size() >> 1] * 0.5 - face
	into = (into - up * into.dot(up)).normalized()
	var s := CrystalCleaver.Slash.new()
	var frame: Basis = crystal.global_basis.inverse()
	s.at = crystal.to_local(mid)
	s.up = (frame * up).normalized()
	s.inward = (frame * into).normalized()
	s.slope = clampf(face.dot(up) / maxf(-face.dot(into), 0.35), -0.4, 1.2)
	s.half_width = maxf(at[0].distance_to(at[at.size() - 1]) * 0.5, 2.0)
	# Como cualquier golpe: el daño, por lo que muerde en la capa a la que da.
	var bite: float = GameState.LAYERS[layer].bite(level)
	s.budget = arts.full_damage(def, level) * c.share * bite
	s.allowed = CrystalHardness.mask(true, level)
	# Lo que no quepa en la pieza va contra la capa más dura que ceda: si no, un tajo enorme en la
	# Corteza se llevaría el Corazón como si fuera Corteza.
	s.rest = CrystalHardness.overflow(layer, level, s.allowed)
	return s


## Cuándo ha llegado la hoja a cada sitio. Aquí no se rompe nada: sólo suena y queda la línea.
func _land(c: Cut) -> void:
	var before: int = c.landed
	for mark: Dictionary in c.marks:
		var i: int = mark["index"]
		if mark.has("done") or c.radius < c.stop[i]:
			continue
		mark["done"] = true
		c.landed += 1
	if before == 0 and c.landed > 0:
		AudioDirector.play_sfx(HIT_SFX, -5.0, randf_range(1.0, 1.12), AudioDirector.VALLEY_BUS)
		arts.shake(0.12)
	if c.landed >= c.marks.size() and c.landed > 1:
		_leave_scar(c)


## La línea de luz que queda por donde pasó el corte.
func _leave_scar(c: Cut) -> void:
	c.path.clear()
	for i: int in c.dirs.size():
		if c.stop[i] < REACH * 0.9:
			c.path.append(c.eye + c.dirs[i] * (c.stop[i] - LINE_OFF))
	c.mesh.visible = false
	if c.path.size() < 2:
		return
	SpellArt.mat(c.scar).set_shader_parameter(&"energy", 1.5)
	c.scar.visible = true
	c.state = 2
	c.age = 0.0
	_draw_line(c)


func _draw_line(c: Cut) -> void:
	var eye: Vector3 = arts.camera.global_position
	var far: float = eye.distance_to(c.path[c.path.size() >> 1])
	SpellArt.draw_ribbon(c.scar, c.path, LINE + LINE_FAR * far, eye)


## Se suelta una pieza: el cristal ya la ha descontado; aquí se dice cuánto y se oye.
func _on_parted(at: Vector3, normal: Vector3, essence: float, layer: int) -> void:
	var hit: SpellHit = arts.make_hit(self, at, normal, 0.0, true)
	hit.damage = maxi(1, roundi(essence))
	hit.layer = layer
	hit.echo = true  # cuenta y enseña su número, pero sin viñeta de impacto ni onda
	Events.spell_impacted.emit(hit)
	AudioDirector.play_sfx(PART_SFX, -6.0, randf_range(0.8, 0.95), AudioDirector.VALLEY_BUS)


## Y se rompe contra el suelo: pesa lo que pesa.
func _on_shattered(at: Vector3, radius: float, layer: int, worth: float) -> void:
	arts.stage.crumble(at, radius, layer)
	var shards := get_tree().get_first_node_in_group(&"shard_pool") as ShardPool
	if shards:
		shards.spawn_worth(at + Vector3.UP, Vector3.UP, worth * LOOT, 1.0, layer)
	var near: float = 1.0 - clampf(arts.camera.global_position.distance_to(at) / 160.0, 0.0, 0.8)
	var heavy: float = clampf(radius / 24.0, 0.1, 1.0)
	arts.shake(0.75 * heavy * near)
	var deep: float = lerpf(1.25, 0.8, heavy)
	AudioDirector.play_sfx(FALL_SFX, lerpf(-14.0, -2.0, heavy), deep, AudioDirector.VALLEY_BUS)
	AudioDirector.play_sfx(BREAK_SFX, -6.0, deep, AudioDirector.VALLEY_BUS)


## Han llegado todos (o ya no van a llegar): el mundo se para y se parte la pantalla.
func _wait_for_all() -> void:
	var late: float = STAGGER * float(_made.size() - 1) + LAND_MAX
	for c: Cut in _made:
		if c.state == 1 and c.landed < c.marks.size() and _flight < late:
			return
	if _flight < STAGGER * float(_made.size()):
		return
	_flight = -1.0
	_hold = 0.0
	AudioDirector.play_sfx(SPLIT_SFX, 1.0)
	if arts.active() == null:
		HitStop.set_world(0.02)


## La imagen se separa por cada trazo, con un fogonazo de tinta al partirse.
func _split_screen() -> void:
	var k: float = clampf(_hold / HOLD_SEC, 0.0, 1.0)
	if k >= 1.0:
		_hold = -1.0
		arts.stage.split(PackedVector4Array(), 0.0, 0.0, 0.0, def.color)
		_let_go()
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
	var ink: float = 1.0 if k < 0.14 else 0.0
	arts.stage.split(
		lines, HOLD_SLIDE * open * (1.0 - smoothstep(0.8, 1.0, k)), HOLD_GAP * open, ink, def.color
	)


## La pantalla se junta y el mundo sigue: lo cortado empieza a resbalar.
func _let_go() -> void:
	if arts.active() == null:
		HitStop.set_world(1.0)
	_falling.drop()
	for c: Cut in _made:
		c.age = 0.0
		if c.state == 1:
			c.state = 0
			c.mesh.visible = false
	arts.stage.leave(self, 1.6 if _falling.is_busy() else 0.5)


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
