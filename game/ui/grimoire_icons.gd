class_name GrimoireIcons
extends RefCounted
## Qué icono (`GameIcons`) lleva cada estrella del Grimorio y cada una de sus constelaciones.

## Uno por constelación, en el orden de `StarChart.PAGES`.
const PAGE_ICONS: Array[StringName] = [
	&"page_mage",
	&"element_spark",
	&"element_frost",
	&"element_bolt",
	&"element_wind",
	&"element_earth",
	&"element_arcane",
	&"page_core",
	&"page_owl",
	&"staff",
]
## Las mejoras de despertar llevan el símbolo del elemento que despiertan.
const AWAKEN: Dictionary[StringName, StringName] = {
	&"awaken_frost": &"element_frost",
	&"awaken_bolt": &"element_bolt",
	&"awaken_wind": &"element_wind",
	&"awaken_earth": &"element_earth",
	&"awaken_arcane": &"element_arcane",
}
const ELEMENTS: Dictionary[StringName, StringName] = {
	&"spark": &"element_spark",
	&"frost": &"element_frost",
	&"bolt": &"element_bolt",
	&"wind": &"element_wind",
	&"earth": &"element_earth",
	&"arcane": &"element_arcane",
}


## El icono de una mejora, por su id.
static func of(upgrade: StringName) -> StringName:
	return AWAKEN.get(upgrade, upgrade)
