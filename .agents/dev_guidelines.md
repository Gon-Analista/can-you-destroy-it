# Dev Guidelines: Can you destroy it?

> El **cómo** trabajamos. Léelo entero antes de tocar código o assets. El **qué** está en
> `.agents/project_context.md` y en el GDD (`Can_You_Destroy_It_GDD.pdf`).

Tres prioridades, en este orden cuando choquen:

1. **Calidad visual y sensación.** Este juego vive de que cada golpe se vea y se sienta increíble.
2. **Rendimiento.** 60 fps estables en Steam Deck, sin tirones, aunque haya miles de fragmentos.
3. **Simplicidad del código.** La solución más simple que cumpla 1 y 2.

---

## 1. Antes de empezar cualquier tarea

1. Lee `project_context.md` y las secciones del GDD que toque la tarea.
2. **Investiga la mejor tecnología disponible** si la tarea introduce un sistema nuevo (ver sección 2).
3. Define cómo vas a verificar el resultado: qué se ve en pantalla, qué test, qué medición de rendimiento.
4. Si la tarea cambia una decisión del proyecto, actualiza el **registro de decisiones** de `project_context.md`.

## 2. Elegir tecnología: buscar siempre lo mejor

No implementes de memoria un sistema no trivial (shaders de pixel art, destrucción, partículas, guardado,
integración con Steam, audio adaptativo, input, localización...). Antes:

- **Consulta la documentación de Godot 4.7** y sus notas de versión: el motor cambia rápido y puede que ya exista
  una solución integrada (p. ej. 4.7 trae salida HDR y `AreaLight3D`; Jolt viene integrado como motor de física).
- **Busca alternativas actuales**: Asset Store de Godot, GitHub, charlas y artículos recientes de la comunidad.
- **Compara 2 o 3 opciones** con estos criterios:
  - compatible con **Godot 4.7** (probado, no "debería funcionar");
  - licencia compatible con un juego comercial (MIT, BSD, Apache, zlib, CC0);
  - mantenimiento activo (commits e issues recientes);
  - coste de rendimiento medido;
  - cuánto código o dependencia añade.
- **Prefiere lo integrado en el motor** frente a un addon, y un addon pequeño y mantenido frente a uno enorme.
- Anota la elección y el porqué en el registro de decisiones de `project_context.md`.
- Todo addon va en `addons/` con su licencia, y se lista en la sección 13 de este archivo.

Tecnologías ya previstas (validar la versión al integrarlas):

