class_name Defense
extends Node3D
## El modo de defensa: "Defiende el castillo". De día la horda baja de frente por el
## desfiladero y el mago la para a hechizos desde la muralla (y con el cañón, una vez); de noche se
## repara todo, se gastan la piedra (obras, con F en su sitio; también de día) y el maná (las
## estrellas del Grimorio), se duerme y se elige un sueño. Quince días y, si se quiere, los que
## vengan después.
##
## Ésta es la escena entera (valle, castillo, mago y HUD) y el director de la partida: pasa de la
## noche al sueño, al día y al resumen. Las reglas viven aparte y se prueban solas (`DefenseRun`,
## `WavePlan`); el guardado también (`DefenseSave`).

enum Phase { NIGHT, DREAM, DAY, DUSK, FALLEN }

const MUSIC_LAYERS: Array[AudioStream] = Main.MUSIC_LAYERS
const DAWN_TIME: float = 0.31
const DUSK_TIME: float = 0.735
const NIGHT_TIME: float = 0.93
const DAWN_SFX: AudioStream = preload("res://audio/sfx/sfx_bells_peal_01.ogg")
const WIN_SFX: AudioStream = preload("res://audio/sfx/sfx_rank_up_02.ogg")
const TRIUMPH_SFX: AudioStream = preload("res://audio/sfx/sfx_rank_up_05.ogg")
const LOSE_SFX: AudioStream = preload("res://audio/sfx/sfx_titan_crumble_01.ogg")
const WARN_SFX: AudioStream = preload("res://audio/sfx/sfx_resonant_hit_01.ogg")
const BREAK_CARE_SEC: float = 12.0
const C_WARN := Color("#ff8a6a")

## Partida nueva aunque haya una guardada.
var fresh: bool = false
var run: DefenseRun
var cfg: DefenseConfig = DefenseSave.CONFIG
var phase: Phase = Phase.NIGHT
var fort: Fortress
var horde: Horde
var target: HordeTarget
var director: DayDirector
var sites: FortSites
var marker: DefenseHud
var dreams: DreamScreen
var sheet: DaySheet

var _day_night: DayNight
var _sky_life: SkyLife
var _render_camera: PixelSnapCamera
var _time_to: float = NIGHT_TIME
var _time_speed: float = 0.1
var _plan: WavePlan
var _mana_at_dawn: int = 0
var _kills_at_dawn: int = 0
var _shield_warned: float = -99.0
var _keep_warned: float = -99.0
var _t: float = 0.0
var _lesson: FirstNight
var _cinema: SpellCinema
## Lo que pesaban los que ya han caído hoy.
var _slain: float = 0.0

@onready var _world: SubViewport = $WorldView/WorldViewport
@onready var _sun: DirectionalLight3D = $WorldView/WorldViewport/Sun
@onready var _player: Player = $WorldView/WorldViewport/Player
@onready var _hud: Hud = $HUDLayer/Hud
@onready var _magic: MagicLayer = $MagicView


func _enter_tree() -> void:
	# Antes de que nadie (mago, HUD) lea la partida: la del castillo ocupa el sitio de la otra.
	var args: PackedStringArray = OS.get_cmdline_user_args()
	run = DefenseSave.begin(fresh, not args.has("--autoplay"))
	if OS.is_debug_build():
		DefenseDemo.prepare(run, cfg, args)
		DefenseSave.sync_progress()


func _exit_tree() -> void:
	DefenseSave.save()
	DefenseSave.end()


func _ready() -> void:
	_magic.bind(_player.get_camera())
	_setup_render_camera()
	_build_fx()
	_build_castle()
	_build_sky()
	_build_hud()
	_player.global_position = FortLayout.WAKE
	_player.rotation.y = PI
	AudioDirector.play_music(MUSIC_LAYERS, 1)
	GameState.emit_all()
	_connect_all()
	_go_night(true)
	if OS.is_debug_build() and OS.get_cmdline_user_args().has("--autoplay"):
		var demo := DefenseDemo.new()
		demo.name = "Demo"
		demo.setup(self, _player, _hud, _day_night)
		add_child(demo)
	_warm_up()


