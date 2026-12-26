class_name Lessons
extends RefCounted
## Lecciones sueltas del tutorial: lo que no hace falta saber al salir de la casucha se enseña una
## sola vez, la primera vez que pasa (rebotar en una capa dura, un elemento nuevo, un Arte). Alt es
## un paso del tutorial, y una lección para quien lo terminó antes de que existiera.
## Reglas puras; el panel lo pinta `Tutorial`. Lo dado se guarda en `Progression.learned`.

const HARD_LAYER: StringName = &"lesson_hard_layer"
const ELEMENT: StringName = &"lesson_element"
const MIX: StringName = &"lesson_mix"
## Soltar el ratón con Alt. La apunta `FreeMouse` la primera vez que se hace.
const FREE_MOUSE: StringName = &"lesson_free_mouse"
## Que los hechizos también se dicen. Llega cuando la voz está lista (`VoiceSpells`).
const VOICE: StringName = &"lesson_voice"
## Una por Arte, con el id de su mejora detrás ("lesson_art_solar_forge").
const ART_PREFIX: String = "lesson_"
const ART_UPGRADES: Array[StringName] = [
	&"art_solar_forge",
	&"art_frost_dragon",
	&"art_constellation",
	&"art_dimensional_cut",
	&"art_stone_titan",
	&"art_hurricane_eye",
]
## Segundos a la vista como mucho: si no se hace lo que dice, se retira y no vuelve.
const MAX_SEC: float = 25.0
## La de la capa dura sólo se lee.
const READ_SEC: float = 10.0


static func art_key(upgrade: StringName) -> StringName:
	return StringName(ART_PREFIX + String(upgrade))


static func is_done(prog: Progression, key: StringName) -> bool:
	return prog.times(key) > 0


static func seconds(key: StringName) -> float:
	return READ_SEC if key == HARD_LAYER else MAX_SEC


## Lecciones que trae la mejora recién comprada. `elements` = elementos que ya se conocen.
static func for_upgrade(prog: Progression, id: StringName, elements: int) -> Array[StringName]:
	var out: Array[StringName] = []
	if ART_UPGRADES.has(id):
		out.append(art_key(id))
	elif String(id).begins_with("awaken_") and elements == 2:
		out.append(ELEMENT)
		out.append(MIX)
	return out.filter(func(k: StringName) -> bool: return not is_done(prog, k))


## Todo sabido: al renacer, en el modo demo y al comprarlo todo desde la depuración.
static func mark_all(prog: Progression) -> void:
	for key: StringName in [HARD_LAYER, ELEMENT, MIX, FREE_MOUSE, VOICE]:
		prog.learned[key] = 1
	for id: StringName in ART_UPGRADES:
		prog.learned[art_key(id)] = 1
