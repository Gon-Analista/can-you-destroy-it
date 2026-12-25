# Project Context: Can you destroy it?

> Fuente de verdad del **qué** y el **por qué** del proyecto. El diseño completo está en
> `Can_You_Destroy_It_GDD.pdf` (raíz del repo). Si este archivo y el GDD se contradicen, manda el GDD.
> Si una tarea cambia una decisión, actualiza este archivo en el mismo commit.

---

## 1. El juego en 30 segundos

- **Género:** incremental / clicker activo en **primera persona**, finito (tiene final), **2 a 3 horas**.
- **Motor:** **Godot 4.7**, GDScript tipado. **Plataforma:** PC (Steam), Steam Deck como objetivo.
- **Estilo:** **pixel art** vibrante y luminoso (cielo azul intenso, bosques verdes, castillo de tejados azules,
  aldea de tejados rojos, magia violeta/rosa/cian). Referencias en `docs/referencias/`.
- **Premisa:** en un valle al pie de un castillo ha brotado un **Cristal Madre** gigante. Eres un aprendiz con
  una chispita ridícula. Le pegas, caen pedacitos, los **entregas al Pilón de Maná**, ganas maná, mejoras en
  tu **Santuario** y vuelves con hechizos cada vez más locos hasta destruirlo.
- **Referencias de diseño:** *One Million Coins* (recurso finito y visible, empiezas sin nada, ~2 h, árbol de
  mejoras con muchos nodos) y *Aerolicious* (destruir un bloque enorme pieza a pieza, ritmo relajante).

## 2. Pilares (todo se mide contra esto)

1. **Sentirse un mago.** Manos visibles en primera persona, la magia es el arma. Cada mejora se **ve y se oye**.
   El primer hechizo da vergüenza a propósito; el contraste con el final es el corazón del juego.
2. **Destrucción satisfactoria.** Cada golpe al cristal tiene que sentirse bien la milésima vez ("tink" + grieta + fragmento).
3. **Progreso siempre visible.** El cristal se vacía, el Pilón se llena, el Santuario crece, el valle cambia.
4. **Descubrir, no comprar.** Las combinaciones de hechizos se descubren probando.
5. **Corto y redondo.** 2 a 3 horas, ritmo sin baches y un final memorable (la Gran Convergencia).

## 3. Glosario (usar estos nombres en código, UI y commits)

| Término | Significado | Nombre en código |
|---|---|---|
| Cristal Madre | El objeto gigante que se destruye. 3.000.000 de Esencia. | `MotherCrystal` |
| Faceta | Cara plana del cristal; al excavar quedan facetas nuevas. (El GDD hablaba de ≈ 4.000 piezas físicas; se cambió a un volumen excavable, ver decisiones.) | `CrystalVolume` |
| Capa | Corteza, Manto Geódico, Venas Resonantes, Corazón Cristalino, Núcleo. | `CrystalLayer` |
| Esencia | Vida restante del cristal. Sólo baja. | `essence` |
| Fragmento | Pedazo que cae al golpear. Por tamaño según el daño: **Astilla** (pequeña, `splinter`), **Fragmento** (mediano, `shard`), **Fragmento grande** (`chunk`). Especiales futuros: Geoda, Resonante, Lágrima del Núcleo. | `Shard`, `ShardType` (`data/shards/`) |
| Bolsa | Fragmentos recogidos y aún no entregados, por tipo. | `Progression.bag` |
| Pilón de Maná | Columna que se llena al entregar. Es la barra de victoria. Nunca baja. | `ManaPylon`, `pylon_progress` |
| Maná | Moneda gastable para mejoras. | `mana` |
| Reserva | Con lo que se lanzan los hechizos: cada uno gasta y vuelve sola. No es la moneda. | `ManaReserve`, `GameState.reserve` |
| Arte | Hechizo grande con tecla propia (Z, X, C, V) que se hace con el ratón, no cargando. | `SpellArts`, `ArtDef` |
| Santuario | Torre del mago: lugar físico donde se compran mejoras. Crece visualmente. | `Sanctum` |
| Grimorio | Árbol de mejoras (7 ramas, ≈ 200 nodos). | `Grimoire`, `UpgradeNode` |
| Elemento | Chispa, Escarcha, Rayo, Tierra, Arcano. | `Element` |
| Hechizo combinado | Resultado de combinar elementos (p. ej. Chispa + Chispa = Bola de Fuego). | `SpellRecipe` |
| Runa | Modificador de hechizo (multidisparo, rebote, perforación...). | `Rune` |
| Familiar | Ayudante que recoge / entrega / lanza automáticamente. | `Familiar` |
| Gran Convergencia | Hechizo final de los 5 elementos; único que daña al Núcleo. | `GrandConvergence` |

## 4. Bucle principal

```
Lanzar hechizo -> cae fragmento -> entregar al Pilón -> ganar maná -> mejorar en el Santuario -> (hechizos más fuertes)
```

- Entregar un fragmento suma su valor a `pylon_progress` (permanente) **y** a `mana` (gastable).
- La entrega evoluciona: manos (1 fragmento) -> bolsa -> telequinesis -> familiares -> vórtice.

## 5. Números clave (punto de partida, a balancear)

| Parámetro | Valor |
|---|---|
| Esencia total del Cristal | 3.000.000 (cabe en `int`, no hace falta BigNumber) |
| Daño inicial de la chispa | 0 (tutorial: "deshonra de mago"); juntar las dos manos hace 1; la primera Potencia (3 maná) sube a 2 |
| Capacidad inicial | Bolsa de 15 (sube a 30, 60 y 150) |
| Distancia Cristal -> Pilón | ≈ 10 m (≈ 4 s caminando) |
| Primera mejora | 3 maná; con el tutorial llega hacia los 45 s |
| Coste por nivel | base x 1,15 a 1,25 según rama |
| Regla de ritmo | algo comprable cada < 60 s en la 1.ª hora; nunca > 3 min sin mejora |

Todos estos números viven en recursos de datos (`.tres`), nunca hardcodeados (ver dev guidelines).

## 6. Dirección visual (resumen)

- Mundo **3D renderizado a baja resolución** (1280x720 de serie, 640x360 en PIXEL; ver Detalle del valle) escalado para llenar la pantalla con "sharp bilinear", shading
  por bandas, contorno por post-proceso. Fondo lejano (cielo, montañas, castillo, aldea) en **capas 2D con parallax**.
- **Manos**: sprites pixel art 2D generados con **Sprite AI**: animación de 6 frames de la mano izquierda en
  vertical (antebrazo desde abajo) que se ahueca; la derecha es su reflejo. Con la carga suben desde abajo y
  separadas hasta juntarse; sobre las palmas vive el hechizo (`SpellOrb`, Orbe Arcano), que estalla al lanzar.
  No hay artista: el arte 2D sale de Sprite AI (`docs/sprite_ai.md`).
- **Todo es reactivo**: cada impacto dispara la lista completa de respuestas del GDD 10.3 (manos, proyectil,
  cristal, fragmentos, partículas, luz, cámara, sonido y HUD). Racha y golpe resonante: GDD 10.4.
- **Cristal Madre:** racimo de cristales de hielo azul (luz arriba a la izquierda, sombras azul profundo,
  corazón violeta oscuro en la base). Ver `docs/referencias/cristal_referencia.png`.
- **Paleta base** (orientativa, sacada de las referencias):
  `#3978da` cielo · `#2a43a7` azul profundo · `#a5dae5` cristal luz · `#458fb8` cristal medio ·
  `#284b86` cristal sombra · `#654fae` violeta manga · `#c79bff` magia violeta · `#ff7ad9` magia rosa ·
  `#3f9a3c` bosque · `#c8423a` tejados · `#e6dddb` piedra castillo · `#d8a23a` oro.
- Alternativa si el prototipo M1 no convence: 2D puro con vista frontal y tres pantallas.

## 7. Estado actual del repo

| Ruta | Qué es |
|---|---|
| `Can_You_Destroy_It_GDD.pdf` | GDD v0.3 (fuente del diseño). |
| `CHANGELOG.md` | Registro de cada push a `main`. |
| `CREDITS.md` | Licencias de fuentes y recursos de terceros. |
| `tools/music_synth.py` | Compone y sintetiza la música por capas (`python3 tools/music_synth.py [--preview RUTA]`, requiere numpy, scipy y ffmpeg). |
| `tools/sfx/` | Todos los efectos de sonido, a partir de grabaciones CC0 (`python3 tools/sfx/sources.py` y `python3 tools/sfx/build.py`; requiere numpy, scipy, soundfile y ffmpeg). |
| `tools/godot/make_spark_element.gd` | Volcado inicial de `data/elements/spark.tres`. |
| `tools/blender/` | Manos 3D del mago: modelo, huesos, piel, poses y animaciones con Blender (`make_hands.py`). El modelo editable queda en `art_source/blender/wizard_hand.blend`. También los bichos y todo el mapa (`hut`, `sanctum`, `machines`, `land`, `crystals`). |
| `docs/capturas/` | Capturas y GIF del prototipo. |
| `docs/sprite_ai.md` | Cómo usar Sprite AI, costes y registro de sprites generados. |
| `tools/sprite_ai/sai.py` | Cliente mínimo del MCP de Sprite AI. |
| `art_source/sprite_ai/` | Sprites descartados o fuentes de Sprite AI. |
| `tools/make_gdd.py` | Genera el PDF del GDD (`python3 tools/make_gdd.py Can_You_Destroy_It_GDD.pdf`). Requiere `reportlab` y `Pillow`. |
| `docs/referencias/` | Imágenes de referencia de cristal y estilo. **No son arte final.** |
| `AGENTS.md`, `.agents/` | Instrucciones para agentes. |
| `game/` | Proyecto Godot 4.7 (abrir `game/project.godot`). |
| `.mcp.json` | Servidor MCP de Godot para agentes (ver dev guidelines, sección 14). |
| `tools/make_branding.py` | Icono del juego (32 px x8, `.png` y `.ico` de Windows) y pantalla de arranque con el logo, en pixel art (`python3 tools/make_branding.py`, requiere Pillow, fontTools y brotli). Salida en `game/branding/`. |
| `game/export_presets.cfg` | Presets de exportación Windows y Linux (x86_64, con el `.pck` junto al ejecutable, sin `tests/`, con `crystal/data/*.bin`). Salida en `build/` (ignorada). |

**Prototipo M1b jugable: el bucle completo** (`game/main/main.tscn`). Golpeas el cristal, recoges los
fragmentos con F (la bolsa empieza en 15), se los das de comer al Tragón junto al Pilón, ganas maná y compras
en el Grimorio del Santuario mejoras que cambian los hechizos. Lo que hay:

- **Valle** (`world/valley.gd`; suelo por código, lo demás modelos de Blender): suelo ondulado con colisión, ~900 árboles (abetos y de copa redonda) en `MultiMesh`, montañas
  nevadas, colina con castillo de tejados azules y aldea de tejados rojos; cielo con cúmulos esculpidos,
  Vía Láctea y luna (`world/sky.gdshader`, texturas de `tools/sky_clouds.py`); niebla de profundidad para la perspectiva atmosférica.
- **Cristal Madre** (`crystal/`): **destructible de verdad**. Un volumen (rejilla de distancias de 0,7 m,
  `crystal/data/crystal_volume.bin`, horneado por `tools/crystal_volume.py`) con forma de racimo de 63 m: punta
  principal, 8 puntas secundarias, racimos al pie y un zócalo ancho. Cada golpe lo erosiona (`CrystalVolume.carve`)
  y la malla se rehace por trozos de 16^3 celdas en otros hilos (`CrystalChunks`, surface nets, caras planas).
  Las **capas están por profundidad**: Corteza, Manto Geódico (con 26 bolsas de geoda dentro), Venas Resonantes,
  Corazón (sólo cede ante combinaciones) y Núcleo (no cede); se llega a ellas excavando. La esencia que quita un
  golpe es el volumen que arranca por la densidad de su capa (las densidades reparten el total como el GDD 6).
  Shader con paleta y dibujo por capa, placas y estrías por fuera, interior que centellea, corazón
  violeta, grietas persistentes (voronoi 3D) y destellos/ondas de impacto. La excavación se guarda aparte
  (`user://crystal_volume.bin`). Tamaño actual: ~210 m de alto, base de ~150 m (escala 3,3203125 en el script, celda de 1,25 m).
