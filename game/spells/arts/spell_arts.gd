class_name SpellArts
extends Node3D
## Las Artes del mago (ver `ArtDef`): cada una con su tecla, su recarga y su coste. Hijo de
## `SpellCaster`: recibe el ratón antes que él y que la cámara, así un Arte que se está
## canalizando se queda con los clics y la mirada. Aquí están el único punto de cobro (`_charge`),
## el tiempo parado (`HitStop.set_world`) y la fábrica de golpes (`make_hit`) de todas.

const DEFS: Array[ArtDef] = [
	preload("res://data/arts/solar_forge.tres"),
	preload("res://data/arts/frost_dragon.tres"),
	preload("res://data/arts/constellation.tres"),
	preload("res://data/arts/dimensional_cut.tres"),
	preload("res://data/arts/stone_titan.tres"),
	preload("res://data/arts/hurricane_eye.tres"),
]
const READY_SFX: AudioStream = preload("res://audio/sfx/sfx_art_ready_01.ogg")
const DENY_SFX: AudioStream = preload("res://audio/sfx/sfx_spark_fizzle_01.ogg")
const STOP_SFX: AudioStream = preload("res://audio/sfx/sfx_time_stop_01.ogg")
const RESUME_SFX: AudioStream = preload("res://audio/sfx/sfx_time_resume_01.ogg")
## Lo que crece un Arte por nivel además de su elemento: lo mismo que ganan las combinaciones con
## su Potencia, para que siempre valga unas cuantas.
const LEVEL_GROWTH: float = 1.1

var caster: SpellCaster
var camera: Camera3D:
	get:
		return caster.camera
var hands: WizardHands:
	get:
		return caster.hands
## Depuración (modo dios y capturas): sin recarga ni coste.
var free_cast: bool = false
## El estallido de las bombas (nivel 13 en adelante), de las Artes y de los combinados.
var nuke: NukeBlast
## El cielo, la luz y los remates de las Artes.
var stage: ArtStage

var _arts: Array[SpellArt] = []
var _cooldown: PackedFloat32Array = PackedFloat32Array()
var _active: SpellArt
## Lo que ha costado el Arte en curso.
var _paid: float = 0.0
var _veil: TimeVeil
var _by_input: bool = false


func setup(p_caster: SpellCaster) -> void:
	caster = p_caster
	top_level = true
	_veil = TimeVeil.new()
	_veil.name = "TimeVeil"
	add_child(_veil)
	nuke = NukeBlast.new()
	nuke.name = "NukeBlast"
	add_child(nuke)
	stage = ArtStage.new()
	stage.name = "ArtStage"
	stage.arts = self
	add_child(stage)
	for d: ArtDef in DEFS:
		var a: SpellArt = (load(d.script_path) as GDScript).new()
		a.name = String(d.id).to_pascal_case()
		a.def = d
		a.arts = self
		add_child(a)
		_arts.append(a)
	_cooldown.resize(DEFS.size())
	Events.menu_opened.connect(cancel)
	Events.grimoire_opened.connect(cancel)


