class_name BookEntry
extends RefCounted
## Lo que el Libro de Hechizos sabe de un hechizo: un elemento, un Arte, una combinación o una
## reacción. Reúne en un solo sitio los datos de los `.tres`; el dibujo es de `BookPage`.

enum Kind { ELEMENT, ART, COMBO, REACTION }
## FOUND: se sabe todo. UNKNOWN: se sabe el nombre y hay una pista. LOCKED: falta aprender algo.
enum State { FOUND, UNKNOWN, LOCKED }

## Página del Grimorio (y su icono) de cada elemento.
const ELEMENT_PAGE: Dictionary[StringName, int] = {
	&"spark": 1, &"frost": 2, &"bolt": 3, &"wind": 4, &"earth": 5, &"arcane": 6
}
## Cómo se lanza, según SpellRecipe.Delivery.
# i18n
const HOW: PackedStringArray = [
	"Junta las manos, carga y suelta: sale hacia delante.",
	"Carga mirando el blanco: se abren círculos en el cielo y cae desde arriba.",
	"Carga mirando el blanco: llueve del cielo sobre toda la zona.",
	"Carga y suelta: atraviesa el cristal y perfora un túnel hondo.",
	"Carga y suelta: un haz continuo que sigue tu mirilla.",
	"Carga y suelta: una onda corre por el suelo hasta el cristal.",
	"Carga y suelta: imanta el cristal, le arranca losas y se las estampa de vuelta.",
	"Carga y suelta: se abre un pozo delante de ti que se traga los fragmentos del valle.",
	"Carga mirando el cristal: lo hace vibrar entero y tus golpes resuenan unos segundos.",
	"Carga y suelta: una nube de tormenta se queda sobre el blanco y descarga sola.",
	"Carga y suelta: una estrella vuela al blanco, se contrae y estalla.",
	"Carga y suelta: los remolinos corren hasta el cristal y lo muelen donde mires.",
]
## Las triples piden la gema del báculo.
# i18n
const HOW_TRIPLE: String = "Pon el tercer elemento en la gema del báculo (R) y junta las manos."
## Los Ecos repiten otra combinación.
# i18n
const HOW_ECHO: String = "Carga y suelta: sale el hechizo y sus ecos fantasma lo repiten."
# i18n
const HOW_REACTION: String = "Reacción: no se lanza. Pasa en el cristal cuando un elemento toca la huella de otro."
# i18n
const HOW_ELEMENT: String = "Un clic lo lanza con esa mano. Q y E cambian el elemento de cada una."
# i18n
const SPARK_TEXT: String = "Tu primera magia: una chispa de fuego en la palma. Sola es poca cosa; con otra al lado, ya veremos."
# i18n
const DOOM_HOW: String = "Mantén su tecla. O mejor, no."
# i18n
const DOOM_TEXT: String = "Esta página no estaba aquí. Alguien la ha escrito con prisa, y se acaba a mitad de la frase: «si lees esto, no lo»"
# i18n
const LOCKED_ELEMENT: String = "Aún duerme. Despiértalo en el cielo de mejoras (TAB)."
# i18n
const LOCKED_ART: String = "Aún no la sabes. Se aprende en el cielo de mejoras (TAB)."
# i18n
const LOCKED_COMBO: String = "Pide un elemento que aún duerme. Despiértalo en el cielo de mejoras (TAB)."
# i18n
const LOCKED_TRIPLE: String = "Pide el báculo: búscalo en la constelación del Báculo del Grimorio."

var kind: Kind = Kind.COMBO
var id: StringName
var title: String
var elements: Array[StringName] = []
var color := Color.WHITE
## Acción de su tecla (sólo las Artes).
var action: StringName
var recipe: SpellRecipe
## Mejora que lo enseña (vacío: se sabe desde el principio).
var unlock: StringName
var _how: String
var _text: String


## Todos los hechizos, en el orden de las páginas del libro.
static func all() -> Array[BookEntry]:
	var out: Array[BookEntry] = []
	for el: ElementDef in _in_order():
		out.append(_of_element(el))
	for d: ArtDef in SpellArts.DEFS:
		out.append(_of_art(d))
	for reactions: bool in [false, true]:
		for r: SpellRecipe in SpellCaster.RECIPES:
			if r.is_reaction == reactions:
				out.append(_of_recipe(r))
	for r: SpellRecipe in StaffCombos.triples():
		out.append(_of_recipe(r))
	# La última página está en blanco hasta que se coge el pergamino.
	if Doom.is_known():
		out.append(_doom())
	return out


