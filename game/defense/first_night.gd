class_name FirstNight
extends Node3D
## La lección del modo de defensa, haciendo las cosas y de una en una: levantar la primera torreta,
## gastar el maná en las estrellas, dormir y, al alba, subir a la muralla y disparar. Cada paso dice
## qué hacer y con qué tecla (`text`) y señala dónde (`spot`): el HUD pone la marca y, si es al aire
## libre, aquí se alza un haz de luz. Hasta levantar algo, la cama espera.

enum Step { NONE, BUILD, STARS, SLEEP, CLIMB, FIGHT }

const BEACON: Shader = preload("res://defense/beacon.gdshader")
const BEAM_H: float = 40.0
const BEAM_R: float = 0.9
const C_BEAM := Color("#ffd27a")
## La torre que se señala: la de la derecha según se sale de la alcoba, junto a la puerta sur.
const FIRST_PLOT: int = 5
## La escalera más cercana a esa torre: su paño y a qué lado queda el pie.
const STAIR_SIDE: int = 5
const STAIR_FOOT: float = 9.0
const LESSON_KILLS: int = 4

var step: Step = Step.NONE
var text: String = ""
var spot := Vector3.INF
## "1/3", "2/3"...
var count: String = ""

var _game: Defense
var _player: Player
var _looked_up: bool = false
var _beam: MeshInstance3D
var _mat: ShaderMaterial
var _light: OmniLight3D
var _t: float = 0.0


func setup(game: Defense, player: Player) -> void:
	_game = game
	_player = player
	Events.grimoire_opened.connect(func() -> void: _looked_up = true)


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = BEACON
	_mat.set_shader_parameter("tint", C_BEAM)
	_mat.set_shader_parameter("tall", BEAM_H)
	var tube := CylinderMesh.new()
	tube.top_radius = BEAM_R * 1.6
	tube.bottom_radius = BEAM_R
	tube.height = BEAM_H
	tube.radial_segments = 16
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	_beam = MeshInstance3D.new()
	_beam.mesh = tube
	_beam.material_override = _mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	_light = OmniLight3D.new()
	_light.light_color = C_BEAM
	_light.omni_range = 9.0
	_light.shadow_enabled = false
	add_child(_light)
	_show_beam(false)


func _process(delta: float) -> void:
	_t += delta
	step = _current()
	text = ""
	count = ""
	spot = Vector3.INF
	var beam: bool = false
	match step:
		Step.BUILD:
			count = "1/3"
			spot = FortLayout.corner_frame(FIRST_PLOT).origin + Vector3.UP * FortLayout.WALK_Y
			beam = true
			if _game.sites.on_empty_plot():
				text = tr("PULSA F: LEVANTA TU PRIMERA TORRETA")
				spot = Vector3.INF
			else:
				text = tr("VE A LA TORRE DEL HAZ DE LUZ")
		Step.STARS:
			count = "2/3"
			text = tr("PULSA TAB: GASTA EL MANÁ EN LAS ESTRELLAS")
		Step.SLEEP:
			count = "3/3"
			spot = FortLayout.BED + Vector3.DOWN * 0.3
			text = tr("VUELVE A LA CAMA Y DUERME CON F: AL ALBA VIENE LA HORDA")
		Step.CLIMB:
			beam = true
			spot = _way_up()
			text = tr("SUBE A LA MURALLA DEL SUR: LA HORDA VIENE POR AHÍ")
		Step.FIGHT:
			text = tr("¡DISPÁRALES! LA DEFENSA ERES TÚ: LAS TORRETAS SÓLO AYUDAN")
	_game.sites.bed_waits = step == Step.BUILD and _game.run.day == 1
	_show_beam(beam)


func _current() -> Step:
	var run: DefenseRun = _game.run
	if _game.phase == Defense.Phase.DAY:
		if run.day > 1 or run.kills >= LESSON_KILLS:
			return Step.NONE
		var on_wall: bool = _player.global_position.y > FortLayout.WALK_Y - 0.6
		return Step.FIGHT if on_wall or _game.director.wave >= 0 else Step.CLIMB
	if _game.phase != Defense.Phase.NIGHT or run.day > 2:
		return Step.NONE
	if not run.built_any() and run.stone >= run.turret_cost(FIRST_PLOT):
		return Step.BUILD
	if not _looked_up and GameState.cheapest_affordable() != null:
		return Step.STARS
	return Step.SLEEP if run.day == 1 else Step.NONE


## Primero el pie de la escalera y, ya arriba, el centro del adarve sobre la puerta sur.
func _way_up() -> Vector3:
	if _player.global_position.y > FortLayout.WALK_Y * 0.4:
		return FortLayout.wall_frame(0) * Vector3(0.0, FortLayout.WALK_Y, 0.0)
	return FortLayout.wall_frame(STAIR_SIDE) * Vector3(STAIR_FOOT, 0.0, Fortress.STAIR_Z)


func _show_beam(on: bool) -> void:
	_beam.visible = on and spot != Vector3.INF
	_light.visible = _beam.visible
	if not _beam.visible:
		return
	global_position = spot
	_beam.position.y = BEAM_H * 0.5
	_light.position.y = 1.4
	var beat: float = 0.5 + 0.5 * sin(_t * 3.0)
	_mat.set_shader_parameter("power", lerpf(1.4, 2.2, beat))
	_light.light_energy = lerpf(1.2, 2.4, beat)
