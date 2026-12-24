class_name ElementDef
extends Resource
## Un elemento base (Chispa, Escarcha, Rayo, Tierra, Arcano).

## Nivel máximo de todos los hechizos (el 11 es la Ascensión, el 12 la Apoteosis y del 13 al 15
## son las bombas: ver `apex_damage_mult`, `apotheosis_damage_mult` y `NUKE_GROWTH`).
const MAX_LEVEL: int = 15
## Nivel de la Ascensión: el que convierte al mago en un cataclismo.
const APEX_LEVEL: int = 11
## Nivel de la Apoteosis: por encima de la Ascensión. Se abre más tarde que ella y cuesta más;
## pega más y, sobre todo, se ve distinto (luz prismática, ráfaga de tinta).
const APOTHEOSIS_LEVEL: int = 12
## Desde este nivel los combinados son bombas de destrucción masiva (`NukeBlast`): Cataclismo
## (13), Extinción (14) y Fin del Mundo (15).
const NUKE_LEVEL: int = 13
## Lo que multiplican el daño del nivel anterior el 13, el 14 y el 15.
const NUKE_GROWTH: Array[float] = [2.36, 2.5, 2.62]
## Desde este nivel empiezan los efectos de nivel alto (círculos mágicos...).
const ASCENDED_LEVEL: int = 6

@export var id: StringName
@export var display_name: String
@export var color: Color = Color.WHITE
@export var base_damage: float = 1.0
@export var cooldown_sec: float = 1.5
## Lo que gasta de la Reserva cada disparo suelto (por `BalanceConfig.mana_cost_by_level`).
@export var mana_cost: float = 3.0
@export var unlock_pylon_ratio: float = 0.0
## Niveles de poder del elemento (el índice 0 es el inicial).
@export var tiers: Array[SpellTier] = []
## Cuánto crece el daño en cada nivel que `ensure_levels` añade (x1,38: de nivel 5 a 10, x5).
@export var damage_growth: float = 1.38
## Y el enfriamiento (x0,92 por nivel).
@export var cooldown_growth: float = 0.92
## Los niveles 9 y 10 pegan además x`late_growth` cada uno (antes casi no se notaban).
@export var late_growth: float = 1.0
## Nivel 11 (Ascensión): x`apex_damage_mult` del daño del 10. Con todo al máximo, tres o cuatro
## combinados cargados a tope deshacen el cristal (ver tools/balance_sim.py).
@export var apex_damage_mult: float = 1.0
## Nivel 12 (Apoteosis): x`apotheosis_damage_mult` del daño del 11.
@export var apotheosis_damage_mult: float = 3.0
## Lo que flota sobre la palma de la mano que lleva este elemento.
@export var hand_visual: SpellVisualDef
## Estadística de mejora que da su nivel (índice en `tiers`), p. ej. &"spark_tier".
@export var power_stat: StringName
## Estadística de mejora del tamaño del hechizo (multiplicador, 1 = el de siempre).
@export var size_stat: StringName
## Mejora que hay que tener para poder ponerlo en una mano (vacío = disponible desde el inicio).
@export var unlock_upgrade: StringName
## Sonido al lanzar (si está vacío, el crepitar de la Chispa) y su tono.
@export var cast_sfx: Array[AudioStream] = []
@export var cast_pitch: float = 1.0
## Sonido extra al impactar (además del "tink" del cristal); vacío = ninguno.
@export var impact_sfx: Array[AudioStream] = []

@export_group("Efecto en el cristal")
## La zona golpeada queda debilitada: los golpes de otros elementos hacen x`weaken_mult` durante
## `weaken_sec` (la Escarcha congela). 1 = nada.
@export var weaken_mult: float = 1.0
@export var weaken_sec: float = 0.0
## Rayos que saltan desde el impacto a otros puntos del cristal (Rayo).
@export var chain_count: int = 0
## Fragmentos un tamaño más grandes (Tierra).
@export var shard_bonus: int = 0
## Ráfaga (Viento): cada golpe barre hacia ti hasta `gust_count` fragmentos del suelo que haya a
## `gust_radius` m del impacto (+1 cada dos niveles). 0 = nada.
@export var gust_radius: float = 0.0
@export var gust_count: int = 0
## Color de sus círculos de toque (nivel 6+).
@export var circle_color: Color = Color(1.0, 0.6, 0.2)

@export_group("Eco (Arcano)")
## Cada disparo deja `SpellTier.echoes` copias fantasma que vuelven a golpear el mismo punto,
## una cada `echo_delay` s y con `echo_damage` del daño (GDD 5.1: "amplifica y duplica").
@export var echo_delay: float = 0.25
@export_range(0.0, 1.0) var echo_damage: float = 0.5
## Sonido de cada eco (sube un tono por eco).
@export var echo_sfx: Array[AudioStream] = []
## Probabilidad extra de golpe resonante de sus golpes (0.06 = +6 %).
@export var resonant_bonus: float = 0.0


