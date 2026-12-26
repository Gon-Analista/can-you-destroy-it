class_name GameIcons
extends RefCounted
## Los iconos del juego: esculturas 3D pequeñas que dibuja `tools/icons/build.py`
## (`art/<id>.png`, 192 px). Se piden por su nombre y por el lado que ocupan en la interfaz
## (640x360); aquí se reducen una sola vez al tamaño justo de la pantalla, así se ven nítidos a
## cualquier resolución sin suavizar las letras.

const DIR: String = "res://ui/icons/art/"
## Un icono de Artes o mejoras sin dibujo propio.
const FALLBACK: StringName = &"star"
## Lado mínimo y máximo (px de pantalla) a los que se reduce.
const MIN_PX: int = 4
const MAX_PX: int = 1024
## Lado de todos los dibujos.
const WORLD_PX: float = 192.0
## Apagado: casi sin color y más oscuro.
const DIM_SATURATION: float = 0.25
const DIM_LIGHT: float = 0.5

static var _images: Dictionary[StringName, Image] = {}
## Por icono, su textura para cada lado en px de pantalla (en negativo, la apagada).
static var _textures: Dictionary[StringName, Dictionary] = {}
static var _world: Dictionary[StringName, Texture2D] = {}
static var _world_dim: Dictionary[StringName, Texture2D] = {}
## Texturas ajenas (los retratos de la horda) reducidas igual.
static var _fitted: Dictionary[Texture2D, Dictionary] = {}


static func has(id: StringName) -> bool:
	return ResourceLoader.exists(DIR + id + ".png")


## El ratón con los botones que se piden encendidos.
static func mouse(left: bool, right: bool) -> StringName:
	if left and right:
		return &"mouse_both"
	if left:
		return &"mouse_left"
	return &"mouse_right" if right else &"mouse_idle"


## El dibujo entero.
static func image(id: StringName) -> Image:
	if not _images.has(id):
		_images[id] = load(DIR + (id if has(id) else FALLBACK) + ".png") as Image
	return _images[id]


## Dibuja el icono en `on`, en un cuadrado de `side` px de la interfaz con la esquina en `at`.
## `dim`: apagado (bloqueado, recargando).
static func draw(
	on: CanvasItem,
	id: StringName,
	at: Vector2,
	side: float,
	tint: Color = Color.WHITE,
	dim: bool = false
) -> void:
	var tex: Texture2D = texture(id, screen_px(on, side), dim)
	on.draw_texture_rect(tex, Rect2(at, Vector2(side, side)), false, tint)


## Dibuja cualquier textura (un retrato) reducida a `side` px de lado mayor, centrada en `center`.
static func draw_fitted(
	on: CanvasItem, source: Texture2D, center: Vector2, side: float, tint: Color = Color.WHITE
) -> void:
	var full: Vector2 = source.get_size()
	var fit: Vector2 = full * (side / maxf(full.x, full.y))
	var px: int = screen_px(on, side)
	var sizes: Dictionary = _fitted.get_or_add(source, {})
	if not sizes.has(px):
		var img: Image = source.get_image()
		if img.is_compressed():
			img.decompress()
		sizes[px] = _reduced(img, fit * (float(px) / side), false)
	var tex: Texture2D = sizes[px]
	on.draw_texture_rect(tex, Rect2(center - fit * 0.5, fit), false, tint)


## Textura cuadrada de `px` de lado.
static func texture(id: StringName, px: int, dim: bool = false) -> Texture2D:
	var sizes: Dictionary = _textures.get_or_add(id, {})
	var key: int = -px if dim else px
	if not sizes.has(key):
		sizes[key] = _reduced(image(id), Vector2(px, px), dim)
	return sizes[key]


## El dibujo entero con sus versiones pequeñas, para un cartel del mundo 3D (`WORLD_PX` de lado).
static func world_texture(id: StringName, dim: bool = false) -> Texture2D:
	var cache: Dictionary[StringName, Texture2D] = _world_dim if dim else _world
	if not cache.has(id):
		var img: Image = image(id).duplicate() as Image
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGBA8)
		if dim:
			img.adjust_bcs(DIM_LIGHT, 1.0, DIM_SATURATION)
		img.generate_mipmaps()
		cache[id] = ImageTexture.create_from_image(img)
	return cache[id]


## Cuántos píxeles de pantalla son `side` px de la interfaz.
static func screen_px(on: CanvasItem, side: float) -> int:
	var k: float = on.get_viewport().get_final_transform().get_scale().x
	return clampi(roundi(side * k), MIN_PX, MAX_PX)


static func _reduced(source: Image, size: Vector2, dim: bool) -> Texture2D:
	var img: Image = source.duplicate() as Image
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	var to := Vector2i(size.round()).maxi(1)
	if to != img.get_size():
		img.resize(to.x, to.y, Image.INTERPOLATE_LANCZOS)
	if dim:
		img.adjust_bcs(DIM_LIGHT, 1.0, DIM_SATURATION)
	# Con filtro propio: la interfaz se dibuja sin suavizar (las letras son píxeles).
	var tex := CanvasTexture.new()
	tex.diffuse_texture = ImageTexture.create_from_image(img)
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return tex
