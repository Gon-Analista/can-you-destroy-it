class_name HandAnimator
extends RefCounted
## Decide qué animación hace una mano 3D y funde unas con otras. Los clips (hechos en Blender,
## `tools/blender/hand_clips.py`) empiezan y acaban en tres poses: `rest`, `hold` y `cradle`.
##   sin llama -> rest · con llama -> hold · manos juntas -> cradle
##   lanzar -> uno de `CASTS`, por turnos · lanzar con las manos juntas -> release
##   cambiar de elemento -> snap · recoger -> grab · subir de nivel -> power
##   un rato quieta con la llama -> un gesto suelto de `IDLES`

const CASTS: Array[StringName] = [&"cast_push", &"cast_point", &"cast_slash"]
const IDLES: Array[StringName] = [&"idle_ripple", &"idle_circle", &"idle_show"]
const LOOPS: Array[StringName] = [&"rest", &"hold", &"cradle"]
## Segundos del golpe de cada lanzamiento: hasta entonces nada lo corta salvo otro lanzamiento.
const STRIKE: Dictionary[StringName, float] = {
	&"cast_push": 0.3, &"cast_point": 0.33, &"cast_slash": 0.3, &"release": 0.5
}
## Segundos sosteniendo la llama hasta hacer un gesto suelto (mínimo y máximo).
const IDLE_WAIT := Vector2(6.0, 13.0)

var clip: StringName = &"hold"

var _player: AnimationPlayer
var _side: int = 0
var _t: float = 0.0
var _next_cast: int = 0
var _idle_in: float = 0.0
var _last_idle: int = -1


func _init(player: AnimationPlayer, side: int) -> void:
	_player = player
	_side = side
	_next_cast = side  # las dos manos no lanzan igual a la vez
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for name: StringName in LOOPS:
		_player.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	_wait_idle()
	_play(&"hold", 0.0)


## Gesto breve: `cast`, `snap`, `grab` o `power`. Con las manos juntas sólo cuenta lanzar.
func gesture(name: StringName) -> void:
	if name == &"cast":
		if clip == &"cradle":
			_play(&"release", 0.05)
		else:
			_play(CASTS[_next_cast], 0.04)
			_next_cast = (_next_cast + 1) % CASTS.size()
	elif clip != &"cradle" and not _striking():
		_play(name, 0.08)


## `lifted`: sostiene su llama. `joining`: las manos se están juntando o ya lo están.
func advance(delta: float, lifted: bool, joining: bool) -> void:
	_t += delta
	var done: bool = clip not in LOOPS and _t >= _player.get_animation(clip).length
	if joining:
		if clip != &"cradle" and not (clip == &"release" and _striking()):
			_play(&"cradle", 0.2)
	elif clip == &"cradle":
		_play(&"hold" if lifted else &"rest", 0.25)
	elif STRIKE.has(clip):
		if done:
			_play(&"rest", 0.12)
		elif lifted and not _striking():
			_play(&"hold", 0.26)
	elif clip == &"rest":
		if lifted:
			_play(&"raise", 0.1)
	elif clip == &"hold":
		if not lifted:
			_play(&"lower", 0.1)
		elif _t >= _idle_in:
			_play_idle()
	elif done:
		_play(&"rest" if clip == &"lower" else &"hold", 0.12)
	elif clip in IDLES and not lifted:
		_play(&"lower", 0.15)
	_player.advance(delta)


func _striking() -> bool:
	return STRIKE.has(clip) and _t < STRIKE[clip]


func _play(name: StringName, blend: float) -> void:
	clip = name
	_t = 0.0
	_player.play(name, blend)
	if name in LOOPS:
		if name == &"hold":
			_wait_idle()
		# La derecha va a destiempo: dos reflejos exactos delatan el espejo, y al cargar una mano
		# sube mientras la otra baja.
		if _side == 1:
			_player.seek(_player.get_animation(name).length * 0.5)
	else:
		_player.seek(0.0)


func _play_idle() -> void:
	var pick: int = randi_range(0, IDLES.size() - 2)
	if pick >= _last_idle and _last_idle >= 0:
		pick += 1
	_last_idle = pick
	_play(IDLES[pick], 0.25)


func _wait_idle() -> void:
	_idle_in = randf_range(IDLE_WAIT.x, IDLE_WAIT.y)
