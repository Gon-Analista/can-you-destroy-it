class_name BookCover
extends Control
## Dibujo de la tapa del Libro de Hechizos: cuero violeta con cantoneras de oro y, por fuera, un
## sol de seis elementos con una gema. Lo pega `TomeView` en las tapas 3D.

const COVER := Vector2(252, 318)
const C_LEATHER := Color("#4a2a86")
const C_LEATHER_DARK := Color("#2d1a5c")
const C_GOLD := Color("#e0a93c")
const C_GOLD_DARK := Color("#8f5a1b")
const C_GOLD_LIGHT := Color("#ffe08a")
const C_GEM := Color("#59d6ff")

## Por fuera (con el sol) o por dentro (sólo asoma el borde).
var outside: bool = true


func _ready() -> void:
	size = COVER


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, COVER), C_LEATHER)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in 900:
		var at := Vector2(rng.randi_range(0, 251), rng.randi_range(0, 317))
		draw_rect(Rect2(at, Vector2(rng.randi_range(1, 3), 1)), Color(C_LEATHER_DARK, 0.45))
	var edge := Rect2(Vector2.ZERO, COVER)
	draw_rect(edge.grow(-1.5), C_GOLD_DARK, false, 3.0)
	draw_rect(edge.grow(-1.5), C_GOLD, false, 1.0)
	if outside:
		draw_rect(edge.grow(-14.0), C_GOLD_DARK, false, 3.0)
		draw_rect(edge.grow(-14.0), C_GOLD, false, 1.0)
		_draw_sun(COVER * 0.5)
	for k: int in 4:
		_corner(Vector2(float(k % 2), floorf(float(k) * 0.5)))


## Cantonera: un triángulo de oro con su remache.
func _corner(at: Vector2) -> void:
	var from: Vector2 = at * COVER
	var dir := Vector2(1.0 - 2.0 * at.x, 1.0 - 2.0 * at.y)
	for ring: int in 3:
		var reach: float = 38.0 - 4.0 * float(ring)
		var tri: PackedVector2Array = [
			from, from + Vector2(dir.x * reach, 0.0), from + Vector2(0.0, dir.y * reach)
		]
		var gold: Color = [C_GOLD_DARK, C_GOLD_LIGHT, C_GOLD][ring]
		draw_colored_polygon(tri, gold)
	draw_circle(from + dir * 10.0, 4.0, C_GOLD_DARK)
	draw_circle(from + dir * 10.0 - Vector2(1, 1), 2.0, C_GOLD_LIGHT)


func _draw_sun(c: Vector2) -> void:
	for i: int in 24:
		var d := Vector2.from_angle(TAU * float(i) / 24.0)
		var far: float = 74.0 if i % 2 == 0 else 60.0
		draw_line(c + d * 40.0, c + d * far, C_GOLD, 3.0 if i % 2 == 0 else 1.0)
	draw_arc(c, 82.0, 0.0, TAU, 80, C_GOLD_DARK, 5.0)
	draw_arc(c, 82.0, 0.0, TAU, 80, C_GOLD, 2.0)
	draw_circle(c, 40.0, C_GOLD_DARK)
	draw_circle(c, 37.0, C_GOLD)
	draw_circle(c, 29.0, C_LEATHER_DARK)
	# Un elemento por punta.
	for i: int in 6:
		var at: Vector2 = c + Vector2.from_angle(TAU * float(i) / 6.0 - PI * 0.5) * 82.0
		draw_circle(at, 14.0, C_GOLD_DARK)
		draw_circle(at, 12.0, C_LEATHER_DARK)
		var col := Color(str(Grimoire.PAGES[i + 1][2]))
		_icon(GrimoireIcons.PAGE_ICONS[i + 1], at - Vector2(8, 8), col)
	var gem: PackedVector2Array = [
		c + Vector2(0, -24), c + Vector2(17, 0), c + Vector2(0, 24), c + Vector2(-17, 0)
	]
	draw_colored_polygon(gem, C_GEM)
	draw_colored_polygon([gem[0], gem[1], c], C_GEM.lightened(0.55))
	draw_colored_polygon([gem[2], gem[3], c], C_GEM.darkened(0.35))
	draw_colored_polygon([gem[1], gem[2], c], C_GEM.darkened(0.15))


func _icon(rows: PackedStringArray, at: Vector2, col: Color) -> void:
	for y: int in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] != ".":
				var ink: Color = col.lightened(0.4) if rows[y][x] == "+" else col
				draw_rect(Rect2(at + Vector2(x, y) * 2.0, Vector2(2, 2)), ink)
