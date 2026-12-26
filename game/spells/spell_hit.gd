class_name SpellHit
extends RefCounted
## Datos de un impacto contra el Cristal Madre.

## Contra un escudo elemental de la horda (`FoeWard`): no había, rebotó o lo agrietó.
enum Ward { NONE, BOUNCED, CRACKED }

var position: Vector3
var normal: Vector3
var damage: int
var resonant: bool
var tier: SpellTier
var streak: int = 0
## Si el golpe viene de una combinación (Bola de Fuego...), su receta: área y sonido propios.
var recipe: SpellRecipe
## Elemento del golpe (id de ElementDef): decide cómo reacciona el cristal (el fuego quema).
var element: StringName = &""
## Golpe de precalentamiento (pantalla de carga): se dibuja pero no hace nada.
var warmup: bool = false
## Su elemento (para el efecto en el cristal); null en las combinaciones.
var element_def: ElementDef
## True si cayó en una zona debilitada (congelada o quebradiza) y hizo daño extra.
var weakened: bool = false
## Multiplicador que se aplicó por la zona debilitada.
var weak_mult: float = 1.0
## Capa del cristal en la que cayó (0 = Corteza); la pone MotherCrystal.
var layer: int = 0
## Tamaño del hechizo (mejora de Tamaño): crece al salir de la mano y agranda el impacto, el
## cráter, la quemadura, la zona helada y los fragmentos. 1 = el de siempre.
var size: float = 1.0
## Qué hizo contra el escudo de la horda que lo paró (lo pone `HordeTarget`; no hizo daño).
var ward: Ward = Ward.NONE
## Dirección de vuelo al llegar (las lanzas perforan por ella).
var direction: Vector3 = Vector3.FORWARD
## Golpe menor de un hechizo múltiple (lluvia, haz): sin pausa de impacto ni destello global.
var minor: bool = false
## Eco fantasma del Arcano (repite otro golpe).
var echo: bool = false
## Lo lanza un familiar: no cuenta para la racha ni sacude la cámara del mago.
var familiar: bool = false
## Vena Resonante en la que cayó (sector del cristal, ver CrystalVeins) o -1 si no cayó en una.
var vein: int = -1
## True si dio en la vena con su elemento débil (daño extra y Fragmentos Resonantes).
var vein_weak: bool = false
## False si no lo lanzó el jugador (rayo del Pilón, familiares): no cuenta para la racha ni mueve
## la mirilla, la cámara o la levitación, y no da avisos.
var by_player: bool = true
## Nivel del hechizo: en las combinaciones, el de su Potencia (o la media de las manos). Decide el
## aspecto y qué capas del cristal cede (`CrystalLayerDef.bite`): ponerlo también en los golpes
## que salen de otro.
var level: int = 1
## Parte del daño que mordió la capa en la que cayó (la pone MotherCrystal; `damage` ya la lleva).
var bite: float = 1.0
## Golpe de un hechizo en la Apoteosis (nivel 12; en las combinaciones, su nivel de carga): la
## toma de cine le da la ráfaga larga de tinta y los rayos prismáticos.
var apotheosis: bool = false
## Escala sólo visual del impacto (estallido, grietas, sacudida): los combinados cargados a tope
## estallan más grandes (ver `SpellCaster._launch_combine`). 1 = el de siempre.
var fx_scale: float = 1.0
## Multiplicador de la velocidad de vuelo (los combinados cargados salen disparados de las manos,
## ver `SpellDelivery.deliver`). 1 = la de su `SpellTier`.
var speed_mult: float = 1.0
## Runas (RuneCaster, al lanzar): rebotes que le quedan al golpe y el daño de cada rebote
## (fracción del golpe del que sale); fracción de su daño que sigue por dentro del cristal
## (Perforación; 0 = no perfora) y fondo de ese túnel (m).
var rune_bounces: int = 0
var rune_bounce_frac: float = 0.0
var rune_pierce: float = 0.0
var rune_depth: float = 0.0
## Chispa de más o rebote de una runa: no vuelve a disparar las runas al lanzarse.
var rune_spawn: bool = false


## Una parte de este golpe con `part_damage`: mismo hechizo, golpe menor. La Perforación de las
## runas va en cada parte (es una fracción de su daño); el Rebote, quien lo copie a mano.
func part(part_damage: int) -> SpellHit:
	var sub := SpellHit.new()
	sub.tier = tier
	sub.recipe = recipe
	sub.element = element
	sub.damage = part_damage
	sub.minor = true
	sub.echo = echo
	sub.size = size
	sub.level = level
	sub.fx_scale = fx_scale
	sub.apotheosis = apotheosis
	sub.by_player = by_player
	sub.familiar = familiar
	sub.rune_pierce = rune_pierce
	sub.rune_depth = rune_depth
	sub.position = position
	sub.normal = normal
	sub.direction = direction
	return sub
