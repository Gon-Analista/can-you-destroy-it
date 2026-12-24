class_name Main
extends Node3D
## Escena del prototipo "El golpe": el valle, el Cristal Madre, el mago y el HUD.
## Captura el ratón al hacer clic y lo suelta con Esc. Los trucos de depuración (menú Alt+F1 y
## modo demo) comparten las funciones `debug_*` de aquí.

## Música del valle por capas (tools/music_synth.py): 1 Aprendiz ... 5 Archimago.
const MUSIC_LAYERS: Array[AudioStream] = [
	preload("res://audio/music/music_valley_1_aprendiz.ogg"),
	preload("res://audio/music/music_valley_2_iniciado.ogg"),
	preload("res://audio/music/music_valley_3_hechicero.ogg"),
	preload("res://audio/music/music_valley_4_magus.ogg"),
	preload("res://audio/music/music_valley_5_archimago.ogg"),
]
## Demo `--stats`: cifras del Espejo de una partida avanzada.
const DEMO_STATS: Dictionary[StringName, int] = {
	&"spells_cast": 6184,
	&"shards_collected": 3411,
	&"mana_earned": 128450,
	&"best_streak": 47,
	&"resonant_hits": 512,
	&"geodes_broken": 6,
	&"veins_hit": 233,
	&"deliveries": 1210,
}

var _day_night: DayNight
var _hut: ApprenticeHut
var _flock: FamiliarFlock
var _critters: CritterHerd
## El final (GDD 9): Núcleo expuesto, Gran Convergencia, fiesta y pantalla final.
var _ending: EndingDirector
## La cámara que dibuja el valle (giro a píxel exacto, ver PixelSnapCamera).
var _render_camera: PixelSnapCamera

@onready var _world: SubViewport = $WorldView/WorldViewport
@onready var _sun: DirectionalLight3D = $WorldView/WorldViewport/Sun
@onready var _player: Player = $WorldView/WorldViewport/Player
@onready var _hud: Hud = $HUDLayer/Hud
@onready var _magic: MagicLayer = $MagicView


func _ready() -> void:
	# Todo en su sitio según WorldLayout (y a ras del suelo ondulado).
	_magic.bind(_player.get_camera())
	_setup_render_camera()
	# Toma de cine de los hechizos grandes: encima del valle, la magia y las manos; bajo el HUD.
	# (--no-cinema la quita, para capturas de antes/ahora.)
	var cinema := SpellCinema.new()
	cinema.enabled = not OS.get_cmdline_user_args().has("--no-cinema")
	cinema.name = "SpellCinema"
	cinema.camera = _player.get_camera()
	cinema.hands = _player.get_caster().hands
	cinema.caster = _player.get_caster()
	add_child(cinema)
	move_child(cinema, $HUDLayer.get_index())
	# El aire del valle reacciona a la magia: burbujas de choque, calor y vacío (--no-world-fx
	# lo quita, para capturas de antes/ahora).
	if not OS.get_cmdline_user_args().has("--no-world-fx"):
		var distortion := ScreenDistortion.new()
		distortion.name = "ScreenDistortion"
		distortion.setup($WorldView, _player.get_camera())
		add_child(distortion)
		# Y el suelo: la hierba y los árboles se doblan con las ondas; los golpes dejan marca.
		var reactions := WorldReactions.new()
		reactions.name = "WorldReactions"
		_world.add_child(reactions)
	# Lo que queda tras un combinado cargado: cascotes que flotan, el elemento ardiendo y polvo.
	if cinema.enabled:
		var aftermath := SpellAftermath.new()
		aftermath.name = "SpellAftermath"
		_world.add_child(aftermath)
	_place(_world.get_node(^"ManaPylon") as Node3D, WorldLayout.PYLON)
	(_world.get_node(^"ManaPylon") as Node3D).rotation.y = WorldLayout.pylon_yaw()
	_place(_world.get_node(^"Sanctum") as Node3D, WorldLayout.SANCTUM)
	(_world.get_node(^"Sanctum") as Node3D).rotation.y = deg_to_rad(WorldLayout.SANCTUM_YAW_DEG)
	# Los familiares y su jaula (aparecen con la primera mejora de Familiar).
	_flock = FamiliarFlock.new()
	_flock.name = "FamiliarFlock"
	_world.add_child(_flock)
	# Bichos del valle (critters/): pasean por la hierba y revientan con los hechizos.
	_critters = CritterHerd.new()
	_critters.name = "CritterHerd"
	_world.add_child(_critters)
	# Se empieza dentro de la casucha, mirando a la puerta: el cristal no se ve hasta abrirla.
	_hut = ApprenticeHut.new()
	_hut.name = "ApprenticeHut"
	_world.add_child(_hut)
	_place(_hut, WorldLayout.HUT)
	_player.global_position = _hut.start_position()
	_player.rotation.y = 0.0
	if not _hut.is_open:
		AudioDirector.muffle_music(true, 0.01)
		_hud.set_intro.call_deferred(true)
		_hut.door_opened.connect(func() -> void: _hud.set_intro(false))
	# El día y la noche mueven el sol, el cielo y el sonido ambiente.
	_day_night = DayNight.new()
	_day_night.name = "DayNight"
	_world.add_child(_day_night)
	var env: Environment = (_world.get_node(^"WorldEnvironment") as WorldEnvironment).environment
	_day_night.setup(_sun, env)
	# Bruma volumétrica y rayos de sol al amanecer y al atardecer (calidad en Opciones).
	var haze := VolumetricHaze.new()
	haze.name = "VolumetricHaze"
	_world.add_child(haze)
	haze.setup(env, _day_night)
	# Luciérnagas sobre la hierba cuando cae la noche.
	var fireflies := Fireflies.new()
	fireflies.name = "Fireflies"
	_world.add_child(fireflies)
	# El valle cambia con los hitos del Pilón (faroles, estandartes; las auroras van en el cielo).
	var milestones := ValleyMilestones.new()
	milestones.name = "ValleyMilestones"
	_world.add_child(milestones)
	# Nubes 3D que rodean la punta del cristal y dan escala al cielo.
	var clouds := CrystalClouds.new()
	clouds.name = "CrystalClouds"
	_world.add_child(clouds)
	_day_night.light_clouds(clouds.material)
	_hud.bind(_player.get_camera(), _player.get_caster())
	# Diferido: el Santuario crea el Espejo y la Mesa de Runas después de colocarse.
	_hud.bind_world.call_deferred(_world)
	_ending = EndingDirector.new()
	_ending.name = "EndingDirector"
	_ending.setup(self, _world, _player, _hud, _day_night)
	add_child(_ending)
	_hud.debug_menu.bind(self, _player, _day_night, _hut)
	# La música crece con el rango del mago (GDD 11.4): una capa por rango, de Aprendiz a
	# Archimago (Leyenda las mantiene todas). Al subir de rango la capa nueva entra con la
	# ceremonia (RankCeremony); al cargar, ya suena la del rango guardado.
	AudioDirector.play_music(MUSIC_LAYERS, rank_music_layers())
	Events.rank_changed.connect(
		func(_r: int, _p: int) -> void: AudioDirector.set_music_layers(rank_music_layers(), 4.0)
	)
	GameState.emit_all()
	if OS.is_debug_build():
		_setup_autoplay()
	# Con el cielo del Grimorio delante, ni el valle ni la magia se dibujan.
	Events.sky_covered.connect(
		func(on: bool) -> void:
			_world.render_target_update_mode = (
				SubViewport.UPDATE_DISABLED if on else SubViewport.UPDATE_ALWAYS
			)
			_magic.set_drawing(not on)
	)
	_warm_up()


