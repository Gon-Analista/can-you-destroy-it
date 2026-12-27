class_name Horde
extends CritterHerd
## La horda del modo de defensa: el rebaño de bichos (`CritterHerd`: sus materiales, voces y
## reventones de caricatura) puesto a marchar contra el castillo. Aquí está el pool de `Foe`, las
## búsquedas que usan hechizos y torretas, los golpes al escudo y al cristal, los escupitajos y el
## maná que sueltan. Quién sale y cuándo lo decide `DayDirector`; lo que le pasa al mago cuando le
## pegan, `MageHurt`, y sus gruñidos y pisadas, `FoeVoices`.

signal foe_killed(foe: Foe)
signal foe_left(foe: Foe)

const FROST: ElementDef = preload("res://data/elements/frost.tres")
const EARTH: ElementDef = preload("res://data/elements/earth.tres")
const FOE_POOL: int = 128
const GLOBS: int = 18
const GLOB_SEC: float = 0.75
const BOULDER: PackedScene = preload("res://defense/models/engines.glb")
const TOON: Shader = preload("res://fx/toon.gdshader")
const SKIN: Shader = preload("res://defense/foe_toon.gdshader")
const HELMET_SFX: AudioStream = preload("res://audio/sfx/sfx_shard_break_02.ogg")
const LAUNCH_SFX: AudioStream = preload("res://audio/sfx/sfx_titan_swing_01.ogg")
const LAND_SFX: AudioStream = preload("res://audio/sfx/sfx_titan_punch_01.ogg")
const FIRE_SFX: AudioStream = preload("res://audio/sfx/sfx_titan_burst_01.ogg")
const BOOM_SFX: AudioStream = preload("res://audio/sfx/sfx_hit_fire_02.ogg")
## Estallido de un bomba: al castillo y, si lo revienta el mago lejos de ella, a los suyos (en
## vidas de un gelatín).
const BOMB_TO_FOES: float = 1.6
const SPREAD_EVERY: int = 3
## Para no comparar a todos con todos: calles de tantos metros en las que se reparten.
const CELL: float = 5.0
const CELLS: int = 18
const ROCKS: int = 4
const ROCK_SEC: float = 1.7
## A qué altura del escudo dan los peñascos y el fuego.
const ROCK_Y: float = 9.0
const BREATH_Y: float = 7.0
const SCRAPS: int = 4
const SCRAP_SEC: float = 1.3
## Hasta dónde empuja al mago la caída del Rey (m).
const SLAM_R: float = 15.0
const WARD_UP_SFX: AudioStream = preload("res://audio/sfx/sfx_ward_up_01.ogg")
const WARD_TAKES: int = 3
const WARD_SFX: String = "res://audio/sfx/sfx_ward_%s_%02d.ogg"
## Cada cuánto (s) se recuerda qué elemento rompe el escudo si se le pega con otro.
const WARD_HINT_SEC: float = 14.0
const BREATH_TICK: float = 0.25
## Meterse a menos de esto (m) del chorro del dragón quema.
const BREATH_R: float = 2.8
## Desde qué escala tiembla el suelo al pisar, y un escupitajo que cae a menos de esto (m) da.
const HEAVY: float = 2.0
const SPIT_R: float = 1.7
const BOULDER_SCALE: float = 1.6
## Cuerpos de cada especie que se dejan hechos (uno por fotograma, sin tirones): los jefes, uno.
const BODIES_READY: int = 9


class Glob:
	extends RefCounted
	var mesh: MeshInstance3D
	var from: Vector3
	var to: Vector3
	var t: float = -1.0
	var damage: float = 0.0
	var at_keep: bool = false
	## Va a por el mago: lo que le quita y lo que lo empuja (0 = va contra el castillo).
	var claw: float = 0.0
	var push: float = 0.0
	var sec: float = GLOB_SEC
	var arc: float = 2.6


## Una armadura rota, por los aires.
class Scrap:
	extends RefCounted
	var mesh: MeshInstance3D
	var vel: Vector3
	var t: float = -1.0


var target: HordeTarget
var fort: Fortress
var cfg: DefenseConfig
var run: DefenseRun
var motes: ManaMotes
var mage: MageHurt
var cries: FoeVoices
## La piel de los de la horda (`body_material` es la de los trozos que sueltan).
var foe_material: ShaderMaterial
var day_hp: float = 6.0
var day_damage: float = 1.0
## Maná por unidad de peso (el del día entre lo que pesa su horda).
var mana_per_weight: float = 1.0

## Por debajo de esta parte de su vida, revientan (sueño Último suspiro; a los gigantes no).
var execute_at: float = 0.0
## Vida que hoy le han quitado a la horda los hechizos y el castillo (torretas, runas y sueños).
var mage_share: float = 0.0
var castle_share: float = 0.0

