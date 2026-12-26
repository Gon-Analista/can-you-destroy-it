# Artes por voz (prueba)

Se mantiene **Ctrl**, se dice el nombre de un Arte ("¡Titán de Piedra!") y sale. Las teclas de siempre siguen valiendo. Todo se
reconoce en el PC del jugador: el sonido no se envía ni se guarda. **No está en `main`**: es una prueba.

## Cómo funciona

| Pieza | Qué hace |
|---|---|
| `game/voice/voice_spells.gd` | La tecla, qué frase es cada Arte y lanzarla (`SpellArts.try_begin`). Hijo de `SpellCaster`. |
| `game/voice/voice_ear_worker.gd` | En su hilo: lee el micrófono y lo pasa al reconocedor. |
| `game/ui/voice_badge.gd` | El micrófono y lo entendido, bajo la mira. |
| `tools/voice/` | `VoiceEar`, la GDExtension que une Godot con [Vosk](https://alphacephei.com/vosk/), y `build.py`, que la compila. |

La carpeta de voz (`voz/`: `VoiceEar`, Vosk y el modelo de español) **no va en el proyecto**: se carga al vuelo si está junto
al ejecutable o en `user://voz`. Sin ella el juego va igual y la opción no sale. Los nombres salen de `ArtDef.display_name`:
un Arte nueva ya se puede decir. En otro idioma harían falta su modelo (`modelo-en`) y medirlo; sin él, se dicen en español.

El micrófono está abierto mientras la opción está encendida, pero sólo se reconoce con la tecla apretada.

## Por qué Vosk

Medido el 2026-12-25 con 6 voces **sintéticas** a tres velocidades (108 grabaciones de Artes y 72 de otras frases):

| | Aciertos | Tarda | Pesa |
|---|---|---|---|
| Vosk, modelo pequeño, sólo las seis frases | 108 de 108, también con ruido fuerte (5 dB) | sale unos 0,0 s tras callarse (de -0,3 a 0,2) | 58 MB + 55 MB de bibliotecas |
| Whisper tiny y base | 6 de 36 (exige el nombre exacto) | 0,12 y 0,16 s por frase, tras soltar | 99 y 153 MB |

Con Vosk, 0 de 216 frases ajenas lanzaron un Arte al soltar, y 4 mientras se hablaba. Para lanzar antes de soltar hay que
esperar 0,25 s sin cambios (`SETTLE_SEC`): con menos, el 2 % salía otra Arte. Falta medirlo con personas y sus micrófonos.

## Entrega

- **Parzel:** no ve nada nuevo, porque en `game/` sólo hay GDScript. Falta comprobarlo con un commit suyo.
- **Actualización automática:** el código llegaría como siempre. La carpeta de voz tendría que bajarla el juego aparte, a
  `user://voz` (unos 60 MB comprimida; en Cloudflare, en trozos de menos de 25 MiB). Eso no está hecho.

## Probar

```bash
python3 tools/voice/build.py windows build/PruebaVoz --game   # juego de prueba
godot --headless --path game --script res://tests/smoke/voice_smoke.gd -- --wavs=$PWD/tools/voice/muestras
```

El juego de prueba tiene las seis Artes sin recarga ni coste, no se actualiza y juega con una copia de la partida (carpeta
`CanYouDestroyIt-PruebaVoz`). La prueba necesita la carpeta de voz en su sitio. `.github/workflows/voz.yml` la pasa en Windows.
