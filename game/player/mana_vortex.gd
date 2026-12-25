class_name ManaVortex
extends Node3D
## El Vórtice (nodo hito de la Telequinesis, GDD 2.2 y 7: "atraer fragmentos -> envío directo al
## Pilón -> Vórtice"). Con `vortex` inscrito, un remolino de maná gira alrededor del mago: cada
## `vortex_interval_sec` atrapa el fragmento suelto más cercano dentro de `vortex_radius` (que ya
## haya caído y que no vaya a buscar un familiar) y lo sube en espiral hasta el mago
## (`ShardPool.vortex_pull`); al llegar va al Tragón por el envío directo, como lo que se recoge
## (`Player.gravity_collect`). Las Lágrimas del Núcleo no son fragmentos del pool: el Vórtice no
## las toca (se recogen a mano, como pide el GDD 6.1).
##
## Se ve en los fragmentos, que brillan en su espiral, y se oye: un viento que gira y, por cada
## uno que entra, un "fwip" con campanita que sube por la pentatónica. Alrededor del mago no se
## dibuja nada (el equipo, 2026-12-25: "esa aura alrededor tuyo es demasiado, sacala").
## Lo crea el mago (Player) y va con él (top_level, sigue su posición).

const UPGRADE: StringName = &"vortex"
const STAT: StringName = &"vortex_radius"
const LOOP_SFX: AudioStream = preload("res://audio/sfx/amb_vortex_loop.ogg")
const AWAKEN_SFX: AudioStream = preload("res://audio/sfx/sfx_vortex_awaken_01.ogg")
const CATCH_SFX: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_vortex_catch_01.ogg"),
	preload("res://audio/sfx/sfx_vortex_catch_02.ogg"),
	preload("res://audio/sfx/sfx_vortex_catch_03.ogg"),
]
## Pentatónica de La (semitonos) por la que suben los "fwip" seguidos.
const CATCH_LADDER: PackedInt32Array = [0, 2, 4, 7, 9, 12, 14, 16]
const CATCH_GAP_SEC: float = 0.07
const LOOP_DB := Vector2(-40.0, -9.0)
const C_CYAN := Color(0.45, 0.85, 1.0)

## Fragmentos que ha llevado el Vórtice (pruebas y demo).
var caught_total: int = 0

var _player: Node3D
var _shards: ShardPool
var _flock: FamiliarFlock
var _no_claims := PackedInt32Array()
var _timer: float = 0.0
var _recount: float = 0.0
var _in_flight: int = 0
## 0..1: cuánto aspira ahora (suaviza el viento).
var _activity: float = 0.0
var _awake_seen: bool = false
var _catch_at: float = -1.0
var _catch_step: int = 0
var _now: float = 0.0
var _loop: AudioStreamPlayer
var _catch_random: AudioStreamRandomizer
var _catch_player: AudioStreamPlayer


func _ready() -> void:
	top_level = true
	_player = get_parent() as Node3D
	_loop = AudioStreamPlayer.new()
	_loop.name = "WindLoop"
	_loop.bus = &"SFX"
	_loop.stream = LOOP_SFX  # bucle activado en la importación
	_loop.volume_db = LOOP_DB.x
	add_child(_loop)
	_catch_random = SoundTakes.pool(CATCH_SFX, 1.03)
	_catch_player = AudioStreamPlayer.new()
	_catch_player.name = "Catch"
	_catch_player.bus = &"SFX"
	_catch_player.stream = _catch_random
	_catch_player.max_polyphony = 4
	_catch_player.volume_db = -9.0
	add_child(_catch_player)
	# Ya inscrito al cargar la partida: despierto sin ceremonia.
	_awake_seen = GameState.has_upgrade(UPGRADE)
	Events.upgrade_bought.connect(_on_upgrade_bought)


## True con el Vórtice inscrito.
func is_active() -> bool:
	return GameState.stat(STAT, 0.0) > 0.0


func _process(delta: float) -> void:
	_now += delta
	var radius: float = GameState.stat(STAT, 0.0)
	if radius <= 0.0 or _player == null:
		_loop.stop()
		return
	global_position = _player.global_position
	if _shards == null:
		_bind()
	if _shards:
		_catch_shards(radius, delta)
	_activity = move_toward(_activity, 1.0 if _in_flight > 0 else 0.0, delta * 2.2)
	_loop.volume_db = lerpf(LOOP_DB.x, LOOP_DB.y, sqrt(_activity))
	_loop.pitch_scale = lerpf(0.9, 1.12, _activity)
	if _activity > 0.01 and not _loop.playing:
		_loop.play()
	elif _activity <= 0.01 and _loop.playing:
		_loop.stop()


func _bind() -> void:
	_shards = get_tree().get_first_node_in_group(&"shard_pool") as ShardPool
	_flock = get_tree().get_first_node_in_group(&"familiar_flock") as FamiliarFlock
	if _shards == null:
		return
	_shards.vortex_target = _player
	if not _shards.vortexed.is_connected(_on_vortexed):
		_shards.vortexed.connect(_on_vortexed)


## Atrapa fragmentos sueltos a su ritmo, sin pasar del tope de los que giran a la vez.
func _catch_shards(radius: float, delta: float) -> void:
	var bal: BalanceConfig = GameState.BALANCE
	_recount -= delta
	if _recount <= 0.0:
		# Un fragmento reciclado por el pool a media espiral no avisa: se recuenta a veces.
		_recount = 0.5
		_in_flight = _shards.orbiting_count(1)
	_timer -= delta
	var claims: PackedInt32Array = _flock.claims if _flock else _no_claims
	while _timer <= 0.0 and _in_flight < bal.vortex_max_in_flight:
		_timer += bal.vortex_interval_sec
		var i: int = _shards.loose_near(global_position, radius, claims, bal.vortex_settle_sec)
		if i < 0:
			_timer = maxf(_timer, 0.0)
			return
		var d: float = _shards.position_of(i).distance_to(global_position)
		var k: float = clampf(d / radius, 0.0, 1.0)
		var sec: float = lerpf(bal.vortex_spiral_min_sec, bal.vortex_spiral_max_sec, sqrt(k))
		if _shards.vortex_pull(i, sec * randf_range(0.9, 1.1)):
			_in_flight += 1


## Un fragmento terminó la espiral: al Tragón (o a la bolsa) como lo que recoge el mago.
func _on_vortexed(index: int) -> void:
	_in_flight = maxi(0, _in_flight - 1)
	caught_total += 1
	if _player and _player.has_method(&"gravity_collect"):
		_player.call(&"gravity_collect", index)
	if _now - _catch_at < CATCH_GAP_SEC:
		return
	_catch_step = _catch_step + 1 if _now - _catch_at < 0.6 else 0
	_catch_at = _now
	var semis: int = CATCH_LADDER[_catch_step % CATCH_LADDER.size()]
	_catch_player.pitch_scale = pow(2.0, float(semis) / 12.0)
	_catch_player.play()


## Al inscribirlo: el remolino despierta con su ráfaga, el acorde y un aviso.
func _on_upgrade_bought(id: StringName, _level: int) -> void:
	if id != UPGRADE or _awake_seen:
		return
	_awake_seen = true
	AudioDirector.play_sfx(AWAKEN_SFX, -2.0)
	_activity = 1.0
	Events.hint.emit(tr("¡VÓRTICE! LOS FRAGMENTOS SUELTOS VUELAN SOLOS AL TRAGÓN"), C_CYAN)
