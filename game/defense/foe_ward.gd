class_name FoeWard
extends Node3D
## El escudo elemental de uno de la horda: una burbuja del color de un elemento que sólo se rompe
## con ese elemento (suelto, o en un combinado que lo lleve). Mientras aguanta, lo demás rebota: ni
## daño ni castigos. No cuenta daño, sino golpes, así que vale lo mismo un elemento recién comprado
## que uno al máximo. Encima lleva el icono del elemento con un tramo de aro por golpe.
##
## Los elementos de cada día (`elements_for`) salen siempre de los que el mago ya tiene: nunca hay
## un escudo que no se pueda romper.

signal raised

## Lo que hace un golpe contra el escudo.
enum Result { NONE, BOUNCED, CRACKED, BROKEN }

const SHELL: Shader = preload("res://defense/foe_ward.gdshader")
const BADGE: Shader = preload("res://defense/ward_badge.gdshader")
## Vale por cualquier elemento (las Artes).
const ANY: StringName = &"any"
const ICON_PX: int = 64
const RAISE_SEC: float = 0.45
const FLASH_SEC: float = 0.45
const SHOUT_SEC: float = 0.35
## Tamaño del icono (m) para un bicho de talla normal y para un jefe.
const BADGE_M: float = 0.95
const BADGE_BOSS_M: float = 3.2
const SP_TINT: StringName = &"tint"
const SP_LEFT: StringName = &"left"
const SP_FLASH: StringName = &"flash"
const SP_RAISE: StringName = &"raise"
const SP_FROM: StringName = &"hit_from"
const SP_BOUNCED: StringName = &"bounced"
const SP_LAYER: StringName = &"layer"
const SP_HITS: StringName = &"hits"
const SP_HITS_LEFT: StringName = &"hits_left"
const SP_SHOUT: StringName = &"shout"

static var _shell_mat: ShaderMaterial
static var _badge_mat: ShaderMaterial
static var _sphere: SphereMesh
static var _quad: QuadMesh

## El elemento que lo rompe.
var element: StringName = &""
## Golpes que aguantaba y los que le quedan.
var full: float = 0.0
var left: float = 0.0

var _shell: MeshInstance3D
var _badge: MeshInstance3D
var _raise: float = 1.0
var _flash: float = 0.0
var _shout: float = 0.0


func _init() -> void:
	if _shell_mat == null:
		_shell_mat = ShaderMaterial.new()
		_shell_mat.shader = SHELL
		_badge_mat = ShaderMaterial.new()
		_badge_mat.shader = BADGE
		_badge_mat.set_shader_parameter(&"icons", _icon_sheet())
		_badge_mat.render_priority = 2
		_sphere = SphereMesh.new()
		_sphere.radius = 1.0
		_sphere.height = 2.0
		_sphere.radial_segments = 28
		_sphere.rings = 14
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	_shell = _part("Shell", _sphere, _shell_mat)
	_badge = _part("Badge", _quad, _badge_mat)
	_badge.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	visible = false