var _foes: Array[Foe] = []
var _alive: Array[Foe] = []
## Los que andan por cada calle del campo, y los jefes, que ocupan varias.
var _cells: Array[Array] = []
var _giants: Array[Foe] = []
var _ash: GPUParticles3D
var _globs: Array[Glob] = []
var _rocks: Array[Glob] = []
var _scraps: Array[Scrap] = []
var _breath: FireBreath
var _last_breath: float = -10.0
var _tick_i: int = 0
var _mana_rest: float = 0.0
## Cuerpos libres de cada especie.
var _bodies: Dictionary[CritterDef, Array] = {}
var _to_build: Array[CritterDef] = []
## Los elementos de los escudos de hoy.
var _ward_elements: Array[StringName] = []
var _ward_next: int = 0
var _ward_hint_at: float = -INF
var _ward_ping_at: float = -INF
var _ward_bounce: AudioStreamRandomizer
var _ward_break: AudioStreamRandomizer
var _ward_crack: AudioStreamRandomizer


func bind(p_target: HordeTarget, p_fort: Fortress, p_cfg: DefenseConfig, p_run: DefenseRun) -> void:
	target = p_target
	fort = p_fort
	cfg = p_cfg
	run = p_run


func _ready() -> void:
	_instance = self
	ambient = false
	add_to_group(&"critter_herd")
	_rng.randomize()
	_build_materials()
	# Vienen a contraluz: que se les vea la cara.
	body_material.set_shader_parameter("self_light", 0.52)
	foe_material = ShaderMaterial.new()
	foe_material.shader = SKIN
	foe_material.set_shader_parameter("self_light", 0.52)
	voices = CritterVoices.new()
	voices.name = "Voices"
	add_child(voices)
	gore = CritterGore.new()
	gore.name = "Gore"
	add_child(gore)
	gore.setup(config, voices, self)
	_hd = HdImpact.new()
	_hd.name = "HdImpact"
	_hd.pool_size = 4
	add_child(_hd)
	_fx = ImpactFx.new()
	_fx.name = "ImpactFx"
	_fx.pool_size = 6
	add_child(_fx)
	motes = ManaMotes.new()
	motes.name = "ManaMotes"
	add_child(motes)
	mage = MageHurt.new()
	mage.name = "MageHurt"
	add_child(mage)
	cries = FoeVoices.new()
	cries.name = "Cries"
	add_child(cries)
	for i: int in FOE_POOL:
		var f := Foe.new()
		f.name = "Foe%d" % i
		add_child(f)
		f.setup(self, i)
		_foes.append(f)
		_critters.append(f)
	for i: int in CELLS:
		_cells.append([])
	for i: int in GLOBS:
		_globs.append(_make_glob())
	var stone := ShaderMaterial.new()
	stone.shader = TOON
	for i: int in ROCKS:
		var g := Glob.new()
		g.mesh = ModelKit.add(self, BOULDER, &"Boulder", stone)
		g.mesh.top_level = true
		g.mesh.visible = false
		g.mesh.scale *= BOULDER_SCALE
		g.sec = ROCK_SEC
		g.arc = 13.0
		_rocks.append(g)
	for i: int in SCRAPS:
		var s := Scrap.new()
		s.mesh = MeshInstance3D.new()
		s.mesh.material_override = foe_material
		s.mesh.top_level = true
		s.mesh.visible = false
		add_child(s.mesh)
		_scraps.append(s)
	_ward_bounce = _ward_pool("bounce")
	_ward_crack = _ward_pool("crack")
	_ward_break = _ward_pool("break")
	_breath = FireBreath.new()
	_breath.name = "FireBreath"
	add_child(_breath)


func _process(delta: float) -> void:
	_now += delta
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam:
		_cam_pos = cam.global_position
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	if _player:
		_player_pos = _player.global_position
	mage.player = _player as Player
	cries.listener = _cam_pos
	_build_one()
	_refresh()
	_tick_i += 1
	for i: int in _foes.size():
		var f: Foe = _foes[i]
		if f.state == Critter.State.HIDDEN:
			continue
		if (i + _tick_i) % SPREAD_EVERY == 0 and f.is_alive():
			f.set_spread(_push_apart(f))
		f.tick(delta, _cam_pos, _player_pos, i + _tick_i)
	_tick_globs(delta)
	_tick_scraps(delta)


# --- Cuerpos --------------------------------------------------------------------------------


## Los que hacen falta para el día `day`, ya hechos cuando salgan (los de los días siguientes, no).
func _order_bodies(day: int) -> void:
	_to_build.clear()
	for d: FoeDef in cfg.foes:
		if d.first_day > day:
			continue
		var free: Array = _bodies.get(d.critter, [])
		var have: int = free.size()
		for i: int in range(have, 1 if d.is_boss else BODIES_READY):
			_to_build.append(d.critter)