| Necesidad | Opción preferida | Notas |
|---|---|---|
| Física (fragmentos, facetas) | Jolt (integrado en Godot) | Más estable y rápido con muchos cuerpos. |
| Tests | gdUnit4 | Alternativa: GUT. Verificar compatibilidad con 4.7. |
| Lint y formato | gdtoolkit (`gdlint`, `gdformat`) | Ejecutar antes de cada commit. |
| Steam (logros, nube) | GodotSteam (GDExtension) | Sólo a partir de M4. |
| Arte pixel | Aseprite (fuentes `.aseprite`) + exportación PNG | Importar con filtro nearest. |
| Mallas del prototipo | `core/mesh_kit.gd` (prismas, conos, cajas con normales planas y color por vértice) | Corrige el orden de vértices solo. |
| Bichos y familiares | **Blender** por código (`pip install bpy`): `tools/blender/{kit,critters,owls}.py` -> `critters/models/*.glb`, `familiars/models/*.glb` | Colores, tamaño y ojos salen de los `.tres`: si cambian, volver a ejecutarlo. UV.x = vaivén, UV.y = brillo (`critter_toon.gdshader`). |
| Muralla, torres, acantilados, campana y cañón | **Blender** por código: `tools/blender/bulwark.py` -> `defense/models/bulwark.glb` y `warworks.glb` | Las medidas salen de `FortLayout`: si cambia una, cámbiala en los dos sitios. |
| Horda del castillo | **Blender** por código: `tools/blender/horde.py [id] [--preview DIR] [--portraits]` (especies en `horde_small.py`, `horde_elite.py` y `horde_bosses.py`, animaciones en `horde_clips.py`, esqueleto en `horde_rig.py`) -> `defense/models/horde/*.glb` | Un esqueleto y una malla por especie. La zancada (`Stride`) ha de ser paso / tiempo de apoyo, o patinan. Un desplazamiento de hueso que no cambia en todo el clip se pierde al exportar. Verlos: `tests/tools/horde_lab.gd`; medirlos: `horde_bench.gd`. Voces: `FOES` en `tools/sfx/world.py`. |
| Lo que cruza el cielo | **Blender** por código: `tools/blender/sky_creatures.py [id] [--preview DIR]` -> `sky_life/models/*.glb`; en el juego, `SkyLife` y `SkyVisitor` | Una malla sin huesos: la mueve `sky_life/sky_creature.gdshader` (UV.x = aleteo, UV.y = luz propia). Cuándo, por dónde y cómo se mueve cada uno, en `data/sky_life/*.tres`. Uno nuevo: función en el script, `.tres` y a la lista de `sky_life_config.tres`. Para verlo: `tests/tools/sky_life_shots.gd` o `-- --sky-life=whale`. |
| Mapa (casas, muebles, estaciones, paisaje, cristales sueltos) | **Blender** por código: `tools/blender/{hut,sanctum,machines,glutton,land,crystals}.py` (taller común: `forge.py`) -> `*/models/*.glb` | En el juego se cogen por pieza con `ModelKit.add/mesh`. Alfa del color = dibujo de `terrain.gdshader`; UV.y = brillo (`gloss_map` = 1). `plants.glb` y `crystals.glb` se importan sin LOD. Las medidas de los fragmentos salen de `data/shards/*.tres`. Para verlo: `tests/tools/map_shots.gd` y `model_gallery.gd`. |
| Contorno pixel art | `fx/outline.gdshader`: post-proceso de profundidad + normales | Técnica estándar de "3D pixel art" en Godot 4. |
| Efectos de sonido (todos) | `tools/sfx/sources.py` (baja las grabaciones CC0) y `tools/sfx/build.py [--only regex] [--out DIR]` -> `game/audio/sfx/*.ogg` | Mezclas de grabaciones reales con semilla fija. `spells.py`: los sonidos de cada combinación; `world.py`: el resto; `elements.py`: fuego, hielo, rayo, roca...; `kit.py`: el taller; `levels.json`: la sonoridad de cada uno. Todo lo que tiene nota, en La mayor. |
| Elementos y combinaciones | `tools/gen_spells.py` -> `game/data/elements/{bolt,earth,arcane}.tres`, `game/data/spells/{vfx_*,recipe_*}.tres` | Números, textos, colores y sonidos de Rayo, Tierra, Arcano y sus combinaciones; Chispa, Escarcha, Bola de Fuego y Choque Térmico siguen a mano. |
| Balance | `tools/balance_sim.py` | Simula la partida con los datos reales; ver sección 8. |
| Iconos (hechizos, Artes, mejoras, runas, sueños, recursos, rangos, mago del HUD) | `python3 tools/icons/build.py [nombres] [--sheet hoja.png]` -> `game/ui/icons/art/*.png` | Recorta y retoca las hojas pintadas con SpriteCook (`tools/icons/hojas`); cómo pedir más, en `docs/spritecook.md`. En el juego, sólo con `GameIcons.draw(self, &"id", sitio, lado)`: reduce al tamaño exacto de pantalla. Una mejora, runa o sueño nuevos necesitan su entrada en `ART`; prueba: `icons_smoke.gd`. |
| Retratos y caras de la horda | `tools/blender/horde.py --portraits` -> `game/defense/icons/` | Repetir al cambiar un modelo. |
| Sprite del báculo | `tools/make_staff_sprite.py` | Pixel art procedural. |
| Cielo del Grimorio | `tools/sky_art.py [--only nebula\|figures\|<figura>] [--preview DIR]` -> `game/ui/sky/*.webp` | Las figuras se esculpen en 3D en `tools/sky_sculpt.py` (una función por figura) y van en un lienzo de 440x300, el mismo de `UpgradeNode.star_pos` y `StarChart.TRUNKS`. Capturas: `tests/tools/grimoire_shots.gd`. |
| Música | `tools/music_synth.py` (valle por capas) y `tools/music_title.py` (vals del título) | Mismos instrumentos sintetizados; bucles sin costura. |
| Cielo (nubes y noche) | `tools/sky_clouds.py` (numpy + scipy) -> `game/world/sky/{clouds_a,clouds_b,night_sky}.webp`; en el juego, `world/sky.gdshader` y `CrystalClouds` | Cada nube guarda la luz desde seis lados; los colores los reparte `DayNight`. `night_sky.webp` sale de la nebulosa del Grimorio (`--nebula`). Para verlo: `tests/tools/sky_shots.gd`. |
| Cristal destructible | `tools/crystal_volume.py` (numpy + scipy) -> `game/crystal/data/crystal_volume.bin`; en el juego `CrystalVolume` + `CrystalChunks` | La forma, las capas, las geodas y las densidades se cambian en el script y se vuelve a hornear. |
| DOOM | `tools/make_doom_scroll.py` -> `ending/doom/doom_sheet.png`; sonidos `sfx_doom*` en `tools/sfx/world.py` | Los tiempos de `sfx_doom` son las constantes de `Doom`. Vídeo: `tests/tools/doom_shots.gd`; prueba: `doom_smoke.gd`. |
| Textos e idiomas | `tools/extract_strings.py` -> `game/localization/strings.csv` | Conserva las traducciones; prueba: `localization_smoke.gd`. |
| Avisos de GDScript | `tools/gd_warnings.py [--summary] [filtros]` | Los del Depurador del editor (vía su LSP); deben ser 0. |
| Estelas de hechizos | `spells/vfx/spell_trail.gd` (`ImmediateMesh` orientada a cámara + `spell_trail.gdshader`) | Píxeles sólidos con bandas; se estrecha cerca de la cámara. |
| Título, logotipo, icono y arranque | `tools/blender/title_scene.py` (escena en **Blender**, capas en `art_source/title/`) y `tools/title_art.py` -> `game/title/title_*.png`, `title_logo_pieces.gd`, `game/branding/` | Unos 20 s los dos. Para verlo sin abrir el juego: `title_art.py --preview RUTA.png`. |
| Fuentes | Fusion Pixel (Ark Pixel) 10 px normal y negrita y 12 px negrita, OFL, por `ui/ui_fonts.gd` (`UiFonts.BODY/BOLD/TITLE`); Pixelify Sans en rótulos grandes; el logotipo del título son sprites | Importadas sin antialiasing, hinting ni subpíxel; 1 píxel de fuente = 1 píxel del juego. `tools/make_ui_fonts.py` las prepara. |
| Sprites pixel art (manos, efectos) | **Sprite AI** (MCP `sprite-ai` en `.mcp.json`, o `tools/sprite_ai/sai.py`) | No hay artista: es la fuente de arte 2D. Ver sección 15 y `docs/sprite_ai.md`. |
| Manos animadas | `tools/blender/make_hands.py` (Blender 5.2 como módulo `bpy`, Python 3.13) -> `player/hands/wizard_hand.glb` y `wizard_hand_skin.png` | Poses en `hand_poses.py`, animaciones en `hand_clips.py`, piel y sellos en `hand_skin.py`. Para verlas: `tests/tools/hands_lab.gd` (`--clip= --rank= --night`). |
| Hechizos con cuerpo (fuego, roca, hielo) | **Blender** por código (`pip install bpy`): `tools/blender/spells.py` -> `spells/models/*.glb`; en el juego, `SpellModel` y `SpellVisualDef.model` | Las mallas no llevan color: las UV guardan datos (grieta, arista, lengua) y pintan `spells/vfx/spell_{rock,ice,flame,bits}.gdshader` con la rampa del hechizo. Ver `tests/vfx_gallery/models_lab.tscn` y, en partida, `tests/tools/spell_shots.gd`. |
| VFX de hechizos | `spells/vfx/spell_orb.gd` + un `SpellVisualDef` (`.tres`) | Núcleo, cintas, destellos y luz; píxeles sólidos y animación a `anim_fps`. Probar en `tests/vfx_gallery/`. |