# --- Montaje --------------------------------------------------------------------------------


## Como en `Main`: el valle se dibuja con una cámara aparte que gira en pasos de un píxel.
func _setup_render_camera() -> void:
	var snap := PixelSnapCamera.new()
	snap.name = "RenderCamera"
	snap.setup(_player.get_camera(), $WorldView as CanvasItem)
	var comp := Compositor.new()
	comp.compositor_effects = [WorldDepthCopy.new()]
	snap.compositor = comp
	_world.add_child(snap)
	_render_camera = snap
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--detail="):
			Settings.world_detail = clampi(a.trim_prefix("--detail=").to_int(), 0, 2)
	_apply_world_detail()
	Settings.changed.connect(_apply_world_detail)


## Opciones > Detalle del valle (ver `Main._apply_world_detail`).
func _apply_world_detail() -> void:
	var res: Vector2i = Settings.world_resolution()
	var view: SubViewportContainer = $WorldView
	if _world.size == res and not view.stretch:
		return
	view.stretch = false
	_world.size = res
	_world.size_2d_override = Vector2i(640, 360)
	_world.size_2d_override_stretch = true
	_world.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.size = Vector2(res)
	view.scale = Vector2(640.0 / float(res.x), 360.0 / float(res.y))
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if _render_camera != null:
		_render_camera.set_low_res(Vector2(res))


func _build_fx() -> void:
	var cinema := SpellCinema.new()
	cinema.name = "SpellCinema"
	cinema.camera = _player.get_camera()
	cinema.hands = _player.get_caster().hands
	cinema.caster = _player.get_caster()
	add_child(cinema)
	_cinema = cinema
	move_child(cinema, $HUDLayer.get_index())
	var distortion := ScreenDistortion.new()
	distortion.name = "ScreenDistortion"
	distortion.setup($WorldView as CanvasItem, _player.get_camera())
	add_child(distortion)
	var reactions := WorldReactions.new()
	reactions.name = "WorldReactions"
	_world.add_child(reactions)
	var aftermath := SpellAftermath.new()
	aftermath.name = "SpellAftermath"
	_world.add_child(aftermath)


func _build_castle() -> void:
	target = HordeTarget.new()
	target.name = "HordeTarget"
	horde = Horde.new()
	horde.name = "Horde"
	fort = Fortress.new()
	fort.name = "Fortress"
	target.setup(horde, cfg)
	horde.bind(target, fort, cfg, run)
	fort.bind(run, cfg, target, horde)
	_world.add_child(target)
	_world.add_child(fort)
	_world.add_child(horde)
	# El suelo también para los hechizos (y las ondas que corren por él).
	var ground: StaticBody3D = _world.get_node(^"Valley/GroundBody")
	ground.collision_layer |= 1 << 1
	ground.set_meta(&"mother_crystal", target)
	director = DayDirector.new()
	director.name = "DayDirector"
	director.horde = horde
	director.fort = fort
	director.cfg = cfg
	director.run = run
	add_child(director)
	fort.bell.bind(director)
	fort.cannon.bind(_player, _cinema)
	sites = FortSites.new()
	sites.name = "FortSites"
	sites.setup(run, cfg, fort, _player)
	add_child(sites)
	_lesson = FirstNight.new()
	_lesson.name = "FirstNight"
	_lesson.setup(self, _player)
	_world.add_child(_lesson)


func _build_sky() -> void:
	_day_night = DayNight.new()
	_day_night.name = "DayNight"
	_world.add_child(_day_night)
	var env: Environment = (_world.get_node(^"WorldEnvironment") as WorldEnvironment).environment
	_day_night.setup(_sun, env)
	# El sol lo mueve la batalla, no el reloj.
	_day_night.day_length_sec = 1.0e9
	_day_night.time_of_day = NIGHT_TIME
	var haze := VolumetricHaze.new()
	haze.name = "VolumetricHaze"
	_world.add_child(haze)
	haze.setup(env, _day_night)
	var fireflies := Fireflies.new()
	fireflies.name = "Fireflies"
	_world.add_child(fireflies)
	_sky_life = SkyLife.new()
	_sky_life.name = "SkyLife"
	_world.add_child(_sky_life)
	_sky_life.setup(_player, _day_night, env)


