extends Node
## SFX con pool de reproductores (sin instanciar en caliente) y polifonía limitada.
## Música por capas sincronizadas que se suman con el rango del mago (GDD, dev guidelines 7).

const SFX_POOL_SIZE: int = 24
## Volumen de una capa apagada (silencio práctico sin parar la reproducción ni perder la sincronía).
const MUTED_DB: float = -60.0

## Espacio de los golpes (ver `_setup_space`): bus "Valley" con reverb y eco que devuelve el
## valle; los golpes grandes llevan además cola subgrave y "bombean" la música.
const VALLEY_BUS: StringName = &"Valley"
const SUB_TAILS: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_sub_tail_01.ogg"),
	preload("res://audio/sfx/sfx_sub_tail_02.ogg"),
	preload("res://audio/sfx/sfx_sub_tail_03.ogg"),
]
const INHALE_SFX: AudioStream = preload("res://audio/sfx/sfx_inhale_01.ogg")
## Lo que dura el soplo al revés de `INHALE_SFX` (s): termina justo en el golpe.
const INHALE_SEC: float = 0.9
## Golpe grande que ya cuenta (0..1): por debajo, ni cola ni bombeo.
const HEAVY_MIN: float = 0.2
## Cuánto baja (dB) la música y el ambiente en el silencio de antes del golpe.
const HUSH_DB: float = -22.0

var _pool: Array[AudioStreamPlayer] = []
## Quedan tomas alternativas por cargar de fondo (ver `SoundTakes`).
var _loading_takes: bool = true
var _next: int = 0
var _ambience: AudioStreamPlayer
var _music: AudioStreamPlayer
var _music_stream: AudioStreamSynchronized
var _music_layers: int = 0
var _music_tween: Tween
## Tema aparte (el del título) que suena por encima de la música del valle, que se silencia.
var _theme: AudioStreamPlayer
var _theme_tween: Tween
var _music_base_db: float = -8.0
## Filtro de paso bajo en el bus de música: la música "se oye desde dentro" de la casucha.
var _muffle: AudioEffectLowPassFilter
var _muffle_tween: Tween

## Baja música y ambiente sin tocar el volumen de Opciones (es un efecto del bus, no el bus).
var _duck: Array[AudioEffectAmplify] = []
var _duck_tween: Tween
var _duck_db: float = 0.0
var _space_player: AudioStreamPlayer
var _inhale_player: AudioStreamPlayer
var _last_tail: float = -10.0
## Silencio en curso hasta este momento (s de `_clock`): el golpe lo rompe.
var _hush_until: float = -1.0
var _clock: float = 0.0


func _ready() -> void:
	for i: int in SFX_POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = &"SFX"
		add_child(player)
		_pool.append(player)
	var bus: int = AudioServer.get_bus_index(&"Music")
	if bus >= 0:
		_muffle = AudioEffectLowPassFilter.new()
		_muffle.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(bus, _muffle)
	_setup_space()


## Música amortiguada (dentro de un sitio cerrado) o abierta, con un fundido.
func muffle_music(on: bool, fade_sec: float = 2.0) -> void:
	if _muffle == null:
		return
	if _muffle_tween:
		_muffle_tween.kill()
	_muffle_tween = create_tween()
	(
		_muffle_tween
		. tween_property(_muffle, "cutoff_hz", 700.0 if on else 20000.0, fade_sec)
		. set_trans(Tween.TRANS_EXPO)
	)


## Calla el valle (música por capas y ambiente) y quita el amortiguado: al volver al título.
func stop_world() -> void:
	if _music_tween:
		_music_tween.kill()
	if _music:
		_music.stop()
	_music_stream = null
	_music_layers = 0
	if _ambience:
		_ambience.stop()
	if _muffle_tween:
		_muffle_tween.kill()
	if _muffle:
		_muffle.cutoff_hz = 20000.0


## Reproduce un sonido, cada vez con una de sus tomas (`SoundTakes`). Para mezclar varios sonidos
## distintos, `SoundTakes.pool`.
## `pitch` desplaza el tono (p. ej. un hechizo más grave cuanto más nivel tiene).
## `bus`: `VALLEY_BUS` para que el valle lo devuelva con eco (golpes, estruendos).
func play_sfx(
	stream: AudioStream, volume_db: float = 0.0, pitch: float = 1.0, bus: StringName = &"SFX"
) -> void:
	if stream == null:
		return
	var player: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % SFX_POOL_SIZE
	player.bus = bus
	player.stream = SoundTakes.of(stream)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


## Ambiente en bucle (bus Ambience). Llamar de nuevo cambia la pista.
func play_ambience(stream: AudioStream, volume_db: float = -6.0) -> void:
	if _ambience == null:
		_ambience = AudioStreamPlayer.new()
		_ambience.bus = &"Ambience"
		add_child(_ambience)
	# El bucle se activa en la importación del OGG (loop=true), no aquí.
	_ambience.stream = stream
	_ambience.volume_db = volume_db
	_ambience.play()


