class_name Crosshair
extends Control
## Mira pixel art: cruz central, un arco por mano que se llena mientras recarga (el izquierdo, la
## mano izquierda; el derecho, la derecha), con el color de su elemento, y desaparece con un
## destello cuando vuelve a estar lista: sin arcos, se puede lanzar. Pulsar antes de tiempo los
## pone en rojo. Al juntar las manos, un anillo de 12 puntos con la carga del combinado. Marcador
## de impacto (4 diagonales) que destella al acertar. Con la carga por etapas de un
## combinado, una fila de rombos debajo (uno por círculo) que se encienden al encajar cada etapa,
## con un latido del anillo; con la última, una onda. Todo dibujado a píxel entero.

const DOTS: int = 12
## Arcos de recarga: radio, puntos de cada uno y lo que se abre desde la horizontal (rad).
const ARC_R: float = 12.0
const ARC_DOTS: int = 19
const ARC_SPAN: float = 1.0
const C_DENY := Color("#ff5a6a")
const C_MAIN := Color("#f2f6ff")
const C_SHADOW := Color("#14183a")
const C_CHARGE := Color("#ffd27a")
const C_HIT := Color("#c9f6ff")
const C_RESONANT := Color("#ffd27a")
## Rombo de 5 píxeles de cada etapa.
const PIP: Array[Vector2] = [
	Vector2(0, 0), Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)
]
## Contorno oscuro del rombo (se lee también sobre el fuego del orbe, que es amarillo).
const PIP_RIM: Array[Vector2] = [
	Vector2(-2, 0),
	Vector2(2, 0),
	Vector2(0, -2),
	Vector2(0, 2),
	Vector2(-1, -1),
	Vector2(1, -1),
	Vector2(-1, 1),
	Vector2(1, 1),
]

var caster: SpellCaster
var _hit_flash: float = 0.0
var _hit_resonant: bool = false
var _cast_kick: float = 0.0
## Destello del anillo con el combinado cargado a tope.
var _ready_flash: float = 0.0
## Por mano: destello de "lista", rojo de "todavía no" y si recargaba en el fotograma anterior.
var _hand_flash := PackedFloat32Array([0.0, 0.0])
var _deny := PackedFloat32Array([0.0, 0.0])
var _recharging: Array[bool] = [false, false]
## Etapas de la carga en curso (0 = sin etapas) y cuántas van; latido al encajar y onda final.
var _stage_total: int = 0
var _stage_lit: int = 0
var _stage_kick: float = 0.0
var _stage_wave: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Events.spell_impacted.connect(_on_impact)
	Events.spell_cast.connect(func(_t: SpellTier, _s: int) -> void: _cast_kick = 1.0)
	Events.spell_ready.connect(_on_ready)
	Events.cast_denied.connect(_on_denied)
	Events.spell_charge_stage.connect(_on_charge_stage)


## Avisa igual una mano lista y el combinado a tope: el anillo es sólo para el combinado.
func _on_ready() -> void:
	if caster and caster.is_combining():
		_ready_flash = 1.0


func _on_denied(action: StringName) -> void:
	var side: int = SpellCaster.ACTIONS.find(action)
	if side >= 0:
		_deny[side] = 1.0


func _on_charge_stage(stage: int, total: int) -> void:
	if stage < 0:
		_stage_total = 0
		return
	_stage_total = total
	_stage_lit = stage
	if stage > 0:
		_stage_kick = 1.0
		if stage >= total:
			_stage_wave = 1.0


func _on_impact(hit: SpellHit) -> void:
	if not hit.by_player:
		return
	_hit_flash = 1.0
	_hit_resonant = hit.resonant


func _process(delta: float) -> void:
	_hit_flash = maxf(0.0, _hit_flash - delta * 5.0)
	_cast_kick = maxf(0.0, _cast_kick - delta * 8.0)
	_ready_flash = maxf(0.0, _ready_flash - delta * 4.0)
	for side: int in 2:
		_hand_flash[side] = maxf(0.0, _hand_flash[side] - delta * 4.0)
		_deny[side] = maxf(0.0, _deny[side] - delta * 4.0)
		var busy: bool = caster != null and caster.cooldown_left(side) > 0.0
		if _recharging[side] and not busy:
			_hand_flash[side] = 1.0
		_recharging[side] = busy
	_stage_kick = maxf(0.0, _stage_kick - delta * 6.0)
	_stage_wave = maxf(0.0, _stage_wave - delta * 2.8)
	queue_redraw()


func _px(p: Vector2, c: Color) -> void:
	draw_rect(Rect2(p.floor(), Vector2.ONE), c)