## Completa `tiers` hasta el nivel 15 a partir del último escrito a mano: cada nivel nuevo pega
## más (`damage_growth`; los niveles 9 y 10, además x`late_growth`), es algo más rápido, más grande
## y de más área, y el color tira hacia el violeta arcano. El 11 (Ascensión) multiplica el daño por
## `apex_damage_mult` y brilla dorado; el 12 (Apoteosis), por `apotheosis_damage_mult` y brilla
## blanco, casi sol; del 13 al 15 (las bombas), por `NUKE_GROWTH`. Los números salen del
## simulador (tools/balance_sim.py).
func ensure_levels() -> void:
	while tiers.size() < MAX_LEVEL and not tiers.is_empty():
		var prev: SpellTier = tiers[tiers.size() - 1]
		var t: SpellTier = prev.duplicate()
		var k: float = clampf(float(tiers.size() - 4) / float(APEX_LEVEL - 5), 0.0, 1.0)
		var level: int = tiers.size() + 1
		var growth: float = damage_growth
		if level >= 9 and level < APEX_LEVEL:
			growth *= late_growth
		elif level == APEX_LEVEL:
			growth *= apex_damage_mult
		elif level == APOTHEOSIS_LEVEL:
			growth = apotheosis_damage_mult
		elif level >= NUKE_LEVEL:
			growth = NUKE_GROWTH[level - NUKE_LEVEL]
		t.damage = maxi(prev.damage + 1, roundi(float(prev.damage) * growth))
		t.cooldown_sec = maxf(0.1, prev.cooldown_sec * cooldown_growth)
		t.speed = prev.speed + 4.0
		t.orb_scale = prev.orb_scale + 0.5
		t.crack_radius = prev.crack_radius * 1.04
		t.shards_max = prev.shards_max + 1
		t.shards_min = prev.shards_min + (1 if tiers.size() % 2 == 0 else 0)
		t.impact_particles = prev.impact_particles + 2
		t.light_energy = prev.light_energy
		t.shake = minf(prev.shake + 0.02, 0.3)
		t.trail_width = prev.trail_width * 1.06
		t.color_glow = prev.color_glow.lerp(Color(0.78, 0.45, 1.0), 0.12 + k * 0.1)
		# Lo que deja ecos suma uno más a nivel 6, a nivel 9, en la Ascensión y en la Apoteosis.
		if prev.echoes > 0 and (level in [6, 9, APEX_LEVEL, APOTHEOSIS_LEVEL]):
			t.echoes = prev.echoes + 1
		if level == APEX_LEVEL:
			# Ascensión: más grande, con más luz y con el resplandor dorado.
			t.orb_scale = prev.orb_scale * 1.3
			t.crack_radius = prev.crack_radius * 1.5
			t.shake = minf(prev.shake + 0.08, 0.4)
			t.light_energy = prev.light_energy * 1.4
			t.trail_width = prev.trail_width * 1.3
			t.color_glow = prev.color_glow.lerp(Color(1.0, 0.85, 0.45), 0.45)
		elif level == APOTHEOSIS_LEVEL:
			# Apoteosis: aún más grande y con luz blanca de sol (los rayos, de arco iris).
			t.cooldown_sec = prev.cooldown_sec
			t.orb_scale = prev.orb_scale * 1.25
			t.crack_radius = prev.crack_radius * 1.35
			t.shake = minf(prev.shake + 0.08, 0.48)
			t.light_energy = prev.light_energy * 1.5
			t.trail_width = prev.trail_width * 1.3
			t.impact_particles = prev.impact_particles + 8
			t.color_glow = prev.color_glow.lerp(Color(1.0, 0.97, 0.9), 0.55)
			t.color_core = prev.color_core.lerp(Color(1.0, 1.0, 1.0), 0.5)
		elif level >= NUKE_LEVEL:
			# Las bombas: el proyectil crece poco (lo enorme es el estallido, ver NukeBlast).
			t.cooldown_sec = prev.cooldown_sec
			t.orb_scale = prev.orb_scale * 1.1
			t.crack_radius = prev.crack_radius * 1.25
			t.shake = minf(prev.shake + 0.06, 0.65)
			t.light_energy = prev.light_energy * 1.15
			t.trail_width = prev.trail_width * 1.12
			t.shards_max = prev.shards_max
			t.shards_min = prev.shards_min
			t.color_glow = prev.color_glow
		tiers.append(t)