## Música por capas: todas suenan a la vez y en sincronía exacta (AudioStreamSynchronized);
## sólo las `active_layers` primeras se oyen. Cada OGG necesita `loop=true` en su importación.
func play_music(
	layers: Array[AudioStream], active_layers: int = 1, volume_db: float = -8.0
) -> void:
	if _music == null:
		_music = AudioStreamPlayer.new()
		_music.bus = &"Music"
		add_child(_music)
	_music_stream = AudioStreamSynchronized.new()
	_music_stream.stream_count = layers.size()
	_music_layers = clampi(active_layers, 0, layers.size())
	for i: int in layers.size():
		_music_stream.set_sync_stream(i, layers[i])
		_music_stream.set_sync_stream_volume(i, 0.0 if i < _music_layers else MUTED_DB)
	_music.stream = _music_stream
	_music_base_db = volume_db
	_music.volume_db = volume_db if _theme == null or not _theme.playing else -60.0
	_music.play()


## Sube o baja el número de capas audibles con un fundido (p. ej. al subir de rango).
func set_music_layers(count: int, fade_sec: float = 3.0) -> void:
	if _music_stream == null:
		return
	count = clampi(count, 0, _music_stream.stream_count)
	if count == _music_layers:
		return
	var from: int = _music_layers
	_music_layers = count
	if _music_tween != null:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	for i: int in _music_stream.stream_count:
		var target: float = 0.0 if i < count else MUTED_DB
		var current: float = _music_stream.get_sync_stream_volume(i)
		if is_equal_approx(current, target):
			continue
		# Las capas que entran lo hacen con curva suave; las que salen, un poco más rápido.
		var dur: float = fade_sec if i >= from else fade_sec * 0.6
		_music_tween.tween_method(_set_layer_volume.bind(i), current, target, dur)


func get_music_layers() -> int:
	return _music_layers


func _set_layer_volume(db: float, index: int) -> void:
	_music_stream.set_sync_stream_volume(index, db)


## Tema propio (p. ej. el del título): suena solo y la música del valle se calla mientras.
func play_theme(stream: AudioStream, volume_db: float = -6.0) -> void:
	if _theme == null:
		_theme = AudioStreamPlayer.new()
		_theme.bus = &"Music"
		_theme.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_theme)
	if _theme_tween:
		_theme_tween.kill()
	if _theme.playing and _theme.stream == stream:
		_theme.volume_db = volume_db
		return
	_theme.stream = stream  # bucle activado en la importación
	_theme.volume_db = volume_db
	_theme.play()
	if _music:
		_music.volume_db = -60.0


## Sube o baja el tema (sin cambiar la música del valle, que sigue callada): la Gran Convergencia
## apaga la música mientras se carga.
func fade_theme(volume_db: float, fade_sec: float = 1.0) -> void:
	if _theme == null or not _theme.playing:
		return
	if _theme_tween:
		_theme_tween.kill()
	_theme_tween = create_tween()
	_theme_tween.tween_property(_theme, "volume_db", volume_db, maxf(fade_sec, 0.01))


## Funde el tema con la música del valle.
func stop_theme(fade_sec: float = 2.5) -> void:
	if _theme == null or not _theme.playing:
		return
	if _theme_tween:
		_theme_tween.kill()
	_theme_tween = create_tween().set_parallel(true)
	_theme_tween.tween_property(_theme, "volume_db", -60.0, fade_sec)
	if _music:
		_theme_tween.tween_property(_music, "volume_db", _music_base_db, fade_sec * 1.2)
	_theme_tween.chain().tween_callback(_theme.stop)


## El valle tiene espacio: un bus "Valley" (tras el de efectos, al que manda, así el volumen de
## Opciones manda) con reverb de exterior grande y dos ecos que vuelven de las montañas, más
## apagados. Los impactos de hechizo suenan por él (`play_sfx(..., VALLEY_BUS)` o
## `player.bus`). La música y el ambiente llevan un amplificador para bajarlos un momento.
func _setup_space() -> void:
	if AudioServer.get_bus_index(VALLEY_BUS) < 0:
		var sfx: int = AudioServer.get_bus_index(&"SFX")
		AudioServer.add_bus()
		var idx: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, VALLEY_BUS)
		AudioServer.set_bus_send(idx, &"SFX" if sfx >= 0 else &"Master")
		var verb := AudioEffectReverb.new()
		verb.room_size = 0.82
		verb.damping = 0.55
		verb.spread = 0.9
		verb.predelay_msec = 45.0
		verb.predelay_feedback = 0.25
		verb.hipass = 0.12
		verb.dry = 1.0
		verb.wet = 0.2
		AudioServer.add_bus_effect(idx, verb)
		var echo := AudioEffectDelay.new()
		echo.dry = 1.0
		echo.tap1_active = true
		echo.tap1_delay_ms = 340.0
		echo.tap1_level_db = -15.0
		echo.tap1_pan = -0.35
		echo.tap2_active = true
		echo.tap2_delay_ms = 720.0
		echo.tap2_level_db = -21.0
		echo.tap2_pan = 0.4
		echo.feedback_active = true
		echo.feedback_delay_ms = 1050.0
		echo.feedback_level_db = -26.0
		echo.feedback_lowpass = 1800.0
		AudioServer.add_bus_effect(idx, echo)
	for bus_name: StringName in [&"Music", &"Ambience"]:
		var b: int = AudioServer.get_bus_index(bus_name)
		if b < 0:
			continue
		var amp := AudioEffectAmplify.new()
		AudioServer.add_bus_effect(b, amp)
		_duck.append(amp)
	_space_player = AudioStreamPlayer.new()
	_space_player.bus = &"SFX"
	add_child(_space_player)
	_inhale_player = AudioStreamPlayer.new()
	_inhale_player.bus = &"SFX"
	add_child(_inhale_player)
	var events: Node = get_node_or_null(^"/root/Events")
	if events:
		events.connect(&"spell_impacted", _on_spell_impacted)


