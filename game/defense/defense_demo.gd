class_name DefenseDemo
extends Node
## Modo demo del castillo (sólo debug, con `--autoplay`), para capturas y para medir el equilibrio:
## --day=N empieza la noche antes del día N; --stone=N, --mana=N; --up=id:nivel,...; --levels=N;
## --discover=a,b; --turrets=0,1,2,3,-1,-1[:nivel] torretas ya puestas; --shield=N y --traps=N
## niveles; --cannon=N el del cañón; --dreams=id:nivel,...; --go duerme y elige solo; --bot juega
## solo (compra, construye, dispara) y escribe cómo va cada día; --bot-weak=x dispara x veces más
## despacio; --days=N sale tras N días; --speed=N acelera; --warp=x,y,z --yaw= --pitch= cámara fija;
## --time=0..1 la hora; --foes=id:n,... saca esos bichos a --foes-at m del castillo (con --go, al
## empezar el día); --shot=ruta:s guarda la pantalla a los s segundos (se puede repetir); --blind
## sólo dibuja para esas capturas; --film=carpeta:de:a graba en JPG cada fotograma entre esos
## segundos (con --fixed-fps); --quit=s sale; --hold=s carga y suelta combinados; --dream-open
## enseña los sueños.

## Cada cuánto suelta el bot un combinado (s).
const COMBO_EVERY: float = 3.0
## Lo que tarda en cambiar de elemento cuando un escudo pide otro (s).
const SWAP_SEC: float = 0.9

var game: Defense
var player: Player
var hud: Hud
var clock: DayNight

var _bot: bool = false
var _weak: float = 1.0
var _days_left: int = 999
var _fire_t: float = 0.0
var _charge_t: float = 0.0
var _combo_t: float = 0.0
var _side: int = 0
var _swap_t: float = SWAP_SEC
var _night_t: float = 0.0
var _was: Defense.Phase = Defense.Phase.NIGHT
var _go: bool = false
var _fixed: bool = false
var _day_t: float = 0.0
var _shots: Array[Vector2] = []
var _stand := Vector3.ZERO
var _yaw: float = 0.0
var _line: String = ""
var _line_at: float = 60.0
var _film_dir: String = ""
var _film: Vector2 = Vector2(INF, INF)
var _filmed: int = 0
var _paths: PackedStringArray = []
var _real: float = 0.0
var _hold_time: float = -1.0
var _leaks: float = 1.0
var _speed: float = 1.0
var _blind: bool = false
var _quit_at: float = INF
## Lo que lleva yendo a levantar el escudo.
var _walk_t: float = 0.0


## Antes de montar la escena: la partida que pidan los argumentos.
static func prepare(run: DefenseRun, _cfg: DefenseConfig, args: PackedStringArray) -> void:
	var p: Progression = GameState.progression
	for a: String in args:
		var v: String = a.get_slice("=", 1)
		if a.begins_with("--day="):
			run.day = maxi(1, int(v))
		elif a.begins_with("--stone="):
			run.stone = int(v)
		elif a.begins_with("--mana="):
			p.mana = int(v)
		elif a.begins_with("--levels="):
			for node: UpgradeNode in GameState.UPGRADES:
				if not p.banned.has(node.id):
					p.upgrade_levels[node.id] = mini(int(v), node.get_max_level())
		elif a.begins_with("--up="):
			for pair: String in v.split(","):
				p.upgrade_levels[StringName(pair.get_slice(":", 0))] = int(pair.get_slice(":", 1))
		elif a.begins_with("--discover="):
			for id: String in v.split(","):
				p.discover_recipe(StringName(id))
		elif a.begins_with("--turrets="):
			var types: PackedStringArray = v.get_slice(":", 0).split(",")
			var level: int = int(v.get_slice(":", 1)) if v.contains(":") else 1
			for i: int in mini(types.size(), DefenseRun.TURRETS):
				run.turret_types[i] = int(types[i])
				run.turret_levels[i] = level if int(types[i]) >= 0 else 0
		elif a.begins_with("--shield="):
			run.shield_level = int(v)
		elif a.begins_with("--traps="):
			run.trap_levels.fill(int(v))
		elif a.begins_with("--cannon="):
			run.cannon_level = int(v)
		elif a.begins_with("--dreams="):
			for pair: String in v.split(","):
				run.dreams[StringName(pair.get_slice(":", 0))] = int(pair.get_slice(":", 1))


