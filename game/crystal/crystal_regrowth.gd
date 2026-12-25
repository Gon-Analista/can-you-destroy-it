class_name CrystalRegrowth
extends Node
## Truco del menú de depuración ("REGENERAR CADA 5 S", `Settings.crystal_regrow`): mientras está
## activado, el Cristal Madre vuelve a estar entero a los `BalanceConfig.crystal_regrow_sec`
## segundos de empezar a romperse, y otra vez cada vez que se rompe. También con el Núcleo ya
## expuesto (se vuelve a cerrar). No toca el maná, el Pilón ni las mejoras.
##
## La rejilla entera se lee del horneado en otro hilo al activarlo (y se suelta al apagarlo). Sólo
## se rehacen los trozos tocados, de abajo arriba: el cristal crece desde el pie.
## Espera si el Núcleo está a mitad de su momento o la Gran Convergencia cargando; con la partida
## terminada no hace nada (ya no hay cristal).

const GROW_SFX: AudioStream = preload("res://audio/sfx/sfx_reveal_01.ogg")
## Lo que se aparta al mago de la cara del cristal si le crece encima (m), y el paso al buscarla.
const CLEARANCE: float = 2.5
const PUSH_STEP: float = 1.0
## Alto del mago (m): se mira que quepa entero.
const PLAYER_HEIGHT: float = 1.8

var _crystal: MotherCrystal
var _chunks: CrystalChunks
var _geodes: CrystalGeodes
var _aftershocks: CrystalAftershocks
var _tears: CoreTears
var _burn: CrystalBurn
var _reveal: CoreReveal
## Distancias del cristal entero (vacío hasta que acaba de leerse).
var _whole: PackedFloat32Array = []
var _task: int = -1
var _loaded: CrystalVolume
var _broken_sec: float = 0.0


static func attach(crystal: MotherCrystal) -> void:
	var r := CrystalRegrowth.new()
	r.name = "Regrowth"
	r._crystal = crystal
	crystal.add_child(r)


func _ready() -> void:
	_chunks = _crystal.get_node(^"Chunks") as CrystalChunks
	_geodes = _crystal.get_node(^"Geodes") as CrystalGeodes
	_aftershocks = _crystal.get_node(^"Aftershocks") as CrystalAftershocks
	_tears = _crystal.get_node(^"CoreTears") as CoreTears
	_burn = _crystal.get_node(^"Burn") as CrystalBurn
	_reveal = _crystal.get_node(^"CoreReveal") as CoreReveal
	Settings.changed.connect(_refresh)
	_refresh()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _refresh() -> void:
	set_process(Settings.crystal_regrow or _task >= 0)
	if Settings.crystal_regrow:
		_load_whole()
	else:
		_whole = PackedFloat32Array()
		_broken_sec = 0.0


func _load_whole() -> void:
	if _task >= 0 or not _whole.is_empty():
		return
	var v := CrystalVolume.new()
	_loaded = v
	_task = WorkerThreadPool.add_task(
		func() -> void: v.load_baked(), false, "crystal_regrowth_load"
	)


func _process(delta: float) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_whole = _loaded.sdf
		_loaded = null
		_refresh()  # por si se apagó mientras se leía
		return
	if not _is_broken():
		_broken_sec = 0.0
		return
	# Con el Núcleo resquebrajándose la cuenta vuelve a empezar: al quedar a la vista, se ve.
	if _reveal.is_opening():
		_broken_sec = 0.0
		return
	# Segundos reales: ni el hit-stop ni la velocidad de depuración los cambian.
	_broken_sec += delta / maxf(Engine.time_scale, 0.01)
	if _broken_sec >= GameState.BALANCE.crystal_regrow_sec and not _must_wait():
		regrow()


func _is_broken() -> bool:
	var prog: Progression = GameState.progression
	if prog.game_complete:
		return false
	return prog.essence < prog.total_essence or _chunks.has_changes()


## Hay un hilo mirando el cristal de antes, o la Gran Convergencia ya va hacia el Núcleo.
func _must_wait() -> bool:
	if _reveal.is_measuring() or _aftershocks.is_measuring():
		return true
	var final: GrandConvergence = (
		get_tree().get_first_node_in_group(&"grand_convergence") as GrandConvergence
	)
	return final != null and final.is_casting()


## El cristal entero otra vez: volumen, esencia, capas, geodas y marcas.
func regrow() -> void:
	if _whole.is_empty():
		return
	_broken_sec = 0.0
	var prog: Progression = GameState.progression
	# Copia: GDScript pasa los arrays por referencia y el siguiente golpe excavaría `_whole`.
	_crystal.volume.sdf = _whole.duplicate()
	prog.essence = prog.total_essence
	prog.deepest_layer = 0
	prog.geodes.clear()
	_geodes.clear_all()
	_aftershocks.reset()
	_burn.extinguish()
	_reveal.close()
	_crystal.mend()
	_chunks.restore_changed()
	_tears.collect_buried()
	_push_player_out()
	_crystal.play_accent(GROW_SFX, 0.8, -6.0)
	Events.essence_changed.emit(prog.essence, prog.total_essence)
	Events.crystal_regrown.emit()


## Si el cristal crece encima del mago (un túnel, el Núcleo), lo saca en línea recta hacia fuera.
func _push_player_out() -> void:
	var player: Player = get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return
	var at: Vector3 = player.global_position
	if not _touches(at):
		return
	var out: Vector3 = at - _crystal.global_position
	out.y = 0.0
	out = out.normalized() if out.length() > 0.1 else Vector3.BACK
	var limit: int = ceili(_crystal.volume.size.x * _crystal.volume.cell / PUSH_STEP)
	for i: int in limit:
		at += out * PUSH_STEP
		at.y = maxf(at.y, Valley.ground_height(at.x, at.z) + 0.2)
		if not _touches(at):
			break
	player.global_position = at
	player.velocity = Vector3.ZERO


## El mago, de pie en `at` (global), toca cristal o está a menos de `CLEARANCE` de él.
func _touches(at: Vector3) -> bool:
	var v: CrystalVolume = _crystal.volume
	for h: float in [0.0, PLAYER_HEIGHT * 0.5, PLAYER_HEIGHT]:
		var p: Vector3 = _crystal.to_local(at + Vector3.UP * h)
		if v.is_solid(p):
			return true
		for dir: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			if v.is_solid(p + dir * CLEARANCE):
				return true
	return false
