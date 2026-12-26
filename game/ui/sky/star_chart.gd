class_name StarChart
extends RefCounted
## El mapa del cielo del Grimorio, sin nodos: qué constelaciones hay, qué estrellas tiene cada una,
## dónde están y de cuál cuelga cada una. Lo dibujan `SkyDome` (cielo) y `Grimoire` (textos).
##
## Cada constelación es un árbol: nace en una raíz (el despertar del elemento, o una estrella que
## ya brilla) y se abre hacia arriba. La Potencia de cada elemento es el tronco, con una estrella
## por nivel, siguiendo la figura; las demás mejoras son medallones en las ramas, con sus niveles
## en un anillo. Las posiciones van en el lienzo de la figura (440x300, x derecha, y abajo; ver
## `tools/sky_art.py`): las de los medallones en `UpgradeNode.star_pos`, las del tronco en `TRUNKS`.

## Estado de una estrella.
enum State {
	## Le falta algo antes (una mejora, el Pilón, una combinación...).
	ASLEEP,
	## Ya se puede llegar a ella, pero falta maná (o que el cristal esté más roto).
	OPEN,
	## Se puede inscribir ahora mismo.
	READY,
	## Tiene todos sus niveles.
	LIT,
}

## Lienzo de cada constelación (px de la interfaz a la distancia normal).
const CANVAS := Vector2(440, 300)
## Última página: los nodos finales, pagados con Lágrimas del Núcleo (GDD 6.1). Duerme hasta
## llegar al Corazón Cristalino.
const CORE_PAGE: StringName = &"core"
## [id (el `element` de sus mejoras; "" = Mago), rama, color, archivo de la figura, figura, lema].
## El orden es el del anillo del cielo (y el de los colores de la nebulosa en `tools/sky_art.py`).
# i18n
const PAGES: Array[Array] = [
	[&"", "MAGO", "#ffd27a", &"mage", "EL MAGO", "Reserva, resonancia y vuelo"],
	[&"spark", "CHISPA", "#ff9a3a", &"phoenix", "EL FÉNIX", "Chispa y Bola de Fuego"],
	[&"frost", "ESCARCHA", "#a5dae5", &"stag", "EL CIERVO", "Escarcha y Choque Térmico"],
	[&"bolt", "RAYO", "#ffe66b", &"serpent", "LA SERPIENTE", "El rayo que salta"],
	[&"wind", "VIENTO", "#9ff0d0", &"ship", "EL NAVÍO", "El aire que empuja y corta"],
	[&"earth", "TIERRA", "#e0b070", &"turtle", "LA TORTUGA", "El peso de la montaña"],
	[&"arcane", "ARCANO", "#c79bff", &"eye", "EL OJO", "Magia pura y sus ecos"],
	[CORE_PAGE, "NÚCLEO", "#ff7ad9", &"heart", "EL CORAZÓN", "Se paga con Lágrimas del Núcleo"],
	[&"owl", "BÚHO", "#9fc8ff", &"owl", "EL BÚHO", "Recoger, dar de comer y familiares"],
]
## Raíz de las constelaciones que no nacen de un despertar.
const ROOTS: Dictionary[StringName, Vector2] = {
	&"": Vector2(220, 284),
	&"spark": Vector2(220, 288),
	&"core": Vector2(220, 280),
	&"owl": Vector2(220, 286),
}
## Raíz de los elementos que hay que despertar: la propia mejora.
const AWAKENINGS: Dictionary[StringName, StringName] = {
	&"frost": &"awaken_frost",
	&"bolt": &"awaken_bolt",
	&"wind": &"awaken_wind",
	&"earth": &"awaken_earth",
	&"arcane": &"awaken_arcane",
}
## Tronco de cada elemento (su Potencia): camino que recorre la figura. Las estrellas se reparten
## a distancias iguales.
const TRUNKS: Dictionary[StringName, PackedVector2Array] = {
	&"spark_power":
	[
		Vector2(219, 264),
		Vector2(219, 234),
		Vector2(220, 202),
		Vector2(219, 168),
		Vector2(214, 134),
		Vector2(212, 104),
		Vector2(217, 74),
		Vector2(222, 48),
		Vector2(204, 22),
	],
	&"frost_power":
	[
		Vector2(192, 258),
		Vector2(182, 226),
		Vector2(202, 196),
		Vector2(220, 170),
		Vector2(214, 142),
		Vector2(221, 121),
		Vector2(236, 100),
		Vector2(262, 81),
		Vector2(287, 62),
		Vector2(302, 44),
		Vector2(311, 25),
	],
	&"bolt_power":
	[
		Vector2(72, 269),
		Vector2(102, 277),
		Vector2(153, 275),
		Vector2(207, 262),
		Vector2(260, 251),
		Vector2(307, 247),
		Vector2(345, 228),
		Vector2(349, 198),
		Vector2(313, 183),
		Vector2(260, 185),
		Vector2(205, 187),
		Vector2(152, 181),
		Vector2(115, 159),
		Vector2(123, 129),
		Vector2(165, 116),
		Vector2(216, 118),
		Vector2(260, 110),
		Vector2(281, 89),
		Vector2(287, 66),
		Vector2(306, 50),
	],
	&"wind_power":
	[
		Vector2(112, 216),
		Vector2(156, 224),
		Vector2(204, 224),
		Vector2(230, 208),
		Vector2(224, 168),
		Vector2(216, 124),
		Vector2(216, 78),
		Vector2(218, 38),
		Vector2(242, 20),
		Vector2(274, 22),
	],
	&"earth_power":
	[
		Vector2(86, 222),
		Vector2(140, 221),
		Vector2(200, 223),
		Vector2(260, 220),
		Vector2(296, 200),
		Vector2(244, 199),
		Vector2(190, 199),
		Vector2(144, 190),
		Vector2(156, 160),
		Vector2(200, 150),
		Vector2(232, 126),
		Vector2(218, 96),
		Vector2(204, 68),
		Vector2(206, 34),
	],
	&"arcane_power":
	[
		Vector2(172, 258),
		Vector2(106, 228),
		Vector2(68, 152),
		Vector2(103, 108),
		Vector2(145, 80),
		Vector2(220, 64),
		Vector2(295, 80),
		Vector2(337, 108),
		Vector2(368, 152),
		Vector2(295, 208),
		Vector2(220, 222),
		Vector2(164, 184),
		Vector2(170, 116),
		Vector2(220, 88),
		Vector2(268, 116),
		Vector2(264, 168),
		Vector2(220, 146),
	],
}
## De qué mejora cuelga la rama cuando no lo dicen sus requisitos (sólo para el dibujo: abrirse,
## se abre con `UpgradeNode.prerequisites`).
const PARENTS: Dictionary[StringName, StringName] = {
	&"fireball_size": &"fireball_power",
	&"thermal_size": &"thermal_power",
	&"heart_fracture": &"",
	&"core_eye": &"",
	&"grand_convergence": &"heart_fracture",
}