## El valle se dibuja con una cámara aparte que gira en pasos de un píxel (PixelSnapCamera,
## sin parpadeo al mirar alrededor) y pasa su profundidad a la capa de magia (WorldDepthCopy).
## `--no-pixel-snap` la deja girar libre (capturas de antes/ahora).
func _setup_render_camera() -> void:
	var snap := PixelSnapCamera.new()
	snap.name = "RenderCamera"
	snap.enabled = not OS.get_cmdline_user_args().has("--no-pixel-snap")
	snap.setup(_player.get_camera(), $WorldView as CanvasItem)
	var comp := Compositor.new()
	if not OS.get_cmdline_user_args().has("--no-world-depth"):
		comp.compositor_effects = [WorldDepthCopy.new()]
	snap.compositor = comp
	_world.add_child(snap)
	_render_camera = snap
	# `--detail=N` (0 pixel, 1 fino, 2 nítido) fuerza el detalle del valle para capturas.
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--detail="):
			Settings.world_detail = clampi(a.trim_prefix("--detail=").to_int(), 0, 2)
	_apply_world_detail()
	Settings.changed.connect(_apply_world_detail)


## Opciones > Detalle del valle: el mundo 3D se dibuja a 640x360, 960x540 o 1280x720. Lo 2D del
## valle (manos, marcas) y todo lo que proyecta a pantalla (`unproject_position`) sigue en
## 640x360 gracias a `size_2d_override`; la vista se escala para ocupar lo mismo en pantalla.
func _apply_world_detail() -> void:
	var res: Vector2i = Settings.world_resolution()
	var view: SubViewportContainer = $WorldView
	if _world.size == res and not view.stretch:
		return
	view.stretch = false
	_world.size = res
	_world.size_2d_override = Vector2i(640, 360)
	_world.size_2d_override_stretch = true
	# Las manos y lo 2D del valle se estiran de 640x360 a esta resolución: a píxel entero.
	_world.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.size = Vector2(res)
	view.scale = Vector2(640.0 / float(res.x), 360.0 / float(res.y))
	# Escalado "sharp bilinear" en world_view.gdshader: necesita la textura con filtro lineal.
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if _render_camera != null:
		_render_camera.set_low_res(Vector2(res))