func _build_hud() -> void:
	_hud.bind(_player.get_camera(), _player.get_caster())
	_hud.enter_defense()
	marker = DefenseHud.new()
	marker.name = "DefenseHud"
	marker.run = run
	marker.cfg = cfg
	marker.horde = horde
	marker.director = director
	marker.sites = sites
	marker.lesson = _lesson
	marker.camera = _player.get_camera()
	marker.player = _player
	$HUDLayer.add_child(marker)
	$HUDLayer.move_child(marker, 0)
	marker.bind(fort)
	# Por encima de la mira y del resto del HUD.
	sheet = DaySheet.new()
	sheet.name = "DaySheet"
	marker.sheet = sheet
	$HUDLayer.add_child(sheet)
	dreams = DreamScreen.new()
	dreams.name = "DreamScreen"
	$HUDLayer.add_child(dreams)


func _connect_all() -> void:
	sites.sleep_asked.connect(sleep)
	sites.built.connect(_on_built)
	sites.refused.connect(func(text: String) -> void: Events.hint.emit(text, C_WARN))
	dreams.chosen.connect(_on_dreamt)
	sheet.closed.connect(_go_night)
	director.wave_started.connect(_on_wave)
	director.day_won.connect(_win_day)
	fort.shield_hit.connect(_on_shield_hit)
	fort.shield_broken.connect(_on_shield_broken)
	fort.keep_changed.connect(_on_keep_hurt)
	fort.keep_fallen.connect(_lose_day)
	horde.foe_left.connect(_on_foe_left)
	director.called.connect(_on_called)
	director.unleashed.connect(_on_unleashed)
	Events.upgrade_bought.connect(func(_id: StringName, _l: int) -> void: _refresh_hand())
	# Con el cielo del Grimorio delante, ni el valle ni la magia se dibujan.
	Events.sky_covered.connect(
		func(on: bool) -> void:
			_world.render_target_update_mode = (
				SubViewport.UPDATE_DISABLED if on else SubViewport.UPDATE_ALWAYS
			)
			_magic.set_drawing(not on)
	)


# --- La noche -------------------------------------------------------------------------------


func _go_night(first: bool = false) -> void:
	phase = Phase.NIGHT
	run.night = true
	DefenseSave.sync_progress()
	_plan = WavePlan.build(cfg, run.day)
	marker.plan = _plan
	_refresh_hand()
	fort.refresh(true)
	fort.cannon.rearm()
	GameState.reserve.fill()
	sites.enabled = true
	_sun_to(NIGHT_TIME, 0.12)
	_grimoire().sealed_text = ""
	AudioDirector.set_music_layers(1, 4.0)
	if not first:
		DefenseSave.mark_night()


func _on_built(_s: FortSites.Site) -> void:
	if run.night:
		DefenseSave.save()


## A la cama: negro, un sueño y el alba.
func sleep() -> void:
	if phase != Phase.NIGHT:
		return
	phase = Phase.DREAM
	sites.enabled = false
	DefenseSave.mark_dawn()
	Events.menu_opened.emit()
	AudioDirector.muffle_music(true, 1.0)
	var tw: Tween = create_tween()
	tw.tween_property(marker, ^"black", 1.0, 0.9)
	tw.tween_callback(_offer_dream)


func _offer_dream() -> void:
	var list: Array[DreamDef] = run.dream_choices(3)
	if list.is_empty() or run.dreamt_day == run.day:
		_wake()
		return
	dreams.open(run, list)


func _on_dreamt(d: DreamDef) -> void:
	run.take_dream(d)
	run.dreamt_day = run.day
	_wake()


# --- El día ---------------------------------------------------------------------------------