func setup(p_game: Defense, p_player: Player, p_hud: Hud, p_clock: DayNight) -> void:
	game = p_game
	player = p_player
	hud = p_hud
	clock = p_clock


func _ready() -> void:
	hud.force_captured_look = true
	var foes_at: float = 60.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--foes-at="):
			foes_at = float(a.get_slice("=", 1))
	for a: String in OS.get_cmdline_user_args():
		var v: String = a.get_slice("=", 1)
		if a == "--bot":
			_bot = true
			_go = true
		elif a == "--go":
			_go = true
		elif a.begins_with("--bot-weak="):
			_weak = float(v)
		elif a.begins_with("--days="):
			_days_left = int(v)
		elif a.begins_with("--speed="):
			_speed = float(v)
			HitStop.base_scale = _speed
		elif a.begins_with("--hold="):
			_hold_time = float(v)
		elif a.begins_with("--warp="):
			var p: PackedStringArray = v.split(",")
			_fixed = true
			_stand = Vector3(float(p[0]), float(p[1]), float(p[2]))
			player.global_position = _stand
		elif a.begins_with("--yaw="):
			_yaw = deg_to_rad(float(v))
			player.rotation.y = _yaw
		elif a.begins_with("--pitch="):
			(player.get_node(^"Head") as Node3D).rotation.x = deg_to_rad(float(v))
		elif a.begins_with("--time="):
			clock.time_of_day = float(v)
			game._sun_to(float(v), 0.0)
		elif a == "--blind":
			_blind = true
		elif a.begins_with("--foes="):
			_line = v
			_line_at = foes_at
			if not OS.get_cmdline_user_args().has("--go"):
				game.horde.start_day.call_deferred(
					game.run.day, WavePlan.build(game.cfg, game.run.day)
				)
				_line_up.call_deferred(v, foes_at)
		elif a.begins_with("--shot="):
			_paths.append(v.get_slice(":", 0))
			_shots.append(Vector2(float(v.get_slice(":", 1)), 0.0))
		elif a.begins_with("--film="):
			_film_dir = v.get_slice(":", 0)
			_film = Vector2(float(v.get_slice(":", 1)), float(v.get_slice(":", 2)))
			_quit_at = _film.y
			_blind = true
		elif a.begins_with("--quit="):
			_quit_at = float(v)
		elif a == "--dream-open":
			get_tree().create_timer(3.0).timeout.connect(game.sleep)


## Los bichos pedidos, en filas de lado a lado del campo.
func _line_up(spec: String, at_z: float) -> void:
	var k: int = 0
	for part: String in spec.split(","):
		var def: FoeDef = game.cfg.foe(StringName(part.get_slice(":", 0)))
		for i: int in int(part.get_slice(":", 1)):
			var x: float = 0.0 if def.is_boss else -24.0 + fmod(float(k) * 3.4, 48.0)
			game.horde.send(def, x, at_z + floorf(float(k) / 14.0) * 3.2)
			k += 1


func _process(delta: float) -> void:
	if LoadingCover.current == null:
		_real += delta / maxf(Engine.time_scale, 0.001)
	if _real > _quit_at:
		get_tree().quit()
	if _blind:
		# Sólo se dibuja justo antes de cada captura (sin tarjeta gráfica, dibujar es lo lento).
		var draw: bool = _real < 0.3 or LoadingCover.current != null
		for s: Vector2 in _shots:
			draw = draw or (s.y == 0.0 and s.x - _real < 0.4)
		draw = draw or _real >= _film.x - 0.3
		RenderingServer.render_loop_enabled = draw
	for i: int in _shots.size():
		if _shots[i].y == 0.0 and _real >= _shots[i].x:
			_shots[i].y = 1.0
			_shoot.call_deferred(_paths[i])
	if _real >= _film.x:
		_shoot.call_deferred("%s/%05d.jpg" % [_film_dir, _filmed])
		_filmed += 1
	if game.phase != _was:
		_changed()
	match game.phase:
		Defense.Phase.NIGHT:
			_night_t += delta
			if _go and _night_t > 1.5 and LoadingCover.current == null:
				if _bot:
					_shop()
				_night_t = -999.0
				game.sleep()
		Defense.Phase.DREAM:
			if _go and game.dreams.is_open and game.dreams._t > 0.8:
				game.dreams.pick(0)
		Defense.Phase.DAY:
			_day_t += delta
			_leaks = minf(_leaks, game.fort.keep_ratio())
			if _bot or _hold_time >= 0.0:
				_fight(delta)