## Modo demo para grabar capturas sin ratón (sólo debug):
## godot --path game -- --autoplay [--tier=N] [--yaw=grados] [--pitch=grados] [--combo]
## --delay=s espera antes de empezar. --no-cast no lanza; --mana=N, --bag=N y --warp=x,z
## preparan la partida; --grimoire abre el Grimorio (y --buy inscribe y lo cierra).
## Con --combo junta las manos, carga la Bola de Fuego `--hold=s` segundos y la suelta.
## --look-around gira la vista a un lado y a otro (para grabar la inercia de las manos).
## En modo demo no se carga ni se guarda la partida (ver SaveSystem).
func _setup_autoplay() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.has("--autoplay"):
		return
	# La demo no hace el tutorial (salvo --tutorial).
	if not args.has("--tutorial"):
		_hud.tutorial.skip()
	# La demo empieza ya fuera, delante de la casucha y con la puerta abierta (salvo --hut).
	if not args.has("--hut"):
		_hut.set_open()
		# Abierta sin animación (no emite door_opened): el HUD enseña ya la esencia y el Pilón.
		_hud.set_intro.call_deferred(false)
		_player.global_position = WorldLayout.HUT + Vector3(0.0, 0.2, -5.0)
	var tier: int = -1
	for a: String in args:
		if a.begins_with("--tier="):
			tier = int(a.get_slice("=", 1)) - 1
		elif a.begins_with("--yaw="):
			_player.rotation.y = deg_to_rad(float(a.get_slice("=", 1)))
		elif a.begins_with("--pitch="):
			(_player.get_node(^"Head") as Node3D).rotation.x = deg_to_rad(
				float(a.get_slice("=", 1))
			)
	if tier > 0:
		_player.get_caster().set_tier(tier)
	if args.has("--look-around"):
		var yaw0: float = _player.rotation.y
		var look := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		look.tween_property(_player, ^"rotation:y", yaw0 + 0.6, 0.7)
		look.tween_interval(0.5)
		look.tween_property(_player, ^"rotation:y", yaw0 - 0.6, 1.0)
		look.tween_interval(0.5)
		look.tween_property(_player, ^"rotation:y", yaw0, 0.7)
		look.tween_interval(0.8)
	_hud.force_captured_look = true
	# --menu-hint: enseña "ESC: MENÚ Y OPCIONES" aunque ya se haya abierto el menú alguna vez.
	_hud.show_menu_hint = args.has("--menu-hint")
	if _hud.show_menu_hint:
		Settings.menu_hint_seen = false
	# Estado de partida para probar el bucle: --mana=N, --bag=N (astillas), --warp=x,z.
	for a: String in args:
		if a.begins_with("--mana="):
			GameState.deliver(int(a.get_slice("=", 1)))
		elif a.begins_with("--bag="):
			for i: int in int(a.get_slice("=", 1)):
				GameState.progression.collect_shard(&"splinter")
			GameState.emit_all()
		elif a.begins_with("--levels="):
			# --levels=N: todas las mejoras a ese nivel (o a su máximo), para ver el Grimorio lleno.
			var lv: int = int(a.get_slice("=", 1))
			for node: UpgradeNode in GameState.UPGRADES:
				GameState.progression.upgrade_levels[node.id] = mini(lv, node.get_max_level())
			GameState.emit_all()
		elif a.begins_with("--hands="):
			# --hands=0,4: elemento de cada mano (índices de SpellCaster.ELEMENTS: 0 Chispa,
			# 1 Escarcha, 2 Rayo, 3 Tierra, 4 Arcano, 5 Viento); despierta la Escarcha y los de las manos.
			GameState.progression.upgrade_levels[&"awaken_frost"] = 1
			var hs: PackedStringArray = a.get_slice("=", 1).split(",")
			var caster: SpellCaster = _player.get_caster()
			for s: int in 2:
				caster.hand_element[s] = int(hs[s])
				var el: ElementDef = SpellCaster.ELEMENTS[int(hs[s])]
				if el.unlock_upgrade != &"":
					GameState.progression.upgrade_levels[el.unlock_upgrade] = 1
			caster.set_tier(caster.tier_index)
		elif a.begins_with("--staff="):
			# --staff=N: el báculo con la gema en el elemento N (índice de SpellCaster.ELEMENTS,
			# como --hands), despierto. Con --hands=0,1 --staff=2 --combo sale la Tormenta.
			_demo_staff(int(a.get_slice("=", 1)))
		elif a.begins_with("--staff-cycle="):
			# --staff-cycle=s: cada s segundos la gema pasa al siguiente elemento (como la R).
			var every: float = float(a.get_slice("=", 1))
			var cycler := Timer.new()
			cycler.wait_time = every
			cycler.autostart = true
			cycler.timeout.connect(func() -> void: _player.get_caster().call(&"_cycle_staff", 1))
			add_child(cycler)
		elif a.begins_with("--litter="):
			# --litter=N: N fragmentos sueltos por el suelo alrededor del mago (para la Gravedad).
			_demo_litter.call_deferred(int(a.get_slice("=", 1)))
		elif a.begins_with("--layer="):
			# --layer=N: empieza en esa capa del cristal (1 = Manto Geódico...).
			var crystal: MotherCrystal = _world.get_node(^"MotherCrystal")
			CrystalDemo.tunnel_to_layer(crystal, int(a.get_slice("=", 1)))
		elif a.begins_with("--dig="):
			# --dig=N: N golpes de 30 de daño donde apunta la cámara (cráter sin efectos).
			_demo_dig.call_deferred(int(a.get_slice("=", 1)))
		elif a == "--geode":
			# --geode: túnel hasta la geoda más cercana y el jugador mirándola desde la boca.
			debug_geode()
		elif a.begins_with("--vein="):
			# --vein=N: túnel hasta la Vena Resonante N (0 Chispa, 1 Escarcha, 2 Rayo, 3 Tierra,
			# 4 Arcano), el jugador en la boca mirando al fondo y las manos con ese elemento.
			_demo_vein(int(a.get_slice("=", 1)))
		elif a.begins_with("--open-door="):
			# --open-door=s (con --hut): abre la puerta a los s segundos.
			get_tree().create_timer(float(a.get_slice("=", 1))).timeout.connect(_hut.open_door)
		elif a.begins_with("--up="):
			# --up=id:nivel,id:nivel: mejoras ya compradas (p. ej. double_jump:1,levitation:3).
			for pair: String in a.get_slice("=", 1).split(","):
				GameState.progression.upgrade_levels[StringName(pair.get_slice(":", 0))] = int(
					pair.get_slice(":", 1)
				)
			Events.upgrade_bought.emit(&"", 0)
		elif a.begins_with("--fly="):
			# --fly=s: a los s segundos salta, hace el doble salto y mantiene Espacio para levitar.
			var t0: float = float(a.get_slice("=", 1))
			var tree: SceneTree = get_tree()
			tree.create_timer(t0).timeout.connect(func() -> void: Input.action_press(&"jump"))
			tree.create_timer(t0 + 0.15).timeout.connect(
				func() -> void: Input.action_release(&"jump")
			)
			tree.create_timer(t0 + 0.55).timeout.connect(
				func() -> void: Input.action_press(&"jump")
			)
			tree.create_timer(t0 + 5.5).timeout.connect(
				func() -> void: Input.action_release(&"jump")
			)
		elif a.begins_with("--spell-level="):
			# --spell-level=N: todos los hechizos a nivel N (1..15), con sus efectos.
			_player.get_caster().set_debug_level(int(a.get_slice("=", 1)))
		elif a.begins_with("--discover="):
			# --discover=fireball,meteor: combinaciones ya descubiertas (Libro de Combinaciones).
			for id: String in a.get_slice("=", 1).split(","):
				GameState.progression.discover_recipe(StringName(id))
		elif a == "--book" or a == "--book-triples":
			# --book-triples: el Libro abierto por la página de las triples.
			var page: int = 1 if a == "--book-triples" else 0
			get_tree().create_timer(0.8).timeout.connect(
				func() -> void:
					var book: SpellBook = _hud.get_node(^"SpellBook")
					book.open()
					book.open_page(page)
			)
		elif a.begins_with("--menu="):
			# --menu=pause|options[N]: abre ese menú (options2: la pestaña 2, Controles, para
			# capturas de la interfaz). Espera a que acabe la pantalla de carga: la pausa pararía el
			# precalentado. El título es su propia escena (se abre sin --autoplay de escena).
			get_tree().create_timer(3.2).timeout.connect(
				_hud.menu.demo_open.bind(a.get_slice("=", 1))
			)
		elif a == "--debug-open":
			# --debug-open: abre el menú de depuración al acabar la pantalla de carga.
			get_tree().create_timer(3.2).timeout.connect(_hud.debug_menu.open)
		elif a == "--debug-buy":
			# --debug-buy: a los 3,6 s, "COMPRAR TODO Y HECHIZOS AL MÁXIMO" del menú de depuración.
			get_tree().create_timer(3.6).timeout.connect(_hud.debug_menu.buy_everything)
		elif a.begins_with("--fov="):
			# --fov=N: campo de visión (sin guardarlo en las opciones).
			Settings.fov = clampf(float(a.get_slice("=", 1)), Settings.FOV_MIN, Settings.FOV_MAX)
		elif a.begins_with("--scatter="):
			# --scatter=N: N fragmentos sueltos por el suelo delante del cristal (familiares).
			_demo_scatter.call_deferred(int(a.get_slice("=", 1)))
		elif a.begins_with("--summon="):
			# --summon=s: a los s segundos se compra un Familiar más (jaula, sonido y aviso).
			get_tree().create_timer(float(a.get_slice("=", 1))).timeout.connect(
				func() -> void:
					var lv: int = GameState.progression.get_level(&"familiar") + 1
					GameState.progression.upgrade_levels[&"familiar"] = lv
					Events.upgrade_bought.emit(&"familiar", lv)
			)
		elif a.begins_with("--pylon="):
			# --pylon=0.6: el Pilón ya lleno a ese punto (hitos del valle incluidos, sin fiesta).
			debug_set_pylon(float(a.get_slice("=", 1)))
		elif a.begins_with("--pylon-bolt="):
			# --pylon-bolt=s: a los s segundos el Pilón dispara su rayo (y luego cada 3 s).
			var pylon: ManaPylon = _world.get_node(^"ManaPylon")
			var t0: float = float(a.get_slice("=", 1))
			for k: int in 4:
				get_tree().create_timer(t0 + 3.0 * k).timeout.connect(pylon.resonance().fire)
		elif a.begins_with("--milestone="):
			# --milestone=s: a los s segundos se entrega justo lo que falta para la siguiente marca.
			get_tree().create_timer(float(a.get_slice("=", 1))).timeout.connect(_demo_next_mark)
		elif a.begins_with("--tutorial-step="):
			# --tutorial-step=N (con --tutorial): empieza en ese paso (5 recoger, 6 triturar...).
			get_tree().create_timer(0.4).timeout.connect(
				_hud.tutorial.jump_to.bind(int(a.get_slice("=", 1)))
			)
		elif a.begins_with("--tears="):
			# --tears=N: Lágrimas del Núcleo para gastar (página del Núcleo del Grimorio).
			GameState.progression.tears = int(a.get_slice("=", 1))
			GameState.progression.tears_total = maxi(GameState.progression.tears_total, 1)
		elif a.begins_with("--destroyed="):
			# --destroyed=0.99: el cristal ya destruido a esa fracción (sólo la cuenta de esencia).
			var prog: Progression = GameState.progression
			prog.essence = roundi(prog.total_essence * (1.0 - float(a.get_slice("=", 1))))
		elif a == "--tear-pity":
			# --tear-pity: el siguiente combinado en el Corazón suelta una Lágrima seguro.
			GameState.progression.tear_pity = 1.0e6
		elif a == "--heart-close":
			# --heart-close (con --layer=3): dentro del túnel, a unos metros del fondo del Corazón.
			get_tree().create_timer(1.0).timeout.connect(_demo_heart_close)
		elif a.begins_with("--tear-drop="):
			# --tear-drop=s: a los s segundos brota una Lágrima donde mira la cámara (en el cristal).
			get_tree().create_timer(float(a.get_slice("=", 1))).timeout.connect(_demo_tear_drop)
		elif a.begins_with("--tear-pick="):
			# --tear-pick=s: a los s segundos mantiene F 0,4 s (recoger la Lágrima apuntada).
			var tp: float = float(a.get_slice("=", 1))
			get_tree().create_timer(tp).timeout.connect(
				func() -> void: Input.action_press(&"interact")
			)
			get_tree().create_timer(tp + 0.4).timeout.connect(
				func() -> void: Input.action_release(&"interact")
			)
		elif a == "--core-exposed":
			# --core-exposed: el cristal al 99 % (con su momento) y el mago delante del Núcleo.
			get_tree().create_timer(3.4).timeout.connect(_ending.debug_core)
		elif a.begins_with("--ending"):
			# --ending[=s]: además lanza sola la Gran Convergencia (a los s segundos, 3,4 por
			# defecto); --ending-screen: la partida ya terminada y la pantalla final.
			if a == "--ending-screen":
				get_tree().create_timer(3.4).timeout.connect(
					func() -> void:
						_ending.demo_complete()
						_ending.show_final_screen()
				)
			else:
				var at: float = float(a.get_slice("=", 1)) if a.contains("=") else 3.4
				get_tree().create_timer(at).timeout.connect(_ending.debug_convergence)
		elif a == "--altar":
			# --altar: la partida terminada y el Altar del Renacer abierto (capturas).
			get_tree().create_timer(3.4).timeout.connect(
				func() -> void:
					_ending.demo_complete()
					_ending.altar().open()
			)
		elif a.begins_with("--legacy="):
			# --legacy=eye:3,star:1: ya renacido, con esos Dones del Renacer (id sin "legacy_").
			var legacy: Legacy = GameState.legacy
			legacy.rebirths = maxi(legacy.rebirths, 1)
			for part: String in a.get_slice("=", 1).split(","):
				legacy.levels[StringName("legacy_" + part.get_slice(":", 0))] = int(
					part.get_slice(":", 1)
				)
		elif a.begins_with("--eye") or a.begins_with("--star"):
			# --eye / --star[=s]: abre el Ojo del Cristal (donde mira la cámara) o hace caer una
			# Estrella fugaz a los s.
			var gifts: CrystalGifts = _world.get_node(^"MotherCrystal/Gifts")
			var at: float = float(a.get_slice("=", 1)) if a.contains("=") else 3.4
			var call: Callable = (
				gifts.open_eye_at_aim if a.begins_with("--eye") else gifts.drop_star_now
			)
			get_tree().create_timer(at).timeout.connect(func() -> void: call.call())
		elif a == "--complete":
			# --complete: la partida ya terminada (el valle de fiesta, sin cristal).
			_ending.demo_complete.call_deferred()
		elif a.begins_with("--rank="):
			# --rank=N: ya con ese rango (0 Aprendiz ... 5 Leyenda), sin ceremonia.
			debug_set_rank(int(a.get_slice("=", 1)), false)
		elif a.begins_with("--rank-up="):
			# --rank-up=N: sube al rango N con su ceremonia al acabar la pantalla de carga.
			var to: int = int(a.get_slice("=", 1))
			debug_set_rank(to - 1, false)
			get_tree().create_timer(3.4).timeout.connect(debug_set_rank.bind(to, true))
		elif a == "--mirror":
			# --mirror: abre las estadísticas del Espejo del Archimago al acabar la carga.
			get_tree().create_timer(3.3).timeout.connect(_hud.mirror_screen.open)
		elif a.begins_with("--runes"):
			# --runes=multishot:2,bounce:1: runas aprendidas e inscritas en ese orden (la mesa abierta
			# y las ranuras que hagan falta); --runes sin más, todas al máximo y tres inscritas.
			debug_runes(_rune_spec(a.get_slice("=", 1) if a.contains("=") else ""))
		elif a == "--rune-table":
			# --rune-table: abre la pantalla de la Mesa de Runas al acabar la carga.
			get_tree().create_timer(3.3).timeout.connect(_hud.rune_screen.open)
		elif a == "--at-rune-table":
			# --at-rune-table: el mago delante de la Mesa de Runas, mirándola.
			var front: Vector3 = Vector3.BACK.rotated(
				Vector3.UP, deg_to_rad(WorldLayout.RUNE_TABLE_YAW_DEG)
			)
			var at: Vector3 = WorldLayout.RUNE_TABLE + front * 3.2
			at.y = Valley.ground_height(at.x, at.z) + 0.2
			debug_teleport.call_deferred(at, WorldLayout.RUNE_TABLE + Vector3.UP * 1.2)
		elif a == "--at-staff-vitrine":
			# --at-staff-vitrine: el mago delante de la Vitrina del Báculo, mirándola.
			var front: Vector3 = Vector3.BACK.rotated(
				Vector3.UP, deg_to_rad(WorldLayout.STAFF_VITRINE_YAW_DEG)
			)
			var at: Vector3 = WorldLayout.STAFF_VITRINE + front * 3.4
			at.y = Valley.ground_height(at.x, at.z) + 0.2
			debug_teleport.call_deferred(at, WorldLayout.STAFF_VITRINE + Vector3.UP * 1.6)
		elif a.begins_with("--rune-unseal"):
			# --rune-unseal[=s]: a los s segundos (3,4) el Pilón llega al 10 % y la mesa despierta.
			var at_s: float = float(a.get_slice("=", 1)) if a.contains("=") else 3.4
			get_tree().create_timer(at_s).timeout.connect(
				debug_set_pylon.bind(RuneBook.BALANCE.rune_table_pylon)
			)
		elif a == "--backdrop":
			# --backdrop: sin HUD ni manos, para capturar el fondo del título.
			_hud.visible = false
			(_player.get_node(^"Hands") as CanvasLayer).visible = false
			get_tree().create_timer(1.0).timeout.connect(
				func() -> void:
					var hands: Node = _player.get_node(^"Hands")
					hands.process_mode = Node.PROCESS_MODE_DISABLED
					for f: Node3D in hands.get(&"_flames"):
						f.visible = false
			)
		elif a == "--stats":
			# --stats: cifras de una partida avanzada para el Espejo (capturas).
			var st: PlayStats = GameState.progression.stats
			st.play_time = 4931.0
			for k: StringName in DEMO_STATS:
				st.counts[k] = DEMO_STATS[k]
			GameState.progression.critters_popped = 37
		elif a.begins_with("--palette="):
			# --palette=actual|suave|pastel: otra paleta del valle (por defecto, azulada).
			_day_night.set_palette(StringName(a.get_slice("=", 1)))
		elif a.begins_with("--time="):
			_day_night.time_of_day = float(a.get_slice("=", 1))
		elif a.begins_with("--warp="):
			var xz: PackedStringArray = a.get_slice("=", 1).split(",")
			var wx: float = float(xz[0])
			var wz: float = float(xz[1])
			_player.global_position = Vector3(wx, Valley.ground_height(wx, wz) + 0.2, wz)
	# Nodos hito: --autofire, --vortex, --facet-crit, --facet-hit=D (ver MilestoneDemo).
	MilestoneDemo.setup(self, args, _player)
	if args.has("--grimoire"):
		get_tree().create_timer(0.6).timeout.connect(
			func() -> void: Events.grimoire_requested.emit(true)
		)
		# --page=N abre esa constelación, --select=N elige estrella, --buy inscribe y cierra.
		var book: Grimoire = _hud.get_node(^"Grimoire")
		for a: String in args:
			if a.begins_with("--page="):
				var pg: int = int(a.get_slice("=", 1))
				get_tree().create_timer(0.9).timeout.connect(book.open_page.bind(pg))
			if a.begins_with("--select="):
				var idx: int = int(a.get_slice("=", 1))
				get_tree().create_timer(0.9).timeout.connect(book.select.bind(idx))
		if args.has("--buy"):
			get_tree().create_timer(1.6).timeout.connect(book.try_buy)
			get_tree().create_timer(3.4).timeout.connect(book.close)
	for a: String in args:
		if a.begins_with("--feed="):
			# --feed=s: mantiene F junto a la trituradora s segundos y luego tira de la palanca.
			CrystalCrusher.demo_input = true
			var secs: float = float(a.get_slice("=", 1))
			get_tree().create_timer(3.0).timeout.connect(
				func() -> void: Input.action_press(&"interact")
			)
			get_tree().create_timer(3.0 + secs).timeout.connect(
				func() -> void: Input.action_release(&"interact")
			)
			get_tree().create_timer(4.6 + secs).timeout.connect(
				func() -> void:
					Input.action_press(&"interact")
					await get_tree().process_frame
					await get_tree().process_frame
					Input.action_release(&"interact")
			)
	if args.has("--no-cast"):
		return
	var timer := Timer.new()
	timer.wait_time = 0.05
	# --delay=s: unos segundos quieto antes de empezar (para ver las manos en reposo).
	var delay: float = 0.0
	for a: String in args:
		if a.begins_with("--delay="):
			delay = float(a.get_slice("=", 1))
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(timer.start)
	else:
		timer.autostart = true
	var side: Array[int] = [0]
	if args.has("--combo"):
		var hold: float = 0.9
		for a: String in args:
			if a.begins_with("--hold="):
				hold = float(a.get_slice("=", 1))
		var held: Array[float] = [0.0]
		timer.timeout.connect(
			func() -> void:
				var caster: SpellCaster = _player.get_caster()
				if caster.is_combining():
					held[0] += timer.wait_time
					if held[0] >= hold:
						caster.try_release_combine()
				elif caster.try_begin_combine():
					held[0] = 0.0
		)
	else:
		timer.timeout.connect(
			func() -> void:
				_player.get_caster().try_cast(side[0])
				side[0] = 1 - side[0]
		)
	add_child(timer)
	if args.has("--collect"):
		# Tras unos golpes: camina hacia el cristal y mantiene F para recoger.
		var t1: SceneTreeTimer = get_tree().create_timer(3.0)
		t1.timeout.connect(
			func() -> void:
				timer.stop()
				Input.action_press(&"move_forward")
		)
		var t2: SceneTreeTimer = get_tree().create_timer(5.2)
		t2.timeout.connect(
			func() -> void:
				Input.action_release(&"move_forward")
				Input.action_press(&"interact")
		)
	if args.has("--report"):
		get_tree().create_timer(4.0, true, false, true).timeout.connect(_print_report)