func _wake() -> void:
	phase = Phase.DAY
	run.start_day()
	_refresh_hand()
	fort.refresh(true)
	fort.cannon.rearm()
	horde.start_day(run.day, _plan)
	_slain = 0.0
	_mana_at_dawn = GameState.progression.mana
	_kills_at_dawn = run.kills
	_day_night.time_of_day = DAWN_TIME - 0.05
	_sun_to(DAWN_TIME, 0.02)
	_grimoire().sealed_text = tr("DE DÍA NO SE VEN LAS ESTRELLAS")
	_player.global_position = FortLayout.WAKE
	_player.velocity = Vector3.ZERO
	_player.rotation.y = PI
	_capture_mouse()
	Events.menu_closed.emit()
	AudioDirector.muffle_music(false, 1.0)
	AudioDirector.play_sfx(DAWN_SFX, -8.0, 1.1)
	sites.enabled = true
	var news: Array[FoeDef] = _plan.debuts(cfg)
	var sub: String = ""
	if not news.is_empty():
		sub = "%s: %s" % [tr(news[0].display_name).to_upper(), tr(news[0].tip)]
	var face: Texture2D = news[0].portrait if not news.is_empty() else null
	marker.announce(tr("DÍA %d") % run.day, sub, DefenseHud.C_GOLD, 6.0 if sub != "" else 3.0, face)
	var tw: Tween = create_tween()
	tw.tween_property(marker, ^"black", 0.0, 1.2)
	director.start(_plan)
	# La música crece con la oleada, no con el rango.
	AudioDirector.set_music_layers(2, 3.0)


## Va cayendo piedra con la horda: por eso se puede construir en plena batalla.
func _on_foe_left(f: Foe) -> void:
	if phase != Phase.DAY or f.spent:
		return
	_slain += f.foe.weight
	marker.gained_stone(run.mine(_slain / maxf(_plan.total_weight, 1.0)))


func _on_called(stack: int) -> void:
	marker.toll(stack)


func _on_unleashed(count: int) -> void:
	marker.toll(0)
	if count > 1:
		marker.announce(tr("¡%d OLEADAS A LA VEZ!") % count, "", C_WARN, 2.6)


func _on_wave(i: int, total: int) -> void:
	var last: bool = i == total - 1
	AudioDirector.set_music_layers(clampi(3 + int(last) + int(run.day >= 8), 2, 5), 2.0)
	if last and cfg.is_boss_day(run.day):
		var boss: FoeDef = _plan.boss(cfg)
		marker.announce(tr(boss.display_name).to_upper(), tr(boss.tip), C_WARN, 5.0, boss.portrait)
		AudioDirector.play_sfx(WARN_SFX, -2.0, 0.5)
	elif last:
		marker.announce(tr("¡ÚLTIMA OLEADA!"), "", C_WARN, 2.6)
	elif i == 0:
		marker.announce(tr("¡YA VIENEN!"), "", DefenseHud.C_GOLD, 2.6)


func _on_shield_hit(at: Vector3) -> void:
	if (
		phase != Phase.DAY
		or not fort.shield_up()
		or _t - _shield_warned < 18.0
		or fort.cannon.busy()
	):
		return
	# Sólo si le pegan por un lado que el mago no ve.
	var cam: Camera3D = _player.get_camera()
	if (at - cam.global_position).normalized().dot(-cam.global_basis.z) > 0.3:
		return
	_shield_warned = _t
	Events.hint.emit(tr("¡ESTÁN GOLPEANDO EL ESCUDO!"), C_WARN)


func _on_shield_broken() -> void:
	if phase != Phase.DAY:
		return
	marker.announce(
		tr("¡CAE EL ESCUDO!"),
		tr("LEVÁNTALO CON F EN EL OBELISCO DEL PATIO (%d DE PIEDRA)") % cfg.rebuild_cost,
		C_WARN,
		3.6
	)
	AudioDirector.play_sfx(WARN_SFX, -2.0, 0.6)


func _on_keep_hurt() -> void:
	if phase != Phase.DAY or fort.keep_ratio() >= 1.0:
		return
	marker.hurt_flash()
	if _t - _keep_warned > BREAK_CARE_SEC:
		_keep_warned = _t
		Events.hint.emit(tr("¡ATACAN EL CRISTAL!"), DefenseHud.C_RED)


