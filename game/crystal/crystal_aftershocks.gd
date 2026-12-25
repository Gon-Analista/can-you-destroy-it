class_name CrystalAftershocks
extends Node
## Que el contador y el cristal digan lo mismo. Un golpe descuenta su daño de la esencia, pero no
## siempre arranca ese volumen: el cráter no pasa de `MAX_RADIUS` y puede caer donde queda poco.
## Lo contado y no arrancado se apunta aquí como deuda, y las réplicas (derrumbes junto al último
## golpe y en lo más alto, uno por fotograma como mucho) la pagan con cristal de verdad. Así, al
## llegar al 99 %, el Núcleo queda expuesto porque lo que lo tapaba se ha roto.
## Las réplicas no vuelven a contar esencia.

## Radio máximo (m) de un cráter (el de siempre, en celdas).
const MAX_RADIUS: float = 17.5
## Radio mínimo (m) de una réplica.
const MIN_RADIUS: float = 3.0
## Deuda (esencia) desde la que hay réplicas; la menor la van compensando los golpes siguientes.
const THRESHOLD: float = 900.0
## Cuánto puede subir o bajar un golpe su cráter para compensar la deuda (parte del daño).
const REPAY_MORE: float = 0.5
const REPAY_LESS: float = 0.4
## Segundos entre réplicas.
const INTERVAL: float = 0.05
## Las primeras réplicas de un golpe salen a su lado; las demás, de lo más alto que quede: el
## cristal cae de arriba abajo y no se queda la punta flotando.
const NEAR_SHOCKS: int = 1
## Réplicas seguidas con estallido completo; las demás de la tanda sólo sueltan polvo.
const FULL_FX_SHOCKS: int = 10
## Búsqueda de cristal cerca del último golpe: pasos (m), alcance (m) y direcciones por paso.
const SEARCH_STEP: float = 2.5
const SEARCH_REACH: float = 60.0
const SEARCH_RAYS: int = 10
## Diferencia (parte del total) entre lo contado y lo que queda a partir de la que una partida
## cargada se pone al día (por debajo es el redondeo de mirar una de cada 2 celdas).
const LOAD_TOLERANCE: float = 0.02

## Hasta el próximo golpe, sólo polvo: lo que se viene abajo tras un corte limpio no estalla.
var quiet: bool = false

var _crystal: MotherCrystal
## Esencia contada y aún no arrancada (> 0) o arrancada de más (< 0).
var _debt: float = 0.0
var _at: Vector3 = Vector3.ZERO  # último golpe (local del cristal)
## Capas que cede el último golpe: sus réplicas no rompen lo que él no puede romper.
var _allowed: int = 0
var _shocks: int = 0
var _top: float = INF  # hasta dónde puede quedar cristal (m, local)
var _wait: float = 0.0
var _rng := RandomNumberGenerator.new()
var _load_task: int = -1
var _load_result: Array[float] = [-1.0]


func setup(crystal: MotherCrystal) -> void:
	_crystal = crystal
	_rng.randomize()
	set_process(false)
	var prog: Progression = GameState.progression
	if prog.essence < prog.total_essence and not GameState.core_exposed:
		_measure()


func _exit_tree() -> void:
	if _load_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_load_task)
		_load_task = -1


## Un golpe que cede las capas `allowed` cae en `at` (local): las réplicas que hagan falta salen
## de ahí.
func aim(at: Vector3, allowed: int) -> void:
	_at = at
	if allowed != _allowed:
		_allowed = allowed
		_top = INF  # con otras capas, lo más alto que cede es otro
	_shocks = 0
	quiet = false
	_wait = maxf(_wait, 0.12)


## Esencia que debería arrancar un golpe de `damage` para ir cuadrando la cuenta.
func goal(damage: float) -> float:
	return damage + clampf(_debt, -damage * REPAY_LESS, damage * REPAY_MORE)