## Demo: el báculo comprado y su gema en el elemento `idx` (despierto).
func _demo_staff(idx: int) -> void:
	GameState.progression.upgrade_levels[StaffCombos.UNLOCK_UPGRADE] = 1
	var el: ElementDef = SpellCaster.ELEMENTS[clampi(idx, 0, SpellCaster.ELEMENTS.size() - 1)]
	if el.unlock_upgrade != &"":
		GameState.progression.upgrade_levels[el.unlock_upgrade] = 1
	var caster: SpellCaster = _player.get_caster()
	caster.staff.element_index = SpellCaster.ELEMENTS.find(el)
	caster.set_tier(caster.tier_index)


## Demo: `count` fragmentos repartidos por el suelo entre 6 y 30 m del mago (delante y a los
## lados), de los tres tamaños, que caen y se quedan quietos.
func _demo_litter(count: int) -> void:
	var pool: ShardPool = get_tree().get_first_node_in_group(&"shard_pool") as ShardPool
	if pool == null:
		return
	var base: Vector3 = _player.global_position
	var yaw: float = _player.rotation.y
	for i: int in count:
		var a: float = yaw + randf_range(-2.0, 2.0)
		var d: float = randf_range(6.0, 30.0)
		var at: Vector3 = base + Vector3(-sin(a), 0.0, -cos(a)) * d + Vector3.UP * 3.0
		pool.spawn(at, Vector3.UP, ShardPool.TYPES[i % ShardPool.TYPES.size()], 1, 0.3)