func _process(delta: float) -> void:
	_clock += delta
	if _loading_takes:
		_loading_takes = SoundTakes.preload_step()


## Lo pesado que es un golpe para el oído (0 = nada especial .. 1 = Meteoro cargado a tope).
static func heaviness(hit: SpellHit) -> float:
	if hit.warmup or hit.echo or hit.familiar:
		return 0.0
	if hit.recipe == null:
		return 0.22 if hit.resonant and hit.level >= 6 else 0.0
	if hit.minor:
		return 0.0
	# El golpe grande de un Arte (`ArtDef`) es siempre lo más pesado del juego.
	if hit.recipe.id.begins_with("art_"):
		return 1.0
	var charge: float = clampf((hit.fx_scale - 1.0) / 0.8, 0.0, 1.0)
	match hit.recipe.delivery:
		SpellRecipe.Delivery.SKY, SpellRecipe.Delivery.GROUND, SpellRecipe.Delivery.NOVA:
			return 0.6 + 0.4 * charge
	return 0.25 + 0.55 * charge


## Silencio antes del golpe: lo que viene del cielo (Meteoro, Cañón) avisa con `lead` s; el
## valle se calla los últimos instantes y "toma aire" (soplo al revés que se corta en el golpe).
## El golpe (`spell_impacted`) rompe el silencio.
func hush_before(lead: float, strength: float) -> void:
	var k: float = clampf(strength, 0.0, 1.0)
	var quiet_at: float = maxf(0.0, lead - 0.55)
	_hush_until = _clock + lead + 0.4
	get_tree().create_timer(quiet_at, false).timeout.connect(
		func() -> void:
			if _clock <= _hush_until:
				_tween_duck(HUSH_DB * (0.6 + 0.4 * k), minf(0.45, lead), Tween.EASE_OUT)
	)
	if lead >= 0.35:
		var start: float = maxf(0.0, lead - INHALE_SEC)
		var offset: float = maxf(0.0, INHALE_SEC - lead)
		get_tree().create_timer(start, false).timeout.connect(
			func() -> void:
				_inhale_player.stream = INHALE_SFX
				_inhale_player.volume_db = lerpf(-12.0, -4.0, k)
				_inhale_player.play(offset)
		)


func _on_spell_impacted(hit: SpellHit) -> void:
	impact_space(hit)


## Lo que el valle hace con un golpe: cola subgrave y bombeo si es grande; si había silencio
## de antes del golpe, lo rompe. También para lo que cae en el suelo (`WorldReactions`).
func impact_space(hit: SpellHit) -> void:
	var k: float = heaviness(hit)
	if k < HEAVY_MIN:
		if _hush_until > _clock and hit.recipe and not hit.minor:
			_release_duck(1.2)
		return
	_hush_until = -1.0
	if _clock - _last_tail >= 0.35:
		_last_tail = _clock
		_space_player.stream = SUB_TAILS[randi() % SUB_TAILS.size()]
		_space_player.volume_db = lerpf(-15.0, -1.0, k)
		_space_player.pitch_scale = randf_range(0.94, 1.06)
		_space_player.play()
	# La música "bombea": baja de golpe y vuelve despacio, como si el golpe la empujara.
	var dip: float = lerpf(-4.0, -13.0, k)
	if _duck_db > dip:
		_set_duck(dip)
	_release_duck(0.5 + 1.6 * k)


func _tween_duck(db: float, sec: float, ease_mode: Tween.EaseType) -> void:
	if _duck_tween:
		_duck_tween.kill()
	_duck_tween = create_tween()
	(
		_duck_tween
		. tween_method(_set_duck, _duck_db, db, maxf(sec, 0.01))
		. set_trans(Tween.TRANS_SINE)
		. set_ease(ease_mode)
	)


func _release_duck(sec: float) -> void:
	_tween_duck(0.0, sec, Tween.EASE_IN)


func _set_duck(db: float) -> void:
	_duck_db = db
	for amp: AudioEffectAmplify in _duck:
		amp.volume_db = db


func get_duck_db() -> float:
	return _duck_db
