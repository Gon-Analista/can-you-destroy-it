class_name WizardPortrait
extends Control
## Retrato del mago (40 x 40) para el HUD, con vida propia: respira y los ojos se encienden del
## color de lo que se está cargando (o en rojo, sin Reserva). El mago pintado y el fondo cambian con
## el rango (`RankDef`). Los dibujos son `wizard_*`, de `tools/icons`.

const SIZE: int = 40
const FACES: Array[StringName] = [
	&"wizard_0", &"wizard_1", &"wizard_2", &"wizard_3", &"wizard_4", &"wizard_5"
]
## Lado del dibujo (los hombros se salen por abajo) y dónde caen sus ojos.
const FACE: float = 45.0
const FACE_AT := Vector2(-2.5, -0.5)
const EYES: Array[Vector2] = [Vector2(22.6, 21.5), Vector2(28.6, 21.5)]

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


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(SIZE, SIZE)
	clip_contents = true


func _process(delta: float) -> void:
	_t += delta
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
	var look: int = clampi(rank, 0, FACES.size() - 1)
	var at: Vector2 = FACE_AT + Vector2(0, bob)
	GameIcons.draw(self, FACES[look], at, FACE, tint)
	_draw_eyes(at)


## Los ojos, encendidos mientras se carga un hechizo o cuando falta Reserva.
func _draw_eyes(at: Vector2) -> void:
	var glow: float = maxf(charge, tired * 0.7)
	if glow < 0.05:
		return
	var col: Color = charge_color.lightened(0.35) if charge > tired * 0.7 else Color("#ff5a6a")
	for eye: Vector2 in EYES:
		draw_circle(at + eye, 3.4 + glow, Color(col, 0.35 * glow), true, -1.0, true)
		draw_circle(at + eye, 1.3, Color(col.lightened(0.3), glow), true, -1.0, true)