func _print_report() -> void:
	var shards: int = 0
	for body: Node in get_tree().get_nodes_in_group(&"shards"):
		if not (body as RigidBody3D).freeze:
			shards += 1
	print(
		(
			(
				"REPORT draw_calls=%d objects=%d primitives=%d physics_active=%d"
				+ " shards_moving=%d time_scale=%.2f"
			)
			% [
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
				shards,
				Engine.time_scale,
			]
		)
	)


func _process(_delta: float) -> void:
	# Red de seguridad: el tiempo nunca se queda ralentizado fuera de un hit-stop.
	if Engine.time_scale != HitStop.normal_scale() and not HitStop.is_active():
		Engine.time_scale = HitStop.normal_scale()


## Clic para capturar el ratón. En `_input` (no en `_unhandled_input`): el clic lo consume
## la vista del valle al pasárselo a su SubViewport.
func _input(event: InputEvent) -> void:
	if (
		event is InputEventMouseButton
		and event.is_pressed()
		and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
		and not (_hud.get_node(^"Grimoire") as Grimoire).is_open
		and not _hud.menu.is_open()
		and not _hud.debug_menu.is_open()
	):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if (
		OS.is_debug_build()
		and event is InputEventKey
		and (event as InputEventKey).pressed
		and not (event as InputEventKey).echo
		and (event as InputEventKey).keycode == KEY_M
	):
		# Debug: M sube una capa de música (1 -> 5 -> 1) para oír cómo crece con el rango.
		AudioDirector.set_music_layers(AudioDirector.get_music_layers() % MUSIC_LAYERS.size() + 1)


