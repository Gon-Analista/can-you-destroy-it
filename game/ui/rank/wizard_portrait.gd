class_name WizardPortrait
extends Control
## Retrato del mago (40 x 40) para el HUD, con vida propia: respira, el sombrero se mece, parpadea
## y los ojos toman el color de lo que se está cargando. La túnica, la gema y el fondo cambian con
## el rango (`RankDef`). El cuerpo y el sombrero son dibujos de `tools/icons` (`wizard_*`).

const SIZE: int = 40
const BODIES: Array[StringName] = [
	&"wizard_body_0",
	&"wizard_body_1",
	&"wizard_body_2",
	&"wizard_body_3",
	&"wizard_body_4",
	&"wizard_body_5"
]
const HATS: Array[StringName] = [
	&"wizard_hat_0",
	&"wizard_hat_1",
	&"wizard_hat_2",
	&"wizard_hat_3",
	&"wizard_hat_4",
	&"wizard_hat_5"
]
## Alrededor de dónde se mece el sombrero.
const HAT_PIVOT := Vector2(20.0, 17.0)
const EYE_Y: float = 22.6
const EYE_X: PackedFloat32Array = [15.8, 24.2]
const BLINK_SEC: float = 0.14

## Rango que enseña.
var rank: int = 0
## Color de los ojos en calma (el del rango) y del hechizo que se carga, y cuánto pesa éste (0..1).
var charge_color := Color.WHITE
var charge: float = 0.0
## Sin Reserva: ojos entornados y rojizos (0..1).
var tired: float = 0.0
## Destello en blanco (subida de rango, 0..1).
var flash: float = 0.0

var _t: float = 0.0
var _blink_in: float = 2.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(SIZE, SIZE)
	clip_contents = true
	_rng.randomize()


func _process(delta: float) -> void:
	_t += delta
	_blink_in -= delta
	if _blink_in < -BLINK_SEC:
		# De vez en cuando, dos parpadeos seguidos.
		_blink_in = 0.12 if _rng.randf() < 0.2 else _rng.randf_range(1.8, 5.0)
	queue_redraw()


func _draw() -> void:
	var def: RankDef = WizardRanks.def_of(rank)
	# Fondo: cielo del color del rango, más claro arriba, con motas que suben.
	draw_rect(Rect2(0, 0, SIZE, SIZE), def.color_dark.darkened(0.25))
	var glow: Color = def.color.lerp(charge_color, charge)
	for i: int in 4:
		var inset: float = 4.0 + i * 5.0
		draw_rect(
			Rect2(inset, inset * 0.6, SIZE - inset * 2.0, SIZE - inset),
			Color(glow, 0.10 + 0.10 * charge)
		)
	for i: int in 7:
		var life: float = fmod(_t * (0.16 + 0.03 * float(i % 3)) + float(i) * 0.37, 1.0)
		var mote := Vector2(fmod(float(i) * 17.0 + 4.0, 38.0), roundf(SIZE * (1.0 - life)))
		mote.x = roundf(mote.x + sin(_t * 1.3 + i) * 1.5)
		draw_rect(Rect2(mote, Vector2.ONE), Color(glow.lightened(0.4), sin(life * PI) * 0.9))
	var tint: Color = Color.WHITE.lerp(Color(3.0, 3.0, 3.0), flash)
	var bob: float = 0.5 + 0.5 * sin(_t * 1.7)
	var look: int = clampi(rank, 0, BODIES.size() - 1)
	GameIcons.draw(self, BODIES[look], Vector2(0, bob), SIZE, tint)
	_draw_eyes(def, bob)
	var sway: float = sin(_t * 1.1) * 0.035 + sin(_t * 2.3) * 0.015
	var pivot := HAT_PIVOT + Vector2(0, bob)
	draw_set_transform(pivot, sway)
	GameIcons.draw(self, HATS[look], -HAT_PIVOT, SIZE, tint)
	draw_set_transform(Vector2.ZERO)


## Dos ascuas en la sombra del sombrero.
func _draw_eyes(def: RankDef, bob: float) -> void:
	if _blink_in < 0.0:
		return
	var col: Color = def.color_light.lerp(charge_color.lightened(0.35), charge)
	col = col.lerp(Color("#ff5a6a"), tired * 0.7)
	var open: float = 0.55 if tired > 0.4 else 1.0
	for x: float in EYE_X:
		draw_set_transform(Vector2(x, EYE_Y + bob), 0.0, Vector2(1.0, open))
		draw_circle(Vector2.ZERO, 3.4 + charge, Color(col, 0.18 + 0.22 * charge), true, -1.0, true)
		draw_circle(Vector2.ZERO, 1.7, col, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