func _build_one() -> void:
	if not _to_build.is_empty():
		var def: CritterDef = _to_build.pop_back()
		give_body(_new_body(def))


func _new_body(def: CritterDef) -> FoeBody:
	var b := FoeBody.new()
	b.name = String(def.id).capitalize()
	b.setup(def, foe_material)
	return b


## Un cuerpo de esa especie, listo para colgar.
func take_body(def: CritterDef) -> FoeBody:
	var free: Array = _bodies.get(def, [])
	if free.is_empty():
		return _new_body(def)
	var b: FoeBody = free.pop_back()
	return b


func give_body(b: FoeBody) -> void:
	b.show_bones(false)
	if not _bodies.has(b.def):
		_bodies[b.def] = []
	_bodies[b.def].append(b)


func _exit_tree() -> void:
	super()
	for free: Array in _bodies.values():
		for b: FoeBody in free:
			b.free()
	_bodies.clear()


func _refresh() -> void:
	_alive.clear()
	_giants.clear()
	for c: Array in _cells:
		c.clear()
	for f: Foe in _foes:
		if f.is_alive():
			_alive.append(f)
			if f.foe.is_boss:
				_giants.append(f)
			else:
				_cells[_cell(f.global_position.x)].append(f)


static func _cell(x: float) -> int:
	return clampi(floori(x / CELL) + CELLS / 2, 0, CELLS - 1)


# --- Quién hay ------------------------------------------------------------------------------


## Los que siguen en pie.
func standing() -> Array[Foe]:
	var out: Array[Foe] = []
	for f: Foe in _foes:
		if f.is_alive():
			out.append(f)
	return out


func count_alive() -> int:
	return standing().size()


func has_room() -> bool:
	if count_alive() >= cfg.max_alive:
		return false
	return _free_foe() != null


func player_position() -> Vector3:
	return _player_pos


## Los que pilla un golpe de radio `radius`, del más cercano al más lejano.
func foes_near(at: Vector3, radius: float) -> Array[Foe]:
	var out: Array[Foe] = []
	var dist: Dictionary[Foe, float] = {}
	for f: Foe in _foes:
		if f.is_alive():
			var d: float = f.center().distance_to(at) - f.body_radius()
			if d <= radius:
				dist[f] = d
				out.append(f)
	out.sort_custom(func(a: Foe, b: Foe) -> bool: return dist[a] < dist[b])
	return out


func nearest(at: Vector3, radius: float) -> Foe:
	var best: Foe = null
	var best_d: float = radius
	for f: Foe in _foes:
		if f.is_alive():
			var d: float = f.center().distance_to(at) - f.body_radius()
			if d < best_d:
				best_d = d
				best = f
	return best


# --- Salir ----------------------------------------------------------------------------------


func start_day(day: int, plan: WavePlan) -> void:
	execute_at = run.dream(&"execute", 0.0)
	day_hp = cfg.foe_hp(day) / cfg.crowd
	day_damage = pow(cfg.foe_damage_growth, float(day - 1)) / cfg.crowd
	_order_bodies(day)
	_ward_elements = FoeWard.elements_for(cfg, day, FoeWard.owned_elements())
	_ward_next = 0
	_ward_hint_at = -INF
	mana_per_weight = float(cfg.day_mana(day)) / maxf(plan.total_weight, 1.0)
	_mana_rest = 0.0
	mage_share = 0.0
	castle_share = 0.0


func _free_foe() -> Foe:
	for f: Foe in _foes:
		if f.state == Critter.State.HIDDEN:
			return f
	return null


## Sale por la calle `x` del campo. `group`: los que salen juntos llevan el escudo del mismo
## elemento (-1 = el que toque). Los sueltos culebrean y, si ven al mago, van a por él.
func send(
	def: FoeDef, x: float, z: float = FortLayout.SPAWN_Z, group: int = -1, stray: bool = false
) -> Foe:
	var f: Foe = _free_foe()
	if f == null:
		return null
	var hp: float = day_hp * def.hp * (cfg.crowd if def.is_boss else 1.0)
	f.march(def, x, maxf(1.0, hp), Vector3(x, 0.0, z), stray)
	ward_up(f, group)
	if def.is_boss:
		cries.play(f, FoeVoices.Kind.CALL, true)
	return f


## Se acabó el día (o el castillo): los que quedan revientan solos o se esconden.
func clear(loud: bool) -> void:
	for f: Foe in _foes:
		if f.is_alive() and loud:
			f.expire(Critter.Flavor.ARCANE)
		elif f.state != Critter.State.HIDDEN:
			f.hide_now()
	for g: Glob in _globs + _rocks:
		g.t = -1.0
		g.mesh.visible = false


