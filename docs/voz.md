# Hechizos por voz (prueba)

Se dice el nombre de un hechizo y sale, sin tecla: las seis Artes, las 21 combinaciones ("¡Bola de Fuego!") y los seis
elementos. En una combinación las manos toman los elementos que haga falta y se carga sola hasta arriba (un clic la
suelta antes). Las teclas de siempre siguen valiendo. Todo se reconoce en el PC del jugador: el sonido no se envía ni se guarda. **No está en `main`**: es una prueba.

## Cómo funciona

| Pieza | Qué hace |
|---|---|
| `game/voice/voice_spells.gd` | Cuándo se escucha, qué frase es cada hechizo y lanzarlo (`SpellArts.try_begin`, `SpellCaster.speak`). Hijo de `SpellCaster`. |
| `game/voice/voice_ear_worker.gd` | En su hilo: lee el micrófono, lo pasa al reconocedor y decide si se ha dicho una frase. |
| `game/ui/voice_badge.gd` | El micrófono, abajo a la izquierda, y el hechizo dicho, bajo la mira. |
| `tools/voice/` | `VoiceEar`, la GDExtension que une Godot con [Vosk](https://alphacephei.com/vosk/), y `build.py`, que la compila. |

La carpeta de voz (`voz/`: `VoiceEar`, Vosk y el modelo de español) **no va en el proyecto**: se carga al vuelo si está junto
al ejecutable o en `user://voz`. Sin ella el juego va igual y la opción no sale. Los nombres salen de su `display_name`:
uno nuevo ya se puede decir. En otro idioma harían falta su modelo (`modelo-en`) y medirlo; sin él, se dicen en español.

El micrófono está abierto mientras la opción está encendida, pero sólo se reconoce mientras se juega: en los menús o con otra
ventana delante, lo que se oye se tira.

## Que no salgan solos

Escuchando siempre, una charla cualquiera lanzaba hechizos (35 en 10 minutos). Se evita con cuatro reglas:

- El reconocedor conoce también unas 120 palabras corrientes (`FILLERS_ES`): entiende la charla como charla.
- Un nombre de varias palabras vale con 2 palabras delante como mucho ("dale, bola de fuego").
- Uno de una sola palabra ("rayo") tiene que decirse solo, entre silencios, y con confianza de 0,8. Por eso tarda más.
- Un nombre de varias palabras espera 0,25 s sin cambios (`SETTLE_SEC`): con menos salía otro a media palabra.

Medido escuchando seguido, con 6 voces sintéticas:

| | |
|---|---|
| Hechizos dichos, la mitad con el juego sonando por los altavoces | 583 de 600 (97 %); ninguna vez salió otro |
| Demora tras callarse | varias palabras, 0,1 a 0,3 s; una palabra, 0,7 a 0,9 s |
| 17 minutos de charla, con muchas de las palabras puestas adrede | 2 hechizos solos ("viento" y "escarcha") |
| 12 minutos de música y efectos del juego | ninguno |
| 3 minutos de ruido | ninguno |

## Por qué Vosk

Medido frase a frase con 6 voces **sintéticas** a tres velocidades.

| | Aciertos | Tarda | Pesa |
|---|---|---|---|
| Vosk, modelo pequeño, sólo las seis Artes | 324 de 324, también con ruido fuerte (5 dB) | sale al callarse (de -0,3 a 0,2 s) | 58 MB + 55 MB de bibliotecas |
| Vosk, los 33 nombres | 1.161 de 1.188 (98 %; con ruido de 15 dB o sin él); 2 veces, otro hechizo | ver arriba | igual |
| Whisper tiny y base | 6 de 36 (exige el nombre exacto) | 0,12 y 0,16 s por frase, tras acabarla | 99 y 153 MB |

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
