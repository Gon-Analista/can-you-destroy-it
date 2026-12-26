class_name FoeVoices
extends Node
## Las voces y las pisadas de la horda (tools/sfx/world.py, `sfx_foe_<especie>_<qué>`). Cada especie
## tiene su gruñido de marcha, su grito al atacar y su queja al recibir. Son muchos: sólo suenan
## unos
## pocos a la vez, los más cercanos, y lo que va contra el mago pasa por delante de lo demás.

enum Kind { CALL, ATTACK, HURT }

const PATH: String = "res://audio/sfx/sfx_foe_%s_%s_%02d.ogg"
const NAMES: PackedStringArray = ["call", "attack", "hurt"]
const STEPS: Array[Array] = [
	[
		preload("res://audio/sfx/sfx_foe_step_01.ogg"),
		preload("res://audio/sfx/sfx_foe_step_02.ogg"),
	],
	[
		preload("res://audio/sfx/sfx_foe_stomp_01.ogg"),
		preload("res://audio/sfx/sfx_foe_stomp_02.ogg"),
	],
]
const TAKES: int = 2
const PLAYERS: int = 10
const STEP_PLAYERS: int = 5
## Hasta dónde se oyen (m): los de a pie, los jefes, y las pisadas pequeñas.
const FAR: float = 55.0
const FAR_BOSS: float = 160.0
const FAR_STEP: float = 22.0
## Separación mínima (s) entre dos voces cualesquiera y entre dos iguales de la misma especie.
const GAP: float = 0.07
const GAP_KIND: PackedFloat32Array = [1.6, 0.35, 0.18]
const GAP_STEP: float = 0.09
const DB: PackedFloat32Array = [-7.0, -3.0, -5.0]
const STEP_DB: float = -9.0

var listener := Vector3.ZERO
## Voces que han sonado (para los tests).
var played: int = 0

var _pools: Dictionary[StringName, Array] = {}
var _steps: Array[AudioStreamRandomizer] = []
var _players: Array[AudioStreamPlayer3D] = []
var _weight: PackedFloat32Array = []
var _feet: Array[AudioStreamPlayer3D] = []
var _next_foot: int = 0
var _now: float = 0.0
var _last: float = -10.0
var _last_step: float = -10.0
var _last_kind: Dictionary[StringName, PackedFloat32Array] = {}


func _ready() -> void:
	for group: Array in STEPS:
		_steps.append(SoundTakes.pool(group, 1.12, 1.5))
	for i: int in PLAYERS:
		_players.append(_player("Cry%d" % i))
		_weight.append(0.0)
	for i: int in STEP_PLAYERS:
		_feet.append(_player("Step%d" % i))


func _player(node_name: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = node_name
	p.bus = &"SFX"
	p.top_level = true
	add_child(p)
	return p


func _process(delta: float) -> void:
	_now += delta


## Los sonidos de una especie (se cargan la primera vez que sale).
func _pool(id: StringName) -> Array:
	if not _pools.has(id):
		var kinds: Array[AudioStreamRandomizer] = []
		for kind: String in NAMES:
			var takes: Array[AudioStream] = []
			for i: int in TAKES:
				takes.append(load(PATH % [id, kind, i + 1]) as AudioStream)
			kinds.append(SoundTakes.pool(takes, 1.1, 1.0))
		_pools[id] = kinds
		_last_kind[id] = PackedFloat32Array([-10.0, -10.0, -10.0])
	return _pools[id]


## Grita `f`. `urgent`: va contra el mago o es cosa de un jefe; suena aunque haya que callar a otro.
func play(f: Foe, kind: Kind, urgent: bool = false) -> void:
	var at: Vector3 = f.center()
	var d: float = at.distance_to(listener)
	var far: float = FAR_BOSS if f.foe.is_boss else FAR
	if d > far:
		return
	var pool: Array = _pool(f.def.id)
	var last: PackedFloat32Array = _last_kind[f.def.id]
	if not urgent and (_now - _last < GAP or _now - last[kind] < GAP_KIND[kind]):
		return
	# Cuanto más cerca y más importante, más pesa: el que menos, se calla.
	var weight: float = 1.0 - d / far + (2.0 if urgent else 0.0) + (1.0 if f.foe.is_boss else 0.0)
	var slot: int = _slot(weight)
	if slot < 0:
		return
	_last = _now
	last[kind] = _now
	_last_kind[f.def.id] = last
	_weight[slot] = weight
	played += 1
	var p: AudioStreamPlayer3D = _players[slot]
	var take: AudioStream = pool[kind]
	p.stream = take
	p.global_position = at
	p.unit_size = 24.0 if f.foe.is_boss else 9.0
	p.max_distance = far * 1.2
	p.volume_db = DB[kind] + (5.0 if f.foe.is_boss else 0.0) + (2.0 if urgent else 0.0)
	p.play()


func _slot(weight: float) -> int:
	var worst: int = -1
	var least: float = weight
	for i: int in PLAYERS:
		if not _players[i].playing:
			return i
		if _weight[i] < least:
			least = _weight[i]
			worst = i
	return worst


## Una pisada de `f`, que está a `d` m del mago.
func step(f: Foe, d: float) -> void:
	var heavy: bool = f.foe.scale >= Horde.HEAVY
	var far: float = (FAR_BOSS if f.foe.is_boss else FAR) if heavy else FAR_STEP
	if d > far or (not f.foe.is_boss and _now - _last_step < GAP_STEP):
		return
	_last_step = _now
	var p: AudioStreamPlayer3D = _feet[_next_foot]
	_next_foot = (_next_foot + 1) % STEP_PLAYERS
	p.stream = _steps[1 if heavy else 0]
	p.global_position = f.global_position
	p.unit_size = 20.0 if f.foe.is_boss else 7.0
	p.max_distance = far * 1.2
	p.volume_db = STEP_DB + (8.0 if f.foe.is_boss else 0.0)
	p.pitch_scale = 0.72 if f.foe.is_boss else clampf(1.7 / f.foe.scale, 0.75, 1.3)
	p.play()