## No se pisan: se apartan de los que tienen pegados.
func _push_apart(f: Foe) -> Vector3:
	var p: Vector3 = f.global_position
	var out: Vector3 = _apart_from(f, _giants)
	var c: int = _cell(p.x)
	for i: int in range(maxi(c - 1, 0), mini(c + 1, CELLS - 1) + 1):
		out += _apart_from(f, _cells[i])
	if f.stray or FortLayout.gap(p) < 9.0:
		return out.limit_length(2.5)
	# De marcha, sobre todo hacia los lados: empujar hacia delante aceleraba a los de cabeza.
	return Vector3(out.x, 0.0, out.z * 0.25).limit_length(2.5)


func _apart_from(f: Foe, list: Array) -> Vector3:
	var out := Vector3.ZERO
	var p: Vector3 = f.global_position
	var r: float = f.body_radius() + 0.1
	for o: Foe in list:
		var dz: float = p.z - o.global_position.z
		var gap: float = r + o.body_radius()
		if absf(dz) >= gap or o == f:
			continue
		var d := Vector3(p.x - o.global_position.x, 0.0, dz)
		var l2: float = d.length_squared()
		if l2 >= gap * gap or not o.is_alive():
			continue
		if o.at_the_crystal() != f.at_the_crystal() or o.flying() != f.flying():
			continue
		var l: float = sqrt(l2)
		if l < 0.05:
			d = Vector3(_rng.randf_range(-1, 1), 0.0, _rng.randf_range(-1, 1))
			l = maxf(d.length(), 0.1)
		out += d / l * (gap - l) * 3.0
	return out


# --- Los golpes de los hechizos -------------------------------------------------------------


## Los bichos del valle se quedaban los hechizos; aquí los reparte el `HordeTarget`.
func on_spell_arrived(_hit: SpellHit, _collider: Object) -> bool:
	return false


func frighten(at: Vector3, radius: float) -> void:
	for f: Foe in _alive:
		if f.global_position.distance_to(at) < radius + 3.0:
			f._kick_pupils(0.6)


static func _tier(el: ElementDef, level: int) -> SpellTier:
	el.ensure_levels()
	return el.tiers[clampi(level, 1, el.tiers.size()) - 1]


func count_damage(n: int) -> void:
	target.dealt += n


## Vida que ha perdido la horda hoy: la que quitan los hechizos y la que quita el castillo.
func tally(lost: float, castle: bool) -> void:
	if castle:
		castle_share += lost
	else:
		mage_share += lost
		GameState.reserve.refund(cfg.reserve_per_foe * lost / maxf(day_hp * cfg.crowd, 1.0))


## Qué parte del daño de hoy es del mago (0..1).
func mage_ratio() -> float:
	return mage_share / maxf(mage_share + castle_share, 0.001)


## La armadura salta por los aires.
func armor_off(f: Foe, armor: MeshInstance3D) -> void:
	AudioDirector.play_sfx(HELMET_SFX, -6.0, 0.8)
	_fx.play(f.center() + Vector3.UP * 0.5, Vector3.UP, _tier(SPARK, 5), false, 0.6)
	for s: Scrap in _scraps:
		if s.t >= 0.0:
			continue
		s.t = 0.0
		s.mesh.mesh = armor.mesh
		s.mesh.global_transform = armor.global_transform
		s.mesh.visible = true
		s.vel = f.global_basis.z * 4.0 + Vector3(_rng.randf_range(-2, 2), 8.5, 0.0)
		return


func _tick_scraps(delta: float) -> void:
	for s: Scrap in _scraps:
		if s.t < 0.0:
			continue
		s.t += delta / SCRAP_SEC
		s.vel.y -= 20.0 * delta
		s.mesh.global_position += s.vel * delta
		s.mesh.rotate_x(delta * 7.0)
		s.mesh.rotate_z(delta * 3.0)
		if s.t >= 1.0:
			s.t = -1.0
			s.mesh.visible = false


# --- Los escudos ----------------------------------------------------------------------------


func _ward_pool(kind: String) -> AudioStreamRandomizer:
	var takes: Array[AudioStream] = []
	for i: int in WARD_TAKES:
		takes.append(load(WARD_SFX % [kind, i + 1]) as AudioStream)
	return SoundTakes.pool(takes, 1.08, 1.0)


## Los elementos de los escudos de hoy (para el marcador y los tests).
func ward_elements() -> Array[StringName]:
	return _ward_elements


## El escudo de `f`, si su papel lo lleva a estas alturas. `group` decide de qué elemento.
func ward_up(f: Foe, group: int = -1) -> void:
	if run and f.foe.ward > 0 and run.day >= f.foe.ward_day:
		_give_ward(f, f.foe.ward, group)


func _give_ward(f: Foe, hits: int, group: int = -1) -> void:
	if _ward_elements.is_empty():
		_ward_elements = FoeWard.elements_for(cfg, run.day, FoeWard.owned_elements())
	if group < 0:
		group = _ward_next
		_ward_next += 1
	f.ward.wrap(f, _ward_elements[group % _ward_elements.size()], hits)