## Pantalla de carga que evita los tirones: la primera vez que se dibuja un shader o un sistema
## de partículas, el motor lo compila y el juego se congela un instante (al primer golpe, la
## primera entrega...). Por detrás de la pantalla de carga, la cámara mira al cristal, al
## Pilón y al Santuario y dispara una vez cada efecto, sin tocar la partida.
func _warm_up() -> void:
	# Llegando del título (SceneFlow) la pantalla de carga ya está puesta y sigue su barra; abierta
	# la escena directamente (editor, pruebas, modo demo), se pone aquí.
	var from_flow: bool = LoadingCover.current != null
	var cover: LoadingCover = LoadingCover.open(get_tree())
	var base: float = SceneFlow.MOUNT_AT if from_flow else 0.0
	var step := func(k: float, stage: String = "") -> void:
		cover.set_progress(lerpf(base, 1.0, k), stage)
	step.call(0.05, "PREPARANDO LA MAGIA")
	var cam: Camera3D = _player.get_camera()
	var saved: Transform3D = cam.transform
	var crystal: MotherCrystal = _world.get_node(^"MotherCrystal")
	var pylon: ManaPylon = _world.get_node(^"ManaPylon")
	var sanctum: Sanctum = _world.get_node(^"Sanctum")
	var caster: SpellCaster = _player.get_caster()
	var hands: WizardHands = _player.get_node(^"Hands")
	await get_tree().process_frame
	# 1) El cristal: impactos, fuego, fragmentos y todos los hechizos en vuelo y en la mano.
	var front := Vector3(0.0, 4.0, WorldLayout.CRYSTAL_FOOTPRINT * 0.8)
	var surf: Dictionary = crystal.surface_toward(Vector3(0.0, 4.0, WorldLayout.PLAYER_START.z))
	if not surf.is_empty():
		front = surf["position"]
	_aim(cam, front)
	var defs: Array[SpellVisualDef] = [caster.current_recipe().visual]
	for t: SpellTier in SpellCaster.ELEMENT.tiers:
		if not defs.has(t.visual):
			defs.append(t.visual)
	hands.warm_up(defs)
	caster.warm_up(front)
	var tiers: Array[SpellTier] = SpellCaster.ELEMENT.tiers
	crystal.warm_up(front, Vector3.BACK, tiers[tiers.size() - 1], caster.current_recipe().tier)
	_critters.warm_up(cam.global_position.lerp(front, 0.2))
	_ending.warm_up(front + Vector3.BACK * 6.0)
	(_hud.get_node(^"Grimoire") as Grimoire).warm_up()
	step.call(0.3)
	await _frames(24)
	step.call(0.5)
	_aim(cam, front)
	await _frames(12)
	# 2) El Pilón: fragmentos que vuelan a la boca y la salpicadura.
	_aim(cam, pylon.mouth_position())
	pylon.warm_up()
	step.call(0.6, "ENCENDIENDO EL PILÓN")
	await _frames(24)
	step.call(0.78)
	_flock.warm_up(pylon.mouth_position() + Vector3(1.5, 1.0, 0.0))
	await _frames(12)
	# 3) El Santuario: el destello de objeto nuevo.
	_aim(cam, sanctum.marker_position())
	sanctum.warm_up()
	step.call(0.9, "ABRIENDO EL SANTUARIO")
	await _frames(10)
	cam.transform = saved
	_clear_warm_particles()
	await _frames(2)
	cover.finish()
	# El tema del título, que sonaba durante la carga, deja paso a la música del valle, y el
	# ratón (suelto en el título) vuelve a la mira.
	AudioDirector.stop_theme(2.0)
	if from_flow and not _hud.menu.is_open():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Borra las chispas, motas y humo que dejó el precalentado: muchas viven 1-3 s y, al quitar la
