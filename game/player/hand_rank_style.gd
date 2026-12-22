class_name HandRankStyle
extends Node
## Las manos cambian con el rango del mago (RankDef: gema del brazalete, ribete de la manga,
## runas del puño y tela), con un shader sobre los sprites de Sprite AI, sin arte nuevo. Al cargar
## se ponen sin más; en la ceremonia de subida (`celebrate`) una línea de luz sube por la manga.

const SHADER: Shader = preload("res://player/hands/hand_rank.gdshader")
## Lo que dura la luz de la subida (s).
const FLASH_SEC: float = 1.6

## Las manos 3D, si están puestas (WizardHands).
var view: HandsView3D:
	set(value):
		view = value
		if view:
			view.set_rank(WizardRanks.def_of(GameState.progression.rank))

var _mat: ShaderMaterial
## Un material por mano (comparten el aspecto del rango; la luz de los hechizos es de cada una).
var _mats: Array[ShaderMaterial] = []
var _flash: float = 0.0


func _ready() -> void:
	add_to_group(&"hand_rank_style")
	set_process(false)


## Pone el material a los sprites de las manos con el aspecto del rango actual.
func bind(sprites: Array[Sprite2D]) -> void:
	_mats.clear()
	for s: Sprite2D in sprites:
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("mirrored", 1.0 if s.flip_h else 0.0)
		s.material = m
		_mats.append(m)
	_mat = _mats[0] if not _mats.is_empty() else null
	apply(GameState.progression.rank)


## Pone el mismo parámetro del shader a las dos manos.
func set_param(param: StringName, value: Variant) -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter(param, value)


## Material de cada mano, para la luz de los hechizos (ver WizardHands).
func material_of(index: int) -> ShaderMaterial:
	return _mats[index] if index < _mats.size() else null


## Aspecto del rango `rank`, sin destello.
func apply(rank: int) -> void:
	if _mat == null:
		return
	var def: RankDef = WizardRanks.def_of(rank)
	set_param(&"gem_color", def.hand_gem)
	set_param(&"trim_color", def.hand_trim)
	set_param(&"rune_color", def.hand_runes)
	set_param(&"sleeve_color", def.hand_sleeve)
	set_param(&"prismatic", 1.0 if def.hand_prismatic else 0.0)
	if view:
		view.set_rank(def)


## Subida de rango: el aspecto nuevo con la luz que recorre la manga (lo llama RankCeremony).
func celebrate(rank: int) -> void:
	apply(rank)
	_flash = 1.0
	set_process(true)


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta / FLASH_SEC)
	# La luz sube deprisa y se apaga suave.
	set_param(&"flash", _flash)
	if view:
		view.set_flash(_flash)
	if _flash <= 0.0:
		set_process(false)