func _shoot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if path.ends_with(".jpg"):
		img.save_jpg(path, 0.92)
	else:
		img.save_png(path)


func _changed() -> void:
	var run: DefenseRun = game.run
	if game.phase == Defense.Phase.DAY:
		_day_t = 0.0
		if _fixed:
			# Al dormir se vuelve a la alcoba.
			player.global_position = _stand
			player.rotation.y = _yaw
		if _line != "":
			_line_up(_line, _line_at)
		_leaks = 1.0
	if _was == Defense.Phase.DAY:
		print(
			(
				"DIA %d %s en %.0f s  cristal %.0f%%  escudo %d%%  mano %d  mana %d  piedra %d  mago %.0f%%"
				% [
					run.day - int(game.phase == Defense.Phase.DUSK),
					"GANADO" if game.phase == Defense.Phase.DUSK else "PERDIDO",
					_day_t,
					_leaks * 100.0,
					roundi(game.fort.shield.ratio() * 100.0),
					roundi(game.fort.hand_damage),
					GameState.progression.mana,
					run.stone,
					game.horde.mage_ratio() * 100.0
				]
			)
		)
		_days_left -= 1
		if _days_left <= 0:
			get_tree().quit()
	if game.phase == Defense.Phase.NIGHT:
		_night_t = 0.0
	_was = game.phase


# --- El bot ---------------------------------------------------------------------------------


## Compra como quien gasta de lo barato a lo caro y reparte la piedra entre lo que usa.
func _shop() -> void:
	var p: Progression = GameState.progression
	for guard: int in 200:
		var best: UpgradeNode = null
		var best_cost: float = INF
		for u: UpgradeNode in GameState.UPGRADES:
			if p.banned.has(u.id) or p.purchase_block(u) != &"" or u.pays_with_tears():
				continue
			var id: String = String(u.id)
			var want: float = 1.0
			if id.ends_with("_size") or id.begins_with("levitation") or id == "free_flight":
				want = 6.0
			elif id.begins_with("art_"):
				want = 3.0
			var cost: float = float(u.cost_for_level(p.get_level(u.id))) * want
			if cost < best_cost:
				best_cost = cost
				best = u
		if best == null or not GameState.buy_upgrade(best):
			break
	var run: DefenseRun = game.run
	var order: Array[int] = [2, 3, 1, 4, 0, 5]
	var types: Array[int] = [1, 3, 0, 2, 1, 0]
	for guard: int in 60:
		var spent: int = run.stone
		for i: int in order:
			if run.turret_levels[i] * 2 <= guard:
				run.upgrade_turret(i, types[i])
		if run.shield_level <= guard:
			run.upgrade_shield()
		if run.keep_level * 3 <= guard:
			run.upgrade_keep()
		if run.cannon_level * 3 < guard:
			run.upgrade_cannon()
		if run.stone == spent and guard > 8:
			break
	game.fort.refresh()
	_pick_hands()


func _post(danger: Foe) -> Vector3:
	var p: Vector3 = danger.global_position
	if danger.at_the_crystal() or (danger.flying() and danger.at_keep()):
		return Vector3(-p.x, 0.0, -p.z).normalized() * 5.4 + Vector3.UP * (FortLayout.KEEP_H + 0.2)
	# Asomado al pretil de fuera, en el hueco entre torres que le pille más cerca; si ya han
	# entrado, al borde de dentro.
	var x: float = clampf(p.x * 0.7, -13.0, 13.0)
	if absf(absf(x) - 7.5) < 4.2:
		x = signf(x) * (3.3 if absf(x) < 7.5 else 12.2)
	var z: float = FortLayout.WALL_Z + (-1.6 if FortLayout.inside_by(p) > 0.0 else 1.0)
	return Vector3(x, FortLayout.WALK_Y + 0.05, z)