## 3. Proyecto Godot

- **Versión fija:** Godot **4.7** estable. No subir de versión sin anotarlo en el registro de decisiones y probar todo.
- **Renderer:** Forward+ (PC y Steam Deck). Evaluar Mobile sólo si el rendimiento en Deck lo exige.
- **Física:** Jolt, tick de física a 60 Hz.
- **Proyecto en la carpeta `game/`** (`game/project.godot`), para que docs y herramientas queden fuera del árbol del motor.
- Configuración ya aplicada en `game/project.godot`: viewport 640x360, stretch `canvas_items` con escalado
  `fractional` (llena cualquier resolución; decisión 2026-12-01),
  filtro nearest por defecto, Jolt, avisos de tipado como error y mapa de entrada base. No cambiarla sin anotarlo.

### 3.1 Estructura de carpetas (por funcionalidad, no por tipo)

```
game/
  project.godot
  addons/                 # addons de terceros, cada uno con su LICENSE
  autoload/               # singletons (ver 4.3)
  core/                   # utilidades sin dependencias de escena (math, formatting, pools)
  data/                   # recursos .tres de diseño: elementos, hechizos, mejoras, capas, balance
  world/                  # valle, fondo parallax, iluminación, cielo
  crystal/                # Cristal Madre, facetas, capas, fragmentos
  pylon/                  # Pilón de Maná
  sanctum/                # Santuario y sus estaciones
  player/                 # controlador primera persona, manos, recogida
  spells/                 # elementos, proyectiles, combinaciones, runas
  familiars/
  ui/                     # HUD, Grimorio, menús, fuentes
  fx/                     # shaders, partículas, post-proceso compartido
  audio/                  # buses, música, sfx compartidos
  localization/           # CSV de traducciones
  tests/
```

Cada funcionalidad agrupa su `.tscn`, `.gd`, shaders y assets propios. Lo compartido va en `core/`, `fx/`, `audio/`.

## 4. Código (GDScript)

### 4.1 Estilo

- Sigue la **guía de estilo oficial de GDScript**. Formatea con `gdformat` y pasa `gdlint`.
- **Tipado estático en todo**: variables, parámetros, retornos, arrays tipados (`Array[Shard]`) y diccionarios
  tipados. Activa en el proyecto los avisos de declaraciones sin tipo y de tipos inferidos inseguros
  como **error**. El tipado también mejora el rendimiento.
- Archivos y carpetas en `snake_case`; `class_name` en `PascalCase`; constantes en `UPPER_SNAKE_CASE`;
  miembros privados con `_`; señales en pasado (`shard_delivered`, `facet_broken`).
- Nombres de código en **inglés** usando el glosario de `project_context.md`. Comentarios y textos de commit en español.
- Usa `@export` para todo lo que se ajuste desde el editor; usa `@onready` para referencias a nodos (nunca `get_node` en bucles).

### 4.2 Arquitectura

- **Lógica separada de presentación.** El estado del juego (esencia, maná, Pilón, mejoras) vive en clases puras
  testeables sin escenas. Las escenas escuchan señales y dibujan.
- **Datos fuera del código.** Todo número de diseño (daños, costes, curvas, valores de fragmentos, tiempos)
  vive en recursos (`ElementDef`, `SpellRecipe`, `UpgradeNode`, `CrystalLayerDef`, `BalanceConfig`). Cero
  números mágicos de balance en scripts.
- **Composición de escenas** pequeñas y reutilizables; "llama hacia abajo, señala hacia arriba".
- **Números grandes:** la esencia total es 6.000.000 y cabe en `int`. Si un multiplicador lo supera, se satura;
  no introducir una librería de números grandes sin necesidad demostrada.

### 4.3 Autoloads (mínimos)

| Autoload | Responsabilidad |
|---|---|
| `Events` | Bus de señales globales (golpe, fragmento entregado, mejora comprada, hito del Pilón). |
| `GameState` | Estado de la partida y reglas puras (esencia, maná, Pilón, mejoras compradas). |
| `SaveSystem` | Guardar y cargar. |
| `AudioDirector` | Música por capas, pools de SFX, buses. |
| `Settings` | Opciones del jugador (vídeo, audio, accesibilidad, controles). |
| `Updates` | Actualizaciones automáticas; siempre el primero (`docs/actualizaciones.md`). |

No añadir más autoloads sin anotarlo en el registro de decisiones: quien ya tenga el juego tendría que descargarlo entero.

### 4.4 Guardado

- JSON en `user://save.json` con `version` para migraciones; escritura atómica (archivo temporal + renombrar).
- Autoguardado cada 30 s y al comprar mejoras o salir. Nunca perder más de 30 s de progreso.
- Compatible con Steam Cloud a partir de M4.

## 5. Calidad visual (pixel art)

El listón es la referencia `docs/referencias/estilo_referencia.png`. Si algo se ve peor que eso, no está terminado.

### 5.1 Reglas de pixel art

- **Resolución interna fija** (640x360) con filtro **nearest**, escalada para llenar la pantalla (fraccional desde
  2026-12-01: con enteros, a 1366x768 o 1600x900 el juego quedaba pequeño con bordes negros).
  Hoy todo el juego (mundo, manos y UI) se dibuja a 640x360 mediante el stretch del proyecto. Si la UI de texto
  necesita más resolución, mover el mundo a un `SubViewport` y dejar la UI a resolución nativa con fuentes pixel
  escaladas por enteros (anotarlo en el registro de decisiones).