## pantalla de carga, quedaban flotando delante del cristal como manchas de luz que tapaban los
## primeros hechizos. Sólo los sistemas parados (los que emiten siempre siguen igual).
func _clear_warm_particles() -> void:
	for n: Node in _world.find_children("*", "GPUParticles3D", true, false):
		var p: GPUParticles3D = n
		if not p.emitting:
			p.restart()
			p.emitting = false


func _aim(cam: Camera3D, target: Vector3) -> void:
	var from: Vector3 = cam.global_position
	if from.distance_to(target) > 0.1:
		cam.global_basis = Basis.looking_at(target - from, Vector3.UP)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _place(node: Node3D, at: Vector3) -> void:
	node.position = Vector3(at.x, Valley.ground_height(at.x, at.z) - 0.05, at.z)


## Capas de música del rango actual (`RankDef.music_layers`); `--music-layers=N` pone un mínimo.
func rank_music_layers() -> int:
	return maxi(
		_arg_int("--music-layers=", 1), WizardRanks.def_of(GameState.progression.rank).music_layers
	)


func _demo_dig(hits: int) -> void:
	await get_tree().physics_frame
	var crystal: MotherCrystal = _world.get_node(^"MotherCrystal")
	var cam: Camera3D = _player.get_viewport().get_camera_3d()
	for i: int in hits:
		var space: PhysicsDirectSpaceState3D = crystal.get_world_3d().direct_space_state
		var from: Vector3 = cam.global_position
		var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * 200.0, 1 << 1)
		var r: Dictionary = space.intersect_ray(q)
		if r.is_empty():
			return
		var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.8
		var at: Vector3 = r["position"]
		var normal: Vector3 = r["normal"]
		crystal.dig(at + jitter, normal, 30.0, false)
		for k: int in 3:
			await get_tree().physics_frame


## Demo: `n` fragmentos que caen por el suelo del claro, delante del cristal.
func _demo_scatter(n: int) -> void:
	await get_tree().physics_frame
	var pool: ShardPool = get_tree().get_first_node_in_group(&"shard_pool")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i: int in n:
		var p := Vector3(rng.randf_range(-32.0, -16.0), 0.0, rng.randf_range(44.0, 58.0))
		p.y = Valley.ground_height(p.x, p.z) + 0.6
		pool.spawn(p, Vector3.UP, ShardPool.TYPES[i % 2], 1, 0.25)


func _demo_vein(sector: int) -> void:
	var mc: MotherCrystal = _world.get_node(^"MotherCrystal")
	var spots: Array[Vector3] = CrystalDemo.tunnel_to_vein(mc, sector)
	var stand: Vector3 = spots[0]
	_player.global_position = Vector3(
		stand.x, Valley.ground_height(stand.x, stand.z) + 0.2, stand.z
	)
	var to_end: Vector3 = spots[2] - (_player.global_position + Vector3.UP * 1.6)
	_player.rotation.y = atan2(-to_end.x, -to_end.z)
	(_player.get_node(^"Head") as Node3D).rotation.x = atan2(
		to_end.y, Vector2(to_end.x, to_end.z).length()
	)
	if OS.get_cmdline_user_args().has("--vein-close"):
		# --vein-close: dentro del túnel, a unos metros del fondo (cuando ya tiene colisión).
		var inside: Vector3 = spots[2] + (spots[1] - spots[2]).normalized() * 7.0
		get_tree().create_timer(1.0).timeout.connect(
			func() -> void: _player.global_position = inside - Vector3.UP * 1.3
		)
	var caster: SpellCaster = _player.get_caster()
	if sector < SpellCaster.ELEMENTS.size():
		for id: StringName in [&"awaken_frost", &"awaken_bolt", &"awaken_earth"]:
			GameState.progression.upgrade_levels[id] = 1
		caster.hand_element[0] = sector
		caster.hand_element[1] = sector
		caster.set_tier(caster.tier_index)


func _demo_tear_drop() -> void:
	var cam: Camera3D = _player.get_camera()
	var from: Vector3 = cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * 60.0, 1 << 1)
	var r: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(q)
	var tears: CoreTears = get_tree().get_first_node_in_group(&"core_tears") as CoreTears
	if not r.is_empty() and tears:
		var at: Vector3 = r["position"]
		var normal: Vector3 = r["normal"]
		tears.drop(at, normal)


