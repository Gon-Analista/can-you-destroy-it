class_name SunGauge
extends Control
## El marcador de Cruel Sun. Mientras espera, un ratón con los dos botones latiendo. Encendido, dos
## medias lunas de fuego abrazan al sol desde los lados: la izquierda es lo que ha crecido y la
## derecha lo que se ha comprimido; cada una se llena de abajo arriba, de brasa a blanco, con su
## llama en la punta y una muesca por cuarto. Debajo, un sol pequeño enciende un rayo por cada
## octavo del total, y la línea que lo cruza es el tiempo que queda. Todo a píxel entero.

const C_BACK := Color("#170a1c")
const C_EMPTY := Color("#3a1626")
const C_RIM := Color("#8a4a2a")
const C_GOLD := Color("#ffd27a")
## De la brasa al blanco, de abajo arriba.
const FIRE: PackedColorArray = [
	Color("#8c1c1c"), Color("#d8401c"), Color("#ff8a2a"), Color("#ffc94a"), Color("#fff2c0")
]
## Media luna: a cuánto del centro está su punto más ancho, medio alto, radio del arco y grosor.
const MOON_X: float = 206.0
const MOON_H: int = 62
const MOON_R: float = 128.0
const MOON_W: float = 9.0
## Bajo la mira: el sol pequeño y la línea del tiempo a cada lado.
const SEAL_Y: float = 91.0
const LINE_W: float = 62.0
## Rayos del sol pequeño: hacia dónde y lo largos que son.
const RAYS: Array[Vector2i] = [
	Vector2i(0, -1),
	Vector2i(1, -1),
	Vector2i(1, 0),
	Vector2i(1, 1),
	Vector2i(0, 1),
	Vector2i(-1, 1),
	Vector2i(-1, 0),
	Vector2i(-1, -1),
]
## Medio ancho de cada fila de su disco.
const DISC: PackedInt32Array = [2, 3, 4, 4, 4, 4, 4, 3, 2]
const OPEN_SEC: float = 0.35

var _arts: SpellArts
var _art: SolarForge
var _t: float = 0.0
## Abiertas (0..1) y destello de cada una al pasar un cuarto o llenarse.
var _open: float = 0.0
var _flash: PackedFloat32Array = [0.0, 0.0]
var _quarter: PackedInt32Array = [0, 0]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


## Enseña el sol, si es el Arte en curso (`arts` nulo: nada).
func follow(arts: SpellArts) -> void:
	_arts = arts
	_art = arts.active() as SolarForge if arts else null
	visible = _art != null
	if not visible or _art.is_waiting():
		_open = 0.0
		_quarter = [0, 0]


func _process(delta: float) -> void:
	if not visible or _art == null:
		return
	var dt: float = HitStop.real(delta)
	_t += dt
	if not _art.is_waiting():
		_open = move_toward(_open, 1.0, dt / OPEN_SEC)
	for side: int in 2:
		var q: int = floori(maxf(_art.gauges()[side], 0.0) * 4.0 + 0.001)
		if q > _quarter[side]:
			_flash[side] = 1.0
		_quarter[side] = q
		_flash[side] = maxf(0.0, _flash[side] - dt * 2.2)
	queue_redraw()


func _draw() -> void:
	if _art == null:
		return
	var c: Vector2 = (size * 0.5).floor()
	if _art.is_waiting():
		_draw_wait(c + Vector2(0.0, SEAL_Y - 14.0))
		return
	var fill: Vector2 = _art.gauges()
	for side: int in 2:
		_draw_moon(c, side, fill[side])
	_draw_seal(c + Vector2(0.0, SEAL_Y), (fill.x + fill.y) * 0.5)


## Un ratón grande: sus dos botones laten hasta que se aprietan, y los rodea un halo de chispas.
func _draw_wait(at: Vector2) -> void:
	var held: Array[bool] = _art.clicks()
	var beat: float = 0.5 + 0.5 * sin(_t * 6.0)
	var colors: Array[Color] = []
	for side: int in 2:
		colors.append(FIRE[4] if held[side] else FIRE[1].lerp(FIRE[3], beat))
	_draw_mouse(at - Vector2(9.0, 11.0), 2.0, colors)
	for i: int in 6:
		var life: float = fposmod(_t * 0.8 + float(i) * 0.37, 1.0)
		var x: float = (11.0 + float(i % 3) * 3.0) * (1.0 if i % 2 else -1.0)
		var p := Vector2(x, 8.0 - life * 26.0).round()
		draw_rect(Rect2(at + p, Vector2.ONE), Color(FIRE[3], 1.0 - life))