## El que más falta le hace un escudo cerca del chamán `f`: el que más pesa de los que no llevan.
func ward_friend(f: Foe) -> Foe:
	var best: Foe = null
	for o: Foe in _alive:
		if o == f or not o.is_alive() or o.ward.is_up() or o.foe.is_boss or o.foe.bless_sec > 0.0:
			continue
		if o.global_position.distance_to(f.global_position) > cfg.bless_radius:
			continue
		if best == null or o.foe.weight > best.foe.weight:
			best = o
	return best


## El chamán descarga: un rayo del báculo a uno de los suyos, y ya lleva escudo.
func bless(f: Foe) -> void:
	var pal: Foe = ward_friend(f)
	if pal == null:
		return
	_give_ward(pal, f.foe.bless_ward)
	var col: Color = FoeWard.element_def(pal.ward.element).color
	target.draw_bolt(f.shell.sling_at(), pal.center(), 0.16, col * 1.8, 0.4)
	if pal.center().distance_to(_player_pos) < FoeVoices.FAR:
		AudioDirector.play_sfx(WARD_UP_SFX, -8.0, _rng.randf_range(0.95, 1.08))


## Lo que le quita a `f` que le revienten el escudo encima (a un jefe, casi nada).
func shatter(f: Foe, castle: bool) -> float:
	var dmg: float = minf(f.max_hp * cfg.ward_break_share * f.foe.control, f.hp - 1.0)
	tally(maxf(dmg, 0.0), castle)
	return maxf(dmg, 0.0)


## Le han dado al escudo de `f`: suena, se ve y, si era con otro elemento, se avisa de cuál toca.
func ward_struck(f: Foe, what: FoeWard.Result, castle: bool) -> void:
	var broke: bool = what == FoeWard.Result.BROKEN
	if castle and not broke:
		return
	if broke:
		var el: ElementDef = FoeWard.element_def(f.ward.element)
		el.ensure_levels()
		AudioDirector.play_sfx(_ward_break, -3.0 if f.foe.is_boss else -7.0)
		_hd.play(f.center(), Vector3.UP, el.tiers[4], false, true, 0.7 * sqrt(f.foe.scale))
		ScreenDistortion.shock(f.center(), 3.0 + f.body_radius() * 2.0, 0.35, 0.4)
		_shake(0.3 if f.foe.is_boss else 0.1)
	elif _now - _ward_ping_at > 0.07:
		_ward_ping_at = _now
		AudioDirector.play_sfx(
			_ward_crack if what == FoeWard.Result.CRACKED else _ward_bounce, -8.0
		)
	if castle:
		return
	if what != FoeWard.Result.BOUNCED:
		GameState.reserve.refund(cfg.ward_refund)
	elif _now - _ward_hint_at > WARD_HINT_SEC:
		_ward_hint_at = _now
		var need: ElementDef = FoeWard.element_def(f.ward.element)
		var text: String = tr("ESE ESCUDO SÓLO LO ROMPE: %s  ·  Q / E CAMBIAN DE ELEMENTO")
		Events.hint.emit(text % tr(need.display_name).to_upper(), need.color)


func on_killed(f: Foe) -> void:
	run.kills += 1
	foe_killed.emit(f)


# --- Los golpes de la horda -----------------------------------------------------------------


## Lo que pega hoy `f`: los del montón se lo reparten, los jefes no.
func _bite(f: Foe) -> float:
	return f.foe.damage * day_damage * (cfg.crowd if f.foe.is_boss else 1.0)


## `f` descarga su golpe: contra el escudo o, si ya lo ha pasado, contra el cristal.
func strike(f: Foe, at_keep: bool) -> void:
	var dmg: float = _bite(f)
	if f.foe.attack == FoeDef.Attack.SPIT:
		_spit(f, dmg, at_keep)
		return
	if f.foe.attack == FoeDef.Attack.THROW:
		_hurl(f, dmg, at_keep)
		return
	var at: Vector3 = f.center() - f.global_basis.z * f.body_radius()
	_deal(dmg, at_keep, at)
	var thorns: float = run.dream(&"thorns", 0.0)
	if thorns > 0.0 and not at_keep:
		fort.smite(f, thorns * fort.hand_damage, Critter.Flavor.GOO, &"", f.global_basis.z)
	if f.foe.attack == FoeDef.Attack.SLAM:
		_slam_down(f)
	elif f.foe.is_boss and f.is_alive():
		stomp(f, 1.0)


## `at` sólo dice desde dónde: el golpe se ve en el escudo o en el cristal.
func _deal(dmg: float, at_keep: bool, at: Vector3) -> void:
	if at_keep:
		fort.hurt_keep(dmg, FortLayout.CRYSTAL)
	else:
		var y: float = clampf(at.y, 0.6, FortLayout.DOME_H * 0.8)
		fort.hurt_shield(dmg, FortLayout.dome_point(at, y))