## Cayó el último: atardece, se cobra y se cuenta.
func _win_day() -> void:
	if phase != Phase.DAY:
		return
	phase = Phase.DUSK
	fort.cannon.release()
	horde.motes.collect_all()
	_sun_to(DUSK_TIME, 0.12)
	AudioDirector.play_sfx(WIN_SFX, -3.0)
	AudioDirector.set_music_layers(2, 3.0)
	var day: int = run.day
	var was_won: bool = run.won
	var up: bool = fort.shield_up()
	var clean: bool = fort.untouched
	var called: int = director.called_today
	var stone: int = run.finish_day(up, clean, called * cfg.call_stone)
	var mana: int = GameState.progression.mana - _mana_at_dawn
	var victory: bool = run.won and not was_won
	var mage: float = horde.mage_ratio()
	var rows: Array[Array] = [
		[tr("BICHOS REVENTADOS"), str(run.kills - _kills_at_dawn)],
		[tr("MANÁ"), "+%s" % Hud.format_int(mana)],
		[tr("PIEDRA"), "+%d" % stone],
		[tr("ESCUDO"), "%d %%" % roundi(fort.shield.ratio() * 100.0)],
	]
	if clean:
		rows.append([tr("¡NI UN RASGUÑO EN EL CRISTAL!"), "+%d" % cfg.stone_untouched])
	if called > 0:
		rows.append([tr("OLEADAS LLAMADAS"), "%d  ·  +%d" % [called, called * cfg.call_stone]])
	rows.append([tr("DAÑO HECHO POR TI"), "%d %%" % roundi(mage * 100.0)])
	var title: String = tr("DÍA %d SUPERADO") % day
	var sub: String = ""
	if victory:
		AudioDirector.play_sfx(TRIUMPH_SFX, 0.0)
		title = tr("¡EL CASTILLO RESISTE!")
		sub = tr("HAS AGUANTADO 15 DÍAS. PUEDES SEGUIR JUGANDO")
	sites.enabled = false
	sheet.open(title, sub, DefenseHud.C_GOLD if victory else DefenseHud.C_GREEN, rows, mage)
	DefenseSave.mark_night()


## El cristal se rompe: se repite el día con parte del maná.
func _lose_day() -> void:
	if phase != Phase.DAY:
		return
	phase = Phase.FALLEN
	fort.cannon.release()
	director.stop()
	horde.motes.collect_all()
	var kept: int = run.fall(GameState.progression, _mana_at_dawn)
	Events.mana_changed.emit(GameState.progression.mana)
	AudioDirector.play_sfx(LOSE_SFX, 0.0, 0.7)
	AudioDirector.set_music_layers(1, 1.0)
	marker.announce(
		tr("SE HA ROTO EL CRISTAL"),
		(
			tr("REPITES EL DÍA CON +%s DE MANÁ Y +%d DE PIEDRA")
			% [Hud.format_int(kept), cfg.stone_fall]
		),
		DefenseHud.C_RED,
		5.0
	)
	var tw: Tween = create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(marker, ^"black", 1.0, 1.2)
	tw.tween_callback(_wake_from_nightmare)
	tw.tween_interval(0.3)
	tw.tween_property(marker, ^"black", 0.0, 1.0)


func _wake_from_nightmare() -> void:
	horde.clear(false)
	_day_night.time_of_day = NIGHT_TIME
	_player.global_position = FortLayout.WAKE
	_player.velocity = Vector3.ZERO
	_player.rotation.y = PI
	_go_night()


# --- Cada fotograma -------------------------------------------------------------------------


func _process(delta: float) -> void:
	_t += delta
	if Engine.time_scale != HitStop.normal_scale() and not HitStop.is_active():
		Engine.time_scale = HitStop.normal_scale()
	if phase == Phase.DAY and director.running:
		_time_to = lerpf(DAWN_TIME, DUSK_TIME - 0.03, director.progress())
		_time_speed = 0.006
	_day_night.time_of_day = move_toward(_day_night.time_of_day, _time_to, _time_speed * delta)
	marker.visible = not _hud.mouse_screen_open()
	_hud.modulate.a = 1.0 - marker.black


