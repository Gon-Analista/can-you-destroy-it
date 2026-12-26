# Créditos y licencias

## Fuentes

| Recurso | Archivo | Autor | Licencia |
|---|---|---|---|
| Fusion Pixel Font (letras latinas de Ark Pixel Font) | `game/ui/fonts/fusion_pixel_*.woff2` | TakWolf y colaboradores | SIL Open Font License 1.1 (`game/ui/fonts/FUSION_PIXEL_OFL.txt`) |
| Pixelify Sans (rótulos grandes) | `game/ui/fonts/pixelify_sans_bold.woff2` | The Pixelify Sans Project Authors (Stefie Justprince) | SIL Open Font License 1.1 (`game/ui/fonts/PIXELIFY_SANS_OFL.txt`) |
| Skranji Bold (letras del logotipo, ya dibujadas: la fuente no va en el juego) | `art_source/title/Skranji-Bold.ttf` | Font Diner | SIL Open Font License 1.1 (`art_source/title/SKRANJI_OFL.txt`) |

Pixelify Sans viene del paquete de Fontsource (`@fontsource/pixelify-sans`). Fusion Pixel viene del
paquete npm `@vp-tw/cjk-web-fonts-fusion-pixel-font` (subconjuntos de la versión 2026.08.11);
`tools/make_ui_fonts.py` junta los bloques latinos y genera las negritas.

## Arte generado con Sprite AI

Las manos del mago (`game/player/hands/`) y el orbe mágico (`game/fx/textures/magic_orb.png`) se generaron con
Sprite AI (https://www.sprite-ai.art) desde la cuenta del equipo. Registro y ids en `docs/sprite_ai.md`.
Pendiente: confirmar los términos de uso comercial de Sprite AI antes de publicar.

## Modelos 3D de terceros

| Recurso | Archivo | Autor | Licencia |
|---|---|---|---|
| Malla base de la mano (`generic-hand`, WebXR Input Profiles 1.0.20) | `art_source/blender/generic_hand/left.glb`, usada en `game/player/hands/wizard_hand.glb` | © 2019 Amazon | MIT (`art_source/blender/generic_hand/LICENSE.md`) |

El antebrazo, la manga, las joyas, la piel, el esqueleto y las animaciones son propios.

## Sonidos

Los efectos son mezclas propias (`tools/sfx/`) hechas con grabaciones **CC0** (dominio público: no obligan a citar a
nadie; se anotan aquí por agradecimiento y para saber de dónde salen).

| Grabaciones | Autores | Paquete de npm del que se bajan |
|---|---|---|
| Golpes, ciencia ficción, rol, interfaz, casino | Kenney | `game-sound-effects` 0.2.5 |
| Animales, agua, truenos, viento, monstruos, objetos | Colaboradores de OpenGameArt y Freesound (FSD50K) | `game-sound-effects` 0.2.5 |
| Ambientes, campanas, tambores | Sonic Pi | `supersonic-scsynth-samples` 0.107.1 |
| Brillos, golpes de cine, mecanismos | SFX Kit (Wyzowl) | `@fastmotion/sfx` 0.7.0 |
| Muelles, silbatos, gongs, soplidos | Ben Burnes, Motion Monkey y otros | `media-cut-workbench-sounds-sfx` 0.1.0 |
| Instrumentos de orquesta | VSCO 2 CE y VCSL (Versilian Studios) | `@minicut/music-samples-1` y `-2` 1.0.0 |

No hay voces ni sonidos generados con IA. La música es propia (`tools/music_*.py`).

## Arte propio

El resto del arte es propio, generado por código en este repo (`game/core/mesh_kit.gd`, `game/world/`, `game/crystal/`).

`docs/referencias/` contiene imágenes de referencia, no se usan como recursos del juego.

## Voz (sólo en la carpeta `voz/`, ver docs/voz.md)

- [Vosk](https://github.com/alphacep/vosk-api) y sus modelos `vosk-model-small-es-0.42` y `vosk-model-small-en-us-0.15`: Apache 2.0.
- [godot-cpp](https://github.com/godotengine/godot-cpp): MIT.
- `tools/voice/muestras/es/`: voz sintética de Piper `es_ES-davefx-medium` (CC0).
- `tools/voice/muestras/en/`: voz sintética de Piper `en_US-libritts_r-medium`, entrenada con
  [LibriTTS-R](https://www.openslr.org/141/) (CC BY 4.0).