## El Rey cae a plomo: una onda en la hierba que levanta al mago si está fuera, cerca.
func _slam_down(f: Foe) -> void:
	var at: Vector3 = f.global_position
	stomp(f, 1.2)
	AudioDirector.play_sfx(LAND_SFX, -2.0, 0.7)
	ScreenDistortion.shock(at + Vector3.UP * 0.5, SLAM_R, 0.6, 0.6)
	_hd.play(at + Vector3.UP * 0.4, Vector3.UP, _tier(EARTH, 6), false, true, 0.8, ImpactStyle.ROCK)
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0
		dust(at + Vector3(cos(a), 0.05, sin(a)) * f.body_radius() * 1.4, 1.2)
	var d: Vector3 = _player_pos - at
	if _exposed() and d.y < 1.5 and Vector2(d.x, d.z).length() < SLAM_R:
		mage.hit(at, f.foe.claw_push, f.foe.claw_damage)


## El escudo no tapa al mago (de lo que viene de fuera).
func _exposed() -> bool:
	return not fort.shelters(_player_pos)


## La catapulta de la torre andante.
func _hurl(f: Foe, dmg: float, at_keep: bool) -> void:
	for g: Glob in _rocks:
		if g.t >= 0.0:
			continue
		g.t = 0.0
		g.from = f.shell.sling_at()
		g.damage = dmg
		g.at_keep = at_keep
		g.to = FortLayout.CRYSTAL if at_keep else FortLayout.dome_point(f.global_position, ROCK_Y)
		g.mesh.global_position = g.from
		g.mesh.visible = true
		AudioDirector.play_sfx(LAUNCH_SFX, -4.0, 0.8)
		return


## El dragón coge aire: se oye y se ve venir.
func inhale(f: Foe) -> void:
	voices.play(CritterVoices.Kind.INFLATE, f.center(), 6.0, 0.35)


## El chorro de fuego, mientras dura: repartido en mordiscos pequeños.
func breathe(f: Foe, at_keep: bool, first: bool) -> void:
	var from: Vector3 = f.shell.mouth_at()
	var to: Vector3 = FortLayout.dome_point(f.global_position, BREATH_Y)
	if at_keep:
		to = FortLayout.CRYSTAL
	_breath.pour(from, to, get_process_delta_time())
	if first:
		AudioDirector.play_sfx(FIRE_SFX, -2.0, 0.85)
		_last_breath = _now
	_shake(0.02)
	if _now - _last_breath < BREATH_TICK:
		return
	_last_breath = _now
	var share: float = BREATH_TICK / (f.foe.swing_sec * 0.58)
	_deal(_bite(f) * share, at_keep, to)
	# Meterse en el chorro es mala idea.
	var near: Vector3 = Geometry3D.get_closest_point_to_segment(_player_pos + Vector3.UP, from, to)
	if _exposed() and near.distance_to(_player_pos + Vector3.UP) < BREATH_R:
		mage.hit(from, f.foe.claw_push, f.foe.claw_damage)


## Cada cuarto de vida: bramido, torretas mudas un momento y los suyos que acuden.
func boss_roar(f: Foe) -> void:
	cries.play(f, FoeVoices.Kind.CALL, true)
	ScreenDistortion.shock(f.center(), 16.0, 0.5, 0.7)
	_shake(0.5)
	if f.foe.roar_sec > 0.0:
		fort.hush_turrets(f.foe.roar_sec)
	var pal: FoeDef = cfg.foe(f.foe.minions) if f.foe.minions != &"" else null
	if pal == null:
		return
	var at: Vector3 = f.global_position
	for i: int in f.foe.minion_count:
		var x: float = at.x + (float(i) - float(f.foe.minion_count - 1) * 0.5) * 2.6
		x = clampf(x, -FortLayout.FIELD_HALF, FortLayout.FIELD_HALF)
		var m: Foe = send(pal, x, maxf(at.z + 1.5, FortLayout.DOME_D + 4.0))
		if m == null:
			return
		# No sueltan maná: así no renta dejar vivo al jefe.
		m.spent = true
		dust(m.global_position, 0.8)


func _spit(f: Foe, dmg: float, at_keep: bool) -> void:
	for g: Glob in _globs:
		if g.t >= 0.0:
			continue
		g.t = 0.0
		g.claw = 0.0
		g.from = f.shell.mouth_at()
		if at_keep:
			g.to = FortLayout.CRYSTAL + Vector3.UP * _rng.randf_range(-2.0, 1.5)
		else:
			g.to = FortLayout.dome_point(
				f.global_position + Vector3.RIGHT * _rng.randf_range(-2.0, 2.0),
				_rng.randf_range(1.5, 6.0)
			)
		g.damage = dmg
		g.at_keep = at_keep
		g.mesh.visible = true
		(g.mesh.material_override as StandardMaterial3D).albedo_color = f.def.goo_color
		voices.play(CritterVoices.Kind.SNEEZE, g.from, -4.0, f.def.voice_pitch)
		return