## El cañón, cuando hay un buen montón a tiro (o un jefe): lo barre de lado a lado. True mientras
## está subido.
func _use_cannon() -> bool:
	var gun: FortCannon = game.fort.cannon
	if gun.busy():
		var sum := Vector3.ZERO
		var n: float = 0.0
		for f: Foe in game.horde.standing():
			var w: float = 6.0 if f.foe.is_boss else 1.0
			sum += f.global_position * w
			n += w
		if n > 0.0:
			var to: Vector3 = sum / n - player.get_camera().global_position
			var sweep: float = (
				sin(gun._t * 2.6) * 0.45 if gun.state == FortCannon.State.FIRE else 0.0
			)
			player.rotation.y = atan2(-to.x, -to.z) + sweep
			(player.get_node(^"Head") as Node3D).rotation.x = -0.16
		return true
	if not gun.ready_to_fire() or game.horde.count_alive() < mini(24 + game.run.day * 2, 46):
		return false
	return gun.operate()


## Las dos mejores manos distintas.
func _pick_hands() -> void:
	var caster: SpellCaster = player.get_caster()
	var list: Array[Vector2i] = []
	for i: int in SpellCaster.ELEMENTS.size():
		var el: ElementDef = SpellCaster.ELEMENTS[i]
		if caster.is_unlocked(el):
			el.ensure_levels()
			var lv: int = clampi(caster.element_level(el.id), 1, el.tiers.size())
			list.append(Vector2i(el.tiers[lv - 1].damage, i))
	list.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x > b.x)
	caster.hand_element[0] = list[0].y
	caster.hand_element[1] = list[mini(1, list.size() - 1)].y
	caster.set_tier(caster.tier_index)


## En el adarve del lado que más peligra (o en la azotea, si ya han subido), disparando al que más
## cerca está de hacer daño.
func _fight(delta: float) -> void:
	if _bot and _use_cannon():
		return
	var danger: Foe = null
	var best: float = INF
	for f: Foe in game.horde.standing():
		var k: float = f.left_to_go() - (10.0 if f.foe.is_boss else 0.0)
		if k < best:
			best = k
			danger = f
	if danger == null:
		return
	if not _fixed:
		player.global_position = _post(danger)
		player.velocity = Vector3.ZERO
		if game.run.stone >= game.cfg.rebuild_cost and not game.fort.shield_up():
			_walk_t += delta
			# Lo que tarda una persona en bajar al patio.
			if _walk_t > 4.0 and game.run.pay(game.cfg.rebuild_cost):
				_walk_t = 0.0
				game.fort.rebuild_shield()
	var eye: Vector3 = player.get_camera().global_position
	var to: Vector3 = danger.center() - eye
	player.rotation.y = lerp_angle(player.rotation.y, atan2(-to.x, -to.z), minf(delta * 9.0, 1.0))
	var head: Node3D = player.get_node(^"Head")
	head.rotation.x = lerpf(
		head.rotation.x, atan2(to.y, Vector2(to.x, to.z).length()), minf(delta * 9.0, 1.0)
	)
	var caster: SpellCaster = player.get_caster()
	if caster.is_combining():
		_charge_t += delta
		if _charge_t > (_hold_time if _hold_time > 0.0 else 1.1):
			caster.try_release_combine()
			_fire_t = 0.25 * _weak
		return
	if _bot and danger.ward.is_up():
		_answer(caster, danger.ward.element)
	_fire_t -= delta
	_combo_t -= delta
	if _fire_t > 0.0:
		return
	if _combo_t <= 0.0 and GameState.reserve.ratio() > 0.45 and caster.recipe_for_hands() != null:
		# Con maná de sobra, un combinado: se espera a tener libres las dos manos.
		if caster.try_begin_combine():
			_charge_t = 0.0
			_combo_t = COMBO_EVERY * sqrt(_weak)
		return
	_fire_t = 0.16 * _weak
	var side: int = _side % 2
	if _bot and danger.ward.is_up():
		# Contra un escudo, sólo la mano que lo rompe.
		for s: int in 2:
			if caster.element_of(s).id == danger.ward.element:
				side = s
	caster.try_cast(side)
	_side += 1


## El escudo que tiene delante pide `id`: si no lo lleva, lo pone en la izquierda (al rato: a una
## persona también le cuesta).
func _answer(caster: SpellCaster, id: StringName) -> void:
	if caster.element_of(0).id == id or caster.element_of(1).id == id:
		_swap_t = SWAP_SEC
		return
	_swap_t -= get_process_delta_time()
	if _swap_t > 0.0:
		return
	_swap_t = SWAP_SEC
	for i: int in SpellCaster.ELEMENTS.size():
		if SpellCaster.ELEMENTS[i].id == id:
			caster.hand_element[0] = i
	caster.set_tier(caster.tier_index)
