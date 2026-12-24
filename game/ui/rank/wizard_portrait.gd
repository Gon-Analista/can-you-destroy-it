class_name WizardPortrait
extends Control
## Retrato del mago (40 x 40) para el HUD, con vida propia: respira, la punta del sombrero se
## mece, parpadea y los ojos toman el color de lo que se está cargando. La túnica, la gema y el
## fondo cambian con el rango (`RankDef`). El dibujo son claves de material y tono
## (`tools/make_wizard_portrait.py`); aquí se pinta una vez por rango y se guarda.

enum Mat { OUTLINE = 1, CLOTH, LINING, GOLD, GEM, FACE, HAIR }

const KEYS: Texture2D = preload("res://ui/rank/wizard_portrait.png")
const SIZE: int = 40
## Separación entre claves en cada canal del PNG.
const KEY_STEP: int = 40
const C_OUTLINE := Color("#14183a")
const C_CLOTH := Color("#43318f")
const C_FACE_DARK := Color("#120f2e")
const C_FACE_LIT := Color("#33203f")
## Filas del sombrero que se mecen y hasta cuántos píxeles.
const TIP_ROWS: int = 9
const EYE_Y: int = 24
const EYE_X: PackedInt32Array = [15, 22]
const BLINK_SEC: float = 0.14

static var _cache: Dictionary[int, ImageTexture] = {}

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


## Textura del retrato con los colores del rango `r` (se crea la primera vez).
static func texture(r: int) -> ImageTexture:
	if _cache.has(r):
		return _cache[r]
	var def: RankDef = WizardRanks.def_of(r)
	var cloth: Color = C_CLOTH.lerp(def.color_dark, 0.55)
	var bases: Dictionary[int, Color] = {
		Mat.CLOTH: cloth,
		Mat.LINING: def.color.lerp(def.color_dark, 0.7),
		Mat.GOLD: def.rim.darkened(0.12),
		Mat.GEM: def.hand_gem.darkened(0.05),
		Mat.HAIR: Color("#aab2d8"),
	}
	var src: Image = KEYS.get_image()
	if src.is_compressed():
		src.decompress()
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y: int in SIZE:
		for x: int in SIZE:
			var k: Color = src.get_pixel(x, y)
			if k.a < 0.5:
				continue
			@warning_ignore("integer_division")
			var mat: int = k.r8 / KEY_STEP + 1
			@warning_ignore("integer_division")
			var tone: int = k.g8 / KEY_STEP
			var col: Color = C_OUTLINE
			if mat == Mat.FACE:
				col = C_FACE_DARK.lerp(C_FACE_LIT, float(tone))
			elif bases.has(mat):
				col = _shade(bases[mat], tone)
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_cache[r] = tex
	return tex


## Cinco tonos de un color: la sombra tira a azul y la luz a claro cálido.
static func _shade(base: Color, tone: int) -> Color:
	match tone:
		0:
			return base.darkened(0.55).lerp(C_OUTLINE, 0.25)
		1:
			return base.darkened(0.3).lerp(C_OUTLINE, 0.1)
		3:
			return base.lightened(0.24)
		4:
			return base.lightened(0.5)
	return base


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
	var bob: float = roundf(0.5 + 0.5 * sin(_t * 1.7))
	var tex: ImageTexture = texture(rank)
	draw_texture_rect_region(
		tex,
		Rect2(0, TIP_ROWS + bob, SIZE, SIZE - TIP_ROWS),
		Rect2(0, TIP_ROWS, SIZE, SIZE - TIP_ROWS),
		tint
	)
	# La punta del sombrero, fila a fila: cuanto más arriba, más se mece.
	var sway: float = sin(_t * 1.1) * 1.2 + sin(_t * 2.3) * 0.5
	for y: int in TIP_ROWS:
		var dx: float = roundf(sway * (1.0 - float(y) / TIP_ROWS))
		draw_texture_rect_region(tex, Rect2(dx, y + bob, SIZE, 1), Rect2(0, y, SIZE, 1), tint)
	_draw_eyes(def, bob)


func _draw_eyes(def: RankDef, bob: float) -> void:
	if _blink_in < 0.0:
		return
	var col: Color = def.color_light.lerp(charge_color.lightened(0.35), charge)
	col = col.lerp(Color("#ff5a6a"), tired * 0.7)
	var h: float = 1.0 if tired > 0.4 else 2.0
	for x: int in EYE_X:
		var r := Rect2(x, EYE_Y + bob + (2.0 - h), 3, h)
		draw_rect(r.grow(1.0), Color(col, 0.10 + 0.25 * charge))
		draw_rect(r, col)