func _sun_to(time: float, speed: float) -> void:
	_time_to = time
	_time_speed = speed


## Torretas, runas y espinas pegan en proporción a la mejor mano del mago.
func _refresh_hand() -> void:
	var caster: SpellCaster = _player.get_caster()
	var best: int = 1
	for el: ElementDef in SpellCaster.ELEMENTS:
		if caster.is_unlocked(el):
			el.ensure_levels()
			var level: int = clampi(caster.element_level(el.id), 1, el.tiers.size())
			best = maxi(best, el.tiers[level - 1].damage)
	fort.hand_damage = float(best) * run.dream(&"power")


func _grimoire() -> Grimoire:
	return _hud.get_node(^"Grimoire") as Grimoire


func _capture_mouse() -> void:
	if not _hud.force_captured_look:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Clic para capturar el ratón (ver `Main._input`).
func _input(event: InputEvent) -> void:
	if sheet.is_open:
		return
	if dreams.is_open:
		if event.is_action_pressed(&"ui_cancel"):
			get_viewport().set_input_as_handled()
		return
	if (
		event is InputEventMouseButton
		and event.is_pressed()
		and (event as InputEventMouseButton).button_index <= MOUSE_BUTTON_MIDDLE
		and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
		and not _hud.mouse_screen_open()
		and not _hud.free_mouse.over_hud()
	):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


# --- Pantalla de carga ----------------------------------------------------------------------


## Dispara una vez cada efecto detrás de la pantalla de carga (ver `Main._warm_up`).
func _warm_up() -> void:
	var from_flow: bool = LoadingCover.current != null
	var cover: LoadingCover = LoadingCover.open(get_tree())
	var base: float = SceneFlow.MOUNT_AT if from_flow else 0.0
	cover.set_progress(lerpf(base, 1.0, 0.05), "PREPARANDO LA MAGIA")
	var cam: Camera3D = _player.get_camera()
	var saved: Transform3D = cam.transform
	var caster: SpellCaster = _player.get_caster()
	var hands: WizardHands = _player.get_node(^"Hands")
	await get_tree().process_frame
	var front := Vector3(0.0, 3.0, 22.0)
	_aim(cam, front)
	var defs: Array[SpellVisualDef] = [caster.current_recipe().visual]
	for t: SpellTier in SpellCaster.ELEMENT.tiers:
		if not defs.has(t.visual):
			defs.append(t.visual)
	hands.warm_up(defs)
	caster.warm_up(front)
	var tiers: Array[SpellTier] = SpellCaster.ELEMENT.tiers
	target.warm_up(front, Vector3.BACK, tiers[tiers.size() - 1], caster.current_recipe().tier)
	horde.warm_up(Vector3(0.0, 0.0, 14.0))
	horde.motes.drop(Vector3(0.0, 2.0, 12.0), 0)
	_sky_life.warm_up(cam.global_position.lerp(front, 0.5))
	_grimoire().warm_up()
	(_hud.get_node(^"SpellBook") as SpellBook).warm_up()
	cover.set_progress(lerpf(base, 1.0, 0.4))
	await _frames(24)
	_aim(cam, front)
	cover.set_progress(lerpf(base, 1.0, 0.8))
	await _frames(24)
	cam.transform = saved
	for n: Node in _world.find_children("*", "GPUParticles3D", true, false):
		var p: GPUParticles3D = n
		if not p.emitting:
			p.restart()
			p.emitting = false
	await _frames(2)
	cover.finish()
	AudioDirector.stop_theme(2.0)
	if from_flow and not _hud.menu.is_open():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _aim(cam: Camera3D, at: Vector3) -> void:
	var from: Vector3 = cam.global_position
	if from.distance_to(at) > 0.1:
		cam.global_basis = Basis.looking_at(at - from, Vector3.UP)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame
