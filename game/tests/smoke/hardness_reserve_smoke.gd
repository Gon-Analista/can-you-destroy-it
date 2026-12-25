extends SceneTree
## Lo que frena al jugador: las capas de dentro piden más nivel (un hechizo flojo no atraviesa el
## cristal por mucho que insista) y cada lanzamiento gasta Reserva, que vuelve al descansar.
## No toca la partida guardada.
## godot --headless --path game --script res://tests/smoke/hardness_reserve_smoke.gd

const MANTLE: int = 1
const HEART: int = 3
## Golpes seguidos al mismo punto con la Bola de Fuego de la segunda mejora.
const EARLY_HITS: int = 120
const EARLY_LEVEL: int = 3
const EARLY_DAMAGE: float = 19.0
## Lo más hondo (m) que puede llegar ese agujero: la Corteza y poco más.
const EARLY_DEPTH: float = 9.0
## Lo más que se lleva del cristal un solo golpe de la Forja Solar de nivel 15 contra la Corteza.
const NUKE_MAX_RATIO: float = 0.05

var _ok: bool = true
var _gs: Node
var _starved: Array[float] = []


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	_gs = root.get_node(^"GameState")
	_gs.call(&"reset")
	change_scene_to_file("res://main/main.tscn")
	for i: int in 240:
		await process_frame
	var menu: Node = current_scene.get_node(^"HUDLayer/Hud/GameMenu")
	if VariantCast.to_bool(menu.call(&"is_open")):
		menu.call(&"_close")
	paused = false
	_check_layers()
	_check_foot()
	_check_rich()
	await _check_hole()
	_check_overflow()
	_check_maths()
	await _check_casting()
	print("hardness_reserve_smoke: ", "OK" if _ok else "FALLA")
	quit(0 if _ok else 1)


## Cada capa pide más nivel y muerde menos que la de fuera.
func _check_layers() -> void:
	var layers: Array = _gs.get(&"LAYERS")
	for i: int in range(1, HEART + 1):
		var outer: CrystalLayerDef = layers[i - 1]
		var inner: CrystalLayerDef = layers[i]
		_check(
			inner.min_level > outer.min_level and inner.hardness > outer.hardness,
			(
				"%s es más dura que %s (nivel %d, x%.1f)"
				% [inner.id, outer.id, inner.min_level, inner.hardness]
			)
		)
		_check(
			inner.bite(inner.min_level - 1) == 0.0 and inner.bite(inner.min_level) > 0.0,
			(
				"%s rebota con nivel %d y cede con %d"
				% [inner.id, inner.min_level - 1, inner.min_level]
			)
		)
		_check(
			inner.bite(inner.full_level) > inner.bite(inner.min_level),
			"%s cede más cuanto más nivel" % inner.id
		)


## Los fragmentos de una capa más dura dan más maná, pero llenan igual el Pilón.
func _check_rich() -> void:
	var layers: Array = _gs.get(&"LAYERS")
	var pool: GDScript = load("res://crystal/shard_pool.gd")
	var chunk: ShardType = pool.get(&"CHUNK")
	var last: int = _gs.call(&"shard_value", chunk)
	for i: int in range(MANTLE, HEART + 1):
		var layer: CrystalLayerDef = layers[i]
		var rich: ShardType = pool.call(&"in_layer", chunk, i)
		var worth: int = _gs.call(&"shard_value", rich)
		_check(
			worth > last and rich.value == chunk.value,
			"%s: el mismo fragmento da %d de maná (antes %d)" % [layer.id, worth, last]
		)
		last = worth
	var heart: ShardType = pool.call(&"in_layer", chunk, HEART)
	_gs.call(&"collect_shard", chunk, Vector3.ZERO)
	_gs.call(&"collect_shard", heart, Vector3.ZERO)
	_check(_gs.call(&"take_for_delivery") == heart, "la bolsa recuerda de qué capa es cada uno")
	_check(_gs.call(&"take_for_delivery") == chunk, "y entrega primero el que más da")