- **Filtro nearest en todas las texturas**: en 2D ya es el valor por defecto del proyecto; en 3D hay que ponerlo en
  cada material (`texture_filter = Nearest`).
  Sin mipmaps en sprites.
- **Densidad de texel constante**: 1 píxel de textura = 1 píxel de pantalla a la distancia de juego habitual.
  Nada de "mixels" (píxeles de tamaños distintos en pantalla).
- No rotar ni escalar sprites pixel en tiempo real salvo en múltiplos que conserven la rejilla. Si hace falta una
  rotación, se dibuja como frame de animación.
- **Paleta limitada**: la paleta del proyecto vive en `game/fx/palette.tres` (o textura de paleta). Todo asset
  nuevo la respeta. El post-proceso puede cuantizar a la paleta.
- Iluminación 3D con **shading por bandas** (toon), **contorno** por post-proceso y sombras con bordes duros.
- Luz principal desde **arriba a la izquierda**, como en la referencia del cristal.
- Fondo lejano (cielo, montañas, castillo, aldea) como capas 2D con parallax y perspectiva atmosférica.

### 5.2 Sensación ("juice"): checklist de cada acción del jugador

Toda acción visible debe tener, como mínimo:

- [ ] **Anticipación** (las manos se cargan, tiemblan, brillan).
- [ ] **Impacto** (destello, partículas, grieta, *hit-stop* de 1 a 3 frames en golpes fuertes).
- [ ] **Reacción del mundo** (la faceta se agrieta o cae, polvo, luz).
- [ ] **Sonido** con variación de tono (nunca el mismo sample idéntico dos veces seguidas).
- [ ] **Escala con el poder**: el mismo efecto a nivel 1 y a nivel 50 debe verse distinto.
- [ ] Sacudida de cámara **sólo** si el golpe la merece y respetando la opción de accesibilidad.

### 5.3 Todo es reactivo

Regla del proyecto: **ningún cambio de estado sin respuesta visual y sonora**. Cada hechizo, impacto, recogida,
compra o hito debe cumplir la especificación del GDD 10.3 (manos, proyectil, objetivo, partículas y luz, cámara,
sonido y HUD) y la de racha y golpe resonante (GDD 10.4). Si falta una capa, no está terminado.

- La reacción escala con el poder: definir los valores visuales en recursos (`SpellTier`), no en el código.
- La dopamina viene de la **variación** (tono que sube con la racha, golpes resonantes aleatorios, hitos) y de
  la **respuesta inmediata** (buffer de entrada, hit-stop, números que ruedan).
- Respeta la accesibilidad: la sacudida de cámara pasa siempre por `Settings.screen_shake`.

### 5.4 Trampas conocidas del pipeline

- **Colores por vértice en sRGB.** En shaders propios, `COLOR` llega en sRGB: convertirlo a lineal (ver
  `fx/toon.gdshader`) o todo sale lavado.
- **Partículas y contorno.** El quad de contorno usa `render_priority = -100` para dibujarse antes que el resto de
  transparentes; si no, taparía las partículas.
- **Fuentes pixel.** Importar sin antialiasing, hinting ni subpíxel y usarlas sólo a su tamaño nativo o múltiplos.
- **Magia aditiva sobre fondos claros.** `blend_add` sobre el cristal o el cielo satura a blanco y se pierde el
  color. Para magia, píxeles sólidos (`blend_mix`, alfa 0 o 1 con tramado) y HDR > 1 sólo donde deba brillar.
- **Render sin GPU (agentes).** Para capturas en contenedores: instalar `mesa-vulkan-drivers` y ejecutar con
  `xvfb-run`; sin Vulkan, Godot cae a OpenGL y el contorno (Forward+) no compila.
- **Bucle de audio.** Activarlo en la importación del OGG (`loop=true`), no duplicando el recurso en código.
- **Magia HD y paredes.** La capa de magia (`MagicLayer`) es otra SubViewport: no ve el valle. La profundidad del
  valle le llega por `WorldDepthCopy` (un `CompositorEffect` en la cámara del valle que la copia al parámetro global
  `world_depth`) y un quad a pantalla completa la escribe en la capa de magia antes que nada
  (`fx/world_depth/world_depth_writer.gdshader`), 0,8 m hacia dentro. Un shader de magia nuevo no debe usar
  `depth_test_disabled` ni escribir profundidad (salvo los modelos sólidos de `SpellModel`, que se tapan a sí
  mismos; ahí, `discard` donde no se vea nada), y para fundirse con suavidad al tocar una superficie incluye
  `fx/world_depth/world_occlusion.gdshaderinc` y multiplica por `world_soft_fade(...)` (ver `fx/hd/hd_glow.gdshader`).
  Para pasar una textura RD a un parámetro global usar `RenderingServer.texture_rd_create` (con `Texture2DRD` los
  materiales fallaban en 4.7: "Texture (binding: 1) is not a valid texture").
- **Cámara del valle.** El valle no se dibuja con la cámara del jugador (`CameraRig`) sino con `PixelSnapCamera`,
  que la copia con el giro redondeado a un píxel; el resto se compensa desplazando la imagen
  (`fx/pixel_snap/world_view.gdshader`). Lo que apunte, proyecte o ancle cosas usa la del jugador
  (`Player.get_camera()`). Una propiedad nueva de la cámara que deba verse se copia en `PixelSnapCamera._follow`.
- **Resolución del valle.** El `WorldViewport` se dibuja a `Settings.world_resolution()` (640x360, 1280x720 o
  1920x1080) con `size_2d_override` = 640x360: `unproject_position` y `get_visible_rect()` siguen dando 640x360,
  pero `get_viewport().size` y `VIEWPORT_SIZE` en los shaders del valle dan la resolución real. Un efecto que cuente
  píxeles del valle debe leerla (no suponer 640x360). Lo aplica `Main._apply_world_detail`.
