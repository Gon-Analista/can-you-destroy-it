class_name CrystalHardness
extends RefCounted
## La dureza de las capas (CrystalLayerDef): qué cede ante un hechizo según su nivel, cuánto
## muerde y qué se dice cuando rebota. Cuanto más adentro, más nivel hace falta.


## Capas que ceden ante un golpe de nivel `level` (bit = índice de capa).
static func mask(combo: bool, level: int = ElementDef.MAX_LEVEL) -> int:
	var bits: int = 0
	for i: int in GameState.LAYERS.size():
		var layer: CrystalLayerDef = GameState.LAYERS[i]
		if layer.bite(level) <= 0.0 or (layer.needs_combo and not combo):
			continue
		bits |= 1 << i
	return bits


## La capa `layer` se come parte del daño de `hit` según su nivel. False si no cede.
static func apply(hit: SpellHit, layer: int) -> bool:
	hit.layer = layer
	hit.bite = 0.0
	if (mask(hit.recipe != null, hit.level) >> layer) & 1 == 0:
		return false
	hit.bite = GameState.LAYERS[layer].bite(hit.level)
	hit.damage = maxi(1, roundi(float(hit.damage) * hit.bite))
	return true


## Cuánto muerde en cada capa un golpe de nivel `level` que cae en `layer`, respecto a ella: lo
## que hay detrás, si es más duro, se erosiona menos y el cráter se aplana contra ello.
static func grip(layer: int, level: int) -> PackedFloat32Array:
	var here: float = GameState.LAYERS[layer].bite(level)
	var out: PackedFloat32Array = []
	for def: CrystalLayerDef in GameState.LAYERS:
		out.append(minf(1.0, def.bite(level) / here))
	return out


## Lo que vale (0..1) el daño que no cabe en un cráter de la capa `layer`: el de la capa más dura
## de `allowed` respecto a ella.
static func overflow(layer: int, level: int, allowed: int) -> float:
	var hardest: float = GameState.LAYERS[layer].bite(level)
	for i: int in GameState.LAYERS.size():
		if (allowed >> i) & 1 == 1:
			hardest = minf(hardest, GameState.LAYERS[i].bite(level))
	return hardest / GameState.LAYERS[layer].bite(level)


## Por qué ha rebotado un golpe de nivel `level` en `layer`, ya traducido.
static func why(layer: CrystalLayerDef, level: int) -> String:
	if level < layer.min_level and not layer.immune:
		return (
			TranslationServer.translate("%s: DEMASIADO DURO. HACE FALTA UN HECHIZO DE NIVEL %d")
			% [TranslationServer.translate(layer.display_name).to_upper(), layer.min_level]
		)
	if layer.too_hard_hint != "":
		return TranslationServer.translate(layer.too_hard_hint)
	return TranslationServer.translate("¡DEMASIADO DURO!")