- **Casucha del aprendiz** (`world/apprentice_hut.gd`): se empieza dentro y el cristal no se ve hasta abrir la
  puerta (F); el HUD esconde la esencia y el Pilón hasta entonces.
  Muebles, techo, tejado y trastos de fuera chocan con formas simples puestas a mano (cajas y cilindros).
  `ShardPool` con 64 fragmentos físicos reciclados en 3 tamaños según el daño (astilla, fragmento, fragmento
  grande), que se congelan al quedarse quietos, se resaltan al apuntarlos y vuelan a la mano al recogerlos.
- **Mago** (`player/`): primera persona (ratón + WASD), manos 2D de Sprite AI; cada mano lleva una llamita de
  Chispa (`SpellOrb`) y recarga por separado (clic izquierdo / derecho). **Combinar** (GDD 5.2): los dos clics a la
  vez juntan las manos, las llamas se funden en la **Bola de Fuego** (`data/spells/recipe_fireball.tres`), que se
  carga manteniendo y sale al soltar como orbe volador con explosión en área; la primera vez se celebra
  (`Events.recipe_discovered`: pausa breve, nombre en grande y fanfarria) y queda guardada,
  recogida de fragmentos con F (apuntando o el más cercano delante), `SpellCaster` con
  enfriamiento, buffer, golpe resonante y pool de 12 chispas; `CameraRig` con sacudida por trauma y golpe de FOV.
- **Chispa** (`spells/`, `data/elements/spark.tres`): 5 niveles de poder (`SpellTier`) que cambian daño, cadencia,
  velocidad, tamaño, color, fragmentos, partículas, luz, grietas y sacudida.
- **Efectos** (`fx/`): shader toon, contorno de post-proceso (profundidad + normales), `ImpactFx` (estrellas,
  esquirlas, anillo y luz en pool), `HitStop`.
- **HUD** (`ui/`): Esencia con número rodante, mira con un arco de recarga por mano, anillo de carga del combinado y
  marcador de impacto, barra de hechizos (`SpellBar`: manos, gema y Artes con su recarga), racha, avisos,
  números flotantes, Pilón, FPS, guía de objetivos (`ObjectiveGuide`), menú de depuración (Alt+F1, `DebugMenu`) y
  opciones por pestañas (`OptionsMenu`, con FOV). Fuente Fusion Pixel 10/12 px (`UiFonts`).