func _draw() -> void:
	var c: Vector2 = (size * 0.5).floor()
	var gap: int = 2 + roundi(_cast_kick * 3.0)
	# Cruz con sombra de 1 píxel para leerse sobre el cielo y el cristal.
	for i: int in range(gap, gap + 3):
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			_px(c + d * i + Vector2(1, 1), C_SHADOW)
			_px(c + d * i, C_MAIN)
	_px(c, C_MAIN)
	# Anillo de carga del combinado (y un destello al completarse); si no, la recarga por mano.
	var combining: bool = caster != null and caster.is_combining()
	if not combining:
		for side: int in 2:
			_draw_hand_arc(c, side)
	if combining or _ready_flash > 0.0:
		var charge: float = caster.combine_charge() if combining else 1.0
		var lit: int = floori(charge * DOTS)
		var radius: float = 9.0 + roundf(_stage_kick * 2.0)
		for i: int in DOTS:
			var a: float = -PI * 0.5 + TAU * float(i) / DOTS
			var p: Vector2 = c + Vector2(cos(a), sin(a)) * radius
			var col: Color = C_CHARGE if i < lit else Color(C_SHADOW, 0.6)
			if i < lit and _stage_kick > 0.0:
				col = C_CHARGE.lerp(Color.WHITE, _stage_kick)
			if _ready_flash > 0.0:
				col = Color(1, 1, 1, _ready_flash)
			_px(p.round(), col)
	if _stage_total > 0:
		_draw_stages(c)
	# Marcador de impacto.
	if _hit_flash > 0.0:
		var hc: Color = C_RESONANT if _hit_resonant else C_HIT
		hc.a = _hit_flash
		var r: int = 5 + roundi((1.0 - _hit_flash) * 3.0) + (2 if _hit_resonant else 0)
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			for i: int in 3:
				_px(c + d * (r + i), hc)


## Arco de una mano: se llena de abajo arriba mientras recarga; al acabar, destella y se va.
func _draw_hand_arc(c: Vector2, side: int) -> void:
	if not _recharging[side] and _hand_flash[side] <= 0.0:
		return
	var out: float = -1.0 if side == 0 else 1.0
	var k: float = caster.charge_ratio(side) if _recharging[side] else 1.0
	var radius: float = ARC_R + (roundf((1.0 - _hand_flash[side]) * 3.0) if k >= 1.0 else 0.0)
	var color: Color = caster.element_of(side).color
	for pass_i: int in 2:
		for i: int in ARC_DOTS:
			var u: float = float(i) / float(ARC_DOTS - 1)
			var a: float = lerpf(ARC_SPAN, -ARC_SPAN, u)
			var p: Vector2 = (c + Vector2(cos(a) * out, sin(a)) * radius).round()
			if pass_i == 0:
				# Fondo oscuro de 3 px: se lee sobre el cielo y sobre el cristal.
				var alpha: float = 0.75 if _recharging[side] else _hand_flash[side] * 0.6
				draw_rect(Rect2(p - Vector2.ONE, Vector2(3, 3)), Color(C_SHADOW, alpha))
				continue
			if not _recharging[side]:
				draw_rect(Rect2(p, Vector2(1, 1)), Color(1, 1, 1, _hand_flash[side]))
			elif _deny[side] > 0.0:
				_px(p, color.lerp(C_DENY, minf(_deny[side] * 2.0, 1.0)))
			else:
				_px(p, color if u <= k else color.lerp(C_SHADOW, 0.65))


## Rombos de las etapas bajo la mira (el recién encendido, en blanco) y la onda de la última.
func _draw_stages(c: Vector2) -> void:
	var step: float = 5.0
	var x0: float = c.x - step * float(_stage_total - 1) * 0.5
	var y: float = c.y + 15.0 + roundf(_stage_kick)
	for i: int in _stage_total:
		var p := Vector2(roundf(x0 + step * i), y)
		var on: bool = i < _stage_lit
		var col: Color = C_CHARGE if on else Color(C_SHADOW, 0.7)
		if on and i == _stage_lit - 1 and _stage_kick > 0.0:
			col = C_CHARGE.lerp(Color.WHITE, _stage_kick)
		for d: Vector2 in PIP_RIM:
			_px(p + d, Color(C_SHADOW, 0.85))
		for d: Vector2 in PIP:
			_px(p + d, col)
	if _stage_wave > 0.0:
		var r: float = 10.0 + (1.0 - _stage_wave) * 14.0
		var wc := Color(C_CHARGE.lerp(Color.WHITE, 0.5), _stage_wave)
		for i: int in 24:
			var a: float = TAU * float(i) / 24.0
			_px((c + Vector2(cos(a), sin(a)) * r).round(), wc)