## Le escupe al mago adonde está ahora: el que se mueve, lo esquiva.
func spit_at(f: Foe, player: Vector3) -> void:
	for g: Glob in _globs:
		if g.t >= 0.0:
			continue
		g.t = 0.0
		g.from = f.shell.mouth_at()
		g.to = player + Vector3.UP * 0.9
		g.claw = f.foe.claw_damage
		g.push = f.foe.claw_push
		g.mesh.visible = true
		(g.mesh.material_override as StandardMaterial3D).albedo_color = f.def.goo_color
		voices.play(CritterVoices.Kind.SNEEZE, g.from, -2.0, f.def.voice_pitch)
		return


func _make_glob() -> Glob:
	var g := Glob.new()
	g.mesh = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.32
	s.height = 0.64
	s.radial_segments = 12
	s.rings = 6
	g.mesh.mesh = s
	var m := StandardMaterial3D.new()
	m.roughness = 0.3
	m.emission_enabled = true
	m.emission = Color(0.12, 0.2, 0.05)
	g.mesh.material_override = m
	g.mesh.visible = false
	g.mesh.top_level = true
	add_child(g.mesh)
	return g


func _tick_globs(delta: float) -> void:
	for g: Glob in _rocks:
		if g.t < 0.0:
			continue
		_fly(g, delta)
		g.mesh.rotate_x(delta * 4.0)
		if g.t >= 1.0:
			g.t = -1.0
			g.mesh.visible = false
			AudioDirector.play_sfx(LAND_SFX, -3.0, 0.9)
			_hd.play(g.to, Vector3.UP, _tier(EARTH, 7), false, true, 1.1, ImpactStyle.ROCK)
			_shake(0.25)
			_deal(g.damage, g.at_keep, g.to)
	for g: Glob in _globs:
		if g.t < 0.0:
			continue
		_fly(g, delta)
		g.mesh.scale = Vector3(1.0, 1.0 + 0.3 * sin(g.t * 20.0), 1.0)
		if g.t >= 1.0:
			g.t = -1.0
			g.mesh.visible = false
			voices.play(CritterVoices.Kind.SPLORCH, g.to, -8.0, 1.5)
			if g.claw > 0.0:
				if _exposed() and g.to.distance_to(_player_pos + Vector3.UP * 0.9) < SPIT_R:
					mage.hit(g.from, g.push, g.claw)
				continue
			_deal(g.damage, g.at_keep, g.to)


func _fly(g: Glob, delta: float) -> void:
	g.t += delta / g.sec
	g.mesh.global_position = g.from.lerp(g.to, g.t) + Vector3.UP * sin(g.t * PI) * g.arc


## Las pisadas: todos suenan; los grandes levantan polvo y, los gigantes, hacen temblar el suelo.
func stomp(f: Foe, power: float = 0.35) -> void:
	var d: float = f.global_position.distance_to(_player_pos)
	cries.step(f, d)
	if f.foe.scale < HEAVY or d > 90.0 or (d > 45.0 and not f.foe.is_boss):
		return
	dust(f.global_position + Vector3.UP * 0.2, minf(f.foe.scale * 0.6, 4.0))
	if f.foe.is_boss and d < 60.0:
		_shake(power * (1.0 - d / 60.0) * 0.5)


func _shake(amount: float) -> void:
	var cam: Camera3D = (_player as Player).get_camera() if _player is Player else null
	if cam is CameraRig:
		(cam as CameraRig).add_trauma(amount)


# --- Reventar -------------------------------------------------------------------------------


func burst(c: Critter) -> void:
	var f: Foe = c as Foe
	var at: Vector3 = f.center()
	var gore_on: bool = Settings.cartoon_gore
	gore.burst(f, gore_on)
	var pitch: float = f.def.voice_pitch * _rng.randf_range(0.9, 1.12) / sqrt(f.foe.scale)
	cries.play(f, FoeVoices.Kind.HURT, true)
	voices.play(
		CritterVoices.Kind.SPLORCH if gore_on else CritterVoices.Kind.CONFETTI, at, -1.0, pitch
	)
	if f.foe.attack == FoeDef.Attack.BLAST:
		_explode(f, at)
	if f.foe.is_boss:
		_fx.play(at, Vector3.UP, _tier(SPARK, 12), true, 2.0)
		_hd.play(at, Vector3.UP, _tier(SPARK, 10), true, true, 2.4, ImpactStyle.FIRE)
		HitStop.trigger(get_tree(), 0.16)
		_shake(0.8)
	if not f.spent:
		_pay(f, at)
	f.hide_now()
	Events.critter_popped.emit(at, f.def.id)
	foe_left.emit(f)
	if f.by_player and not f.spent:
		_count_pop(f.def)
		if _now - _last_stop > 0.3:
			_last_stop = _now
			_shake(0.1)