- **Exportar.** `crystal/data/crystal_volume.bin` no es un recurso de Godot: en cada preset de exportación hay que
  añadir `crystal/data/*.bin` a "Filtros para exportar archivos que no son recursos", o el cristal no carga.
- **Rejilla del cristal y otros hilos.** `CrystalVolume.mesh_chunk` es estática y recibe una copia (COW) de la
  rejilla; nunca tocar nodos ni `volume.sdf` desde el hilo. El resultado se aplica con `call_deferred`.
- **Aviso al salir en headless.** Un `AudioStreamPlayer` con un OGG en bucle deja avisos de "leaked instances" al
  cerrar con `--quit-after`; es del motor y también ocurre en un proyecto vacío. Ignorarlo.

### 5.5 Definición de "terminado" para algo visual

- Probado a la resolución interna y escalado x2, x3 y x4, y en 1280x800 (Steam Deck).
- Sin mixels, sin texturas borrosas, sin parpadeos.
- Captura o GIF en `docs/capturas/` y enlazado en el `CHANGELOG.md`. Para grabar sin ratón:

```bash
godot --path game --write-movie /tmp/captura/f.png --fixed-fps 60 --quit-after 180 -- --autoplay --tier=1
```

  El modo demo se salta el tutorial; `--tutorial` lo deja activo para grabarlo. La escena principal es el título
  (`title/title_screen.tscn`); con `--autoplay` pasa directo al juego, así que los comandos de captura no cambian.
  `--title-play` (sin `--autoplay`) pulsa JUGAR solo para grabar la pantalla de carga; `--backdrop` quita HUD y
  manos (para capturas del paisaje limpio).

- Comparado lado a lado con la referencia de estilo.

## 6. Rendimiento

### 6.1 Presupuestos

| Métrica | Objetivo |
|---|---|
| FPS en Steam Deck (1280x800) | **60 estables**, sin caídas en el peor momento (Tormenta + Vórtice + familiares). |
| FPS en PC medio | 144 con vsync desactivado. |
| Tiempo de frame (Deck) | < 16,6 ms; CPU de scripts < 4 ms. |
| `RigidBody3D` activos a la vez | ≤ 150. El resto, dormidos o convertidos a instancias de `MultiMesh`. |
| Fragmentos en el suelo | Ilimitados visualmente vía `MultiMeshInstance3D`; se fusionan en "montones" si pasan de un umbral. |
| Draw calls | < 1.500 en la escena más cargada. |
| Arranque | < 5 s hasta poder jugar. |
| Memoria | < 1,5 GB. |

### 6.2 Reglas

- **Pools de objetos** para proyectiles, fragmentos, partículas y números flotantes. Nada de `instantiate()` / `queue_free()` en el bucle caliente.
- **Cero asignaciones por frame** en `_process` / `_physics_process`: sin crear arrays, diccionarios ni strings
  (formatea textos de UI sólo cuando el valor cambia).
- **Partículas en GPU** (`GPUParticles3D/2D`) con límites de cantidad; partículas en CPU sólo si hacen falta colisiones precisas.
- **Facetas del cristal pre-fracturadas** (no fractura en tiempo real). Una faceta suelta es un cuerpo físico unos
  segundos y después se congela o se convierte en instancia estática.
- Sólo usar `_process` donde haga falta; desactivar el procesado de nodos inactivos (`set_process(false)`).
- Usar señales y temporizadores en vez de sondear cada frame.
- Shaders sencillos: el look pixel art no necesita efectos caros. Medir cualquier post-proceso nuevo.
- **Nada de un `MultiMesh` que cubra todo el valle**: su caja lo abarca todo y se dibuja entero (y en cada cascada de
  sombra) aunque no se vea. Repartir con `ChunkedMultiMesh.build` (trozos de rejilla, recorte por cámara y
  `visibility_range_end` para lo que se encoge de lejos) y dar LOD a las mallas detalladas con
  `ChunkedMultiMesh.with_lods`. `MeshKit.commit` ya indexa.
- **Medir antes y después** con `tests/stress/world_bench.gd` (tiempo de frame, draw calls, objetos y triángulos,
  también de sombra, en cinco vistas):
  `xvfb-run godot --path game --script res://tests/stress/world_bench.gd -- --autoplay --no-cast`.
  Con lavapipe los ms no valen como cifra absoluta, pero sí para comparar; los triángulos y draw calls son exactos.
- Iluminación global costosa (SDFGI, VoxelGI) **desactivada** salvo que se mida y se justifique.
- Audio con polifonía limitada por sonido (un "tink" no puede sonar 300 veces en el mismo frame).
- **Arranque**: el título no monta el mundo 3D; `SceneFlow` carga `main.tscn` en otro hilo mientras se ve y la
  pantalla de carga (`LoadingCover`, persistente bajo la raíz) cubre la entrada. Lo pesado del `_ready` va a hilos
  antes de montar la escena (`CrystalPrebuild`: rejilla y mallas del cristal). Nada de trabajo de segundos en un
  `_ready`: medirlo (tiempo entre señales `ready`) y llevarlo a la carga o a un hilo. Ojo con
  `create_convex_shape(…, simplify = true)`: costaba ~1 s con 24 piezas.
- **Cero avisos de GDScript** en el panel Depurador del editor: `python3 tools/gd_warnings.py` los lista (vía el LSP
  del editor) y debe acabar en "TOTAL 0".

### 6.3 Medir siempre

- Usa el **Profiler**, el **Visual Profiler** y los **Monitors** de Godot antes y después de cambios que puedan afectar.
- Mantén una **escena de estrés** (`game/tests/stress/stress_scene.tscn`): cristal completo, 500 fragmentos en
  movimiento, todos los hechizos a la vez. Todo cambio de rendimiento se valida ahí y se anota el resultado en el PR.
- Optimiza con datos, no con suposiciones; pero respeta los presupuestos desde el primer día.