## Se han contado `counted` de esencia y el volumen ha perdido `carved`.
func settle(counted: float, carved: float) -> void:
	_debt += counted - carved
	if _debt > THRESHOLD:
		set_process(true)


## Quedan derrumbes por salir.
func is_busy() -> bool:
	return _load_task < 0 and _debt > THRESHOLD


## Olvida la cuenta (no queda cristal que arrancar o el Núcleo ya está expuesto).
func clear() -> void:
	_debt = 0.0


## El cristal vuelve a estar entero (CrystalRegrowth).
func reset() -> void:
	clear()
	_top = INF


## Un hilo mide todavía el cristal de la partida cargada.
func is_measuring() -> bool:
	return _load_task >= 0


func _process(delta: float) -> void:
	if _load_task >= 0:
		_poll_measure()
		return
	_wait -= delta
	if _wait > 0.0:
		return
	if not is_busy():
		set_process(false)
		return
	_wait = INTERVAL
	_shock()


## Un derrumbe: el hueco que paga la deuda (hasta `MAX_RADIUS`) en el cristal más cercano.
func _shock() -> void:
	var vol: CrystalVolume = _crystal.volume
	var allowed: int = _allowed if _allowed != 0 else CrystalHardness.mask(true)
	var p: Vector3 = Vector3.INF
	var sink: float = 0.0
	if _shocks >= NEAR_SHOCKS:
		sink = 0.6  # la esfera baja desde la punta: así muerde cristal y no aire
		p = vol.highest_solid(minf(_top, vol.top), allowed)
		_top = p.y + MAX_RADIUS if p != Vector3.INF else 0.0
	if p == Vector3.INF:
		p = _nearest(vol, allowed)
	if p == Vector3.INF:
		clear()
		return
	# Alrededor de la mitad de la esfera cae en cristal (se abre desde una cara).
	var density: float = vol.layer_density[vol.layer_at(p)]
	var radius: float = clampf(
		pow(_debt / density / (TAU / 3.0), 1.0 / 3.0), MIN_RADIUS, MAX_RADIUS
	)
	_shocks += 1
	_crystal.aftershock(
		p + Vector3.DOWN * radius * sink, radius, allowed, not quiet and _shocks <= FULL_FX_SHOCKS
	)


## Punto (local) con cristal que ceda más cerca del último golpe: primero alrededor, cada vez
## más lejos; si no, por toda la rejilla. `Vector3.INF` si no queda.
func _nearest(vol: CrystalVolume, allowed: int) -> Vector3:
	var d: float = 0.0
	while d <= SEARCH_REACH:
		for i: int in SEARCH_RAYS:
			var dir := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
			var p: Vector3 = _at + dir * d
			if vol.is_solid(p) and (allowed >> vol.layer_at(p)) & 1 == 1:
				return p
		d += SEARCH_STEP
	return vol.nearest_solid(_at, allowed)


## Partida cargada: mira en otro hilo cuánto cristal queda de verdad (las partidas de antes
## contaban esencia que no se había arrancado) y apunta la diferencia. No derrumba nada hasta que
## el jugador golpee.
func _measure() -> void:
	var v: CrystalVolume = _crystal.volume
	var src: PackedFloat32Array = v.sdf
	var res: Array[float] = _load_result
	_load_task = WorkerThreadPool.add_task(
		func() -> void: res[0] = CoreReveal.reachable_shell(v, src), false, "crystal_measure"
	)
	set_process(true)


func _poll_measure() -> void:
	if not WorkerThreadPool.is_task_completed(_load_task):
		return
	WorkerThreadPool.wait_for_task_completion(_load_task)
	_load_task = -1
	set_process(false)
	var prog: Progression = GameState.progression
	var diff: float = _load_result[0] - float(prog.essence - GameState.core_floor)
	if absf(diff) > float(prog.total_essence) * LOAD_TOLERANCE:
		_debt += diff