## El rayo del cañón le quita `amount`; el que cae se va en ceniza de luz, sin trozos.
func disintegrate(f: Foe, amount: float) -> void:
	var at: Vector3 = f.center()
	count_damage(f.vaporize(amount))
	if f.hp > 0.0 or f.state != Critter.State.DOOMED or f.foe.is_boss:
		return
	_ashes(at, f.body_radius())
	if not f.spent:
		_pay(f, at)
	f.hide_now()
	Events.critter_popped.emit(at, f.def.id)
	foe_left.emit(f)
	popped += 1


## Un solo emisor para todos: el rayo se lleva a decenas a la vez.
func _ashes(at: Vector3, r: float) -> void:
	if _ash == null:
		_ash = HdFx.sparks(
			900,
			1.5,
			0.26,
			PackedColorArray([Color(2.4, 2.0, 3.0), Color("#b06bff"), Color("#5ad7ff")])
		)
		_ash.one_shot = false
		_ash.emitting = false
		_ash.top_level = true
		_ash.lifetime = 1.2
		_ash.visibility_aabb = AABB(Vector3(-60, -10, -20), Vector3(120, 60, 180))
		(_ash.process_material as ParticleProcessMaterial).gravity = Vector3.UP * 5.0
		add_child(_ash)
	for i: int in clampi(roundi(10.0 * r), 8, 26):
		var d := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
		var v := Vector3(d.x * 3.0, 3.0 + absf(d.y) * 6.0, d.z * 3.0 + 5.0)
		_ash.emit_particle(
			Transform3D(Basis.IDENTITY, at + d * r),
			v,
			Color.WHITE,
			Color.WHITE,
			GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY
		)


## El maná del día se reparte por lo que pesa cada uno; los picos pasan al siguiente.
func _pay(f: Foe, at: Vector3) -> void:
	var worth: float = f.foe.weight * f.bounty * mana_per_weight * run.dream(&"mana") + _mana_rest
	var whole: int = floori(worth)
	_mana_rest = worth - float(whole)
	if whole > 0:
		motes.drop(at, whole, 8 if f.foe.is_boss else 1)


## La cuenta de reventados es de la otra partida; aquí sólo el combo.
func _count_pop(_def: CritterDef) -> void:
	popped += 1


## La bomba: al escudo o al cristal si llegó; a los suyos, siempre (reventarla lejos es media
## oleada).
func _explode(f: Foe, at: Vector3) -> void:
	_hd.play(at, Vector3.UP, _tier(SPARK, 7), false, true, 1.3, ImpactStyle.FIRE)
	_fx.play(at, Vector3.UP, _tier(SPARK, 7), false, 1.4)
	AudioDirector.play_sfx(BOOM_SFX, -4.0, _rng.randf_range(0.8, 0.95))
	_shake(0.25)
	var at_keep: bool = f.at_the_crystal()
	var gap: float = FortLayout.gap(f.global_position)
	if at_keep or (fort.shield_up() and gap > 0.0 and gap < f.foe.blast_radius + 1.0):
		_deal(_bite(f) * (1.0 if f.spent else 0.5), at_keep, at)
	for o: Foe in foes_near(at, f.foe.blast_radius):
		var got: int = o.hurt(
			day_hp * BOMB_TO_FOES, Critter.Flavor.FIRE, &"spark", true, o.center() - at, f.by_castle
		)
		count_damage(got)
		if got > 0:
			Events.crystal_burned.emit(got, o.center() + Vector3.UP * 0.4)


## El impacto de una torreta o de una runa del castillo.
func puff(at: Vector3, kind: TurretDef.Kind, splash: float) -> void:
	var big: bool = splash > 0.0
	match kind:
		TurretDef.Kind.EMBER:
			_fx.play(at, Vector3.UP, _tier(SPARK, 4), false, 0.5)
		TurretDef.Kind.FROST:
			_hd.play(at, Vector3.UP, _tier(FROST, 5), false, false, 0.7, ImpactStyle.ICE)
		_:
			_hd.play(at, Vector3.UP, _tier(EARTH, 6), false, big, 0.35 * splash, ImpactStyle.ROCK)
			dust(at, splash * 0.5)


func warm_up(at: Vector3) -> void:
	var f: Foe = _free_foe()
	if f == null:
		return
	f.march(cfg.foes[0], at.x, 1.0, Vector3(at.x, 0.0, at.z))
	f.state = Critter.State.STARTLED
	gore.warm_up(at, f)
	_fx.play(at, Vector3.UP, _tier(SPARK, 1), false)
	_hd.play(at, Vector3.UP, _tier(SPARK, 1), false, true)
	get_tree().create_timer(0.4).timeout.connect(f.hide_now)