## 7. Audio

- Buses: `Master`, `Music`, `SFX`, `UI`, `Ambience`. Volumen de cada uno en Opciones.
- **Nada suena dos veces igual** (`SoundTakes`): `sfx_x_01_b.ogg`, `_c`... son otras tomas de `sfx_x_01.ogg`. El código
  nombra sólo la primera; `AudioDirector.play_sfx` reparte las tomas sin repetir la última. Un reproductor propio (3D)
  usa `SoundTakes.of(sonido)`, o `SoundTakes.pool(lista, tono, volumen)` para mezclar varios. Nunca un
  `AudioStreamRandomizer` a mano. Las tomas se cargan de fondo al arrancar.
- **Cada combinación tiene sus sonidos**: inicio de la carga, cinco círculos de menos a más, potencia completa, bucle (que
  es también su vuelo), tres lanzamientos y tres impactos. Una combinación nueva añade su voz en `tools/sfx/spells.py`;
  `tests/smoke/sounds_smoke.gd` falla si comparte alguno con otra.
- **Las Artes (Z, X, C, V, T, G) son lo más espectacular del juego**: ningún combinado suena más fuerte ni más largo que sus finales
  (`sfx_cut_rift`, `sfx_sun_burst`, `sfx_cannon_fire`, `sfx_dragon_burst`, `sfx_titan_burst`, `sfx_hurricane_burst`).
- Los sonidos nuevos salen de `tools/sfx/`, sólo con grabaciones **CC0**, y los `*_loop` se importan con `loop=true`.
- La música añade capas con cada rango de mago (Aprendiz -> Leyenda): `AudioDirector.set_music_layers(n)`.
  Las capas se generan con `tools/music_synth.py`; todas deben durar exactamente lo mismo y tener `loop=true` en su
  importación (lo comprueba `tests/smoke/music_layers_smoke.gd`). Toda música nueva, en La mayor o compatible con la
  pentatónica de La, para que el "tink" del cristal no desafine.
- El "tink" del cristal es la firma del juego: cada capa del cristal tiene su propio timbre.

## 8. Diseño de juego en el código

- Ningún cambio de balance sin actualizar los recursos de `game/data/` (y el GDD si cambia una regla).
- **Simulador de balance**: `python3 tools/balance_sim.py` (añade `--log` para ver cada compra). Lee los `.tres` de
  `game/data/` y juega la partida entera con dos jugadores ("eficiente", cota optimista, y "normal", el que manda
  para las reglas del GDD): daño por nivel, combinaciones, ecos, resonancia, fragmentos por valor del daño, bolsa,
  telequinesis, viajes al Tragón y al Santuario. Informa de la duración, el Pilón al final, los huecos
  entre compras (y para qué se ahorraba) y una nota; objetivo: 2 a 3 h, algo comprable cada < 60 s la primera
  hora y nunca > 3 min sin mejora. Si cambias una regla de juego que toque la economía (daño, fragmentos,
  logística), cópiala también en el simulador. Para probar números sin tocar los datos: `--tuning archivo.py`.
- **Modo debug** (sólo en builds de desarrollo): multiplicador de tiempo, dar maná, saltar a capa, mostrar FPS y contadores.

## 9. UI, accesibilidad y localización

- Todos los textos con `tr()` desde el día 1. Idiomas: **español e inglés** en `game/localization/strings.csv`
  (clave = texto en español, una columna por idioma; ver `game/localization/README.md`). Tras añadir textos:
  `python3 tools/extract_strings.py`. Las constantes con listas de textos llevan `# i18n` encima. Un texto que se
  pinta una vez y no se rehace solo escucha `Events.locale_changed` para traducirse al cambiar de idioma.
- Opciones de accesibilidad: intensidad de sacudida de cámara (0 a 100 %), reducir destellos, remapeo de teclas,
  carga de hechizo por mantener o alternar, tamaño de UI.
- Los elementos se distinguen por **forma y animación**, no sólo por color.
- Soporte de mando (Steam Deck) además de ratón y teclado.

## 10. Tests

- **gdUnit4** para la lógica pura: cálculo de daño, costes de mejoras, combinaciones, guardado y carga, progreso del Pilón.
  Mientras no esté integrado, existe un test rápido sin addons:

```bash
godot --headless --path game --script res://tests/smoke/progression_smoke.gd
```

