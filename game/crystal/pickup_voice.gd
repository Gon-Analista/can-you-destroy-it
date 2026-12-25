class_name PickupVoice
extends AudioStreamPlayer
## La única voz de los fragmentos que absorbe el mago: a mano, con la Telequinesis, el Vórtice o la
## Gravedad. Un soplo grave y apagado, por debajo de los hechizos y de la rotura del cristal.
##
## Suena con el primero y, si llegan muchos seguidos, cada vez menos a menudo y más bajo: una lluvia
## de fragmentos es un murmullo, no un sonido por pieza (el equipo, 2026-12-25: "el sonido de
## absorber cristales sigue siendo demasiado molesto", "quita bastante la epicidad").

const STREAMS: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_shard_pickup_01.ogg"),
	preload("res://audio/sfx/sfx_shard_pickup_02.ogg"),
]
## Espera mínima entre dos sonidos (s): al empezar y en plena racha.
const GAP_SEC := Vector2(0.18, 0.6)
## Volumen (dB): al empezar y en plena racha.
const VOLUME := Vector2(0.0, -8.0)
## Sonidos seguidos hasta la racha completa y pausa (s) que la termina.
const STREAK_FULL: int = 8
const STREAK_END_SEC: float = 1.5
## Tono del fragmento más grande y del más pequeño: apenas cambia, nunca se vuelve agudo.
const PITCH := Vector2(0.84, 1.06)

## Veces que ha sonado (pruebas).
var played: int = 0

var _streak: int = 0
var _since: float = INF


func _ready() -> void:
	bus = &"SFX"
	stream = SoundTakes.pool(STREAMS, 1.05)
	max_polyphony = 2


func _process(delta: float) -> void:
	_since += delta


## Se ha absorbido un fragmento de este tipo.
func absorb(type: ShardType) -> void:
	if _since > STREAK_END_SEC:
		_streak = 0
	var k: float = minf(1.0, float(_streak) / STREAK_FULL)
	if _since < lerpf(GAP_SEC.x, GAP_SEC.y, k):
		return
	_since = 0.0
	_streak += 1
	played += 1
	volume_db = lerpf(VOLUME.x, VOLUME.y, k)
	pitch_scale = remap(clampf(type.pickup_pitch, 0.5, 1.45), 0.5, 1.45, PITCH.x, PITCH.y)
	play()