## Una estrella del cielo.
class Star:
	extends RefCounted
	## La mejora que da (null: la raíz, que siempre brilla).
	var node: UpgradeNode
	## Su índice en `GameState.UPGRADES` (-1: la raíz).
	var index: int = -1
	## En el tronco, qué nivel comprado da esta estrella (0 = el primero); -1: medallón con todos.
	var level: int = -1
	var pos := Vector2.ZERO
	## Estrella de la que cuelga, en la lista de su constelación (-1: ninguna).
	var parent: int = -1

	func is_trunk() -> bool:
		return level >= 0


## Página de una mejora (0 si no la encuentra).
static func page_of(node: UpgradeNode) -> int:
	for i: int in PAGES.size():
		if PAGES[i][0] == node.element:
			return i
	return 0


static func color_of(page: int) -> Color:
	return Color(str(PAGES[page][2]))


## Las estrellas de una página, con las de cada padre antes que las de sus hijos.
static func build(page: int, upgrades: Array[UpgradeNode]) -> Array[Star]:
	var el: StringName = PAGES[page][0]
	var out: Array[Star] = []
	var root := Star.new()
	if ROOTS.has(el):
		root.pos = ROOTS[el]
	out.append(root)
	var pending: Array[int] = []
	for i: int in upgrades.size():
		var n: UpgradeNode = upgrades[i]
		if n.element != el:
			continue
		if AWAKENINGS.get(el, &"") == n.id:
			root.node = n
			root.index = i
			root.pos = n.star_pos
		else:
			pending.append(i)
	# Se cuelgan por rondas: cada mejora, cuando ya está puesta la que la sostiene.
	var at: Dictionary[StringName, int] = {}
	while not pending.is_empty():
		var rest: Array[int] = []
		for i: int in pending:
			var up: StringName = _parent_id(upgrades[i], upgrades, el)
			if up != &"" and not at.has(up):
				rest.append(i)
				continue
			at[upgrades[i].id] = out.size()
			_hang(out, upgrades[i], i, at[up] if at.has(up) else 0)
		if rest.size() == pending.size():
			# Un ciclo en los datos: a la raíz, antes que perder una mejora.
			for i: int in rest:
				_hang(out, upgrades[i], i, 0)
			break
		pending = rest
	return out