## A ras de suelo el centro es tan duro como arriba: no se pasa por debajo del Manto.
func _check_foot() -> void:
	var crystal: Node3D = current_scene.get_node(^"WorldView/WorldViewport/MotherCrystal")
	var volume: CrystalVolume = crystal.get(&"volume")
	for x: float in [-30.0, 0.0, 30.0]:
		var layer: int = volume.layer_at(Vector3(x, 1.7, 0.0))
		_check(layer >= MANTLE, "a pie de suelo, a x = %d, capa %d" % [roundi(x), layer])


## Insistir en un punto con un hechizo de nivel 3 no abre un agujero de lado a lado.
func _check_hole() -> void:
	var crystal: Node3D = current_scene.get_node(^"WorldView/WorldViewport/MotherCrystal")
	var from := Vector3(0, 60, 110)
	var surf: Dictionary = crystal.call(&"surface_toward", from)
	var start: Vector3 = surf["position"]
	var axis: Vector3 = (start - from).normalized()
	var depth: float = 0.0
	var bounced: bool = false
	for i: int in EARLY_HITS:
		var r: Dictionary = _drill(crystal, from, axis)
		if r.is_empty():
			depth = INF  # lo ha atravesado
			break
		var at: Vector3 = r["position"]
		depth = maxf(depth, (at - start).dot(axis))
		var got: float = crystal.call(&"dig", at, r["normal"], EARLY_DAMAGE, true, 1.0, EARLY_LEVEL)
		if got < 0.0:
			bounced = true
			break
		await _remeshed(crystal)
	await _remeshed(crystal)
	_check(bounced, "el nivel %d acaba rebotando contra el Manto" % EARLY_LEVEL)
	_check(depth < EARLY_DEPTH, "y su agujero se queda en %.1f m" % depth)
	var end: Dictionary = _drill(crystal, from, axis)
	var layer: int = crystal.call(&"layer_under", end["position"], end["normal"])
	_check(layer == MANTLE, "en el fondo asoma el Manto")
	var deep: float = crystal.call(&"dig", end["position"], end["normal"], 400.0, true, 1.0, 8)
	_check(deep > 0.0, "con nivel 8 el Manto sí cede")


## Un golpe enorme en la Corteza no se lleva las capas de dentro como si fueran Corteza.
func _check_overflow() -> void:
	var crystal: Node3D = current_scene.get_node(^"WorldView/WorldViewport/MotherCrystal")
	var prog: Progression = _gs.get(&"progression")
	var surf: Dictionary = crystal.call(&"surface_toward", Vector3(110, 60, 0))
	var before: int = prog.essence
	crystal.call(&"dig", surf["position"], surf["normal"], 3_360_000.0, true, 1.0, 15)
	var gone: float = float(before - prog.essence) / float(prog.total_essence)
	_check(
		gone > 0.005 and gone < NUKE_MAX_RATIO,
		"un golpe de nivel 15 en la Corteza quita el %.1f %%" % (gone * 100.0)
	)


## Espera a que las mallas y colisiones del hueco estén al día.
func _remeshed(crystal: Node3D) -> void:
	var chunks: CrystalChunks = crystal.get(&"_chunks")
	while chunks.is_busy():
		await physics_frame
	await physics_frame
	await physics_frame


func _drill(crystal: Node3D, from: Vector3, axis: Vector3) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = crystal.get_world_3d().direct_space_state
	return space.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, from + axis * 220.0, 1 << 1)
	)