## `SpellBar.MOUSE` a `px` píxeles por punto, con cada botón de su color.
func _draw_mouse(at: Vector2, px: float, buttons: Array[Color]) -> void:
	for pass_i: int in 2:
		for y: int in SpellBar.MOUSE.size():
			for x: int in SpellBar.MOUSE[y].length():
				var ch: String = SpellBar.MOUSE[y][x]
				if ch == ".":
					continue
				var box := Rect2(at + Vector2(x, y) * px, Vector2(px, px))
				if pass_i == 0:
					draw_rect(box.grow(1.0), C_BACK)
				else:
					var body: Color = C_GOLD.darkened(0.25)
					draw_rect(box, buttons[0] if ch == "L" else buttons[1] if ch == "R" else body)


## Fila `y` (-MOON_H..MOON_H) de la media luna: dónde empieza por fuera y lo gruesa que es.
static func _row(y: int) -> Vector2:
	var k: float = float(y) / float(MOON_H)
	var bend: float = MOON_R - sqrt(MOON_R * MOON_R - float(y * y))
	return Vector2(roundf(MOON_X - bend), maxf(1.0, roundf(MOON_W * sqrt(1.0 - k * k))))


func _draw_moon(c: Vector2, side: int, fill: float) -> void:
	var way: float = -1.0 if side == 0 else 1.0
	var tall: int = roundi(float(MOON_H) * smoothstep(0.0, 1.0, _open))
	var level: float = float(MOON_H) - roundf(clampf(fill, 0.0, 1.0) * float(MOON_H * 2))
	var full: bool = fill >= 1.0
	var glow: float = maxf(_flash[side], 0.45 + 0.35 * sin(_t * 7.0) if full else 0.0)
	var held: bool = _art.clicks()[side]
	# El borde, por debajo de todo.
	for y: int in range(-tall - 1, tall + 2):
		var r: Vector2 = _row(clampi(y, -MOON_H, MOON_H))
		_run(c, way, y, r.x + 2.0, r.y + 4.0, C_BACK)
	for y: int in range(-tall, tall + 1):
		var r: Vector2 = _row(y)
		_run(c, way, y, r.x + 1.0, 1.0, C_RIM.lerp(C_GOLD, maxf(glow, 0.5 if held else 0.0)))
		if float(y) < level:
			_run(c, way, y, r.x, r.y, C_EMPTY)
			continue
		var heat: float = float(MOON_H - y) / float(MOON_H * 2)
		# Lenguas de fuego que suben por dentro.
		var lick: float = sin(float(y) * 0.35 + _t * 9.0) * sin(float(y) * 0.13 + _t * 4.0)
		var col: Color = _fire(heat * 0.8 + 0.14 * lick + 0.3 * glow)
		_run(c, way, y, r.x, r.y, col)
		if r.y >= 5.0:
			_run(c, way, y, r.x - floorf(r.y * 0.5), 2.0, _fire(heat * 0.8 + 0.3 + 0.2 * lick))
	if _open < 1.0:
		return
	# Muescas de los cuartos, por fuera.
	for q: int in range(1, 4):
		var y: int = MOON_H - roundi(float(q * MOON_H) * 0.5)
		var on: bool = float(y) >= level
		_gem(c + Vector2(way * (_row(y).x + 6.0), y), 2 if q == 2 else 1, on)
	if fill > 0.0 and not full:
		_draw_tip(c, way, int(level), held)
	var foot := Vector2(way * (_row(MOON_H).x - 2.0), float(MOON_H) + 8.0)
	var lit: Color = FIRE[4] if held else FIRE[2].darkened(0.35 + 0.25 * sin(_t * 6.0))
	var off := Color("#6a4a52")
	_draw_mouse(
		(c + foot - Vector2(5.0, 0.0)).floor(),
		1.0,
		[lit if side == 0 else off, lit if side == 1 else off]
	)
	_label(
		tr(_art.gauge_names()[side]),
		c + foot + Vector2(0.0, 23.0),
		C_GOLD if held else C_RIM.lightened(0.25)
	)


## Tramo de una fila, de fuera adentro, a uno u otro lado.
func _run(c: Vector2, way: float, y: int, from: float, wide: float, color: Color) -> void:
	var x: float = c.x + (from - wide if way > 0.0 else -from)
	draw_rect(Rect2(Vector2(x, c.y + float(y)), Vector2(wide, 1.0)), color)


