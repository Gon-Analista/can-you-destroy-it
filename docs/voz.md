# Hechizos por voz

Se dice el nombre de un hechizo y sale, sin tecla: las seis Artes, las 21 combinaciones ("¡Bola de Fuego!") y los seis
elementos. En una combinación las manos toman los elementos que haga falta y se carga sola hasta arriba (un clic la
suelta antes). Las teclas de siempre siguen valiendo. Todo se reconoce en el PC del jugador: el sonido no se envía ni se
guarda.

Viene **encendido** (se apaga en Opciones, Controles). La carpeta de voz, de 95 MB, se baja sola de fondo la primera vez que se
abre el juego, y al estar lista lo enseña el tutorial (`Tutorial._watch_voice`). Sólo en Windows de 64 bits. Sin micrófono o sin
internet se dice unos segundos y se juega como siempre.

## Cómo funciona

| Pieza | Qué hace |
|---|---|
| `game/voice/voice_spells.gd` | Cuándo se escucha, qué frase es cada hechizo y lanzarlo (`SpellArts.try_begin`, `SpellCaster.speak`). Hijo de `SpellCaster`. |
| `game/voice/voice_ear_worker.gd` | En su hilo: lee el micrófono, lo pasa al reconocedor y decide si se ha dicho una frase. |
| `game/voice/voice_pack.gd` | Dónde está la carpeta de voz y, si falta, bajarla. |
| `game/ui/voice_badge.gd` | El micrófono, abajo a la izquierda, con lo que va entendiendo; cómo va la descarga y el hechizo dicho, bajo la mira. |
| `tools/voice/` | `VoiceEar`, la GDExtension que une Godot con [Vosk](https://alphacephei.com/vosk/), y `build.py`, que la compila. |

La carpeta de voz (`voz/`: `VoiceEar`, Vosk y los modelos de español e inglés) **no va en el proyecto**: se carga al vuelo si está junto
al ejecutable o en `user://voz/<versión>`. Los nombres salen de su `display_name`:
uno nuevo ya se puede decir.

El micrófono está abierto mientras la opción está encendida, pero sólo se reconoce mientras se juega: en los menús o con otra
ventana delante, lo que se oye se tira.

## En inglés

Se escucha en el idioma del juego, y al cambiarlo en Opciones cambia también la voz. Se dice lo que sale en pantalla: la columna
inglesa de `strings.csv`. Al cambiar ahí el nombre de un hechizo hay que volver a medir, y mirar que el modelo conozca sus
palabras: si falta una, Vosk avisa con "Ignoring word missing in vocabulary" y se pone en `RESPELL` cómo suena
("stalactite", "act tight").

Medido escuchando seguido, con 12 voces sintéticas inglesas y americanas:

| | |
|---|---|
| Hechizos dichos | 95 % (con y sin el juego sonando); una vez salió otro de más |
| 27 minutos de charla, con muchas de las palabras puestas adrede | 1 hechizo solo ("Stone Titan") |
| 10 minutos de música y efectos del juego | ninguno |
| DOOM | 4 de cada 5 veces |

Con acento español muy cerrado (voces españolas leyendo "fáierbol") baja a cerca del 75 %. En otro idioma harían falta su modelo
(`modelo-xx`), sus palabras corrientes (`FILLERS`) y medirlo; sin él, los nombres se dicen en español.

## DOOM

Se dice una vez y carga sola, como si se mantuviera la R: 2,6 segundos con el aviso en pantalla, y **un clic la para**
(`Doom.speak`). Si aún no se sabe, no pasa nada. Mientras carga no sale ningún otro hechizo. Al principio había que decirlo dos
veces, pero se quedaba a medias y parecía roto.

Es una palabra inglesa y el modelo es de español: vale con "doom" o "dum" (en inglés, "doom" o "dome") y con cualquier confianza, siempre sola. Con las voces
sintéticas se entendió 41 de 72 veces, y ninguna por error en 17 minutos de charla. Falta oír cómo va con voces de verdad.

## Que no salgan solos

Escuchando siempre, una charla cualquiera lanzaba hechizos (35 en 10 minutos). Se evita con cuatro reglas:

- El reconocedor conoce también unas 120 palabras corrientes (`FILLERS`): entiende la charla como charla.
- Un nombre de varias palabras vale con 2 palabras delante como mucho ("dale, bola de fuego").
- Uno de una sola palabra ("rayo") tiene que decirse solo, entre silencios, y con confianza de 0,8. Por eso tarda más.
- "Cruel Sun" tiene varias, pero suena a cualquier cosa: va como los de una sola (`CAREFUL`). Así se entiende 53 de 54 veces
  dicho a la española (27 de 27 en inglés) y no salió solo en ninguna charla; sin la regla, 5 veces.
- Un nombre de varias palabras espera 0,3 s sin cambios (`SETTLE_SEC`): con menos salía otro a media palabra.

Medido escuchando seguido, con 6 voces sintéticas:

| | |
|---|---|
| Hechizos dichos, la mitad con el juego sonando por los altavoces | 581 de 600 (97 %); ninguna vez salió otro |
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

- **El código** llega como siempre: con la actualización automática y con Parzel, que en `game/` sólo ve GDScript.
- **La carpeta de voz** es una versión aparte de GitHub (`voz-2`, `voz-windows.zip`). La baja `VoicePack` desde el
  título, después de buscar actualizaciones; comprueba su huella (SHA-256) y sólo la usa si está entera. Si falla, el micrófono sale tachado unos segundos; se reintenta apagando y
  encendiendo la opción o al volver a jugar.

`.github/workflows/voz.yml` la compila, la prueba en Windows, la publica si su número es nuevo y comprueba que se baja. **Una
versión publicada no se cambia ni se borra**: hay juegos que la piden. Para cambiar algo de `tools/voice/`:

1. Subir el número de `tools/voice/VERSION` y hacer push a `main`.
2. Cuando el workflow la publique, poner en `voice_pack.gd` su `VERSION`, `SIZE` y `SHA256` (los escribe el paso "publicar").

## Probar

```bash
python3 tools/voice/build.py windows build/PruebaVoz --game   # juego de prueba
godot --headless --path game --script res://tests/smoke/voice_smoke.gd -- --lang=en --wavs=$PWD/tools/voice/muestras/en
godot --headless --path game --script res://tests/smoke/voice_pack_smoke.gd -- --net   # la descarga
```

El juego de prueba tiene todos los elementos y las seis Artes (éstas, sin recarga ni coste), no se actualiza y juega con una copia de la partida (carpeta
`CanYouDestroyIt-PruebaVoz`). `voice_smoke` necesita la carpeta de voz en su sitio.
