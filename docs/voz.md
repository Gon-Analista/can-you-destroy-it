# Hechizos por voz (prueba)

Se mantiene **Ctrl**, se dice el nombre de un hechizo y sale: las seis Artes, las 21 combinaciones ("¡Bola de Fuego!") y los
seis elementos. En una combinación las manos toman los elementos que haga falta y se carga sola hasta arriba (un clic la
suelta antes). Las teclas de siempre siguen valiendo. Todo se reconoce en el PC del jugador: el sonido no se envía ni se guarda. **No está en `main`**: es una prueba.

## Cómo funciona

| Pieza | Qué hace |
|---|---|
| `game/voice/voice_spells.gd` | La tecla, qué frase es cada hechizo y lanzarlo (`SpellArts.try_begin`, `SpellCaster.speak`). Hijo de `SpellCaster`. |
| `game/voice/voice_ear_worker.gd` | En su hilo: lee el micrófono y lo pasa al reconocedor. |
| `game/ui/voice_badge.gd` | El micrófono y lo entendido, bajo la mira. |
| `tools/voice/` | `VoiceEar`, la GDExtension que une Godot con [Vosk](https://alphacephei.com/vosk/), y `build.py`, que la compila. |

La carpeta de voz (`voz/`: `VoiceEar`, Vosk y el modelo de español) **no va en el proyecto**: se carga al vuelo si está junto
al ejecutable o en `user://voz`. Sin ella el juego va igual y la opción no sale. Los nombres salen de su `display_name`:
uno nuevo ya se puede decir. En otro idioma harían falta su modelo (`modelo-en`) y medirlo; sin él, se dicen en español.

El micrófono está abierto mientras la opción está encendida, pero sólo se reconoce con la tecla apretada.

## Por qué Vosk

Medido con 6 voces **sintéticas** a tres velocidades. Falta medirlo con personas y sus micrófonos.

| | Aciertos | Tarda | Pesa |
|---|---|---|---|
| Vosk, modelo pequeño, sólo las seis Artes | 324 de 324, también con ruido fuerte (5 dB) | sale al callarse (de -0,3 a 0,2 s) | 58 MB + 55 MB de bibliotecas |
| Vosk, los 33 nombres | 1.161 de 1.188 (98 %; con ruido de 15 dB o sin él); 2 veces, otro hechizo | sale 0,1 s tras callarse; los que dudan, al soltar | igual |
| Whisper tiny y base | 6 de 36 (exige el nombre exacto) | 0,12 y 0,16 s por frase, tras soltar | 99 y 153 MB |

Los que más fallan son los cortos: "Arcano" (entiende "arcana"), "Rayo" y "Tierra". Hablar de otra cosa con la tecla apretada
puede lanzar uno si lleva su palabra (de 144 frases así, elegidas a mala idea, 23: "hace mucho viento").
Para lanzar antes de soltar hay que esperar 0,25 s sin cambios (`SETTLE_SEC`): con menos salía otro hechizo a media palabra.

## Entrega

- **Parzel:** no ve nada nuevo, porque en `game/` sólo hay GDScript. Falta comprobarlo con un commit suyo.
- **Actualización automática:** el código llegaría como siempre. La carpeta de voz tendría que bajarla el juego aparte, a
  `user://voz` (unos 60 MB comprimida; en Cloudflare, en trozos de menos de 25 MiB). Eso no está hecho.

## Probar

```bash
python3 tools/voice/build.py windows build/PruebaVoz --game   # juego de prueba
godot --headless --path game --script res://tests/smoke/voice_smoke.gd -- --wavs=$PWD/tools/voice/muestras
```

El juego de prueba tiene todos los elementos y las seis Artes (éstas, sin recarga ni coste), no se actualiza y juega con una copia de la partida (carpeta
`CanYouDestroyIt-PruebaVoz`). La prueba necesita la carpeta de voz en su sitio. `.github/workflows/voz.yml` la pasa en Windows.