## Gastar, esperar y ampliar.
func _check_maths() -> void:
	var r := ManaReserve.new(100.0, 4.0, 1.0, 3.0)
	_check(r.spend(60.0) and is_equal_approx(r.value, 40.0), "lanzar gasta")
	_check(not r.spend(41.0) and is_equal_approx(r.value, 40.0), "si no llega, no gasta nada")
	r.tick(0.5)
	_check(is_equal_approx(r.value, 42.0) and not r.is_resting(), "vuelve poco a poco")
	r.tick(1.0)
	var before: float = r.value
	r.tick(1.0)
	_check(r.is_resting() and is_equal_approx(r.value - before, 12.0), "y el triple al descansar")
	r.resize(150.0, 5.0)
	_check(is_equal_approx(r.max_value, 150.0), "las mejoras la agrandan")
	r.tick(1000.0)
	_check(is_equal_approx(r.value, 150.0), "nunca pasa de su máximo")


## El mago de verdad: cada hechizo se cobra al salir y sin Reserva no sale.
func _check_casting() -> void:
	var player: Node = get_first_node_in_group(&"player")
	var caster: Node = player.call(&"get_caster")
	var reserve: ManaReserve = _gs.get(&"reserve")
	var events: Node = root.get_node(^"Events")
	events.connect(&"reserve_empty", func(cost: float) -> void: _starved.append(cost))
	var single: float = caster.call(&"single_cost", 0)
	_check(single > 0.0, "un hechizo suelto cuesta %.1f" % single)
	_check(
		reserve.max_value / single < 20.0,
		"la barra da para %.0f chispas seguidas" % (reserve.max_value / single)
	)
	var costliest: float = 0.0
	for recipe: SpellRecipe in caster.get(&"RECIPES"):
		if recipe.mana_cost > 0.0:
			costliest = maxf(costliest, caster.call(&"recipe_cost", recipe))
	_check(
		costliest > single * 5.0 and costliest <= reserve.max_value,
		"y el combinado más caro, %.0f de %.0f" % [costliest, reserve.max_value]
	)
	reserve.fill()
	var full: float = reserve.value
	caster.call(&"_cast_single", 0)
	_check(reserve.value < full, "lanzar de verdad baja la Reserva a %.1f" % reserve.value)
	await _check_panel(caster, reserve)
	reserve.value = 0.0
	caster.call(&"_starve", 5.0)
	await process_frame
	_check(_starved.size() == 1, "sin Reserva se avisa")
	_gs.call(&"emit_all")
	_check(is_equal_approx(reserve.ratio(), 1.0), "al cargar partida empieza llena")


## El panel del mago: la Reserva en números y el retrato que se enciende al cargar.
func _check_panel(caster: Node, reserve: ManaReserve) -> void:
	var loop: Node = current_scene.get_node(^"HUDLayer/Hud/Loop")
	loop.set(&"intro", true)
	var panel: Control = loop.get_node(^"Wizard")
	_check(not panel.visible, "dentro de la casucha el panel no se ve")
	loop.set(&"intro", false)
	_check(panel.visible, "y fuera sí")
	reserve.fill()
	await create_timer(1.0).timeout
	var value: Label = panel.get(&"_value")
	_check(value.text == "100", "enseña la Reserva (%s)" % value.text)
	_check(value.modulate.a < 0.01, "con la Reserva llena, sin número")
	caster.call(&"set_debug_level", 4)
	caster.set(&"_cooldown", PackedFloat32Array([0.0, 0.0]))
	var portrait: Node = panel.get_node(^"Portrait")
	_check(VariantCast.to_bool(caster.call(&"try_begin_combine")), "se juntan las manos")
	await create_timer(0.3).timeout
	_check(
		VariantCast.to_float(portrait.get(&"charge")) > 0.5, "al cargar se le encienden los ojos"
	)
	reserve.fill()
	caster.call(&"try_release_combine")
	await create_timer(0.1).timeout
	var ages: PackedFloat32Array = panel.get(&"_age")
	var flying: int = 0
	for age: float in ages:
		flying += 1 if age > 0.0 else 0
	caster.call(&"set_debug_level", 0)
	_check(flying > 0, "al lanzar, el maná sale volando (%d motas)" % flying)


func _check(cond: bool, what: String) -> void:
	print("  ", "ok  " if cond else "MAL ", what)
	if not cond:
		_ok = false