- **Música** (`audio/music/`): tema del valle en La mayor, 96 BPM, 56 compases (2 min 20 s) con forma de canción
  (intro, estribillo, aventura en F#m, puente, clímax, coda), en 5 capas sincronizadas (una por rango) con
  `AudioDirector.play_music` / `set_music_layers`. En debug, la tecla M suma capas.
- **Audio** (`audio/sfx/`): unos 1200 OGG mezclados con grabaciones reales CC0 (`tools/sfx/`). Cada una de las 26 combinaciones
  carga, sale y golpea con sonidos propios; el resto tiene varias tomas que `SoundTakes` reparte sin repetir.
- **Debug** (sólo builds de desarrollo): teclas 1-5 cambian el nivel de la chispa; modo demo para grabar:
  `godot --path game -- --autoplay --tier=N` (añadir `--report` para imprimir draw calls y física;
  `--combo [--hold=s]` para lanzar Bolas de Fuego; `--delay=s` para esperar antes de empezar).
- `tests/smoke/progression_smoke.gd`: reglas de `Progression`, `SpellRecipe` y `StreakTracker` (pasa).
- `tests/smoke/combine_input_smoke.gd`: clic a la vez = combinación, clic suelto = una mano (pasa).
- `tests/smoke/loop_smoke.gd`: bolsa con tope, entrega en el Pilón, compra en el Grimorio y mejora que cambia la Chispa (pasa).
- **Hechizos por capas** (`spells/vfx/`): `SpellOrb` + `SpellVisualDef` (núcleo en espiral, cintas orbitales,
  destellos y luz; `charge`, `release()`, `appear()`). Primer hechizo: Orbe Arcano (`data/spells/vfx_arcane_orb.tres`).
  Galería para verlo y grabarlo: `godot --path game res://tests/vfx_gallery/vfx_gallery.tscn` (ver `CHANGELOG.md`).

- **Magia HD** (`fx/hd/`): capa de magia a resolución nativa con resplandor (ver registro de decisiones); fuego
  turbulento, halos, estelas, chispas con estela, ondas de choque, humo e impactos (`HdImpact`).
- **Toma de cine de los combinados** (`fx/hd/spell_cinema.gd`): al cargar, el valle se oscurece y el orbe echa rayos de
  luz; al estallar, rayos, onda de choque, tinte y, cargado, el fotograma de tinta con runas. Secuelas de los
  combinados cargados (`fx/hd/spell_aftermath.gd`): el elemento sigue ardiendo, cascotes que flotan y polvo.
- **Hechizos que resaltan** (`spells/`): en vuelo, la misma llama de la mano (`SpellOrb`) de cara a la cámara con
  estela de fuego en píxeles sólidos (`spells/vfx/spell_trail.gd`), brasas y luz; al impactar, un estallido pixel art
  (`fx/impact_blast.gdshader`) con los colores del hechizo. Aspecto por nivel en `SpellTier` (`visual`, `orb_scale`,
  `trail_*`): Chispa (1-2), Llama (3), Infierno (4) y Fuego solar (5+), siempre rojos y también en
  las manos. En la mano, cada nivel suma satélites, aros y el dibujo de su elemento (`player/hands/hand_aura.gd`).
- **Pilón de Maná** (`pylon/`): vidrio y bronce con el maná líquido subiendo (raíz del progreso real, ver
  `ManaPylon.display_fill`), marcas al 10/25/50/75/100 %, cristal flotante, zumbido que crece. Al acercarte con la
  bolsa, los fragmentos vuelan de la mano con estela y cada gota sube una nota de la pentatónica.
- **Santuario** (`sanctum/`): templete con atril y el Grimorio flotando sobre un orbe arcano; aparece un objeto nuevo
  por cada nivel comprado (velas, estantería, bola de cristal, pociones, estandarte, runas, telescopio...).
- **Grimorio de Constelaciones** (`ui/grimoire.gd` + `ui/sky/`): Tab en cualquier sitio (o F en el atril) hace que el
  mago mire arriba y caiga la noche: un cielo 3D aparte (`SkyDome`) con nueve constelaciones en anillo, cada una un
  árbol con su figura (`StarChart`: raíz, tronco de Potencia con una estrella por nivel, ramas con medallones). Ficha
  fija a la derecha (`StarCard`) con antes/después, requisitos y precio. Se inscribe allí mismo.
- **5 mejoras** (`data/upgrades/`): Bolsa de aprendiz (15/30/60/150), Potencia (nivel de la Chispa), Canalización
  (recarga), Resonancia (% de golpes resonantes) y Telequinesis (atrae fragmentos). Costes y valores por nivel en el `.tres`.
- **HUD del bucle** (`ui/hud_loop.gd`): barra del Pilón con marcas (`PylonBar`, sólo al entregar o a su lado), maná rodante, bolsa en casillas, avisos encadenados
  en la primera partida y marcadores hacia los objetivos. El Santuario sólo se marca mientras el tutorial pide comprar.
- Debug: G da 100 de maná; demo con `--no-cast`, `--mana=N`, `--bag=N`, `--warp=x,z`, `--grimoire [--buy --select=N]`.
  En modo demo no se carga ni se guarda la partida.

- **Título y pausa** (`ui/game_menu.gd`) con opciones. **Capas del cristal** por profundidad y **geodas** dentro
  (`crystal/geode.gd`, `data/crystal/`). Demo: `--layer=N` (túnel hasta la capa N), `--geode` (túnel hasta una
  geoda), `--dig=N` (N golpes de 30 donde se apunta).
- **Tragón** (`pylon/crystal_glutton.gd`, `glutton_body.gd`, `mana_hose.gd`): bicho gordo que se come la bolsa entera con un toque de F
  a menos de 6,5 m, sin mirarlo; abre la boca al acercarse y el maná llega al Pilón por el tubo de su trasero. **Reacción del cristal** (`fx/hd/crystal_arcs.gd`): rayos, destellos y resquebrajos.
- **Elementos por mano** (Q / E): Chispa y Escarcha (`data/elements/`); combinaciones Bola de Fuego y Choque
  Térmico (`data/spells/recipe_*.tres`); efecto de cada elemento en el cristal (`MotherCrystal._apply_element`).
- **Movimiento**: correr (Shift), saltar (Espacio), pasos y aterrizaje. **Día y noche** (`world/day_night.gd`) con
  paisaje sonoro. **Arranque**: título ligero (`title/`, sin mundo 3D) que carga el
  juego en otro hilo (`SceneFlow`); **pantalla de carga** con barra, etapas y consejos (`LoadingCover`) mientras se
  talla el cristal en hilos (`CrystalPrebuild`) y se precalientan efectos (`Main._warm_up`).

- **Contenido del GDD ya dentro** (detalle en `CHANGELOG.md`): los seis elementos (Chispa, Escarcha, Rayo,
  Viento, Tierra, Arcano) con sus combinaciones (23 parejas en el Libro, más las triples del báculo), 12 niveles
  por hechizo (el 11, Ascensión, y el 12, Apoteosis, se abren con el cristal al 22 % y al 55 %), familiares recolectores y
  hechiceros, venas, Pureza, hitos del Pilón, simulador de balance (`tools/balance_sim.py`), carga por
  escalones, menú de depuración y opciones, guía de objetivos, **bichos del valle** (`critters/`), **Lágrimas del
  Núcleo** y la página Núcleo del Grimorio, **Báculo** con triples (`StaffCombos`, `SpellDelivery`; apagado por ahora, `StaffCombos.ENABLED`), **rangos de
  mago** y **Espejo del Archimago**, **Mesa de Runas** (`sanctum/rune_table.gd`, `spells/runes/`,
  `RuneBook`), **Vitrina del Báculo** (`sanctum/staff_vitrine.gd`, apagada con el báculo), los nodos hito **Lanzamiento continuo**, **Vórtice** y **Rompefacetas**, y **el final** (`ending/`: Núcleo expuesto, Gran Convergencia, fiesta y
  pantalla "Yes, you could.").

- **Renacer** (`core/legacy.gd`, `ui/rebirth_altar.gd`, `data/legacy/`): Ecos del Cristal por partida y mejoras
  permanentes en el Altar del Renacer: Dones que cambian cómo se juega (`crystal/crystal_gifts.gd`:
  Racha ardiente, Estrella fugaz; Hucha encantada en `GameState`; Buhito leal) y Herencia. **Sellos del Núcleo** (`ending/core_seals.gd`) alrededor del Núcleo expuesto.

**Aún no hay**: trozos de cristal que caen al quedarse sueltos, logros de Steam ni créditos definitivos.

## 8. Hitos

| Hito | Contenido | Criterio de éxito |
|---|---|---|
| **M1a El golpe** ✅ | Arte base del valle y del cristal, una chispa con 5 niveles y la reacción completa del cristal (GDD 10.3 y 10.4). | Golpear el cristal ya da gusto sin nada más. |
| **M1b Prototipo** ✅ (falta validar jugando) | Recoger y entregar fragmentos, Pilón, 5 mejoras. | Los primeros 5 minutos ya son divertidos. 60 fps estables. |
| **M2 Vertical slice** ✅ | Santuario básico, 2 elementos, 1 combinación, telequinesis, capa Corteza completa. | 30 minutos sin baches. |
| **M3 Contenido** ✅ | 5 elementos, todas las combinaciones, 7 ramas, familiares, todas las capas. | Se puede terminar de principio a fin. |
| **M4 Final y pulido** (en curso: final, balance, runas y nodos hito hechos) | Gran Convergencia, balance, audio, logros de Steam. | 2 a 3 h; el final emociona. |

## 9. Registro de decisiones

Añadir una línea por decisión relevante (fecha, decisión, motivo). No borrar entradas: si cambia, añadir otra.

| Fecha | Decisión | Motivo |
|---|---|---|
| 2026-11-15 | Motor: Godot 4.7, GDScript tipado. | Elección del equipo. |
| 2026-11-15 | Estilo pixel art según `docs/referencias/`. | Elección del equipo. |
| 2026-11-15 | Primera persona, 3D a baja resolución + manos 2D (propuesta, a validar en M1). | Permite caminar entre estaciones como One Million Coins manteniendo el look pixel art. |
| 2026-11-15 | Esencia total = 1.000.000; Pilón y maná separados. | Recurso finito y visible; gastar no quita progreso. |
| 2026-11-15 | Proyecto en `game/`; render a 640x360 con stretch `viewport` + escalado `integer` para todo (mundo y UI). | Lo más simple que da pixel art nítido; revisar si la UI necesita más resolución. |
| 2026-11-15 | godot-mcp 0.1.1 como herramienta de agentes (`.mcp.json`). | Permite ejecutar el proyecto y leer errores para verificar cambios. |
| 2026-11-15 | Arte del prototipo generado por código: mallas low-poly (`core/mesh_kit.gd`) + shader toon + contorno de post-proceso a 640x360. | Calidad pixel art coherente sin artista todavía; todo se puede retocar o sustituir. |
| 2026-11-15 | Manos en 3D low-poly en vez de sprites 2D (de momento). | Se integran con la luz y el contorno; los sprites 2D quedan como opción para el arte final. |
| 2026-11-15 | SFX sintetizados con `tools/sfx_synth.py` (OGG). | Sonido reactivo desde el día 1; reproducibles; se sustituirán por diseño de sonido profesional. |
| 2026-11-15 | Fuentes: Silkscreen 8 px (texto pequeño) y Pixelify Sans (números), ambas OFL, sin antialiasing. | Nítidas a 640x360. |
| 2026-11-15 | Números flotantes activados por defecto (antes: ocultos). Racha con escala pentatónica y golpe resonante del 7 %. | Más dopamina en el golpe, pedido explícito. |
| 2026-11-15 | Flujo de git: commit y push a `main`, cada push documentado en `CHANGELOG.md`. | Pedido del equipo. |
| 2026-11-15 | Manos 2D generadas con Sprite AI (reemplazan a las low-poly). Sin artista: Sprite AI es la fuente de arte 2D; la clave va en variable de entorno o secreto del entorno, nunca en el repo. | Calidad pixel art de la referencia; el equipo puede crear más cuentas gratis. |
| 2026-11-15 | Números flotantes activados (confirmado). | Pedido del equipo. |
| 2026-11-15 | 3 tamaños de fragmento según el daño (astilla < 3, fragmento 3-9, grande 10+; resonante sube uno) y recogida con F. | Pedido del equipo; el tamaño comunica la fuerza del golpe. |
| 2026-11-15 | Hit-stop con liberación garantizada y red de seguridad en `main.gd`. | Bug: el tiempo se quedaba congelado. |
| 2026-11-15 | Música generada con `tools/music_synth.py`, en La mayor y en 5 capas (`AudioStreamSynchronized`). | Armoniza con el "tink" pentatónico; las capas cumplen "la música crece con el rango"; reproducible hasta tener compositor. |
| 2026-11-15 | Hechizos como pila de capas (`SpellOrb`) descrita por datos (`SpellVisualDef`). | Cada elemento, combinación y nivel es un `.tres`; misma calidad para todos. |
| 2026-11-15 | Magia con píxeles sólidos (`blend_mix` + tramado) en vez de aditiva; HDR sólo en el centro. | Lo aditivo se lavaba a blanco sobre el cristal y el cielo claros. |
| 2026-11-15 | Animación de VFX escalonada a 12 fps (`anim_fps`). | Lo procedural se lee como pixel art animado a mano. |
| 2026-11-15 | Manos que se juntan (animación de Sprite AI guiada por la carga) con el `SpellOrb` entre las palmas; la chispa sale del orbe. Sustituye a las 4 poses con la palma hacia la cámara. | Las anteriores se veían en diagonal hacia fuera; así coincide con la referencia. |
| 2026-11-15 | Manos en vertical que suben y se juntan desde su posición de reposo (no en horizontal desde los lados). | Pedido del equipo: juntar el hechizo verticalmente. |
| 2026-11-17 | Cada mano lleva su llama (elemento) y recarga por separado; los dos clics a la vez (ventana de 0,09 s, `combine_window_sec`) juntan las manos y funden las llamas en la Bola de Fuego, que se carga manteniendo y sale al soltar. Con las dos manos listas, un clic suelto espera esa ventana o sale al soltar el botón. | GDD 5.2 y 10.1; pedido del equipo ("juntar 2 hechizos de fuego, uno en cada mano, en uno grande"). Sustituye al orbe único entre las manos. |
| 2026-11-17 | Las llamas flotan sobre la punta de los dedos, no delante de la palma. | Las manos son 2D por encima del 3D: lo que queda detrás de la palma no se ve. |
| 2026-11-17 | Bolsa inicial de 3 (no 1): con el Pilón a ~30 m del cristal, 1 por viaje hacía la primera mejora demasiado lenta. | GDD 8.1: primera mejora en menos de 30 s. |
| 2026-11-17 | Capas del cristal por esencia destruida con paleta, tono y geodas (`data/crystal/layer_*.tres`). | GDD 6; progreso siempre visible. (Sustituida: ver "destructible de verdad".) |
| 2026-11-17 | **Cristal destructible de verdad**: volumen excavable (rejilla de distancias horneada + erosión por golpe + malla por trozos en otros hilos) en vez de ≈ 4.000 piezas físicas (GDD 6). Cristal mucho más grande (63 m, base de ~42 m) y layout más abierto (Pilón y Santuario a ~50 m). Las capas van por profundidad: se entra en el cristal excavando. Cada capa tiene densidad de esencia propia para repartir el 1.000.000 como el GDD (Corteza 6,4/m3, Manto 22, Venas 55, Corazón 89). | Pedido del equipo: que se rompa de verdad poco a poco y que las capas sean ir entrando. Con piezas físicas no se puede entrar ni ver el interior, y 4.000 cuerpos son caros. |
| 2026-11-17 | Cristal a escala 1,7 (108 m, base ~75 m, celdas de 0,8 m) apoyado en el suelo; claro de 100 m. Se empieza dentro de una casucha y el cristal se revela al abrir la puerta. | Pedido del equipo: "más grande aún" y que la primera vista del cristal sea un momento. |
| 2026-11-17 | Rayo y Tierra (GDD 5.1) y una combinación por cada pareja de los cuatro elementos (GDD 5.2, con Terremoto para Tierra + Tierra y Lanza de Hielo para Escarcha + Escarcha), cada una con su entrega (`SpellRecipe.Delivery`: frente, cielo, lluvia, lanza, haz, suelo, imán). Reacciones Vapor y Temple. Libro de Combinaciones (B) con acertijos para lo no descubierto. Datos generados con `tools/gen_spells.py`. | Pedido del equipo: combinaciones entretenidas de descubrir y espectaculares (Meteoro "tipo Megumin" con círculos en el cielo, Trueno). |
| 2026-11-17 | Hechizos hasta nivel 10: los niveles 6 a 10 se derivan del último escrito (`ElementDef.ensure_levels`, daño x2 por nivel) y a partir del 6 hay efectos por tipo: círculos mágicos al cargar (uno por nivel sobre 5) y círculos de toque al disparar. | Pedido del equipo; los niveles altos tienen que verse distintos, no sólo hacer más daño. |
| 2026-11-17 | Mejora de Tamaño por hechizo (`size_stat` en `ElementDef` y `SpellRecipe`, `SpellHit.size`): igual en la mano, crece al salir y agranda impacto, área, cráter y fragmentos; daño x(1 + 0,5 (tamaño - 1)). Levitación a 6 niveles (hasta 18 s) e Impulso del cristal (golpes en el aire recargan). | Pedido del equipo; con el cristal de 108 m hay que poder llegar a la punta. |
| 2026-11-17 | Mejoras de movimiento en la constelación del Mago: Doble salto y Levitación (carga de 1,6 / 3 / 5 s que se recarga en el suelo; se activa manteniendo Espacio tras el doble salto). No hay daño por caída. | Pedido del equipo; el cristal de 108 m pide moverse en vertical. |
| 2026-11-17 | El Corazón Cristalino sólo cede ante hechizos combinados y el Núcleo ante nada (por ahora): el golpe rebota con aviso. Geodas: 26 bolsas huecas en el Manto; al abrirlas se ven y un golpe las revienta (8 fragmentos grandes). | GDD 6 ("facetas duras que exigen combinados", "inmune salvo la Gran Convergencia", "geodas"). |
| 2026-11-17 | La capa de magia HD queda tapada por el cristal: copias de sus trozos en esa capa que sólo escriben profundidad, metidas 1 m hacia dentro; los efectos HD dejan de ignorar la profundidad. | Con túneles y geodas dentro, los destellos se veían a través de las paredes. |
| 2026-11-17 | Pantalla de título y pausa (`ui/game_menu.gd`) con opciones guardadas en Settings. | Pasada de calidad pedida por el equipo. |
| 2026-11-17 | Idiomas: un solo `localization/strings.csv` con el texto español como clave y una columna por idioma; `Settings` carga en ejecución todos los `.translation` de la carpeta, elige el del sistema la primera vez (si no, inglés) y se cambia en Opciones (en vivo, con `Events.locale_changed`). `tools/extract_strings.py` añade las claves nuevas. | Pedido del equipo: español e inglés, y que añadir otro idioma sea sólo añadir una columna, sin tocar código. |
| 2026-11-17 | Título con humor: "CAN YOU / DESTROY IT" letra a letra y un "?" de cristal enorme que se puede romper a clics (se queja, se agrieta y se vuelve "!"); frases que rotan. Música propia: vals a 3/4 en La mayor (`tools/music_title.py`) que siempre termina "preguntando"; se funde con la del valle al empezar. | Pedido del equipo: menú gracioso pero de calidad, con su propia música. |
| 2026-11-17 | La entrega deja de ser automática: trituradora junto al Pilón (mantener F echa a la tolva, acelerando; tocar F tira de la palanca y tritura; el maná se gana al triturar). | Pedido del equipo; GDD 2.2 ("entregar no es un trámite"). |
| 2026-11-17 | Golpes al cristal: 10 variantes suaves en 3 timbres; la racha sube dentro de una octava. El cristal reacciona con rayos, destellos y "resquebrajos" cada cierto daño. | Pedido del equipo: menos molesto, más variado y más reactivo. |
| 2026-11-17 | Cada mano lleva un elemento (Q / E). Segundo elemento: Escarcha, que se despierta en el Grimorio (no al 10 % del Pilón todavía) para que Q/E y las combinaciones se puedan jugar ya. | Pedido del equipo (Q/E) y GDD 5.2; M2 pide 2 elementos y 1 combinación. |
| 2026-11-17 | Efecto en el cristal por elemento: el fuego quema (marcas y fuego que sigue ardiendo con daño por quemadura), la Escarcha congela (x2 para los otros elementos 6 s) y el Choque Térmico deja la zona quebradiza (x3 al siguiente golpe). | Pedido del equipo ("afecte al cristal según elementos"); GDD 5.1 y 5.2. |
| 2026-11-17 | Grimorio por elementos: una constelación por elemento en pestañas, más la del Mago (bolsa, telequinesis, resonancia). | Pedido del equipo. |
| 2026-11-17 | Pantalla de carga que precalienta shaders y partículas apuntando la cámara a cada sitio. | Congelaciones la primera vez que se dibuja cada efecto (compilación de shaders). |
| 2026-11-17 | Ciclo de día y noche (`DayNight`, 10 min) con parámetro global de shader `world_tint` para lo que no usa la luz del motor. | Pedido del equipo; GDD 3 ("de noche ilumina todo el valle"). |
| 2026-11-17 | **HD-2D**: el mundo y las manos en pixel art (640x360) y la magia en una capa aparte a resolución nativa con resplandor HDR, compuesta con alfa premultiplicado (`MagicLayer`, capa visual `1 << 10`). Stretch del proyecto a `canvas_items`; el mundo en una SubViewport con filtro nearest. | Pedido del equipo: los hechizos deben verse espectaculares, con efectos de juegos modernos; con píxeles sólidos a 12 fps no se llegaba. Referencia: Octopath Traveler. |
| 2026-11-17 | Cristal Madre a escala 2,3 y posiciones en `WorldLayout` (Pilón y Santuario a ~30 m). | Pedido del equipo: cristal más grande y máquinas menos pegadas; GDD 4.1 (30 veces el mago). |
| 2026-11-17 | El hechizo en vuelo es el mismo `SpellOrb` de la mano + estela de píxeles sólidos (`SpellTrail`) + estallido de impacto pixel art; el rombo aditivo (`spark.gdshader`) deja de usarse. | Pedido del equipo: los hechizos tienen que resaltar mucho más; lo aditivo se perdía contra el cielo y el cristal. |
| 2026-11-17 | Cada nivel de la Chispa tiene su aspecto (`SpellTier.visual`): Chispa, Llama y Llama mágica rosa. | GDD 7 y 10.3: "Chispa -> Llama -> Infierno" y "de naranja a rosa mágico". |
| 2026-11-17 | Pilón a la izquierda (-8, 0, 11) y Santuario a la derecha (9,5, 0, 12,5) del claro, a unos 10 m del cristal; el jugador empieza entre los dos. | GDD 4 y 8.1 (≈ 10 m, 4 s andando). |
| 2026-11-17 | El nivel del Pilón (y su barra) muestra la raíz cuadrada del progreso, con un charco mínimo del 2 %. | Con 1.000.000 de esencia, el progreso real no se vería en la primera hora; así cada entrega se nota y las marcas quedan repartidas. |
| 2026-11-17 | La entrega es automática al acercarse al Pilón (4,5 m), fragmento a fragmento. | Sin tecla extra; el chorro con notas que suben es la recompensa. |
| 2026-11-17 | Se compra sólo junto al atril del Santuario; Tab abre el Grimorio en cualquier sitio para consultarlo. | GDD 4.3 (lugar físico de mejora) y 10.1 (Tab = Grimorio rápido). |
| 2026-11-17 | `UpgradeNode` con costes y valores por nivel explícitos (`costs`, `values`, `level_names`). | Las curvas del GDD no son lineales (bolsa 1/5/20/100); se balancean en el `.tres`. |
| 2026-11-17 | El modo demo (`--autoplay`) no carga ni guarda la partida. | Las capturas empiezan de cero y sus trucos no ensucian la partida del jugador. |
| 2026-11-17 | Bola de Fuego: daño = (mano izq. + mano der.) x 2,5 x potencia (50-100 % según la carga), enfriamiento de 2 s en las dos manos, 3 golpes secundarios en área que sólo agrietan y sueltan astillas. | Mejor que dos chispas sueltas (≈1,85 frente a 1,33 de daño por segundo con la Chispa 1) pero pide comprometerse; valores en el `.tres`, a balancear en M1b. |
| 2026-11-17 | Tutorial exprés al salir de la casucha (`ui/tutorial.gd`, paso guardado en `Progression.tutorial_step`): clic izq. y der. no hacen daño (chispa que se apaga con "clink"), juntar hace 1 y suelta un pedacito, recoger, triturar, juntar 5 y comprar la Potencia (2 de daño). La esencia acreditada por golpe es igual al daño. | Pedido del equipo: empezar siendo un mago lamentable y sentir la primera mejora; enseña las dos manos, la combinación y el bucle en menos de un minuto. |
| 2026-11-17 | Arcano (5.º elemento) con ecos genéricos (`SpellRecipe.echo_of/echo_count/echo_delay/echo_damage`, `SpellEchoes`); Gravedad recoge todo el valle (`ShardPool.gravity_pull`); Resonancia Arcana vuelve resonantes los golpes 5 s (8 s de espera). | GDD 5.1/5.2: el Arcano "repite" y abre las combinaciones raras; la Gravedad es la utilidad de recogida de mitad de partida. |
| 2026-11-17 | Los fragmentos de un golpe valen su daño (`ShardPool.pieces_for`): el tipo sale del daño (umbral = doble de su valor: Astilla 1, Fragmento 5 desde 10, Grande 25 desde 50, Bloque 100 desde 200, Pedrusco 500 desde 1000), de 2 a 9 piezas y hasta 3 trocitos para el resto. Tierra y Lanza Cargada: +25 %. | El maná sale de la esencia que pierde el cristal, así el Pilón y el cristal avanzan juntos; golpes más fuertes = piezas más grandes y números más grandes (y menos viajes). Antes, a nivel alto, el Pilón se quedaba en el 47 %. |
| 2026-11-17 | El maná no se corta con el Pilón lleno (`Progression.deliver`); sólo la barra tiene tope. | Los bonus de valor pueden adelantar un poco el Pilón al cristal y no se debe quedar el jugador sin comprar. |
| 2026-11-17 | Balance con `tools/balance_sim.py`: todos los elementos siguen la misma curva por nivel (x1,38 de daño y x0,92 de enfriamiento por nivel desde el último escrito a mano, `ElementDef.damage_growth`) escalada por elemento (Chispa 1, Escarcha 1,6, Rayo 3, Tierra 7, Arcano ~10); el multiplicador de cada combinación es K x su ciclo (carga + enfriamiento), con K mayor en cada generación (fuego/hielo < rayo < tierra < arcano); las Potencias de Bola de Fuego y Choque Térmico llegan a x2. | Antes cada nivel doblaba el daño y la Chispa sola a nivel 10 rompía el cristal en 40 min; ahora cada elemento nuevo empieza flojo, se pone al día con niveles baratos y sus combinaciones superan a las viejas (el final lo mandan Ecos, Resonancia y Terremoto). |
| 2026-11-17 | Tras la primera mejora la Chispa hace 2 de daño (lo que dice el tutorial) y juntar las manos, 11. | Pedido del equipo ("la primera mejora te hace hacer 2 puntos de daño") y un salto que se nota al salir del tutorial. |
| 2026-11-17 | Familiares (`FamiliarDef` en `data/familiars/`, `FamiliarFlock`, `FamiliarNest` junto al Pilón): recolectores que llevan fragmentos a la tolva y tiran de la palanca, y hechiceros que lanzan chispas reales (`SpellHit.familiar`). | GDD 2.2 (la entrega es lo primero que se quiere automatizar) y 4.3 (Jaula de Familiares). |
| 2026-11-17 | Venas Resonantes (`CrystalVeins`, `CrystalLayerDef.vein_*`): elemento débil por sector, x2 de daño y Fragmentos Resonantes por valor de la mitad del daño (`vein_bonus`). | GDD 6.1 ("premia combinar"); proporcional al daño para que no rompa la economía (maná = esencia). |
| 2026-11-17 | Pureza multiplica sólo el maná (`GameState.shard_value`); el Pilón suma el valor sin Pureza (`Progression.deliver(value, pylon_value)`). | El Pilón es la barra de victoria y debe ir con el cristal; la Pureza es la moneda extra de la rama del Pilón (GDD 7). |
| 2026-11-17 | `SpellHit.by_player = false` en golpes de familiares y del rayo del Pilón: no tocan racha, cámara, mirilla, levitación ni avisos. | Lo automático no debe sentirse como el jugador. |
| 2026-11-18 | Carga por etapas en las combinaciones (`ChargeStages`, `BalanceConfig.charge_stages_by_level`): el daño va por el último escalón completado sobre la curva de siempre; el tiempo extra de cargar sale de la recarga. | Pedido del equipo: cada círculo mágico es un escalón con sonido y golpe; misma potencia media para no mover el balance. |
| 2026-11-18 | Sombras del sol con `shadow_reverse_cull_face` y sin pancake. | El suelo se sombreaba a sí mismo con el sol alto (rayas que bailaban con la sacudida de cámara) y el valle quedaba negro al amanecer. Un cartel o plano de una cara que deba hacer sombra necesita `SHADOW_CASTING_SETTING_DOUBLE_SIDED`. |
| 2026-11-18 | Fuente de la interfaz: Fusion Pixel (latín de Ark Pixel) 10 px y 12 px en rejilla exacta, por `UiFonts`; sustituye a Silkscreen 8 px y Pixelify 16 px. | El equipo no entendía el texto: Silkscreen tenía mayúsculas de 5 px y Pixelify a 16 px no cuadraba con su rejilla de 11 px. Fusion Pixel tiene minúsculas, tildes, ñ, ¡ y ¿. |
| 2026-11-18 | El sol sale en t = 0,25 y se pone en 0,75 (`DayNight._sun_dir`), con mediodía en `NOON_SUN`. | Antes salía en 0,387: la partida empezaba con luz de luna bajo un cielo de día. |
| 2026-11-18 | Halos y anillos de impacto con `cover` (tiñen el fondo en vez de sumar luz) y fuego con 5 capas saturadas sin pasar de 1. | El fuego se veía como una mancha blanca o crema y el anillo de choque fundía la pantalla a blanco. |
| 2026-11-18 | Balance final (propuesta "ritmo" + injertos de los jueces, `tools/balance_sim.py`): normal ~142 min, eficiente ~105, ningún hueco > 180 s, Pilón lleno con el cristal al 95 %. Bola de Fuego 2,5 s de enfriamiento; Tierra y Arcano sueltos lentos (2,6-2,8 s) y su fuerza en las combinaciones; Pureza 12 niveles de +8 %. | Con el simulador fiel la partida duraba 42 min y sobraba más de un millón de maná. Sustituye a la curva x1,38 por nivel de la fila anterior (ahora ~1,05-1,09 por nivel desde el último escrito). |
| 2026-11-18 | Menú de depuración (Alt+F1, `DebugMenu`) en builds de debug o con `--debug-menu`; "comprar todo" pasa por `GameState.buy_upgrade` y el nivel 10 de hechizos es sólo de la sesión. | Pedido del equipo para probar rápido; quita el texto de ayuda de debug del HUD. |
| 2026-11-18 | Guía de objetivos (`Guidance`, `ObjectiveGuide`): un solo marcador que elige el siguiente paso; los avisos con tecla se aprenden (`Progression.learned`, umbrales en `data/ui/guidance.tres`). | El tutorial repetía "[F]" a cada rato; el equipo pidió que te guíe a dónde ir. |
| 2026-11-18 | Bichos del valle (`CritterHerd` bajo el viewport del mundo, sin autoload nuevo): capa de colisión `1 << 4` que sólo ven la mira y el Haz; población cerca del mago (`despawn_distance`); opción `Settings.cartoon_gore`; 2-3 astillas por bicho. | Pedido del equipo: monstruitos graciosos e inofensivos que revientan con los hechizos, sin tocar el balance ni robar golpes al cristal. |
| 2026-11-18 | Lágrimas del Núcleo: segunda moneda (`Progression.tears`), sólo en el Corazón, con piedad; `UpgradeNode.currency` para los nodos del Núcleo; los familiares no las recogen. | GDD 6.1 y 8: desbloquean los nodos finales. |
| 2026-11-18 | Final (`EndingDirector`): ningún golpe baja la esencia del 99 % (`GameState.core_floor`); desde el 95 % una comprobación cada 15 s expone el Núcleo si queda < 0,6 % golpeable. "Yes, you could." se queda en inglés en todos los idiomas. Partida terminada guardada (`game_complete`, `ending_seen`). | Con la rejilla real ~2-3 % de la esencia no se puede golpear: sin la red, el 99 % podía no llegar. |
| 2026-11-18 | Báculo: la entrega de los hechizos pasa a `SpellDelivery` y las triples a `StaffCombos` (sólo una Tormenta a la vez); el elemento de la gema con R / rueda. | `spell_caster.gd` estaba en el límite de líneas y métodos; GDD 5.2. |
| 2026-11-18 | Rangos por progreso (`WizardRanks`, `data/ranks/*.tres`), una capa de música por rango; Leyenda al romper el Núcleo. Cifras del Espejo y de la pantalla final en un solo sitio (`Progression.stats`; `time_played`, `spells_cast` y `shards_collected` son propiedades sobre él; los ecos del Arcano no cuentan como hechizos). | GDD 8 y 11.4; dos ramas contaban lo mismo por separado. |
| 2026-11-19 | Runas como `RuneDef` (hereda `UpgradeNode`): se compran por `GameState.buy_upgrade` y se inscriben en `Progression.inscribed_runes`; reglas en `RuneBook`, efectos en `RuneCaster` (un gancho en `SpellDelivery.launch` y otro en `spell_impacted`). Enteras en hechizos de una mano, a `combo_scale` en combinados FRONT/LANCE; los golpes de runa van `minor` y no rompen facetas. | GDD 4.3 y 5.3; GameState, Progression y SpellCaster ya estaban en 20 métodos públicos. La Cosecha suave cierra un hueco de 227 s del simulador. |
| 2026-11-19 | Nodos hito: Lanzamiento continuo (`AutoCast`, mantener 0,28 s, nunca más rápido que la recarga), Vórtice (`ManaVortex` + `ShardPool.vortex_pull`, sin Lágrimas ni fragmentos de familiares) y Rompefacetas (`FacetBreaker`: el cráter se queda la base y la losa la resonancia + 1,5 veces la base, con tope en `core_floor`). | GDD 7: un hito por rama que cambie la forma de jugar. |
| 2026-11-19 | Cristal Madre un 25 % más grande en todo (`tools/crystal_volume.py`, `S` 1,7 → 2,125; capas, Núcleo y geodas escalan igual): ~135 m de alto y ~95 m de base. `CRYSTAL_FOOTPRINT` 50 y Pilón, Santuario, Espejo, Mesa de Runas y Jaula alejados en proporción; la casucha se queda. El daño sigue mandando: la esencia por golpe no cambia (los cráteres crecen porque baja la densidad). | Pedido del equipo: el cristal tenía que imponer más y rozar las nubes. Las partidas guardadas con el cristal excavado vuelven a tenerlo entero (otra rejilla). |
| 2026-11-19 | Normal de la malla del cristal por el gradiente del campo (no por la geometría) y sin variación por normal cuantizada en `crystal.gdshader`. | Las dos cosas pintaban hileras de "dientes" oscuros en las caras planas. |
| 2026-11-19 | Nubes 3D (`CrystalClouds`, `world/cloud.gdshader`): tres alrededor de la punta y un techo lejano, sin luz del motor y teñidas por `world_tint`; giran despacio. Nombres de las estaciones al acercarse (`StationLabels`), con su línea de ayuda hasta usarlas una vez. Tutorial: primer paso "acércate al cristal" (`Tutorial.Step.APPROACH`). | Pedido del equipo: el mundo no se entendía (qué es cada cosa) y el cielo era plano. |
| 2026-11-19 | Báculo apagado (`StaffCombos.ENABLED = false`): fuera sus tres mejoras de `GameState.UPGRADES` y su página de `Grimoire.PAGES`; `StaffCombos.owned()` siempre falso y `triples()` vacío; sin R, sin triples en el Libro, sin vitrina. El código se queda. | Pedido del equipo: el sistema confundía; de momento sólo la magia de las manos. El final y los rangos no dependen de él. |
| 2026-11-19 | Vitrina del Báculo (`StaffVitrine`, `WorldLayout.STAFF_VITRINE`): urna junto al final del camino del Santuario con el báculo dentro (silueta con candado hasta comprarlo; luego encendido, con la gema del color de su elemento). F abre el Grimorio por la constelación del Báculo (`Events.grimoire_page_requested`, `Grimoire.open_at`), con compra como en el atril. Las mejoras siguen en el Grimorio. | GDD 4.3 la lista como estación; un sitio físico sin duplicar la tienda. |
| 2026-11-19 | Hierba y flores con `shrink_far` en `toon.gdshader` (se encogen de 16 a 40 m de la cámara); postes de los faroles sin sombra. | De lejos, cada mata era un palito negro por el contorno; con el sol bajo, los postes pintaban rayas larguísimas. |
| 2026-11-19 | Círculos de carga: sólo el primero lleva el dibujo entero; los demás son aros huecos (`hollow` en `hd_magic_circle.gdshader`) y crecen un 28 % en pantalla cada uno (antes 17 %). Menú de depuración: los botones de cada fila van en un `HFlowContainer`. | Pedido del equipo: los círculos se amontonaban en una maraña; el menú se salía de la pantalla en inglés. |
| 2026-11-20 | Paisaje con textura pixel art procedural en espacio de mundo (`world/terrain.gdshader`, dibujo elegido por el alfa del color de vértice con `MeshKit.tag`), normales suaves en suelo, montañas, colina, rocas y árboles, y árboles nuevos (abetos de pisos redondeados y árboles de copa redonda). | Pedido del equipo: las texturas eran planas, los árboles feos y todo muy puntiagudo. |
| 2026-11-20 | Bosque, hierba y flores en trozos de rejilla (`ChunkedMultiMesh`, 48 m y 24 m) con recorte por cámara, LOD automático en los árboles y corte por distancia en las plantas; `MeshKit.commit` indexa. Banco `tests/stress/world_bench.gd`. | Pedido del equipo: más FPS sin cambiar lo visual. Un MultiMesh de todo el valle se dibujaba entero en cada vista y cascada de sombra. |
| 2026-11-20 | Nivel 11 de cada hechizo (`ElementDef.APEX_LEVEL`, `apex_damage_mult`): x70 en el daño de los elementos (x175 el Viento) y premio de carga completa x10 (`BalanceConfig.full_charge_bonus_by_level`, repartido por etapas con `ChargeStages.bonus`). La última compra de Potencia espera a que el cristal esté destruido al 80 % (`UpgradeNode.apex_destroyed_ratio`, bloqueo `&"apex"`) y cuesta 100 k (60 k las recetas). Con todo al máximo, 3-5 golpes cargados de las mejores combinaciones rompen el cristal; normal ~138 min, eficiente ~106. | Pedido del equipo: "con todo al máximo, 3 o 4 hechizos cargados deberían destrozar el cristal". Sin el candado del 80 % la partida bajaba de 40 min. |
| 2026-11-20 | Hechizos "de toque" (`SpellRecipe.charge_payoff` 0, `min_power` alto: Lanza de Hielo, Haz de Plasma, Lanza Cargada, Eco de Hielo, Tempestad, Magnetismo, Gravedad, Resonancia): soltarlos sin cargar hace casi lo mismo. El resto premia la carga. | Pedido del equipo: que cargar valga la pena y sólo algunos hechizos se tiren de toque. |
| 2026-11-20 | Cráteres de más de 14 m: el golpe principal se queda en el tope y el resto se lo llevan réplicas alrededor (`CrystalAftershocks`, una por fotograma, sin volver a contar esencia). | Los golpes de nivel 11 pedían cráteres enormes que costaban un fotograma entero. |
| 2026-11-20 | Lo que cae del cielo (Meteoro, Trueno, Glaciar, lluvias) baja a plomo sobre el blanco (`SkyPath.origin`, `SkyPath.landing`) y sus círculos son anillos horizontales apilados en esa columna. En primera persona los círculos de carga salen de las manos y se colocan delante, separados (`MagicCircles.FP_DIST`), y al soltar vuelan hacia delante. | Pedido del equipo: los círculos se superponían al salir de la mano y los del cielo caían de lado. |
| 2026-11-20 | Cada elemento con su forma en `hd_fire.gdshader` (`style`): fuego (0), arcano (1), hielo facetado con copo (2), rayo de arcos quebrados (3), roca que rueda con vetas (4) y viento de medialunas que giran (5). Viento: sexto elemento (índice 5 de `SpellCaster.ELEMENTS`, página entre Rayo y Tierra, Pilón al 35 %), rápido, y cada golpe barre fragmentos del suelo hacia la mano (`ElementDef.gust_radius`); seis combinaciones (Tornado, Torbellino de Fuego, Ventisca, Tempestad, Tormenta de Arena, Eco del Viento) en su propia pestaña del Libro. | Pedido del equipo: la tierra parecía fuego marrón, muchos hechizos se parecían y faltaba el viento. |
| 2026-11-21 | Arranque en dos escenas: `title/title_screen.tscn` (escena principal, fondo pintado, sin 3D) y `main/main.tscn`, que se carga en otro hilo desde el título; `SceneFlow` lleva de una a otra con `LoadingCover` en su propia CanvasLayer; el cristal se talla en hilos antes de montar (`CrystalPrebuild`); la pausa gana MENÚ PRINCIPAL; `--autoplay` sigue yendo directo al juego. | El equipo veía tirones y cuelgues al arrancar: el valle entero se montaba (~2,5 s bloqueado) antes de enseñar nada y el título era el juego ya cargado. Ahora el título sale en ~0,3 s y lo que bloquea al montar baja a ~0,9 s (medido en este servidor sin GPU) tapado por la barra. |
| 2026-11-21 | Cero avisos de GDScript (`tools/gd_warnings.py`). Valores de guardados, opciones y JSON con `VariantCast.to_int/to_float/to_bool` (mismo resultado que `int()`... pero tipado); `@warning_ignore` sólo para las señales del bus `Events` y divisiones enteras buscadas. | El equipo veía cientos de avisos en el Depurador y tapaban los errores de verdad. |
| 2026-11-21 | El remallado del cristal va en tareas de prioridad baja del WorkerThreadPool y los trozos rehechos se aplican con un presupuesto de 3 ms por fotograma (`CrystalChunks`). | Con prioridad alta, un golpe enorme ocupaba todos los núcleos y el render se quedaba sin CPU (tirones de 100-200 ms en Iris Xe). |
| 2026-11-21 | El terreno quita su trama de 1 texel donde un texel mide menos de 2-4 píxeles (`terrain_calm` = 1) y el entorno del mundo usa tonemapping AgX con contraste de ajuste x0,94. | La hierba hacía moiré y parpadeaba al moverse y el cielo quemaba: cansaba la vista. SMAA y supermuestreo 2x se probaron y descartaron. |
| 2026-11-21 | Soltar un combinado tiene peso: lo que sale de las manos vuela más rápido cuanto más cargado (`SpellHit.speed_mult`: x1,6-3,4 los de frente, x1,2-2,2 las lanzas, x1,3-2,2 el Terremoto); el golpe de poder en las manos (`CastBurst`: fogonazo, ondas en cono, chispas) con retroceso de cámara (`CameraRig.recoil`) y empujón al mago (`Player.knockback`, sólo lo que sale hacia delante); lo que se ve en vuelo crece con `fx_scale` (`SparkProjectile.charged_scale`, hasta ~x1,9 a nivel 11 a tope). Meteoro más grande (roca de 3,4 m), Trueno con más descargas, hebras y columna según la carga (`CrystalCombos.sky_bolt(power)`), Terremoto y Erupción como peñasco que rueda (`BoulderRoll`, `SpellVisualDef.boulder`). | Pedido del equipo: "los hechizos cargados no se ven tan poderosos como lo que destruyen" (Bola de Fuego lenta, la tierra una piedrecita). Sólo cambia lo que se ve y lo que tarda en llegar: el daño y el balance, igual. |
| 2026-11-22 | `export_presets.cfg` se versiona (antes estaba en `game/.gitignore`): Windows Desktop y Linux x86_64 con el `.pck` junto al ejecutable (Embed PCK desactivado), `crystal/data/*.bin` como archivo no recurso y sin `tests/`. | El servicio de builds (Parzel) lee los presets de `main` y reparte el `.pck` al lado del ejecutable: con Embed PCK no acepta el preset. |
| 2026-11-22 | Imagen propia en vez de la de Godot: icono del Cristal Madre (ventana, editor, `.exe` y Linux), pantalla de arranque con el logo del título, versión 0.1.0 y nombre del juego en los metadatos del `.exe`. Dibujados por código (`tools/make_branding.py`) con la paleta y la fuente del juego. | Pedido del equipo: que el juego no parezca un proyecto de Godot por defecto. Sprite AI no conecta; por código se retoca y se regenera. |
| 2026-11-26 | Firma de impacto por elemento (`ImpactStyle`): forma del estallido, chispas, humo/polvo/escarcha, ondas, destello, sacudida, campo de visión, hit-stop y capa grave de sonido. Los de una mano van por su elemento; los combinados, por `SpellVisualDef.style`. Tabla en código (una fila por estilo) en vez de un recurso por hechizo. | Pedido del equipo: más personalidad e impacto. Todos estallaban igual y sólo cambiaba el color; seis filas cubren los 6 elementos y las ~30 combinaciones sin tocar sus `.tres`. |
| 2026-11-26 | Chispa de golpe (`hd_hitspark.gdshader`) con contorno oscuro en cada impacto y estrella del elemento en vuelo; la estela en vuelo usa las motas y chispas de `ImpactStyle`. | Pedido del equipo: hechizos más espectaculares sin que ninguno quede atrás; sobre el cristal claro todo se fundía en blanco y en vuelo todos eran una bola de luz. |
| 2026-11-26 | Grimorio con medallones (icono por mejora, estado en el marco, pips de nivel) y ficha flotante al pasar el ratón; la palanca de la Trituradora se elige mirándola con margen (24°) y se tira con F o clic (el clic no lanza hechizo); pulsación corta de 0,2 a 0,3 s; el suelo del Santuario y el atril tienen colisión. | Pedido del equipo: se atravesaba el suelo del Santuario, había que hacer clic en cada estrella para saber qué hacía y la palanca costaba de accionar. |
| 2026-11-26 | Inicio más rápido: bajan los costes de las ~20 primeras mejoras (Potencia de la Chispa 3/8/30/70/150, Bolsa 10/35/250, Telequinesis 12/30/100/280, Despertar la Escarcha 100 y el Rayo 1.200, Envío directo 400, primer familiar 300, Doble salto 60 y los primeros niveles de Escarcha, Bola de Fuego, Choque Térmico, Canalización, Resonancia, Levitación y tamaños); de los ~1.000 maná en adelante, igual. Simulador, jugador normal: primera mejora 67 → 47 s, maná/s a los 5 min 2 → 7, Escarcha 5:56 → 4:24, Rayo ~22 → 13:43 min; partida 139 → 135 min (eficiente 106 → 100), Pilón lleno con el cristal al 100 % y ningún hueco > 180 s. | Pedido del equipo: "la progresión inicial se siente algo lenta". Subir el daño de la Chispa o bajar el umbral del Fragmento también acelera el inicio, pero acortan toda la partida (~126-129 min) y descuadran el Pilón con el cristal; los costes sólo tocan el arranque. |
| 2026-11-26 | Música del valle rehecha (`tools/music_synth.py`): de un bucle de 16 compases a 84 BPM (46 s) a una pieza de 56 compases a 96 BPM (2 min 20 s) en 8 secciones con estribillo, cambios de energía y redobles entre secciones; kalimba en la capa 1, batería completa en la 3, cuerdas en la 4 y arpegio brillante en la 5. Mismas 5 capas y misma tonalidad. | Pedido del equipo: la música aburría (un bucle corto y siempre igual). Sigue en La mayor para que el "tink" no desafine; no cambia el código del juego. |
| 2026-12-01 | Pilón, Trituradora y estaciones de mejora agrupados delante del cristal; bolsa de 15/30/60/150. El tutorial termina tras la primera mejora de Bola de Fuego, recomienda la Bolsa de aprendiz y retira los marcadores de mejora. | Pedido del equipo: acortar los viajes y cerrar el tutorial con una recomendación opcional. |
| 2026-12-01 | Pilón en (-10, 0, 61), al oeste del camino, girado para que su frente (la trituradora y su palanca) mire al cristal (`WorldLayout.pylon_yaw`, `pylon_point`, `CRUSHER_LOCAL`, `PYLON_FRONT_LOCAL`); la Jaula de Familiares detrás, en (-9, 0, 67). | Pedido del equipo: en (5, 58) quedaba encajado detrás de un racimo del pie del cristal y había que rodearlo para entregar. |
| 2026-12-01 | Escalado `fractional` (antes `integer`): el juego llena la ventana a cualquier resolución; la capa de magia HD sigue el mismo factor. | Pedido del equipo: a pantalla completa en resoluciones que no son múltiplo de 640x360 se veía pequeño con bordes negros. |
| 2026-12-02 | El rim de `terrain.gdshader` se apaga entre 140 y 220 m de la cámara. | Pedido del equipo: de lejos, la sierra tenía un reborde claro en cada silueta que se veía mal. |
| 2026-12-04 | Toma de cine de los combinados (`SpellCinema`, `fx/hd/spell_cinema.gdshader`): una pasada a pantalla completa bajo el HUD con foco de carga (el valle se oscurece y del orbe salen rayos de luz), rayos y onda de choque en el impacto, tinte del color del hechizo y, si sale cargado (`fx_scale` ≥ 1,32), dos fotogramas a tinta con círculo de runas (el segundo invertido). Sin tinta con "reducir destellos"; tinta como mucho cada 1,2 s; tiempo real (el hit-stop no la frena). `--no-cinema` la quita para capturas. Pasada de calidad: también al soltar, en los golpes a tics (pulso cada 0,5 s) y suave en los de una mano; secuelas en los combinados cargados (`SpellAftermath`, sólo visuales). | Pedido del equipo con un vídeo de referencia: los hechizos tienen que verse tan bien como los de otro juego de magos (rayos de luz, mundo que se oscurece al cargar, fotograma de impacto). Hecho por pantalla y no por hechizo: lo reciben todos los combinados sin tocar sus `.tres`, y sin nada activo no cuesta nada. |
| 2026-12-04 | Rendimiento del cristal: el maná de cada fragmento se multiplica según el Pilón (`BalanceConfig.mana_yield`: x1 hasta el 0,1 %, x2 del 0,4 al 15 %, x1 desde el 30 %); sólo el maná, no el Pilón. Despertar la Tierra a 10.000 y `tear_essence` a 11.000. | Pedido del equipo: la progresión media era lenta porque los cristales daban muy poco. Simulador (normal): maná/s al minuto 45 115 -> 339, hueco máximo de la 1.ª hora 159 -> 79 s, partida 131 -> 118 min. |
| 2026-12-05 | Modo Renacer: Ecos del Cristal por partida (`Legacy.echoes_for_run`, `BalanceConfig` "Renacer") que se gastan en el Altar del Renacer (`RebirthAltar`) en mejoras permanentes (`LegacyPerk`, `data/legacy/`). Vive en `GameState.legacy` (sin autoload nuevo), se guarda en `save.json` y sobrevive a `reset()`. RENACER sustituye a NUEVA PARTIDA en la pantalla final y está en la pausa. | Pedido del equipo; responde a la pregunta abierta de New Game+. |
| 2026-12-05 | Sellos del Núcleo (`CoreSeals`): cinco sellos que orbitan el Núcleo expuesto, 3 golpes cada uno, sueltan Lágrimas (o fragmentos) y se rehacen 20 s después de romperlos todos. No bloquean la Gran Convergencia. | Pedido del equipo: golpear el Núcleo era aburrido (sólo rebotaba). |
| 2026-12-05 | Círculos de carga limpios (aros de órbita finos, `thin` en `hd_magic_circle.gdshader`), círculos del cielo con sello "portal" arriba y columna de luz (`fx/hd/hd_pillar.gdshader`) hasta el blanco; fuera los carteles del centro salvo el nombre del combinado. **Cañón Orbital** (arcano + rayo, `recipe_orbital_cannon.tres`, `SpellRecipe.orbital`, `fx/hd/orbital_beam.gd`) sustituye al Eco del Trueno. Fotogramas a tinta: cañón siempre que salga a buena potencia, entregas pesadas (cielo, suelo, nova) desde `fx_scale` medio, el resto sólo cargados; también al romper una geoda y al cambiar de capa, y uno corto en los golpes resonantes de una mano a nivel 6+ (como mucho cada 2,5 s). | Pedido del equipo: los círculos hacia adelante se veían feos, los del cielo poco épicos, los carteles molestaban; cambiar el combinado más aburrido por un cañón orbital (el Eco del Trueno sólo repetía el Juicio del Trueno) e impact frames en todo lo que lo requiera. |
| 2026-12-05 | Cristal Madre a escala 2,65625 (~168 m, base ~120 m) con celda de 1,0 m (misma rejilla); casucha y estaciones 15 m más al sur, huella 62,5 m. Al recoger y en la bolsa se enseña el maná que vale cada fragmento. | Pedido del equipo: cristal más grande, y "los grandes valen lo mismo que los pequeños" (todos decían "+1"). |
| 2026-12-11 | Manos con inercia al mirar (se quedan atrás al girar y vuelven con muelle), respiración desfasada por mano, balanceo a contratiempo al andar y flotar en el aire; todo a píxel entero, sin rotar ni escalar el sprite. | Pedido del equipo: las manos se sentían pegadas a la pantalla. Sin gastar tokens de Sprite AI. |
| 2026-12-11 | Renacer con **Dones** que cambian cómo se juega (Ojo del Cristal, Racha ardiente, Estrella fugaz, Hucha encantada, Buhito leal) en vez de multiplicadores; las de sólo números se retiran (`data/legacy/retired/`) y devuelven sus Ecos al cargar. Mesa de Runas como losa compacta a la derecha (224x256) en vez de pantalla completa. | Pedido del equipo: "no solo números aburridos" y "que no ocupen toda la pantalla". |
| 2026-12-11 | Los golpes grandes tienen espacio y el valle reacciona: bus de audio "Valley" (reverb y eco, creado por `AudioDirector`) con cola subgrave, "bombeo" de la música y silencio antes de lo que cae del cielo; distorsión del valle (`ScreenDistortion`: burbuja de choque, calor, vacío) como material del `SubViewportContainer` del mundo, sin tocar la magia ni las manos; hierba y árboles que se doblan con ondas por parámetros globales (`world_shock_*`) y marcas en el suelo con `Decal` (filtro de decals a nearest). `--no-world-fx` quita lo visual para capturas. | Pedido del equipo (ideas 1, 3 y 4 de "hechizos más espectaculares"). Todo con pools y parámetros globales: sin coste en CPU por planta y cero coste sin golpes. |
| 2026-12-11 | **Cámara del valle estable**: se dibuja con `PixelSnapCamera`, que gira en pasos de un píxel exacto, y el resto del giro se compensa desplazando la imagen a resolución de pantalla. `--no-pixel-snap` la quita. | Pedido del equipo: el valle "hervía" al mirar alrededor a 640x360. El movimiento sigue suave y la rejilla de pixel art no se mueve. Andar hacia delante sigue teniendo el arrastre natural de la perspectiva. |
| 2026-12-11 | **La magia HD queda tapada por el valle**: su profundidad (640x360) pasa a la capa de magia con un `CompositorEffect` (`WorldDepthCopy`) y se escribe allí antes que la magia; los shaders HD se funden con borde suave (`world_soft_fade`). `--no-world-depth` lo quita. | La magia atravesaba rocas, casas y colinas. Coste: un dispatch de 640x360 y un quad de profundidad. |
| 2026-12-11 | **Cristal con fondo**: capas internas por paralaje (velos y motas a 2, 5 y 10 m sobre el rayo refractado), destellos de facetitas que reflejan el sol según dónde estés, y **cáusticas** en el suelo de alrededor (red de voronoi animada a 8 fps, más fuerte a la sombra del cristal, `crystal_caustics`). `--no-caustics` las quita. | Pedido del equipo: "cristal que parezca cristal". Sólo ALU en los píxeles del cristal y del anillo de suelo. |
| 2026-12-11 | **Detalle del valle**: el mundo 3D se dibuja a 1280x720 de serie (opción PIXEL 640x360 / NÍTIDO 1280x720 / ULTRA 1920x1080, siempre múltiplos enteros) con `size_2d_override` a 640x360, y se escala con "sharp bilinear" en vez de nearest. Fuera las cáusticas del suelo. La interfaz sigue a 640x360. | Pedido del equipo: de lejos se veía muy pixelado y mareaba (píxeles de tamaños desiguales con escalado fraccional que corrían al girar), quedaban dientes de sierra y las cáusticas se veían feas. MSAA se probó y se descartó (borraba el contorno). |
| 2026-12-11 | **Niebla volumétrica** (`VolumetricHaze`) al amanecer y al atardecer: el sol bajo saca rayos por los bordes del cristal y los árboles, y las luces de los hechizos la tiñen. Opción "Niebla y rayos de sol": Alta (64³ con filtro y bruma finísima todo el día), Baja (40³ sin filtro, sólo amanecer y atardecer; de serie en Steam Deck) y No. `--no-haze` la quita. | Pedido del equipo, con opción pensada para la Deck. Fuera de esas horas, en Baja, la niebla volumétrica está apagada (coste cero). |
| 2026-12-11 | **Fotogramas de impacto más fuertes** (`SpellCinema`): la tinta es una ráfaga (destello al rojo blanco, tinta sobre papel e invertido, 55 ms cada uno) con sombras macizas, contornos gruesos, líneas de velocidad hacia el golpe, círculo que crece y cambia en cada fotograma, zoom de golpe, temblor, aberración cromática, tirón de cámara y congelado de 0,06 a 0,14 s según la carga (`ImpactStyle.combo_stop_sec`). Los golpes de una mano llevan ya su nivel en `SpellHit.level` (antes siempre 1), así que el fotograma corto de los resonantes a nivel 6+ sí sale. | Pedido del equipo: "los impact frames aún les falta más potencia". El zoom y el temblor pasan por la sacudida de Opciones y nada de tinta con "reducir destellos". |
| 2026-12-11 | **Nivel 12, Apoteosis**, por encima de la Ascensión en las ocho Potencias con nivel 11: se abre a la vez (cristal al 80 %) pero cuesta 250 k de maná (150 k la Bola de Fuego y el Choque Térmico). Daño x3 sobre el 11 (`ElementDef.apotheosis_damage_mult`), 6 etapas de carga y 6 círculos, premio de carga x14, un eco más en el Arcano, luz blanca de sol y un nombre propio por elemento. En pantalla (`SpellHit.apotheosis`): la carga apaga casi todo el valle con rayos de arco iris y el golpe da seis fotogramas de tinta (uno del color del hechizo) y congela 0,22 s. | Pedido del equipo: "a los hechizos de nivel máximo añádeles un nivel más, aún más espectacular, que se llame Mastery o algún nombre épico". "Apoteosis" sigue a "Ascensión" y se entiende igual en español e inglés. Con el simulador de balance la partida no cambia: es un capricho de final de partida. |
| 2026-12-11 | **Círculos detrás de las manos** (`HandsMask`): silueta de los sprites de las manos en una SubViewport de 640x360 al parámetro global `hands_mask`; los círculos mágicos se recortan ahí. **Cielo**: gran sello sobre el portal y satélites en órbita alrededor (todo en lo alto: alrededor del blanco se hundía en el cristal). | Pedido del equipo: "los círculos atraviesan los sprites de las manos" y "haz los círculos que caen del cielo más espectaculares". |
| 2026-12-13 | **Estilo gráfico "Pintado" de serie** (parámetro global `art_style`, `Settings.art_style`): 3D pintado con sombreado en degradado, manchas de pintura y aristas gastadas, con la paleta, el cielo, la niebla y la luz de siempre; el pixel art queda como opción (Opciones → Vídeo → Estilo gráfico). Manos, interfaz y magia HD no cambian. | Pedido del equipo: un aspecto como el de SCRAPSCRAP (sólo el aire general, sin assets suyos) manteniendo sus colores e iluminación. |
| 2026-12-22 | Cristal Madre a escala 3,3203125 (~210 m, base ~150 m) con celda de 1,25 m (misma rejilla y mismo coste); casucha y estaciones 16 m más al sur, huella 78 m; relieve y bosque se apartan desde la huella. | Pedido del equipo: el cristal, más grande. |
| 2026-12-22 | **El contador y el cristal dicen lo mismo**: lo que un golpe cuenta y no arranca queda como deuda en `CrystalAftershocks` y se paga con derrumbes de verdad, junto al último golpe y de arriba abajo; `CoreReveal` espera a que terminen (8 s como mucho). Las partidas guardadas se ponen al día con el primer golpe. | Pedido del equipo: al llegar al 99 % desaparecía de golpe lo que quedaba (el cráter tiene tope y el resto sólo se restaba del contador). |
| 2026-12-22 | **Poder repartido**: niveles 6 a 10 crecen x1,28-1,43 cada uno (antes x1,05-1,09); la Ascensión multiplica x4,5 (antes ~x75) y la Apoteosis x5,5 (antes x3); el premio de carga sube desde el nivel 6 y llega a x4,5 / x10. La Ascensión se abre al 22 % destruido y la Apoteosis al 55 % (`UpgradeNode.apotheosis_destroyed_ratio`); costes nuevos en las ocho Potencias. | Pedido del equipo: sentir el poder durante la partida. Simulador, jugador normal: 1.ª Ascensión en el minuto 59 de 74 (antes, 115 de 118). Todo al máximo sigue pidiendo 4 combinados cargados. |
| 2026-12-22 | **Manos 3D animadas en Blender, de serie** (`Settings.hand_style`; las clásicas quedan como opción): malla anatómica con huesos dibujada en vivo en su propio visor, en vez de sprites. | La primera versión copiaba el sprite y salía deforme. En 3D los movimientos son continuos, las articulaciones tienen topes y la luz de la llama es real. La silueta (`HandsMask`) y los rangos siguen valiendo para las dos. |
| 2026-12-22 | Bichos y buhitos modelados en Blender con scripts reproducibles (`tools/blender/`) e importados como GLB, en vez de mallas por código en el juego. La animación sigue siendo por código (muelles, párpados, boca con forma «Open»). | Pedido del equipo: rehacer en Blender lo más feo del juego. |
| 2026-12-22 | Todo el mapa pasa a modelos de Blender por script (`tools/blender/`), cogidos por pieza con `ModelKit`; el código conserva sitios, colliders, luces y animación. El Cristal Madre y la altura del suelo siguen por código. | Pedido del equipo: "todo el mapa a Blender, muebles, casas, todo". El Cristal Madre se excava en vivo: no puede ser una malla fija. |
| 2026-12-22 | **Los hechizos con materia llevan modelos de Blender** (`SpellModel`, `tools/blender/spells.py`): Meteoro, Bola de Fuego y sus variantes, Terremoto, Erupción, Tierra, Escarcha, Ventisca, lanzas de hielo y Estalactitas, y los impactos de fuego, hielo y roca. Rayo, viento, arcano y plasma siguen siendo sólo luz. | Pedido del equipo: "los hechizos que necesiten 3D también deberías ponerlos con Blender". Lo sólido se veía plano (dibujado en un cuadrado de cara a la cámara); lo que es energía gana con luz y partículas. |
| 2026-12-24 | **Dureza por capas** (`CrystalLayerDef.hardness/min_level/full_level`, `CrystalHardness`): el daño se divide por la dureza según el nivel del hechizo; Manto desde el 5, Venas desde el 7, Corazón desde el 9. `SpellHit.level` es obligatorio en todo golpe (sin él, vale 1 y rebota en el Manto). La profundidad horneada no cuenta el suelo como superficie: si no, a ras de suelo todo era Corteza. La Ascensión y la Apoteosis bajan a x1,33-1,49 y x2, con premio de carga x2,6 / x3,2 (sustituye al "Poder repartido" en los niveles 11 y 12). | Pedido del equipo: con la segunda mejora se atravesaba el cristal. Simulador: jugador normal, de 74 a 126 min. |
| 2026-12-24 | **Reserva** (`ManaReserve`, `GameState.reserve`): cada lanzamiento gasta (`ElementDef.mana_cost`, `SpellRecipe.mana_cost` por `BalanceConfig.mana_cost_by_level`) y vuelve sola, el triple al descansar. La recarga por hechizo se conserva. No se guarda: al cargar partida empieza llena. | Pedido del equipo: el juego era lanzar sin parar. Descansar pasa a ser una decisión. Se llama Reserva porque «maná» ya es la moneda. |
| 2026-12-24 | **Artes** (`SpellArts`, `ArtDef`, `data/arts/`): hechizos aparte, con tecla, recarga y nodo propio, que se hacen con el ratón (dibujar cortes con el tiempo parado, forjar un sol, unir estrellas) y suben con la Potencia de su elemento. Su único cobro es `SpellArts._charge`; sus golpes salen de `make_hit`. | Pedido del equipo: algo más que cargar y soltar. Aparte de los niveles 13 a 15 para que se vean desde la primera hora. |
| 2026-12-24 | **Niveles 13 a 15** (`ElementDef.NUKE_LEVEL`, `NUKE_GROWTH`; `UpgradeNode.nuke_destroyed_ratios`): bombas al 55, 70 y 82 % del cristal, con `NukeBlast`. | Pedido del equipo: nivel máximo 15 y destrucción masiva. |
| 2026-12-24 | **El Grimorio es un cielo** (`SkyDome`, `StarChart`, `StarCard`; arte de `tools/sky_art.py`): sustituye al libro. Las mejoras de recoger, triturar y familiares salen del Mago a una constelación nueva, El Búho (`element = &"owl"`). Prerrequisitos y efectos no cambian. | Pedido del equipo: como Skyrim, mirar arriba y que el árbol se abra; que se entienda qué es cada mejora. |
| 2026-12-24 | **Se inscribe en cualquier sitio con Tab** (`BalanceConfig.grimoire_buy_anywhere`; apagado, vuelve a hacer falta el atril). El paso de compra del tutorial ya no guía al Santuario. Sustituye a la decisión del 2026-11-17. Los costes en maná suben para que la partida dure lo mismo (simulador: 117 min, jugador normal). | Mirar al cielo y no poder comprar rompía el gesto. |
| 2026-12-24 | **Sólo Gravedad absorbe fragmentos.** Magnetismo pasa a arrancar losas del cristal y estampárselas (`MagnetSlam`); Viento y Tornado, a abrir tajos (`WindBlades`, `cut_count`/`cut_length`). Telequinesis y Vórtice (mejoras) siguen igual. | Pedido del equipo: había varios hechizos que recogían fragmentos y sólo servía el agujero negro. |
| 2026-12-24 | Lo que pega solo al cristal (Familiar hechicero, rayo de la Resonancia del Pilón) es casi adorno: 5 % de una Chispa y de 2 a 30 de daño, y mejoras más baratas. | Pedido del equipo: el cristal lo rompe el mago con sus hechizos, no los ayudantes. |
| 2026-12-24 | Bichos y buhitos tallados en caras planas (`kit.chisel`, `kit.facet`) y con la pintura del valle (`art_paint`) en `critter_toon.gdshader`; paleta del proyecto y cristales que les brotan. | Pedido del equipo: lisos y brillantes parecían de otro juego. |
| 2026-12-24 | **Cielo nuevo**: los cúmulos se esculpen fuera del juego como volúmenes y se guarda la luz que les llega desde seis lados (`tools/sky_clouds.py` -> `world/sky/`); el sol o la luna los iluminan a cualquier hora por el precio de dos lecturas de textura. `CrystalClouds` pasa de mallas low-poly a carteles con esas mismas nubes. La noche usa la nebulosa del Grimorio (`ui/sky/nebula.webp`) con una Vía Láctea. | Pedido del equipo: "las nubes, el cielo y la noche estrellada hay que mejorarlas más". Nubes volumétricas en tiempo real se descartaron por coste en Steam Deck; un cielo sólo de ruido se veía borroso. |
| 2026-12-24 | **Sonidos nuevos con grabaciones reales** (`tools/sfx/`, `SoundTakes`): sustituyen a los sintetizados con `tools/sfx_*.py`. Sonidos propios por combinación (`SpellRecipe.charge_ring_sfx`, `charge_full_sfx`) y tomas alternativas `_b`, `_c`... | La carga sonaba igual con los 26 hechizos y cansaba. Las fuentes son todas CC0 (se puede vender sin citar) y se bajan de npm con versión y huella fijas. Sin voces de IA. La música no cambia. |
| 2026-12-24 | **Escenario de las Artes** (`ArtStage`): el cielo, la luz del valle, la cámara lenta y los remates de las Artes son de un solo nodo con sus pools (`enter`, `leave`, `finale`, `rain`, `split`). Ningún otro hechizo lo usa. | Pedido del equipo: las Artes tienen que ser las más espectaculares con diferencia; si otro hechizo usa lo mismo, dejan de serlo. |
| 2026-12-24 | **El Tragón sustituye a la trituradora y su palanca** (`CrystalGlutton`, `GluttonBody`, `ManaHose`; modelo de `tools/blender/glutton.py`): un toque de F cerca, sin mirarlo, vacía la bolsa; los cristales no cambian de tamaño, cada tamaño tiene su ruido y el maná se cobra al salir del tubo. Tierno, tipo hámster: sin dientes, voz de hámster y una boca que deforma toda la cara al abrirse (ni la cabeza abatible ni un simple hueco gustaron). Reemplaza las decisiones anteriores sobre tolva y palanca. | Pedido del equipo: entrega mucho más rápida, sin palanca y con gracia. |
| 2026-12-24 | **El menú de depuración (Alt+F1 y botón DEPURACIÓN de la pausa) está en todas las builds**, también en la final; se quitan `DebugMenu.available()`, `--debug-menu` y la etiqueta `debug_menu`. Las teclas sueltas de debug siguen sólo en desarrollo. | Pedido del equipo: que lo tenga todo el mundo. |
| 2026-12-25 | **Actualizaciones automáticas** por Cloudflare Pages (`Updates`, primer autoload; `docs/actualizaciones.md`): al abrir se bajan sólo los archivos que cambian y se montan como paquete de recursos. | Comparar archivo a archivo vale para cualquier juego instalado; los parches de Godot (`--export-patch`) piden saber de qué versión exacta se parte. |
| 2026-12-25 | **Cristal de 3.000.000**, Venas x18 y Corazón x45, niveles 11 a 15 más caros y Gran Convergencia a 8 Lágrimas. El daño que no cabe en el cráter cuenta con la dureza de la capa más dura que ceda (`CrystalHardness.overflow`). La densidad horneada se escala al cargar y el guardado lleva `total_essence`: cambiarla conserva los porcentajes. | Pedido del equipo: el cristal era muy fácil de romper. Un golpe de nivel 15 en la Corteza lo rompía entero. Simulador: normal, de 117 a 164 min. |
| 2026-12-25 | **Regenerar el cristal** (`CrystalRegrowth`, `Settings.crystal_regrow`, `BalanceConfig.crystal_regrow_sec`): truco del menú de depuración que repone volumen y esencia, y emite `Events.crystal_regrown`. Es la única excepción a "la esencia sólo baja". | Pedido del equipo: probar hechizos sin quedarse sin cristal; una vez activado se queda activado, por eso se guarda en las opciones. |
| 2026-12-25 | **El Corte Dimensional separa piezas enteras** (`CrystalCleaver`, `FallingCrystal`): el plano del tajo (ojo y trazo) saca del volumen, en otro hilo, la punta que quede suelta o una losa del tamaño de su daño; pasa por `MotherCrystal.apply_carve` y cae con su propia malla. Sin `ArtStage.finale`. | Pedido del equipo: un tajo limpio, no una explosión. Partir en dos el Cristal Madre entero acabaría la partida de un golpe: el tamaño lo pone el daño. |
| 2026-12-25 | **Las Artes se explican en pantalla** (`SpellArt.guide`, `pointer`) y se lanzan aunque no haya cristal delante (`SpellArts.landing`). | Pedido del equipo: la Constelación no se entendía y el Corte parecía no funcionar. |
| 2026-12-25 | **Las Artes de dibujar van de un solo trazo**: el Corte parte el gesto en tajos por sus giros (`DimensionalCut._turn`) y la Constelación propone una figura (`StarFigures`) en vez de dejar poner estrellas. | Pedido del equipo: poder mantener el clic; poner estrellas a clics era aburrido. |
| 2026-12-25 | **Fuera el Ojo del Cristal y la columna de luz de la Estrella fugaz**: el Don del Ojo pasa a `data/legacy/retired/` y devuelve sus Ecos al cargar; la estrella sigue cayendo, sin haz que la marque. | Pedido del equipo: "esas cosas azules sacalas" y "no sé qué es ese pilar de luz, pero sacalo". Un punto débil invisible no tendría sentido, así que se retira entero. |
| 2026-12-25 | Las manos mandan sobre los efectos: los rayos de `SpellCinema` les pasan por detrás y la luz de los hechizos sobre ellas tiene tope. El Vórtice no dibuja nada alrededor del mago. | Pedido del equipo: "tus manos se deben ver claramente", "esa aura alrededor tuyo es demasiado". |
| 2026-12-25 | Lecciones sueltas (`Lessons`, guardadas en `Progression.learned`) en el panel del tutorial: capa dura, elementos, mezclar y cada Arte, una vez y cuando pasa. `Tutorial.wanted_upgrade()` decide por qué estrella se abre el cielo. | Pedido del equipo: tutorial al día; lo tardío no cabe al principio y tantas palabras molestan. |
| 2026-12-25 | **HUD aligerado y recarga a la vista.** Todo lo que se lanza está en una sola barra abajo en el centro (`SpellBar`) y cada mano tiene su arco en la mira; pulsar antes de tiempo (`Events.cast_denied`) lo pone en rojo. El panel del mago pierde placa y rótulos, la barra del Pilón sólo sale al entregar o a menos de 13 m, y el valor de la bolsa sólo al recoger o llena. Los nombres flotantes de las estaciones (`StationLabels`) pasan a iconos que sólo salen a más de 32 m (`StationIcons`). | Pedido del equipo: "mucho HUD ahí, y no queda claro cuándo tu hechizo está en cooldown"; "molesto tantas palabras flotando, pondría iconos que sólo salgan cuando te alejas mucho". |
| 2026-12-25 | **Alt suelta el ratón jugando** (`FreeMouse`, acción `free_mouse`) y **cursor propio** (`GameCursor`, cursor del sistema con imagen). Todo Control del HUD con `MOUSE_FILTER_STOP` recibe clics con el ratón suelto. Lo que pregunta si se está jugando usa `FreeMouse.playing()`; si hay pantalla abierta, `Hud.mouse_screen_open()` (una pantalla nueva se añade ahí). | Pedido del equipo. El cursor del sistema no tiene retraso aunque bajen los FPS, al contrario que un sprite dibujado por el juego. |
| 2026-12-25 | **Absorber fragmentos tiene una sola voz** (`PickupVoice`): grave, por debajo de los hechizos, y en las rachas suena menos a menudo y más bajo. Nada de notas que suben ni campanitas por pieza. | Pedido del equipo: molestaba y quitaba épica. Lo que suena cientos de veces no puede ser agudo ni ir una vez por fragmento. |
| 2026-12-25 | **Ningún hechizo es "un rayo de otro color".** Lanza de Hielo, Lanza Cargada y Eco de Hielo (`IceSpears`), Haz de Plasma (`PlasmaBeam`) y Tormenta de Arena (`SandTwister`, `Delivery.TWISTER`) tienen cada uno su lanzamiento e impacto. Un hechizo que crece lo declara en su receta (`grow_count` piezas y `grow_size` metros, del nivel 1 al 15). El daño se reparte entre las piezas (`SpellRecipe.split_damage`, `SpellHit.part`): más piezas no es más daño. Los cuatro de toque pasan a `charge_payoff` 0,35 y la Tormenta de Arena baja de x7 a x6,3. | Pedido del equipo: "son como lo mismo con otro color" y "no crece mucho con los niveles". |
| 2026-12-25 | **Más gasto de Reserva y maná por capa**: sueltos y combinados cuestan más y un combinado nunca pasa de la barra entera; los fragmentos de Manto, Venas y Corazón dan x1,3, x1,8 y x2,5 de maná (`CrystalLayerDef.mana_mult`, `ShardPool.in_layer`), con el mismo valor para el Pilón. Los niveles 11 a 15 se abren antes. | Pedido del equipo. El Pilón no se toca para que siga yendo a la par del cristal roto. |
| 2026-12-25 | **Paso veloz** (carrera y levitación hasta x2, andar la mitad) y **Vuelo libre** (Espacio vuela hacia donde se mira; al soltar se planea y recarga) en la constelación del Mago. Límites del valle en `WorldLayout` (`VALLEY_LIMIT`, `SKY_LIMIT`). | Pedido del equipo: el movimiento al final era muy malo. La velocidad no mejoraba nunca y con todo comprado no se llegaba a la punta del cristal. |
| 2026-12-25 | **El Envío directo es la última mejora de recoger**: Telequinesis, Vórtice (Pilón al 40 %), Envío directo (Pilón al 75 %, 500.000). Sin él, el Vórtice sólo atrapa lo que cabe en la bolsa (`ManaVortex._has_room`). Guardado versión 2: `GameState.return_early_direct_send` lo devuelve a quien lo compró pronto. | Pedido del equipo: estaba demasiado roto; por 1.200 de maná quitaba los viajes al Tragón toda la partida. |
| 2026-12-25 | **Mejorar un hechizo no le cambia el color.** El fuego es rojo del nivel 1 al 15 (la Llama mágica rosa y el Fuego estelar azul desaparecen) y `ElementDef.ensure_levels` ya no tira hacia el violeta, el dorado ni el blanco. La mejora se nota en la mano con `HandAura`: satélites, aros, dibujo del elemento y ondas. | Pedido del equipo: "que se quede rojo al mejorarlo pero más espectacular, lo mismo para los demás hechizos". Sustituye a "de naranja a rosa mágico" (2026-11-17). |
| 2026-12-25 | **Las Artes flojas se suben, el Corte no se baja**: `StarCannon` construye en el cielo la figura de la Constelación y la graba con un haz; la Forja Solar acaba en llamaradas (`Phase.BLAZE`). El daño por nivel se iguala con `ArtDef.trim_by_level`, medido con `arts_measure`. | Pedido del equipo. Un solo multiplicador no servía: en los niveles altos el daño concentrado en un hoyo se pierde y hay que repartirlo por el cristal. |

## 10. Preguntas abiertas

- Confirmar 3D a baja resolución frente a 2D puro tras jugar el prototipo M1a.
- Arte 3D (valle, cristal): seguir procedural y pulir; el arte 2D sale de Sprite AI.
- ¿Puntas que se caen enteras al cortarles la base (islas sueltas del volumen)? Sería muy vistoso; pide detectar
  conectividad en una rejilla gruesa en otro hilo.
- Golpes enormes del final (miles de daño): excavar cuesta 20-35 ms en el hilo principal (tras optimizar `carve`, 2026-11-21) y
  cada réplica ~10 ms; si molesta, pasarlo a un hilo.
- Resolución interna final (640x360 propuesta) tras probarla en 1440p y Steam Deck.
- ~~¿Modo infinito o New Game+ tras el final?~~ Resuelto con el modo Renacer (2026-12-05).
- Precio y fecha objetivo en Steam.