- `tests/smoke/icons_smoke.gd`, que cada mejora, runa, don, sueño, elemento y rango tiene icono propio;
- `tests/smoke/progression_smoke.gd` cubre `Progression`, `SpellRecipe` y `StreakTracker`; `tests/smoke/hit_stop_smoke.gd`,
  que el tiempo siempre vuelve a la normalidad tras un hit-stop; `tests/smoke/combine_input_smoke.gd`, la combinación
  con las dos manos (carga la escena principal); `tests/smoke/loop_smoke.gd`, el bucle bolsa -> Pilón -> Grimorio;
  `tests/smoke/localization_smoke.gd`, que todos los idiomas cargan, están completos y conservan los `%d`/`%s`;
  `tests/smoke/hardness_reserve_smoke.gd`, que cada capa pide más nivel, que un hechizo de nivel 3 no pasa de la
  Corteza y que lanzar gasta la Reserva (un `SpellHit` en una prueba necesita `level`, o rebota);
  `tests/smoke/combos_smoke.gd`, que cada pareja de elementos tiene combinación y que las diez se lanzan,
  se descubren y dañan el cristal (carga la escena; ~1 min);
  `tests/smoke/spell_levels_smoke.gd`, los niveles 6 a 15 (Ascensión, Apoteosis y bombas) y los círculos mágicos;
  `tests/smoke/ray_spells_smoke.gd`, que Lanza de Hielo, Lanza Cargada, Eco de Hielo, Haz de Plasma y Tormenta de Arena
  crecen con el nivel y se apagan solos (`tests/tools/combo_measure.gd` mide la esencia que quita cada combinación por nivel);
  `tests/smoke/sky_chart_smoke.gd`, que cada mejora tiene su estrella y ninguna se pisa; `grimoire_click_smoke.gd`, el cielo
  con ratón y Tab (con ventana);
  `tests/smoke/hud_smoke.gd`, la barra de hechizos, la recarga por mano, la barra del Pilón y los iconos de las estaciones
  (para verlo: `tests/tools/hud_shots.gd`);
  `tests/smoke/free_mouse_smoke.gd`, el ratón en cada pantalla, Alt, el HUD que se toca y sus fichas (con ventana; ~70 s);
  `tests/smoke/arts_smoke.gd`, las seis Artes de principio a fin (y que sin Reserva no salen);
  `tests/smoke/voice_smoke.gd`, los hechizos por voz con grabaciones (`-- --wavs=…`, con la carpeta de voz), y
  `tests/smoke/voice_pack_smoke.gd`, su descarga (`-- --net`, la de verdad);
  `tests/smoke/sky_life_smoke.gd`, lo que cruza el cielo: a toda hora hay quien pase, ninguno atraviesa el cristal y todos se van;
  `tests/smoke/sounds_smoke.gd`, que cada combinación tiene sonidos propios y que las tomas no se repiten;
  `tests/smoke/hut_smoke.gd`, que los colliders de la casucha cubren muebles y trastos (al mover uno en `hut.py`, moverlo también
  en `apprentice_hut.gd`), que el caldero no toca la cama y que se sale andando;
  `tests/smoke/movement_smoke.gd`, que saltar no frena, el doble salto, la levitación, Paso veloz y Vuelo libre (no toca la
  partida guardada; `tests/tools/move_measure.gd` mide velocidades y alturas con todo comprado);
  `tests/smoke/tutorial_smoke.gd`, el tutorial del principio de punta a punta (no toca la partida guardada);
  `tests/smoke/arcane_smoke.gd`, el Arcano, sus ecos, la Gravedad y la Resonancia Arcana;
  `tests/smoke/familiars_smoke.gd`, los familiares recolectores y hechiceros, y lo que le llevan al Tragón;
  `tests/smoke/veins_pylon_smoke.gd`, las venas, la Pureza, los hitos y el rayo del Pilón;
  `tests/smoke/hand_levels_smoke.gd`, que mejorar un hechizo no le cambia el color y que su aura crece en la mano (para
  verlo: `tests/tools/hand_levels.gd`);
  `tests/smoke/hand_animator_smoke.gd`, las animaciones y los cambios de estado de las manos 3D;
  `tests/smoke/charge_stages_smoke.gd`, los escalones de carga por nivel, que cada uno suena una vez y que el
  daño no baja al subir de escalón;
  `tests/smoke/meteor_smoke.gd`, la caída del meteorito (a plomo desde lo alto, aterriza en lo primero que toca);
  `tests/smoke/fireball_flight_smoke.gd`, la Bola de Fuego en vuelo (precreada, crece con el nivel, apaga su luz);
  `tests/smoke/core_tears_smoke.gd`, las Lágrimas (sólo en el Corazón, piedad, contador, nodos que cuestan Lágrimas);
  `tests/smoke/ending_smoke.gd`, el final (Núcleo expuesto e inmune, Gran Convergencia, pantalla final, guardado);
  `tests/smoke/staff_smoke.gd`, el Báculo y las triples (gema, recetas, Tormenta, Supernova, libro, bichos);
  `tests/smoke/book_smoke.gd`, el Libro de Hechizos (índice, páginas, ratón, teclado, página de DOOM); se mira con
  `tests/tools/book_shots.gd` (`--film`, `--only=`, `--back=`), que tarda segundos porque no carga el valle;
  `tests/smoke/ranks_smoke.gd`, los rangos (umbrales, ceremonia una vez, capas de música, cifras, Espejo);
  `tests/smoke/critters_smoke.gd`, los bichos: zonas de aparición, tope, reventón por el camino real de la mira,
  que no roban golpes al cristal, el coscorrón sin daño, el Rayo encadenado y la opción sin sangre;
  `tests/smoke/stations_smoke.gd`, el suelo del Santuario (se sube andando, no se atraviesa) y el Tragón
  (abre la boca al llegar y come con un toque de F, sin mirarlo);
  `tests/smoke/debug_menu_smoke.gd`, que "comprar todo" del menú de depuración lo deja todo al máximo;
  `tests/smoke/crystal_regrow_smoke.gd`, que el cristal se regenera (también con el Núcleo expuesto) y queda activado;
  `tests/smoke/settings_smoke.gd`, que las opciones nuevas (FOV, VSync, FPS, invertir Y...) se guardan y se
  aplican, también en pausa;
  `tests/smoke/crystal_ledger_smoke.gd`, que el cristal que queda es el que dice el contador y que el Núcleo se
  abre con el cristal ya roto (no toca la partida guardada);
  `tests/smoke/crystal_volume_smoke.gd`, que el volumen del cristal reparte el 1.000.000, se excava, respeta el
  Núcleo, se malla y se guarda;
  `tests/smoke/runes_smoke.gd`, la Mesa de Runas (sellada, ranuras, inscribir y borrar) y el efecto real de cada runa;
  `tests/smoke/milestones_smoke.gd`, el Lanzamiento continuo, el Vórtice y el Rompefacetas (con el tope del Núcleo);
  `tests/smoke/spell_cinema_smoke.gd`, la toma de cine (tinta e inverso, sin tinta con destellos reducidos, se
  apaga sola);
  `tests/smoke/world_fx_smoke.gd`, el valle que reacciona a los golpes grandes (distorsión, música que bombea y se
  calla antes, ondas en la hierba, marcas en el suelo; lo pequeño no, y sin sacudida no hay distorsión);
  `tests/smoke/boot_smoke.gd`, el arranque: título sin mundo 3D, carga en otro hilo, pantalla de carga que avanza y se
  va, MENÚ PRINCIPAL desde la pausa y otra partida seguida.