static func _hang(out: Array[Star], node: UpgradeNode, index: int, parent: int) -> void:
	if not TRUNKS.has(node.id):
		var s := Star.new()
		s.node = node
		s.index = index
		s.pos = node.star_pos
		s.parent = parent
		out.append(s)
		return
	var spots: PackedVector2Array = spread(TRUNKS[node.id], node.get_max_level())
	for k: int in spots.size():
		var s := Star.new()
		s.node = node
		s.index = index
		s.level = k
		s.pos = spots[k]
		s.parent = parent if k == 0 else out.size() - 1
		out.append(s)


## La mejora de esta misma constelación de la que cuelga `node` ("" = la raíz).
static func _parent_id(
	node: UpgradeNode, upgrades: Array[UpgradeNode], el: StringName
) -> StringName:
	if PARENTS.has(node.id):
		return PARENTS[node.id]
	for req: StringName in node.prerequisites:
		if req == AWAKENINGS.get(el, &""):
			continue
		for n: UpgradeNode in upgrades:
			if n.id == req and n.element == el:
				return req
	return &""


## `count` puntos a distancias iguales por la curva suave que pasa por `path`.
static func spread(path: PackedVector2Array, count: int) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i: int in path.size() - 1:
		var before: Vector2 = path[maxi(i - 1, 0)]
		var after: Vector2 = path[mini(i + 2, path.size() - 1)]
		for k: int in 12:
			line.append(path[i].cubic_interpolate(path[i + 1], before, after, float(k) / 12.0))
	line.append(path[path.size() - 1])
	var total: float = 0.0
	for i: int in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	var out := PackedVector2Array()
	var walked: float = 0.0
	var seg: int = 0
	for k: int in count:
		var want: float = total * float(k) / float(maxi(count - 1, 1))
		while seg < line.size() - 2 and walked + line[seg].distance_to(line[seg + 1]) < want:
			walked += line[seg].distance_to(line[seg + 1])
			seg += 1
		var step: float = line[seg].distance_to(line[seg + 1])
		out.append(line[seg].lerp(line[seg + 1], clampf((want - walked) / maxf(step, 1e-4), 0, 1)))
	return out


static func state_of(star: Star, prog: Progression) -> State:
	if star.node == null:
		return State.LIT
	var level: int = prog.get_level(star.node.id)
	if star.is_trunk() and level != star.level:
		return State.LIT if level > star.level else State.ASLEEP
	match prog.purchase_block(star.node):
		&"max":
			return State.LIT
		&"":
			return State.READY
		&"locked", &"hidden":
			return State.ASLEEP
	return State.OPEN


## [niveles comprados, niveles que hay] de una constelación.
static func tally(stars: Array[Star], prog: Progression) -> Vector2i:
	var out := Vector2i.ZERO
	for s: Star in stars:
		if s.node == null or not prog.is_revealed(s.node):
			continue
		var level: int = prog.get_level(s.node.id)
		if s.is_trunk():
			out += Vector2i(int(level > s.level), 1)
		else:
			out += Vector2i(level, s.node.get_max_level())
	return out


## La página del Núcleo duerme hasta llegar al Corazón Cristalino (o tener alguna Lágrima).
static func is_sealed(page: int, prog: Progression) -> bool:
	return (
		PAGES[page][0] == CORE_PAGE
		and prog.deepest_layer < TearDrops.HEART_LAYER
		and prog.tears_total == 0
	)
