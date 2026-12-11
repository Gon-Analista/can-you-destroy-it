class_name LegacyPerk
extends Resource
## Mejora permanente del Renacer. Se paga con Ecos del Cristal (`Legacy.echoes`) entre partida y
## partida y se queda para siempre. Cada nivel da un valor a una estadística (`stat`); todo número
## de diseño vive en el `.tres` (`data/legacy/`).
##
## Hay dos clases (`group`): los **Dones**, que cambian cómo se juega (un punto débil que perseguir,
## una racha que hay que cuidar, estrellas que caen, maná que crece si lo guardas, un buhito que
## trabaja contigo), y la **Herencia**, lo que te llevas puesto al empezar.
##
## Estadísticas que entiende el juego (ver `Legacy` y `CrystalGifts`):
## - `legacy_eye`: Ojo del Cristal, multiplicador del daño al dar en el punto débil (0 = sin ojo).
## - `legacy_fury`: Racha ardiente, daño extra (fracción) con la racha llena.
## - `legacy_star`: Estrella fugaz, segundos entre estrellas (0 = ninguna).
## - `legacy_interest`: Hucha encantada, fracción del maná guardado que se suma cada minuto.
## - `legacy_mana`: maná con el que empieza la partida.
## - `legacy_memory`: 1 = el Libro de Combinaciones recuerda lo descubierto.
## - `legacy_grant`: niveles regalados de la mejora del Grimorio `grants` al empezar.

enum Group { GIFT, HERITAGE }

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var stat: StringName
## Mejora del Grimorio que regala (sólo con `stat = legacy_grant`).
@export var grants: StringName = &""
## Coste en Ecos de cada nivel (el índice 0 es el primer nivel).
@export var costs: PackedInt32Array = PackedInt32Array()
## Valor de la estadística en cada nivel: [sin comprar, nivel 1, nivel 2...].
@export var values: PackedFloat32Array = PackedFloat32Array()
## Cómo se muestra el valor ("%d maná", "x%.2f"...).
@export var value_format: String = "%s"
## Nombre de cada nivel (opcional, p. ej. "Olvida" / "Recuerda"); si no, el valor con el formato.
@export var level_names: PackedStringArray = PackedStringArray()
## Color de su gema en el Altar.
@export var color: Color = Color("#c79bff")
@export var group: Group = Group.HERITAGE
## Icono 8x8 en el Altar ('#' color, '+' brillo, '.' vacío; ver RuneGlyphs).
@export var glyph: PackedStringArray = PackedStringArray()


func get_max_level() -> int:
	return costs.size()


func cost_for_level(level: int) -> int:
	if costs.is_empty():
		return 0
	return costs[clampi(level, 0, costs.size() - 1)]


func value_at(level: int) -> float:
	if values.is_empty():
		return 0.0
	return values[clampi(level, 0, values.size() - 1)]


func describe_level(level: int) -> String:
	if level < level_names.size() and level_names[level] != "":
		return tr(level_names[level])
	var v: float = value_at(level)
	var fmt: String = tr(value_format)
	if fmt.contains("%d"):
		return fmt % roundi(v)
	return fmt % v