func is_doom() -> bool:
	return id == Doom.LEARNED


static func element(element_id: StringName) -> ElementDef:
	for el: ElementDef in SpellCaster.ELEMENTS:
		if el.id == element_id:
			return el
	return null


func state() -> State:
	var prog: Progression = GameState.progression
	if recipe:
		if prog.discovered_recipes.has(id):
			return State.FOUND
		if recipe.is_triple() and not StaffCombos.owned():
			return State.LOCKED
		for e: StringName in elements:
			var el: ElementDef = element(e)
			if el and el.unlock_upgrade != &"" and prog.get_level(el.unlock_upgrade) == 0:
				return State.LOCKED
		return State.UNKNOWN
	return State.FOUND if unlock == &"" or prog.get_level(unlock) > 0 else State.LOCKED


## Cómo se lanza (vacío: aún no se sabe).
func how() -> String:
	if state() != State.FOUND:
		return tr_key(HOW_REACTION) if kind == Kind.REACTION else ""
	if recipe and recipe.is_triple():
		return tr_key(HOW_TRIPLE) + " " + tr_key(_how)
	return tr_key(_how)


## Qué hace, la pista o lo que falta.
func text() -> String:
	match state():
		State.FOUND:
			return tr_key(_text)
		State.UNKNOWN:
			return TranslationServer.translate("PISTA: %s") % tr_key(recipe.riddle)
	match kind:
		Kind.ELEMENT:
			return tr_key(LOCKED_ELEMENT)
		Kind.ART:
			return tr_key(LOCKED_ART)
	return tr_key(LOCKED_TRIPLE if recipe.is_triple() else LOCKED_COMBO)


static func tr_key(key: String) -> String:
	return TranslationServer.translate(key)


## Los elementos en el orden del Grimorio.
static func _in_order() -> Array[ElementDef]:
	var list: Array[ElementDef] = SpellCaster.ELEMENTS.duplicate()
	list.sort_custom(
		func(a: ElementDef, b: ElementDef) -> bool: return ELEMENT_PAGE[a.id] < ELEMENT_PAGE[b.id]
	)
	return list


static func _of_element(el: ElementDef) -> BookEntry:
	var e := BookEntry.new()
	e.kind = Kind.ELEMENT
	e.id = el.id
	e.title = el.display_name
	e.elements = [el.id]
	e.color = el.color
	e._how = HOW_ELEMENT
	e.unlock = el.unlock_upgrade
	e._text = SPARK_TEXT if el.unlock_upgrade == &"" else _upgrade_text(el.unlock_upgrade)
	return e


static func _of_art(d: ArtDef) -> BookEntry:
	var e := BookEntry.new()
	e.kind = Kind.ART
	e.id = d.id
	e.title = d.display_name
	e.elements = [d.element]
	e.color = d.color
	e.action = d.action
	e.unlock = d.unlock_upgrade
	e._text = _upgrade_text(d.unlock_upgrade)
	return e


static func _doom() -> BookEntry:
	var e := BookEntry.new()
	e.kind = Kind.ART
	e.id = Doom.LEARNED
	e.title = "DOOM"
	e.elements = [&"spark"]
	e.action = Doom.ACTION
	e._how = DOOM_HOW
	e._text = DOOM_TEXT
	return e


static func _of_recipe(r: SpellRecipe) -> BookEntry:
	var e := BookEntry.new()
	e.kind = Kind.REACTION if r.is_reaction else Kind.COMBO
	e.id = r.id
	e.title = r.display_name
	e.elements = r.elements
	e.recipe = r
	var first: ElementDef = element(r.elements[0]) if not r.elements.is_empty() else null
	e.color = first.color if r.is_reaction and first else r.circle_color
	e._text = r.description
	if r.is_reaction:
		e._how = HOW_REACTION
	else:
		e._how = HOW_ECHO if r.echo_of != &"" else HOW[r.delivery]
	return e


static func _upgrade_text(upgrade: StringName) -> String:
	for u: UpgradeNode in GameState.UPGRADES:
		if u.id == upgrade:
			return u.description
	return ""