func _exit_tree() -> void:
	HitStop.set_world(1.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _by_input:
		cancel()


# --- Estado (HUD, tests) -------------------------------------------------------------------------


func is_channeling() -> bool:
	return _active != null


func active() -> SpellArt:
	return _active


func art(id: StringName) -> SpellArt:
	for a: SpellArt in _arts:
		if a.def.id == id:
			return a
	return null


func is_known(d: ArtDef) -> bool:
	return free_cast or GameState.progression.get_level(d.unlock_upgrade) > 0


## Segundos que faltan para poder repetir el Arte `i` y fracción de la recarga (1 = recién usada).
func cooldown_left(i: int) -> float:
	return _cooldown[i]


func cooldown_ratio(i: int) -> float:
	return clampf(_cooldown[i] / maxf(DEFS[i].cooldown_sec, 0.01), 0.0, 1.0)


## Lo que gasta de la Reserva: como mucho la barra entera, para que recién aprendida se pueda usar.
func cost_of(d: ArtDef) -> float:
	return (
		0.0
		if free_cast
		else minf(
			GameState.BALANCE.mana_cost(d.mana_cost, level_of(d)), GameState.reserve.max_value
		)
	)


## Nivel (1..15) de un Arte: el de la Potencia de su elemento.
func level_of(d: ArtDef) -> int:
	return caster.element_level(d.element)


# --- Entrada -------------------------------------------------------------------------------------


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	for i: int in DEFS.size():
		if not event.is_action_pressed(DEFS[i].action):
			continue
		if _active == _arts[i]:
			finish()
		elif _active == null:
			try_begin(i, true)
		get_viewport().set_input_as_handled()
		return
	if _active and _active.input(event):
		get_viewport().set_input_as_handled()


## Empieza el Arte `i` si se conoce, está lista y se puede pagar. Devuelve si empezó.
func try_begin(i: int, by_input: bool = false) -> bool:
	var d: ArtDef = DEFS[i]
	if _active or not is_known(d):
		return false
	if _cooldown[i] > 0.0:
		AudioDirector.play_sfx(DENY_SFX, -10.0, 0.9)
		Events.cast_denied.emit(d.action)
		Events.hint.emit("%s: %d S" % [tr(d.display_name).to_upper(), ceili(_cooldown[i])], d.color)
		return false
	var a: SpellArt = _arts[i]
	a.level = level_of(d)
	a.elapsed = 0.0
	if not a.begin():
		return false
	if not _charge(d):
		a.cancel()
		AudioDirector.play_sfx(DENY_SFX, -6.0, 0.7)
		return false
	_by_input = by_input
	_active = a
	caster.hush()
	if not a.is_waiting():
		AudioDirector.play_sfx(d.begin_sfx, 0.0, 1.0, AudioDirector.VALLEY_BUS)
	if d.world_scale < 1.0:
		AudioDirector.play_sfx(STOP_SFX, -5.0)
		HitStop.set_world(d.world_scale)
		_veil.stop_time(d.color, 1.0 if d.world_scale < 0.05 else 0.6)
		# Los tweens van con el tiempo del juego: el fundido se mide en segundos reales.
		AudioDirector.muffle_music(true, 0.25 * Engine.time_scale)
	# Las que se canalizan llevan sus instrucciones junto a la mira (ArtSlots).
	var text: String = tr(d.display_name).to_upper()
	if d.channel_sec < 1.0:
		text += ": " + tr(d.how)
	Events.hint.emit(text, d.color)
	GameState.progression.spells_cast += 1
	return true


## Único punto de cobro de las Artes.
func _charge(d: ArtDef) -> bool:
	_paid = 0.0
	if free_cast:
		return true
	var cost: float = cost_of(d)
	if GameState.reserve.spend(cost):
		_paid = cost
		return true
	Events.reserve_empty.emit(cost_of(d))
	return false


## Termina la canalización en curso y la suelta.
func finish() -> void:
	if _active == null:
		return
	if _active.is_waiting():
		cancel()
		return
	var a: SpellArt = _active
	_end()
	if not free_cast:
		_cooldown[_arts.find(a)] = a.def.cooldown_sec * GameState.stat(&"cooldown_mult", 1.0)
	a.release()


## La deshace (menú, foco perdido): vuelve pronto, pero lo pagado no se devuelve, salvo que aún no
## se hubiera puesto en marcha.
func cancel() -> void:
	if _active == null:
		return
	var a: SpellArt = _active
	_end()
	if a.is_waiting():
		GameState.reserve.refund(_paid)
	elif not free_cast:
		_cooldown[_arts.find(a)] = 3.0
	a.cancel()


func _end() -> void:
	var d: ArtDef = _active.def
	_active = null
	if d.world_scale < 1.0:
		HitStop.set_world(1.0)
		_veil.resume_time()
		AudioDirector.play_sfx(RESUME_SFX, -3.0)
		AudioDirector.muffle_music(false, 0.6)


func _process(delta: float) -> void:
	var dt: float = HitStop.real(delta)
	for i: int in _cooldown.size():
		if _cooldown[i] > 0.0:
			_cooldown[i] -= delta
			if _cooldown[i] <= 0.0:
				_cooldown[i] = 0.0
				AudioDirector.play_sfx(READY_SFX, -8.0)
	if _active == null:
		return
	if not _active.is_waiting():
		_active.elapsed += dt
	if not _active.channel(dt) or _active.elapsed >= _active.def.channel_sec:
		finish()


## Lo que queda de la canalización (1 = recién empezada).
func time_left_ratio() -> float:
	return 1.0 - clampf(_active.elapsed / _active.def.channel_sec, 0.0, 1.0) if _active else 0.0


# --- Para las Artes ------------------------------------------------------------------------------


func crystal() -> MotherCrystal:
	return get_tree().get_first_node_in_group(&"mother_crystal") as MotherCrystal


func aim() -> Dictionary:
	return caster.aim_point()


## Lo que hay debajo de un punto del aire (el cristal o el suelo), como el resultado de `aim`: ahí
## cae un Arte lanzado mirando al cielo.
func landing(from: Vector3) -> Dictionary:
	var r: Dictionary = cast_ray(from, from + Vector3.DOWN * 400.0)
	if not r.is_empty():
		return r
	var at := Vector3(from.x, Valley.ground_height(from.x, from.z), from.z)
	return {"position": at, "normal": Vector3.UP, "collider": null}


func circles() -> MagicCircles:
	return caster.circles()


## Rayo contra el cristal (y el suelo). {} si no da en nada.
func cast_ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | (1 << 1))
	return get_world_3d().direct_space_state.intersect_ray(q)