## La llama de la punta de lo lleno: una raya blanca y, mientras crece, chispas que se escapan.
func _draw_tip(c: Vector2, way: float, y: int, held: bool) -> void:
	var r: Vector2 = _row(clampi(y, -MOON_H, MOON_H))
	_run(c, way, y, r.x + 1.0, r.y + 2.0, Color.WHITE)
	_run(c, way, y - 1, r.x, r.y, FIRE[4])
	if not held:
		return
	for i: int in 7:
		var life: float = fposmod(_t * 1.6 + float(i) * 0.618, 1.0)
		var x: float = r.x - r.y * fposmod(float(i) * 0.41, 1.0) + sin(_t * 5.0 + float(i)) * 2.0
		var p := Vector2(way * x, float(y) - 2.0 - life * 16.0).round()
		draw_rect(Rect2(c + p, Vector2.ONE), Color(_fire(1.0 - life * 0.7), 1.0 - life * life))


## Rombo pequeño de oro (`half`: medio ancho).
func _gem(at: Vector2, half: int, on: bool) -> void:
	var p: Vector2 = at.round()
	for grow: int in [1, 0]:
		var h: int = half + grow
		for y: int in range(-h, h + 1):
			var w: int = h - absi(y)
			var col: Color = C_BACK if grow == 1 else (C_GOLD if on else C_RIM)
			draw_rect(Rect2(p + Vector2(-w, y), Vector2(w * 2 + 1, 1)), col)


## El sol pequeño (un rayo por octavo) con la línea del tiempo, que se acorta hacia él.
func _draw_seal(at: Vector2, done: float) -> void:
	var left: float = _arts.time_left_ratio()
	var low: bool = left < 0.25 and fmod(_t * 6.0, 1.0) < 0.5
	var long: float = roundf(LINE_W * _open)
	for way: float in [-1.0, 1.0]:
		var x: float = 14.0 if way > 0.0 else -14.0 - long + 1.0
		draw_rect(Rect2(at + Vector2(x, 0.0), Vector2(long, 1.0)).grow(1.0), C_BACK)
		draw_rect(Rect2(at + Vector2(x, 0.0), Vector2(long, 1.0)), C_EMPTY.lightened(0.1))
		var now: float = roundf(long * left)
		x = 14.0 if way > 0.0 else -14.0 - now + 1.0
		draw_rect(Rect2(at + Vector2(x, 0.0), Vector2(now, 1.0)), Color.WHITE if low else FIRE[2])
		_gem(at + Vector2(way * (14.0 + now), 0.0), 1, true)
	var lit: int = floori(done * float(RAYS.size()) + 0.001)
	for i: int in RAYS.size():
		var dir := Vector2(RAYS[i])
		var near: float = 6.0 if RAYS[i].x == 0 or RAYS[i].y == 0 else 5.0
		var col: Color = FIRE[3] if i < lit else C_EMPTY.lightened(0.15)
		for grow: int in [1, 0]:
			for k: int in 3 if near > 5.0 else 2:
				var box := Rect2(at + dir * (near + float(k)), Vector2.ONE)
				draw_rect(box.grow(float(grow)), C_BACK if grow == 1 else col)
	for grow: int in [1, 0]:
		for y: int in DISC.size():
			var w: float = float(DISC[y])
			var box := Rect2(at + Vector2(-w, float(y) - 4.0), Vector2(w * 2.0 + 1.0, 1.0))
			var heat: float = done * 0.7 + 0.25 - float(y) * 0.04 + 0.06 * sin(_t * 5.0 + float(y))
			draw_rect(box.grow(float(grow)), C_BACK if grow == 1 else _fire(heat))


static func _fire(k: float) -> Color:
	var x: float = clampf(k, 0.0, 1.0) * float(FIRE.size() - 1)
	var i: int = mini(int(x), FIRE.size() - 2)
	# A escalones, como el resto del dibujo: sin degradado suave.
	return FIRE[i].lerp(FIRE[i + 1], floorf((x - float(i)) * 3.0) / 3.0)


func _label(text: String, at: Vector2, color: Color) -> void:
	var font: Font = UiFonts.BOLD
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL).x
	var p := Vector2(roundf(at.x - w * 0.5), roundf(at.y))
	for off: Vector2 in [Vector2.ONE, Vector2.ZERO]:
		var col: Color = C_BACK if off == Vector2.ONE else color
		draw_string(font, p + off, text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL, col)
