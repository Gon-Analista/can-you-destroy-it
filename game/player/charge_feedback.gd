class_name ChargeFeedback
extends Node
## El golpe de cada etapa de la carga de un combinado (ver ChargeStages): al encajar un círculo
## suena el golpe propio de ese hechizo (`SpellRecipe.charge_ring_sfx`: fuego, hielo, trueno,
## piedra..., cada etapa mayor que la anterior, por la pentatónica de La), la cámara da un tirón
## y cierra un poco el campo de visión, las manos retroceden y se iluminan, el orbe destella y la
## mirilla late (`Events.spell_charge_stage`). La última etapa es la potencia completa: suena el
## acorde grande del hechizo y todo pega más fuerte. El bucle de carga sube a escalones, uno por
## etapa. Lo crea y lo llama SpellCaster.

## Tono y volumen del bucle de carga sin cargar y con la carga completa.
const LOOP_PITCH := Vector2(0.85, 1.25)
const LOOP_DB := Vector2(-18.0, -6.0)
## Lo que tarda el bucle en subir cada escalón (1/s).
const LOOP_GLIDE: float = 7.0

var camera: Camera3D
var hands: WizardHands
## Golpes que mandan sobre los del hechizo, uno por etapa (el último, el de la potencia completa):
## la Gran Convergencia suena la nota de cada elemento. Vacío: los del hechizo.
var stage_sfx: Array[AudioStream] = []

## El hechizo que se carga (sus sonidos).
var _recipe: SpellRecipe
## Nivel actual del bucle de carga (0..1).
var _loop_level: float = 0.0


## Empieza una carga con `stages` etapas (0 = continua) con los sonidos de `recipe`.
func begin(stages: int, recipe: SpellRecipe = null) -> void:
	_loop_level = 0.0
	_recipe = recipe
	Events.spell_charge_stage.emit(0, stages)


## La carga termina (lanzada o cancelada).
func end() -> void:
	Events.spell_charge_stage.emit(-1, 0)


## Se completa la etapa `stage` de `total`.
func stage(stage_index: int, total: int) -> void:
	var full: bool = stage_index >= total
	var f: float = float(stage_index) / float(maxi(total, 1))
	AudioDirector.play_sfx(stage_sound(stage_index, total), -2.0 if full else lerpf(-7.0, -4.0, f))
	if camera is CameraRig:
		var rig := camera as CameraRig
		rig.add_trauma(0.32 if full else 0.1 + 0.08 * f)
		rig.punch_fov(-3.2 if full else -(0.7 + 1.1 * f))
	if hands:
		hands.play_charge_stage(stage_index, total)
	Events.spell_charge_stage.emit(stage_index, total)


## El golpe de esa etapa: el de `stage_sfx` si manda, o el del hechizo. Se cuentan desde el final:
## el de antes de la potencia completa es siempre el mayor de sus círculos.
func stage_sound(stage_index: int, total: int) -> AudioStream:
	if not stage_sfx.is_empty():
		return stage_sfx[clampi(stage_index - 1, 0, stage_sfx.size() - 1)]
	if _recipe == null:
		return null
	var rings: Array[AudioStream] = _recipe.charge_ring_sfx
	if stage_index >= total or rings.is_empty():
		return _recipe.charge_full_sfx
	return rings[clampi(rings.size() - (total - stage_index), 0, rings.size() - 1)]


## Bucle de carga: con etapas sube a escalones (y un poco dentro de cada una); sin etapas, con
## la carga `k`.
func update_loop(player: AudioStreamPlayer, k: float, stages: ChargeStages, delta: float) -> void:
	var target: float = k
	if stages.is_staged():
		var step: float = 1.0 / float(stages.count)
		var inside: float = clampf(k - float(stages.reached) * step, 0.0, step)
		target = float(stages.reached) * step + inside * 0.15
	_loop_level = move_toward(_loop_level, target, delta * LOOP_GLIDE)
	player.pitch_scale = lerpf(LOOP_PITCH.x, LOOP_PITCH.y, _loop_level)
	player.volume_db = lerpf(LOOP_DB.x, LOOP_DB.y, _loop_level)
