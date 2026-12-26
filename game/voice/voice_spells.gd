class_name VoiceSpells
extends Node
## Hechizos por voz: se dice el nombre de un hechizo y sale, sin tecla: un Arte, una combinación
## (Bola de Fuego) o un elemento (Rayo). Escucha mientras se juega, no en los menús ni con otra
## ventana delante. Se enciende en Opciones, que baja la carpeta de voz (`VoicePack`) la primera
## vez; las teclas de siempre siguen valiendo. Hijo de `SpellCaster`. El sonido no sale del
## ordenador ni se guarda.

## Se ha dicho el nombre de un hechizo (`known`: y se puede lanzar).
signal heard(spell: Resource, known: bool)

enum State { OFF, DOWNLOADING, FAILED, LOADING, READY, NO_MIC }

## Otras formas de entender un nombre, en español.
const ALIASES: Dictionary[String, String] = {"arcana": "arcano"}
## DOOM, que acaba la partida: aquí basta con que lo parezca, porque hay que decirlo dos veces
## (`Doom.speak`).
const DOOM_WORDS: PackedStringArray = ["doom", "dum"]
## Las palabras más corrientes (las que suenan a un hechizo, como "hace" con "haz", no están).
const FILLERS_ES: String = (
	"el la los las un una unos y o a en con por para que no sí se me te lo le es era hay mucho muy "
	+ "más ya como pero si mi tu su este esta ese esa eso esto todo todos nada algo aquí ahí ahora "
	+ "hoy ayer mañana después luego bueno vale pues dale mira espera voy vamos tengo tiene quiero "
	+ "puedo creo sé ver ir hacer vez tiempo día noche juego cristal mago bicho maná gracias favor "
	+ "cómo qué cuándo dónde quién porque cuando fue estaba está están son he ha al del de tres dos "
	+ "uno"
)

var caster: SpellCaster
var state: State = State.OFF
## Las pruebas no tienen ratón que capturar.
var always_listen: bool = false
## Volumen del micrófono (0..1).
var level: float:
	get:
		return _worker.level if _worker else 0.0

## 0..1 de la descarga de la carpeta de voz.
var download: float:
	get:
		return _pack.progress()

var _pack: VoicePack
var _worker: VoiceEarWorker
## Frase -> lo que lanza: ArtDef, SpellRecipe o ElementDef.
var _phrases: Dictionary[String, Resource] = {}
var _focused: bool = true


func setup(p_caster: SpellCaster) -> void:
	caster = p_caster
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pack = VoicePack.shared(get_tree())
	_pack.finished.connect(_on_downloaded)
	Settings.changed.connect(_apply_option)
	Events.locale_changed.connect(_reload)
	_apply_option()


func _exit_tree() -> void:
	_close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true


func _process(_delta: float) -> void:
	if _worker:
		_worker.active = is_listening()


## Lo que se diga ahora puede lanzar un hechizo.
func is_listening() -> bool:
	return state == State.READY and (always_listen or (_focused and FreeMouse.playing()))


## Nombre de un hechizo tal como se dice: en minúsculas y sin signos.
static func spoken(text: String) -> String:
	return " ".join(text.to_lower().replace("-", " ").split(" ", false))


## Todo lo que se puede decir (las reacciones no se lanzan).
static func spells() -> Array[Resource]:
	var out: Array[Resource] = []
	out.append_array(SpellArts.DEFS)
	out.append_array(SpellCaster.ELEMENTS)
	for r: SpellRecipe in SpellCaster.RECIPES:
		if not r.is_reaction:
			out.append(r)
	return out


func _apply_option() -> void:
	if Settings.voice_cast and state == State.OFF:
		_open()
	elif not Settings.voice_cast and state != State.OFF and state != State.DOWNLOADING:
		_close()


func _on_downloaded(ok: bool) -> void:
	state = State.OFF if ok else State.FAILED
	_apply_option()


func _reload() -> void:
	if _worker:
		_close()
		_apply_option()


func _open() -> void:
	var dir: String = VoicePack.dir()
	if dir == "":
		if VoicePack.available():
			state = State.DOWNLOADING
			_pack.download()
		return
	# Sin modelo del idioma del juego, los nombres se dicen en español.
	var locale: String = TranslationServer.get_locale().get_slice("_", 0)
	var model: String = dir.path_join("modelo-" + locale)
	var translated: bool = locale != "es" and DirAccess.dir_exists_absolute(model)
	if not translated:
		model = dir.path_join("modelo-es")
	_phrases.clear()
	for spell: Resource in spells():
		var said: String = str(spell.get(&"display_name"))
		_phrases[spoken(tr(said) if translated else said)] = spell
	var fillers := PackedStringArray()
	if not translated:
		fillers = FILLERS_ES.split(" ")
		for alias: String in ALIASES:
			_phrases[alias] = _phrases[ALIASES[alias]]
	# El ajuste se mira al abrir el micrófono; así no hace falta para quien no usa la voz.
	ProjectSettings.set_setting("audio/driver/enable_input", true)
	var mic: Error = AudioServer.set_input_device_active(true)
	_worker = VoiceEarWorker.new()
	_worker.opened.connect(_on_opened.bind(mic == OK))
	_worker.said.connect(_on_said)
	var words := PackedStringArray(_phrases.keys())
	words.append_array(DOOM_WORDS)
	_worker.loose = DOOM_WORDS
	if _worker.start(dir, model, words, fillers, AudioServer.get_input_mix_rate()):
		state = State.LOADING
	else:
		_close()


func _close() -> void:
	if _worker:
		_worker.stop()
		_worker = null
		AudioServer.set_input_device_active(false)
	state = State.OFF


func _on_opened(ok: bool, mic: bool) -> void:
	if not ok:
		_close()
	elif state == State.LOADING:
		state = State.READY if mic else State.NO_MIC


## Sonido que no viene del micrófono (pruebas).
func hear(frames: PackedVector2Array) -> void:
	_worker.feed(frames)


func _on_said(phrase: String) -> void:
	if not is_listening():
		return
	var doom: Doom = get_tree().get_first_node_in_group(&"doom") as Doom
	if DOOM_WORDS.has(phrase):
		if doom:
			doom.speak()
		return
	if doom and doom.is_busy():
		return
	var spell: Resource = _phrases[phrase]
	var known: bool = true
	if spell is ArtDef:
		known = caster.arts.is_known(spell as ArtDef)
		caster.arts.try_begin(SpellArts.DEFS.find(spell), true)
	else:
		known = caster.speak(spell)
	if not known:
		Events.hint.emit(tr("ESE HECHIZO AÚN NO LO CONOCES"), Color("#a5dae5"))
	heard.emit(spell, known)