## Demo (`--heart-close`): el mago dentro del túnel de `--layer=3`, mirando al fondo.
func _demo_heart_close() -> void:
	var mc: MotherCrystal = _world.get_node(^"MotherCrystal")
	var ray: Array[Vector3] = CrystalDemo.tunnel_ray(mc, TearDrops.HEART_LAYER)
	# El túnel está hueco desde la boca: el primer punto sólido del rayo es el fondo.
	var t: float = 0.0
	while t < 90.0 and not mc.volume.is_solid(ray[0] + ray[1] * t):
		t += 0.4
	var end: Vector3 = mc.to_global(ray[0] + ray[1] * t)
	var stand: Vector3 = end - mc.global_basis * ray[1] * 7.0
	_player.global_position = stand - Vector3.UP * 1.3
	var to_end: Vector3 = end - stand
	_player.rotation.y = atan2(-to_end.x, -to_end.z)
	(_player.get_node(^"Head") as Node3D).rotation.x = atan2(
		to_end.y, Vector2(to_end.x, to_end.z).length()
	)


## Depuración y demo: túnel hasta la geoda más cercana y el jugador mirándola desde la boca.
func debug_geode() -> void:
	var mc: MotherCrystal = _world.get_node(^"MotherCrystal")
	var spots: Array[Vector3] = CrystalDemo.tunnel_to_geode(mc, _player.global_position)
	var mouth: Vector3 = spots[0]
	debug_teleport(Vector3(mouth.x, maxf(mouth.y - 1.2, 0.2), mouth.z), spots[1])


## Depuración: túnel hasta la capa siguiente del cristal (como la tecla L) y el jugador en la
## boca, mirando dentro. Devuelve el índice de la capa a la que llega.
func debug_next_layer() -> int:
	var mc: MotherCrystal = _world.get_node(^"MotherCrystal")
	var idx: int = mini(GameState.layer_index() + 1, GameState.LAYERS.size() - 2)
	CrystalDemo.tunnel_to_layer(mc, idx)
	var ray: Array[Vector3] = CrystalDemo.tunnel_ray(mc, idx)
	var mouth: Vector3 = mc.to_global(ray[0])
	mouth.y = Valley.ground_height(mouth.x, mouth.z) + 0.2
	debug_teleport(mouth, mc.to_global(ray[0] + ray[1] * 30.0))
	return idx


## Pone al mago en `at` (sin velocidad) mirando hacia `target`.
func debug_teleport(at: Vector3, target: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	var to: Vector3 = target - (at + Vector3.UP * 1.6)
	_player.rotation.y = atan2(-to.x, -to.z)
	(_player.get_node(^"Head") as Node3D).rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


## Depuración y demo: pone el rango `rank`. Con `ceremony` (y si sube) se celebra como una subida
## de verdad; si no, el HUD, las manos y la música pasan a él sin más.
func debug_set_rank(rank: int, ceremony: bool) -> void:
	var prog: Progression = GameState.progression
	var previous: int = prog.rank
	prog.rank = clampi(rank, 0, WizardRanks.last())
	if ceremony and prog.rank > previous:
		Events.rank_changed.emit(prog.rank, previous)
		return
	AudioDirector.set_music_layers(rank_music_layers(), 0.1)
	get_tree().call_group(&"hand_rank_style", &"apply", prog.rank)
	get_tree().call_group(&"rank_badge", &"show_rank", prog.rank)
	get_tree().call_group(&"archmage_mirror", &"show_rank", prog.rank)


## Depuración y demo: pone el Pilón a `ratio` sin celebrar los hitos (el valle ya cambiado).
func debug_set_pylon(ratio: float) -> void:
	var prog: Progression = GameState.progression
	prog.pylon_progress = roundi(clampf(ratio, 0.0, 1.0) * float(prog.total_essence))
	GameState.emit_all()
	for node: Node in get_tree().get_nodes_in_group(&"valley_milestones"):
		(node as ValleyMilestones).refresh()


## Depuración y demo: las runas de `levels` (id de RuneDef -> nivel) aprendidas e inscritas por
## ese orden, con la mesa abierta (el Pilón al menos a su marca) y las ranuras que hagan falta.
## Vacío: todas al máximo, todas las ranuras y las tres primeras inscritas.
func debug_runes(levels: Dictionary) -> void:
	var prog: Progression = GameState.progression
	if levels.is_empty():
		for def: RuneDef in RuneBook.RUNES:
			levels[def.id] = def.get_max_level()
	if not RuneBook.table_unlocked(prog):
		debug_set_pylon(RuneBook.BALANCE.rune_table_pylon)
		# El rango que da ese Pilón, sin ceremonia (la demo no la quiere tapando la pantalla).
		debug_set_rank(WizardRanks.earned(prog, prog.rank), false)
	var want: int = mini(levels.size(), RuneBook.MAX_SLOTS)
	prog.upgrade_levels[RuneBook.SLOTS.id] = clampi(
		want - 1, prog.get_level(RuneBook.SLOTS.id), RuneBook.SLOTS.get_max_level()
	)
	prog.inscribed_runes.clear()
	for id: Variant in levels:
		var def: RuneDef = RuneBook.def_of(StringName(str(id)))
		if def == null:
			continue
		var level: int = type_convert(levels[id], TYPE_INT)
		prog.upgrade_levels[def.id] = clampi(level, 1, def.get_max_level())
		RuneBook.inscribe(prog, def.id)
	Events.runes_changed.emit()


## "--runes=multishot:2,bounce:1" -> {&"rune_multishot": 2, &"rune_bounce": 1}.
static func _rune_spec(text: String) -> Dictionary:
	var out: Dictionary = {}
	for part: String in text.split(",", false):
		var id: String = part.get_slice(":", 0)
		out[StringName("rune_" + id)] = int(part.get_slice(":", 1)) if part.contains(":") else 1
	return out


func _demo_next_mark() -> void:
	var prog: Progression = GameState.progression
	for m: float in ManaPylon.MARKS:
		var need: int = ceili(m * float(prog.total_essence)) - prog.pylon_progress
		if need > 0:
			GameState.deliver(need)
			return


func _arg_int(prefix: String, fallback: int) -> int:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return int(a.trim_prefix(prefix))
	return fallback
