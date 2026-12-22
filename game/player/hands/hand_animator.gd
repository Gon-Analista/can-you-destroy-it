class_name HandAnimator
extends RefCounted
## Elige el cuadro de una mano animada (`HandAnimSet`). Los clips empiezan y acaban en poses
## comunes, así que se encadenan sin saltos:
##   rest <-raise-> hold <-join-> cradle     (bucles y paso entre ellos)
##   hold -cast-> (empuje) -relax-> rest, o -recover-> hold si ya ha recargado
##   cradle -release-> (empuje), igual
##   hold -wind / grab-> hold
## Lo mueve `WizardHands`, que le dice en cada fotograma si la llama está encendida y cuánto se
## han juntado las manos.

const PUSHES: Array[StringName] = [&"cast", &"release"]
const JOINED: Array[StringName] = [&"join", &"cradle"]

var clip: StringName = &"hold"

var _set: HandAnimSet
var _t: float = 0.0
var _reverse: bool = false
var _frame: int = 0


func _init(anim_set: HandAnimSet) -> void:
	_set = anim_set
	_frame = _set.clips[clip].x


func frame() -> int:
	return _frame


## Gesto breve (`cast`, `wind` o `grab`). Con las manos juntas sólo cuenta lanzar, que suelta el
## combinado; reunir poder y recoger no cortan un empujón.
func gesture(name: StringName) -> void:
	if name == &"cast":
		_play(&"release" if clip in JOINED else &"cast")
	elif clip not in JOINED and clip not in PUSHES:
		_play(name)


## `lifted`: la mano sostiene su llama. `join`: 0 separadas, 1 juntas.
func advance(delta: float, lifted: bool, join: float) -> void:
	_t += delta
	if clip not in PUSHES:
		if join >= 1.0:
			if clip != &"cradle":
				_play(&"cradle")
		elif join > 0.0:
			_play(&"join")
			var last: int = _set.clips[clip].y - 1
			_frame = _set.clips[clip].x + roundi(join * last)
			return
		elif clip in JOINED:
			_play(&"hold")
	match clip:
		&"rest":
			if lifted:
				_play(&"raise")
		&"hold":
			if not lifted:
				_play(&"raise", true)
		&"cradle":
			pass
		_:
			if _t >= _length():
				_play(_next(lifted))
	_frame = _frame_at(_t)


func _next(lifted: bool) -> StringName:
	match clip:
		&"cast", &"release":
			return &"recover" if lifted else &"relax"
		&"relax":
			return &"rest"
		&"raise":
			return &"rest" if _reverse else &"hold"
	return &"hold"


func _play(name: StringName, reverse: bool = false) -> void:
	clip = name
	_reverse = reverse
	_t = 0.0


func _length() -> float:
	var c: Vector3i = _set.clips[clip]
	return float(c.y) / float(maxi(c.z, 1))


## Los bucles dan la vuelta; los gestos se quedan en el último cuadro.
func _frame_at(time: float) -> int:
	var c: Vector3i = _set.clips[clip]
	var k: int = floori(time * c.z)
	if clip == &"rest" or clip == &"hold" or clip == &"cradle":
		k = k % c.y
	else:
		k = mini(k, c.y - 1)
	return c.x + (c.y - 1 - k if _reverse else k)