- Ojo en los tests `--script`: los autoloads no existen al compilar el script, así que no se pueden nombrar
  (`Events`, `GameState`) ni usar como tipo una clase cuyo script los use (`SpellCaster`, `Player`): se buscan con
  `root.get_node(^"Events")` y se llama a los métodos por nombre.
- Toda regla de juego nueva llega con su test.
- Antes de cada commit, como mínimo: el proyecto abre sin errores en headless, `gdlint` limpio y tests en verde.

```bash
godot --headless --path game --import
```

```bash
gdlint game && gdformat --check game
```

## 11. Assets

- Fuentes de arte (`.aseprite`, `.blend`, `.psd`) en `art_source/`, fuera de `game/`; en `game/` sólo los exportados.
- Usar **Git LFS** para audio (`.wav`, `.ogg`), fuentes de arte y modelos. PNG pequeños pueden ir sin LFS.
- Nombres en `snake_case` y descriptivos: `crystal_facet_large_03.png`, `sfx_crystal_tink_cortex_02.ogg`.
- Todo asset de terceros con licencia registrada en `CREDITS.md`.
- `docs/referencias/` son **referencias**, nunca se usan como asset del juego.

## 12. Git y flujo de trabajo

- Al terminar una tarea: **commit y push a `main`** (decisión del equipo). Commits pequeños con mensaje en
  español en imperativo ("Añade pool de fragmentos"); se puede usar una rama de trabajo local, pero el resultado
  se integra en `main` y se sube.
- **Cada push se documenta en `CHANGELOG.md`** (raíz del repo), en el mismo push: fecha, título, qué cambia,
  cómo se probó, capturas o GIF si es visual, pendientes y problemas conocidos. La entrada más reciente va arriba.
- **Cada cambio que pasa a `main` tiene que llegar solo a los jugadores** (decisión del equipo, 2026-12-25): tras el push,
  comprobar que "Publicar actualización" termina bien en GitHub Actions (`docs/actualizaciones.md`). Si falla, arreglarlo
  es parte de la tarea. Antes del push, `python3 tools/check_parzel.py`: si falla, el .exe de itch.io no se compila (Parzel no
  admite plugins del editor). Si el cambio obliga a descargar el juego entero otra vez, avisar.
- Al terminar, comentar el push al equipo con un resumen (el mismo de la entrada del changelog).
- **Lo que tienen los jugadores es el paquete, no el proyecto**: un modo nuevo o datos nuevos se prueban también exportados
  (`tests/tools/pack_check.gd`, ver `docs/actualizaciones.md`). Un `@export` de lista compacta se escribe con su constructor
  (`= PackedInt32Array()`), nunca `= []`: con el literal, el paquete la lee vacía. Lo vigila `check_parzel.py`.
- No subir `game/.godot/` ni builds (`.gitignore`).
- Mantener al día `project_context.md` (estado del repo, registro de decisiones) en el mismo commit que el cambio.

## 13. Addons en uso

| Addon | Versión | Licencia | Para qué |
|---|---|---|---|
| `VoiceEar` + Vosk | 0.3.45 | Apache-2.0 | Hechizos por voz. No va en `addons/`: se baja aparte (`docs/voz.md`). |

Recursos de terceros (fuentes) en `CREDITS.md`.

## 15. Arte 2D con Sprite AI

No hay artista: el arte 2D a mano (manos del mago, efectos) se genera con **Sprite AI**. Guía completa,
costes y registro de todo lo generado en `docs/sprite_ai.md`. Lo esencial:

- **La clave nunca va al repo.** En local, variable de entorno `SPRITE_AI_API_KEY` (la lee `.mcp.json`). En la
  nube, secreto de red del entorno `can-you-destroy-it` para `www.sprite-ai.art`, que el proxy inyecta solo.
- **Cuentas**: el plan gratis trae 15 tokens por cuenta y el equipo puede crear más. Al cambiar de cuenta se
  actualiza la variable o el secreto (en la nube, pedírselo al agente: abre un formulario seguro). Antes de
  generar, consultar el saldo con `sprite_get_balance` (gratis).
- **Ahorro**: imagen base (`sprite_generate`, 1 token) + poses con `sprite_restyle` modo `pose` (2 tokens) y la
  animación entre poses por código en Godot. `sprite_generate_animation` (14-20 tokens) sólo si de verdad hace falta.
- **Primera persona**: pedirlo explícitamente y con `camera_perspective: top_down`; revisar la lateralidad
  (mano izquierda con la palma hacia la cámara = pulgar a la izquierda) antes de integrar.
- **Coherencia**: todas las poses salen del mismo sprite base (restyle), no de generates sueltos.
- Cada sprite nuevo se anota en la tabla de `docs/sprite_ai.md` (archivo, qué es, id, coste).
- Los sprites se usan a tamaño 1:1 (sin escalar ni rotar) con filtro nearest, como el resto del pixel art.

## 14. Herramientas para agentes: Godot MCP

El repo incluye `.mcp.json` con el servidor **godot-mcp** (`@coding-solo/godot-mcp@0.1.1`, MIT). Permite a los
agentes abrir el editor, ejecutar el proyecto, leer la salida de depuración, crear escenas, añadir nodos y
consultar UIDs.

- Requisitos: Node.js 18 o superior y Godot 4.7 instalado. Si no lo encuentra solo, definir la variable de entorno
  `GODOT_PATH` con la ruta al ejecutable de Godot.
- La ruta de proyecto que hay que pasarle es la carpeta `game/`.
- Úsalo para **verificar** cada cambio: ejecutar el proyecto y revisar errores y avisos antes de dar algo por terminado.
- Las escenas que cree deben cumplir igualmente estas guías (tipado, estructura de carpetas, filtro nearest).
- Versión fijada a propósito: actualizarla sólo tras revisar sus cambios.
