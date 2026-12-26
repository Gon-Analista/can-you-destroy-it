extends SceneTree
## Romper el cristal de verdad: tras golpes de todos los tamaños, el cristal que queda es el que
## dice el contador, y al llegar al 99 % lo que tapaba el Núcleo ya se ha roto (no se borra).
## No toca la partida guardada.
## godot --headless --path game --script res://tests/smoke/crystal_ledger_smoke.gd

## (golpes, mordida): de principiante a la Apoteosis. Es lo que arrancan ya descontada la dureza
## de la capa, que aquí se añade para que ninguna oleada se quede a medias.
const WAVES: Array[Vector2i] = [
	Vector2i(60, 40),
	Vector2i(60, 600),
	Vector2i(30, 5000),
	Vector2i(6, 40000),
	Vector2i(120, 250000)
]
## Diferencia máxima entre contador y cristal (parte del total).
const TOLERANCE: float = 0.02

var _ok: bool = true
var _crystal: Node3D
var _reveal: Node
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var gs: Node = root.get_node(^"GameState")
	gs.call(&"reset")
	_rng.seed = 7
	change_scene_to_file("res://main/main.tscn")
	for i: int in 240:
		await process_frame
	var menu: Node = current_scene.get_node(^"HUDLayer/Hud/GameMenu")
	if VariantCast.to_bool(menu.call(&"is_open")):
		menu.call(&"_close")
	paused = false
	_crystal = current_scene.get_node(^"WorldView/WorldViewport/MotherCrystal")
	var prog: Progression = gs.get(&"progression")
	var floor_e: int = gs.get(&"core_floor")
	_reveal = _crystal.get_node(^"CoreReveal")
	var total: float = float(prog.total_essence)
	for wave: Vector2i in WAVES:
		for k: int in wave.x:
			if prog.essence <= floor_e:
				break
			_hit(float(wave.y))
			await process_frame
			# Los enormes, con lo que tarda en recargar un combinado.
			if wave.y >= 40000 and prog.essence > floor_e:
				await _crumble(3.0)
		if prog.essence > floor_e:
			await _crumble(3.0)
			var counted: float = float(prog.essence - floor_e) / total
			var real: float = _left() / total
			_check(
				absf(real - counted) < TOLERANCE,
				(
					"golpes de %d: quedan %.1f %% contados y %.1f %% de verdad"
					% [wave.y, counted * 100.0, real * 100.0]
				)
			)
	_check(prog.essence == floor_e, "el contador llega al 99 %")
	# El último golpe acaba de derrumbar el cristal antes de que empiece el momento del Núcleo.
	var waited: float = 0.0
	while VariantCast.to_int(_reveal.get(&"state")) == 0 and waited < 8.0:
		await create_timer(0.05).timeout
		waited += 0.05
	_check(VariantCast.to_int(_reveal.get(&"state")) == 1, "el Núcleo se abre (%.1f s)" % waited)
	var rest: float = _left() / total
	_check(rest < TOLERANCE, "y ya casi no queda cristal: %.2f %%" % (rest * 100.0))
	print("crystal_ledger_smoke: ", "OK" if _ok else "FALLA")
	quit(0 if _ok else 1)


## Un golpe en un punto al azar de la cara, a cualquier altura.
func _hit(damage: float) -> void:
	for attempt: int in 40:
		var dir := Vector3.BACK.rotated(Vector3.UP, _rng.randf() * TAU)
		var from: Vector3 = dir * 110.0 + Vector3.UP * _rng.randf_range(1.0, 90.0)
		var surf: Dictionary = _crystal.call(&"surface_toward", from)
		if surf.is_empty():
			continue
		var at: Vector3 = surf["position"]
		var normal: Vector3 = surf["normal"]
		var layer: int = _crystal.call(&"layer_under", at, normal)
		var layers: Array = root.get_node(^"GameState").get(&"LAYERS")
		var def: CrystalLayerDef = layers[layer]
		var bite: float = maxf(0.01, def.bite(ElementDef.MAX_LEVEL))
		var removed: float = _crystal.call(&"dig", at, normal, damage / bite, true)
		if removed > 0.0:
			return


func _crumble(limit: float) -> void:
	var waited: float = 0.0
	while VariantCast.to_bool(_crystal.call(&"is_crumbling")) and waited < limit:
		await create_timer(0.05).timeout
		waited += 0.05


func _left() -> float:
	var volume: CrystalVolume = _crystal.get(&"volume")
	var script: Script = _reveal.get_script()
	var left: float = script.call(&"reachable_shell", volume, volume.sdf)
	return left


func _check(cond: bool, what: String) -> void:
	print("  ", "ok  " if cond else "MAL ", what)
	if not cond:
		_ok = false
