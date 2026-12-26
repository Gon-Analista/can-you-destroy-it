class_name TitleLogoPieces
extends RefCounted
## Piezas de `title_logo.png`: la escribe `tools/title_art.py`, no tocar a mano.

const SHEET: Texture2D = preload("res://title/title_logo.png")
const SIZE := Vector2i(320, 94)
## Recorte en la hoja y sitio en el logotipo.
const BACK: Array[Array] = [
	[Rect2i(0, 0, 283, 79), Vector2i(0, 15)],
]
## Recorte en la hoja y sitio en el logotipo.
const SMALL: Array[Array] = [
	[Rect2i(284, 0, 15, 23), Vector2i(11, 14)],
	[Rect2i(0, 80, 21, 23), Vector2i(26, 15)],
	[Rect2i(22, 80, 19, 23), Vector2i(46, 14)],
	[Rect2i(42, 80, 19, 23), Vector2i(73, 15)],
	[Rect2i(62, 80, 22, 23), Vector2i(89, 14)],
	[Rect2i(85, 80, 18, 23), Vector2i(111, 15)],
]
## Recorte en la hoja y sitio en el logotipo.
const BIG: Array[Array] = [
	[Rect2i(104, 80, 31, 40), Vector2i(9, 38)],
	[Rect2i(136, 80, 28, 40), Vector2i(41, 40)],
	[Rect2i(165, 80, 19, 42), Vector2i(70, 36)],
	[Rect2i(185, 80, 32, 41), Vector2i(89, 39)],
	[Rect2i(218, 80, 31, 40), Vector2i(121, 38)],
	[Rect2i(250, 80, 40, 42), Vector2i(152, 39)],
	[Rect2i(0, 123, 34, 40), Vector2i(192, 38)],
	[Rect2i(35, 123, 14, 40), Vector2i(240, 39)],
	[Rect2i(50, 123, 32, 41), Vector2i(255, 38)],
]
## Recorte en la hoja y sitio en el logotipo.
const QUESTION: Array[Array] = [
	[Rect2i(83, 123, 42, 68), Vector2i(278, 0)],
]
## Recorte en la hoja y sitio en el logotipo.
const BANG: Array[Array] = [
	[Rect2i(126, 123, 20, 67), Vector2i(278, 0)],
]
