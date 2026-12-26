class_name VoiceSpells
extends Node
## Hechizos por voz: se dice el nombre de un hechizo y sale, sin tecla: un Arte, una combinación
## (Bola de Fuego) o un elemento (Rayo). Escucha mientras se juega, no en los menús ni con otra
## ventana delante. Viene encendido (se apaga en Opciones); la carpeta de voz la baja `VoicePack`
## al abrir el juego la primera vez. Las teclas de siempre siguen valiendo. Hijo de
## `SpellCaster`. El sonido no sale del ordenador ni se guarda.

## Se ha dicho el nombre de un hechizo (`known`: y se puede lanzar).
signal heard(spell: Resource, known: bool)
## Lo que se va entendiendo, para enseñarlo.
signal understood(text: String)

enum State { OFF, DOWNLOADING, FAILED, LOADING, READY, NO_MIC }

## Otras formas de entender un nombre, por idioma del modelo. En español, "Cruel Sun" vale como lo
## diría cualquiera, y con su nombre de antes.
const ALIASES: Dictionary[String, Dictionary] = {
	"es":
	{
		"arcana": "arcano",
		"cruel san": "cruel sun",
		"cruel son": "cruel sun",
		"forja solar": "cruel sun",
	},
	"en": {"still act tight rain": "act tight rain", "solar forge": "cruel sun"},
}
## Nombres tan cortos que salían solos en una charla.
const CAREFUL: PackedStringArray = ["cruel sun", "cruel san", "cruel son"]
## Palabras que el modelo no conoce y lo que oye en su lugar.
const RESPELL: Dictionary[String, String] = {"stalactite": "act tight"}
## DOOM, que acaba la partida: aquí basta con que lo parezca, porque tarda en cargarse y un clic lo
## para (`Doom.speak`).
const DOOM_WORDS: Dictionary[String, String] = {
	"es": "doom dum",
	"en": "doom dome",
}
## Las palabras más corrientes. Faltan las que suenan a un hechizo ("hace" y "haz", "wizard" y
## "blizzard").
const FILLERS: Dictionary[String, String] = {
	"es":
	(
		"el la los las un una unos y o a en con por para que no sí se me te lo le es era hay "
		+ "mucho muy más ya como pero si mi tu su este esta ese esa eso esto todo todos nada algo "
		+ "aquí ahí ahora hoy ayer mañana después luego bueno vale pues dale mira espera voy "
		+ "vamos tengo tiene quiero puedo creo sé ver ir hacer vez tiempo día noche juego cristal "
		+ "mago bicho maná gracias favor cómo qué cuándo dónde quién porque cuando fue estaba "
		+ "está están son he ha al del de tres dos uno"
	),
	"en":
	(
		"the a an i you he she it we they me my your his her our them this that these those "
		+ "here there what where who why how and or but so because then than to of in on at for "
		+ "with from by up down out off over again more less very too just not no yes is are was "
		+ "were be been am does did can can't could will would should have has had get got go "
		+ "going gone come look see know think want need like make take give say said let "
		+ "good great bad big little new now today night day time thing okay well hey wait man "
		+ "dude right really all some any one two three about game crystal mana please thanks "
		+ "back something nothing"
	),
}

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
var _doom_words: PackedStringArray = []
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
	var words: PackedStringArray = text.to_lower().replace("-", " ").split(" ", false)
	for i: int in words.size():
		words[i] = RESPELL.get(words[i], words[i])
	return " ".join(words)


static func _model(dir: String, locale: String) -> String:
	return dir.path_join("modelo-" + locale)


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
	# Los nombres se dicen en el idioma del juego o, si no hay modelo suyo, en español.
	var locale: String = TranslationServer.get_locale().get_slice("_", 0)
	if not FILLERS.has(locale) or not DirAccess.dir_exists_absolute(_model(dir, locale)):
		locale = "es"
	_phrases.clear()
	for spell: Resource in spells():
		var said: String = str(spell.get(&"display_name"))
		_phrases[spoken(tr(said) if locale != "es" else said)] = spell
	for alias: String in ALIASES[locale]:
		var name_said: String = ALIASES[locale][alias]
		if _phrases.has(name_said):
			_phrases[alias] = _phrases[name_said]
	_doom_words = DOOM_WORDS[locale].split(" ")
	# El ajuste se mira al abrir el micrófono; así no hace falta para quien no usa la voz.
	ProjectSettings.set_setting("audio/driver/enable_input", true)
	var mic: Error = AudioServer.set_input_device_active(true)
	_worker = VoiceEarWorker.new()
	_worker.opened.connect(_on_opened.bind(mic == OK))
	_worker.said.connect(_on_said)
	_worker.understood.connect(_on_understood)
	var words := PackedStringArray(_phrases.keys())
	words.append_array(_doom_words)
	_worker.loose = _doom_words
	_worker.careful = CAREFUL
	var fillers: PackedStringArray = FILLERS[locale].split(" ")
	var rate: float = AudioServer.get_input_mix_rate()
	if _worker.start(dir, _model(dir, locale), words, fillers, rate):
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


## Un hechizo sale con su nombre; lo que no se reconoce, con puntos suspensivos.
func _on_understood(text: String) -> void:
	if not is_listening():
		return
	if _phrases.has(text):
		text = tr(str(_phrases[text].get(&"display_name")))
	for word: String in RESPELL:
		text = text.replace(RESPELL[word], word)
	understood.emit(text.replace("[unk]", "..."))


func _on_said(phrase: String) -> void:
	if not is_listening():
		return
	var doom: Doom = get_tree().get_first_node_in_group(&"doom") as Doom
	if _doom_words.has(phrase):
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