func _part(id: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = id
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


## Los iconos de los elementos, uno por capa, en el orden de `SpellCaster.ELEMENTS`.
static func _icon_sheet() -> Texture2DArray:
	var list: Array[Image] = []
	for el: ElementDef in SpellCaster.ELEMENTS:
		var img: Image = GameIcons.image(GrimoireIcons.ELEMENTS[el.id]).duplicate() as Image
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(ICON_PX, ICON_PX, Image.INTERPOLATE_LANCZOS)
		img.generate_mipmaps()
		list.append(img)
	var sheet := Texture2DArray.new()
	sheet.create_from_images(list)
	return sheet


# --- Reglas ---------------------------------------------------------------------------------


## Los elementos de los escudos del día `day`: siempre los mismos para el mismo día y lo que se
## tenga despertado (`owned`).
static func elements_for(
	cfg: DefenseConfig, day: int, owned: Array[StringName]
) -> Array[StringName]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5227 + day * 6353
	var pool: Array[StringName] = []
	for el: ElementDef in SpellCaster.ELEMENTS:
		pool.insert(rng.randi() % (pool.size() + 1), el.id)
	var out: Array[StringName] = []
	for id: StringName in pool:
		if owned.has(id) and out.size() < cfg.ward_kinds(day):
			out.append(id)
	return out


## Los elementos que el mago ya puede lanzar.
static func owned_elements() -> Array[StringName]:
	var out: Array[StringName] = []
	for el: ElementDef in SpellCaster.ELEMENTS:
		if el.unlock_upgrade == &"" or GameState.progression.get_level(el.unlock_upgrade) > 0:
			out.append(el.id)
	return out


static func element_def(id: StringName) -> ElementDef:
	for el: ElementDef in SpellCaster.ELEMENTS:
		if el.id == id:
			return el
	return SpellCaster.ELEMENTS[0]


## Con qué elemento cuenta `hit` para un escudo de `ward`: un combinado vale por cualquiera de los
## suyos, y las Artes (recetas de un solo elemento) por todos.
static func key_of(hit: SpellHit, ward: StringName) -> StringName:
	if hit.recipe == null or hit.element == ward:
		return hit.element
	if hit.recipe.elements.size() < 2 or hit.recipe.elements.has(ward):
		return ward
	return hit.element


func is_up() -> bool:
	return left > 0.0


## Rodea a `f` con un escudo de `hits` golpes que sólo rompe `id`. Bien ceñido: el de un jefe, algo
## menos holgado, que ya ocupa bastante.
func wrap(f: Foe, id: StringName, hits: int) -> void:
	if not f.is_alive() or id == &"" or hits <= 0:
		return
	var wide: float = f.body_radius() * (1.3 if f.foe.is_boss else 1.45)
	var tall: float = f.rig.height * f.foe.scale * (1.12 if f.foe.is_boss else 1.22)
	put_up(id, hits, Vector2(wide, tall), f.foe.is_boss)
	raised.emit()


## Lo levanta: `hits` golpes de `id`, alrededor de un cuerpo de `size` (medio ancho y alto, m).
func put_up(id: StringName, hits: int, size: Vector2, boss: bool) -> void:
	element = id
	full = float(hits)
	left = full
	_raise = 0.0
	_flash = 0.0
	_shout = 0.0
	visible = true
	_shell.scale = Vector3(size.x, size.y * 0.5, size.x)
	_shell.position = Vector3(0.0, size.y * 0.5, 0.0)
	var badge: float = BADGE_BOSS_M if boss else BADGE_M
	_badge.scale = Vector3.ONE * badge
	_badge.position = Vector3(0.0, size.y + badge * 0.62, 0.0)
	var col: Color = element_def(id).color
	_shell.set_instance_shader_parameter(SP_TINT, col)
	_badge.set_instance_shader_parameter(SP_TINT, col)
	for i: int in SpellCaster.ELEMENTS.size():
		if SpellCaster.ELEMENTS[i].id == id:
			_badge.set_instance_shader_parameter(SP_LAYER, float(i))
	_badge.set_instance_shader_parameter(SP_HITS, full)
	_paint()


## `element` se queda: dice de qué era el último.
func drop() -> void:
	left = 0.0
	visible = false


## Le pegan con `id`, que vale por `hits` golpes, desde `from` (dirección hacia quien pega).
func take(id: StringName, hits: float, from: Vector3) -> Result:
	if not is_up():
		return Result.NONE
	_flash = 1.0
	if from.length_squared() > 0.0001:
		var local: Vector3 = global_basis.inverse() * from
		_shell.set_instance_shader_parameter(SP_FROM, local.normalized())
	var good: bool = id == element or id == ANY
	_shell.set_instance_shader_parameter(SP_BOUNCED, 0.0 if good else 1.0)
	if not good:
		_shout = 1.0
		_paint()
		return Result.BOUNCED
	left -= hits
	if left <= 0.001:
		drop()
		return Result.BROKEN
	_paint()
	return Result.CRACKED


func tick(delta: float) -> void:
	if not visible or (_raise >= 1.0 and _flash <= 0.0 and _shout <= 0.0):
		return
	_raise = minf(1.0, _raise + delta / RAISE_SEC)
	_flash = maxf(0.0, _flash - delta / FLASH_SEC)
	_shout = maxf(0.0, _shout - delta / SHOUT_SEC)
	_paint()


func _paint() -> void:
	_shell.set_instance_shader_parameter(SP_LEFT, left / maxf(full, 0.001))
	_shell.set_instance_shader_parameter(SP_FLASH, _flash)
	_shell.set_instance_shader_parameter(SP_RAISE, _raise)
	_badge.set_instance_shader_parameter(SP_HITS_LEFT, left)
	_badge.set_instance_shader_parameter(SP_SHOUT, _shout)
