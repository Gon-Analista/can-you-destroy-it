class_name GameCursor
extends RefCounted
## Cursor propio del juego, en pixel art: una punta de cristal con montura de oro y, sobre lo que
## se puede pulsar, el guante del mago señalando. Es el cursor del sistema con otra imagen (sin
## retraso y se ve aunque el juego cargue), a la misma escala entera que los píxeles del juego.
## Los botones y barras sacan el guante solos; lo que se dibuja a mano, con `_get_cursor_shape`.

## "#" contorno, "+" brillo, "=" cuerpo, "o" sombra, "g" oro, "G" oro claro, "p" manga, "P" ribete.
const COLORS: Dictionary[String, Color] = {
	"#": Color("#14183a"),
	"+": Color("#f2f6ff"),
	"=": Color("#8fdcff"),
	"o": Color("#5a6fe0"),
	"g": Color("#d8a23a"),
	"G": Color("#ffd27a"),
	"p": Color("#654fae"),
	"P": Color("#ff7ad9"),
}
const POINTER: PackedStringArray = [
	"##..........",
	"#+#.........",
	"#++#........",
	"#+=+#.......",
	"#+==+#......",
	"#+===+#.....",
	"#+====o#....",
	"#+=====o#...",
	"#+===oooo#..",
	"#+=oo#####..",
	"#+o#GG#.....",
	"#o##gGG#....",
	"##..#gG#....",
	".....##.....",
]
const HAND: PackedStringArray = [
	"....##.......",
	"...#++#......",
	"...#+=#......",
	"...#+=#......",
	"...#+=###....",
	"...#+=#+=##..",
	".###+=#+=#=#.",
	"#++#+=+=+=+=#",
	"#+=#++++++==#",
	".#=++++++===#",
	"..#=++++===o#",
	"...#======o#.",
	"...#GGGGGgg#.",
	"..#PPPPPPPpp#",
	"..#pppppppp##",
	"...########..",
]
const POINTER_HOT := Vector2i(0, 0)
const HAND_HOT := Vector2i(4, 0)
const VIEW := Vector2(640, 360)
## Los sistemas no admiten cursores mayores de 256 px (y los grandes pesan): 16 px por 8.
const MAX_SCALE: int = 8

static var _scale: int = 0


static func install(tree: SceneTree) -> void:
	if DisplayServer.get_name() == "headless":
		return
	tree.root.size_changed.connect(_fit.bind(tree.root))
	tree.node_added.connect(_on_node_added)
	_fit(tree.root)


## Cuántos píxeles de pantalla mide uno del cursor en una ventana de `window` píxeles.
static func scale_for(window: Vector2) -> int:
	return clampi(roundi(minf(window.x / VIEW.x, window.y / VIEW.y)), 1, MAX_SCALE)


static func image_of(rows: PackedStringArray, px: int) -> Image:
	var img := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y: int in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] != ".":
				img.set_pixel(x, y, COLORS[rows[y][x]])
	img.resize(img.get_width() * px, img.get_height() * px, Image.INTERPOLATE_NEAREST)
	return img


static func _fit(window: Window) -> void:
	var px: int = scale_for(window.size)
	if px == _scale:
		return
	_scale = px
	Input.set_custom_mouse_cursor(image_of(POINTER, px), Input.CURSOR_ARROW, POINTER_HOT * px)
	Input.set_custom_mouse_cursor(image_of(HAND, px), Input.CURSOR_POINTING_HAND, HAND_HOT * px)


static func _on_node_added(node: Node) -> void:
	if node is BaseButton or node is Slider or node is ScrollBar:
		(node as Control).mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