## Daño total de un Arte bien hecho a nivel `level` (se reparte entre sus golpes).
func full_damage(d: ArtDef, level: int) -> float:
	var damage: float = 1.0
	for el: ElementDef in SpellCaster.ELEMENTS:
		if el.id == d.element:
			damage = float(el.tiers[clampi(level, 1, el.tiers.size()) - 1].damage)
	var bonus: float = ChargeStages.full_bonus(
		level, GameState.BALANCE.full_charge_bonus_by_level, 1.0
	)
	return maxf(1.0, damage) * 2.0 * d.strength(level) * bonus * pow(LEVEL_GROWTH, float(level - 1))


## Golpe de un Arte: `share` del daño total. `minor`: sin congelado ni toma de cine.
func make_hit(a: SpellArt, at: Vector3, normal: Vector3, share: float, minor: bool) -> SpellHit:
	var d: ArtDef = a.def
	var hit := SpellHit.new()
	hit.recipe = d.recipe
	hit.tier = d.recipe.tier
	hit.element = d.element
	hit.level = a.level
	hit.apotheosis = a.level >= ElementDef.APOTHEOSIS_LEVEL and not minor
	hit.minor = minor
	hit.position = at
	hit.normal = normal if normal.length_squared() > 0.01 else Vector3.UP
	hit.direction = -hit.normal
	hit.damage = maxi(1, roundi(full_damage(d, a.level) * share))
	# El golpe grande crece con el nivel; los menores, algo menos.
	var grow: float = float(a.level - 1) / 14.0
	hit.fx_scale = lerpf(0.7, 1.1, grow) if minor else lerpf(1.2, 2.4, grow)
	return hit


## Golpea lo que haya: el cristal, o el suelo (onda y marca). En la defensa del castillo un golpe en
## el suelo también pilla a la horda que tenga encima.
func strike(hit: SpellHit, collider: Object) -> void:
	var c: MotherCrystal = crystal()
	if c and (is_crystal(collider) or not c.cleaves()):
		c.guide_art(hit)
		c.receive_hit(hit)
	else:
		WorldReactions.ground_hit(hit)


static func is_crystal(collider: Object) -> bool:
	return collider is Node and (collider as Node).has_meta(&"mother_crystal")


## Arranca cristal sin golpe (ni destello ni número): lo que hay entre los golpes de un Arte.
func dig(a: SpellArt, at: Vector3, normal: Vector3, share: float) -> void:
	var c: MotherCrystal = crystal()
	if c:
		c.dig(at, normal, maxf(1.0, full_damage(a.def, a.level) * share), true, 1.0, a.level)


## Lo mismo, con el resultado de `aim` o `cast_ray` (puede venir vacío).
static func on_crystal(ray: Dictionary) -> bool:
	if ray.is_empty():
		return false
	var collider: Object = ray["collider"]
	return is_crystal(collider)


func shake(amount: float) -> void:
	if camera is CameraRig:
		(camera as CameraRig).add_trauma(amount)


## Pantalla de carga: todos los efectos de las Artes, una vez.
func warm_up(at: Vector3) -> void:
	for a: SpellArt in _arts:
		a.warm_up(at)
	nuke.warm_up(at)
	stage.warm_up(at)
