# Sprite AI: arte pixel art por IA

Como no hay artista, los sprites a mano (por ahora, las manos del mago y el orbe) se generan con
**Sprite AI** (https://www.sprite-ai.art), que tiene un servidor MCP.

## La clave nunca va al repo

- **En local (Claude Code)**: define la variable de entorno `SPRITE_AI_API_KEY` con tu clave `sai_sk_…`.
  El `.mcp.json` del repo ya trae el servidor `sprite-ai` y lee la clave de esa variable.
- **En sesiones en la nube**: la clave se guarda como **secreto de red del entorno** `can-you-destroy-it`
  para el host `www.sprite-ai.art`; el proxy la inyecta solo. No hace falta definir nada.
- **Cuenta nueva** (el plan gratis trae 15 tokens): genera la clave en sprite-ai.art y actualiza la
  variable local o el secreto del entorno (en la nube: pedírselo al agente, que abre el formulario seguro).
  Nunca la pegues en un archivo del repo, en un commit ni en el chat.

## Cómo llamarlo sin MCP

`tools/sprite_ai/sai.py` es un cliente mínimo del mismo servidor (útil si el MCP no está cargado):

```bash
python3 tools/sprite_ai/sai.py call sprite_get_balance
```

```bash
python3 tools/sprite_ai/sai.py call sprite_capabilities
```

```bash
python3 tools/sprite_ai/sai.py call sprite_generate '{"prompt": "...", "asset_type": "prop", "width": 192, "height": 192}'
```

La respuesta incluye la imagen en base64 y una URL de descarga sin autenticación.

## Costes (plan gratis: 15 tokens)

| Herramienta | Coste | Uso en este proyecto |
|---|---|---|
| `sprite_generate` | 1 | Imagen nueva desde texto. |
| `sprite_restyle` (modo `pose`, normal) | 2 | Otra pose del mismo personaje: **la forma barata de hacer animaciones**. |
| `sprite_generate_animation` | 14-20 | Hoja animada. Se lleva casi una cuenta entera: evitar. |
| `sprite_rotate` | 12 | 8 direcciones. No aplica a primera persona. |
| `sprite_combine` | 3 | Meter un objeto de un sprite en otro. |
| `sprite_normal_map` | 1 por frame | Normal map para iluminar el sprite en Godot. |

**Estrategia**: generar 1 imagen base (1 token) y sacar poses con `restyle` en modo `pose` (2 tokens cada
una). La animación entre poses se hace en Godot por código (empujones, rebotes, balanceo a píxel entero).
Así una cuenta da 1 base + 7 poses.

## Reglas para que salga bien

- **Primera persona**: pedir explícitamente "seen from the wizard own eyes", antebrazo entrando por abajo,
  `camera_perspective: top_down`. Con la vista por defecto (`side`) sale de perfil y no sirve.
- El prompt describe el sujeto y sus materiales; nada de "pixel art" ni palabras de animación
  ("animate", "walk cycle"…): el generador las rechaza.
- Una mano izquierda con la palma hacia la cámara tiene el **pulgar a la izquierda**. Comprobar la
  lateralidad antes de usar un sprite y reflejar para la otra mano.
- Tamaño: las manos van a 192x192 sobre una pantalla de 640x360, sin escalar. Por encima de 256 ya no se
  puede animar ni cambiar de pose.
- Mantener la paleta de la referencia (mangas violeta oscuro, oro, gemas azules, piel cálida).

## Registro de lo generado

Los ids sirven para seguir trabajando sobre el mismo sprite (más poses, normal maps…) desde la cuenta que los creó.

| Archivo | Qué es | Id (cuenta 1) | Coste |
|---|---|---|---|
| `game/player/hands/hand_l_open.png` | Mano izquierda, palma abierta (base) | `f704df86-8189-4ee8-b255-a8542f07865c` | 1 |
| `game/player/hands/hand_l_charge.png` | Dedos recogidos sujetando el orbe | `5a87cc68-ec51-4e75-add8-8c8cf8d89946` | 2 |
| `game/player/hands/hand_l_cast.png` | Dedos abiertos empujando (lanzar) | `789853d2-f2e8-4465-914a-b654b2a1e070` | 2 |
| `game/player/hands/hand_l_rest.png` | Mano relajada (recargando) | `373a54d2-eeb4-4f21-992c-1012b9c4a90f` | 2 |
| `game/fx/textures/magic_orb.png` | Orbe mágico 48x48 | `aaad1030-c887-4f38-a0bd-06519b38dfb8` | 1 |
| `art_source/sprite_ai/side_*.png` | Primer intento de perfil (descartado para primera persona) | `60fcf7d9-…` y restyles | 7 |

Cuenta 1: 15 de 15 tokens gastados. Las 4 poses con la palma hacia la cámara quedaron descartadas
(`art_source/sprite_ai/hands_v1/`): parecían "manos arriba" y no sujetaban el hechizo como en la referencia.

### Cuenta 2: manos horizontales que se juntan (descartadas)

| Archivo | Qué es | Id (cuenta 2) | Coste |
|---|---|---|---|
| `art_source/sprite_ai/hand_cup_base.png` | Mano izquierda desde el lado del pulgar, palma hacia el centro | `355d1a73-40d3-46eb-bab6-165cf124cdab` | 1 |
| `art_source/sprite_ai/hand_cup_anim_sheet.png` | Animación Custom de 8 frames: la mano se ahueca para sujetar el hechizo | `ac05defa-19ad-4d93-ba81-8d3402a5ca7d` | 14 |
| `art_source/sprite_ai/hands_v2/hand_l_cup_strip.png` | Frames 0-6 procesados (manga alargada, huecos rellenados). Descartadas: los antebrazos en horizontal desde los lados no convencían | derivado | 0 |

Cuenta 2: 15 de 15 tokens gastados.

Procesado: `sprite_generate_animation` devuelve frames donde la mano puede tener huecos transparentes (se ve el
fondo a través); hay que rellenar los huecos internos antes de usarlos sobre 3D. El último frame dibujó una bola
beige (el orbe lo pone `SpellOrb`), por eso se usan sólo los 7 primeros.

### Cuenta 3: manos verticales que se juntan sobre el hechizo (base de la cuenta 4)

| Archivo | Qué es | Id (cuenta 3) | Coste |
|---|---|---|---|
| `art_source/sprite_ai/hand_vertical_base.png` | Mano izquierda en vertical (antebrazo desde abajo), dedos inclinados hacia el centro | `9bd396f4-c966-4964-a100-82a36703a0fe` | 1 |
| `art_source/sprite_ai/hand_vertical_anim_sheet.png` | Animación Custom de 8 frames: los dedos se curvan para acunar el hechizo | `ab94cbab-e861-49d6-a128-77492aa311b6` | 14 |
| `art_source/sprite_ai/hands_v3/hand_l_vertical_strip.png` | Frames 0-5 de esa animación (los 6-7 dibujan una bola); sustituida por las poses de la cuenta 4 | derivado | 0 |

Cuenta 3: 15 de 15 tokens gastados.

En el juego, la carga mueve las manos desde abajo y separadas (recién lanzado) hasta juntas y ahuecadas
(listas), avanzando los frames a la vez; el `SpellOrb` flota sobre las palmas.

### Cuenta 4: poses nuevas desde la mano vertical (en uso)

Diagnóstico previo: la pose de reposo de la cuenta 3 (palma plana hacia la cámara, dedos rectos hacia arriba) se
leía como "manos arriba" y la llama flotaba suelta sobre los dedos. Se importó el frame 0 de la tira vertical
(gratis) y se sacaron poses con `sprite_restyle` modo `pose`, tier normal (2 tokens cada una).

| Archivo (`art_source/sprite_ai/hands_v4/`) | Frame en `hand_l_poses.png` | Qué es | Id (cuenta 4) | Coste |
|---|---|---|---|---|
| (importado) | - | Frame 0 de `hands_v3/hand_l_vertical_strip.png` | `42ed8ff1-cbab-4f0d-b766-05e7db402e89` | 0 |
| `hand_rest.png` | 0 `REST` | Relajada, dedos sueltos hacia el centro (segundo intento) | `1f17d7ad-99f0-4e67-9a95-bb1b996d4cae` | 2 |
| `hand_hold_frente.png` | (antes 1) | 3/4 hacia el centro, palma arriba hacia la cámara, dedos curvados | `81fcf4ea-de44-4cbb-a71a-733df757bab4` | 2 |
| `hand_cradle_frente.png` | (antes 2) | Como la anterior con los dedos más cerrados | `053a0ec4-e032-4061-8851-f0ec64ce83d9` | 2 |
| `hand_hold.png` | 1 `HOLD` | Palma vuelta hacia la llama (a la derecha), lado del pulgar a la vista. Venía con una llama dibujada: borrada | ver `sprite_list_creations` | 2 |
| `hand_cradle.png` | 2 `CRADLE` | Mano en C de lado rodeando el orbe: al juntarlas, las palmas se miran | ver `sprite_list_creations` | 2 |
| `hand_cast.png` | 3 `CAST` | Dorso a la cámara, dedos abiertos empujando | `c262a891-1283-4498-bfd7-60670c3ce30c` | 2 |
| (descartado) | - | Primer reposo: dedos colgando hacia fuera y muñeca corrida | `749603cb-6646-4696-a81a-c365fdea9bb1` | 2 |

Cuenta 4: 14 de 15 tokens gastados; **queda 1**. Las dos primeras versiones de sujetar y acunar miraban a la
cámara ("hacia delante"); se rehicieron mirando a la llama.

Procesado: un píxel de hueco en el reposo rellenado; la manga de `CAST` venía en un violeta más oscuro
(43,0,34) y se pasó al de la paleta (61,2,46) para que `hand_rank.gdshader` la reconozca.

Ideas para una cuenta nueva: un frame intermedio de lanzar (palma hacia delante con los
dedos a medio abrir, 2) para que el empujón tenga 2 frames; una pose de "recoger" para `play_grab` (2); y
`sprite_normal_map` de las 4 poses (1 cada una) para que la llama ilumine las manos de verdad.
