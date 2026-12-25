class_name BalanceConfig
extends Resource
## Números globales de balance. Nunca hardcodear estos valores en scripts.

@export var total_essence: int = 1_000_000
@export var spark_damage: int = 1
@export var spark_cooldown_sec: float = 1.5
@export var hand_capacity: int = 1
@export var first_upgrade_cost: int = 5
@export var autosave_interval_sec: float = 30.0
## Con Tab se inscribe en cualquier sitio. Apagado, el cielo sólo se consulta y hay que ir al
## atril del Santuario para comprar.
@export var grimoire_buy_anywhere: bool = true

@export_group("Sensación del golpe")
## Si se pulsa durante el enfriamiento, el lanzamiento se guarda este tiempo
## y sale en cuanto se pueda.
@export var cast_buffer_sec: float = 0.3
## Margen para pulsar las dos manos "a la vez" y combinar. Un clic con las dos manos listas
## espera como mucho esto por el otro (si se suelta antes, sale en el acto).
@export var combine_window_sec: float = 0.09
## Tiempo máximo entre golpes para mantener la racha.
@export var streak_window_sec: float = 2.6
## Rachas que disparan campanilla y celebración.
@export var streak_milestones: PackedInt32Array = PackedInt32Array([5, 10, 25, 50, 100])
## Probabilidad de golpe resonante (crítico) sin mejoras.
@export_range(0.0, 1.0) var resonant_chance: float = 0.07
@export var resonant_damage_mult: int = 3

@export_group("Carga por etapas")
## Etapas (círculos mágicos) de la carga de un combinado según su nivel (una entrada por nivel,
## del 1 al 10; 0 = carga continua). Cada etapa completada encaja un círculo con sonido y golpe;
## el poder al soltar es el de la última etapa (ver `ChargeStages`). Empieza en el nivel 2, la
## primera Potencia de la Bola de Fuego (minuto 5 a 16 según el simulador), para que se
## descubra pronto y como premio visible de esa compra: un círculo que encaja con la carga
## completa y avisa de cuándo soltar; luego uno más cada dos niveles, hasta 5 a nivel 10 y 11, y
## 6 desde la Apoteosis (nivel 12).
@export var charge_stages_by_level: PackedInt32Array = PackedInt32Array(
	[0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 6, 6]
)
## Premio de la carga completa según el nivel del combinado (una entrada por nivel, del 1 al 15):
## soltar con todas las etapas multiplica el daño por esto (en los combinados que se cargan,
## `SpellRecipe.charge_payoff` = 1); cada etapa completada se lleva su parte (geométrica: con 5
## etapas y x10, cada círculo que encaja multiplica x1,58). Los de toque (`charge_payoff` 0) no lo
## tienen: salen casi enteros sin cargar. Sube desde el nivel 6, un poco en cada uno, y da el
## salto en las bombas (13 a 15).
## Ver `ChargeStages.bonus`.
@export var full_charge_bonus_by_level: PackedFloat32Array = PackedFloat32Array(
	[1.0, 1.0, 1.0, 1.0, 1.0, 1.15, 1.35, 1.6, 1.9, 2.2, 2.6, 3.2, 4.5, 6.5, 10.0]
)
## Duración mínima de cada etapa (s): si las etapas no caben en la carga del hechizo, la carga
## se alarga y ese tiempo se descuenta de la recarga (el ciclo y el daño por segundo no cambian).
@export var charge_stage_min_sec: float = 0.28
## Recarga mínima tras un combinado cuando se le descuenta el tiempo de más de la carga (s).
@export var charge_stage_cooldown_floor_sec: float = 0.25

@export_group("Reserva de maná")
## Con lo que se lanza (`ManaReserve`): tope y lo que se rellena por segundo sin mejoras.
@export var reserve_max: float = 100.0
@export var reserve_flow: float = 4.0
## Tras estos segundos sin lanzar se rellena `reserve_rest_mult` veces más deprisa.
@export var reserve_rest_delay_sec: float = 1.0
@export var reserve_rest_mult: float = 3.0
## Parte del coste que devuelve un golpe resonante.
@export_range(0.0, 1.0) var reserve_resonant_refund: float = 0.5
## Coste de cada hechizo (`mana_cost` de ElementDef y SpellRecipe) según su nivel, del 1 al 15.
@export var mana_cost_by_level: PackedFloat32Array = PackedFloat32Array(
	[1.0, 1.0, 1.0, 1.0, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.8, 2.0, 2.3, 2.6, 3.0]
)

@export_group("Rendimiento del cristal")
## Maná de cada fragmento entregado según el Pilón (progreso real, 0-1): tramos lineales entre los
## puntos `mana_yield_at` con los multiplicadores `mana_yield_mult` (misma longitud). Sólo el maná,
## como la Pureza: el Pilón sigue sumando el valor real del fragmento. Los primeros minutos van
## a x1 (ya afinados con el tutorial); a la mitad de la partida, cuando la dureza del
## Manto y de las Venas deja poca esencia por golpe, hasta x2,8; desde el 30 % baja hacia x1,4 al
## 60 %, cuando los combinados grandes ya dan maná de sobra (ver `tools/balance_sim.py`).
@export
var mana_yield_at: PackedFloat32Array = PackedFloat32Array([0.0, 0.001, 0.004, 0.1, 0.3, 0.6])
@export var mana_yield_mult: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 2.0, 2.8, 2.6, 1.4])

@export_group("Resonancia del Pilón")
## Daño del rayo del Pilón con el Pilón casi vacío y lleno (crece con su nivel visible). Muy bajo a
## propósito: el cristal lo rompe el mago, no lo que pega solo.
@export var pylon_bolt_damage_min: int = 2
@export var pylon_bolt_damage_max: int = 30
## Tiempo que el Pilón carga el rayo (brilla y zumba) antes de dispararlo.
@export var pylon_bolt_charge_sec: float = 0.9

@export_group("Lágrimas del Núcleo")
## Esencia que arrancan de media los combinados del Corazón por cada Lágrima: un golpe de daño D
## tiene D / tear_essence de probabilidad de soltar una (GDD 6.1). Ver tools/balance_sim.py.
@export var tear_essence: float = 12000.0
## Tope de esa probabilidad por golpe (un golpe enorme no da una Lágrima segura).
@export_range(0.0, 1.0) var tear_chance_max: float = 0.35
## Segundos de buen juego en el Corazón sin Lágrima tras los que la siguiente sale seguro.
@export var tear_pity_sec: float = 100.0
## Entre dos golpes al Corazón cuenta como buen juego como mucho esto (pasear no carga la
## piedad).
@export var tear_active_gap_sec: float = 6.0
## Con el Núcleo expuesto y sin Lágrimas para la Gran Convergencia, el Núcleo llora una cada
## tantos segundos de golpes combinados (nunca se queda la partida sin final).
@export var core_tear_pity_sec: float = 15.0
## Fracción del cristal destruida con la que el Núcleo queda expuesto (último 1 %, GDD 9).
@export_range(0.0, 1.0) var core_exposed_ratio: float = 0.99

@export_group("El final")
## Segundos que hay que mantener los dos botones para cargar la Gran Convergencia (GDD 9: "la
## carga dura varios segundos"). Va en cinco etapas, una por elemento.
@export var convergence_charge_sec: float = 5.5
## Con el cristal destruido a esta fracción se empieza a mirar cuánto queda de verdad a tiro
## (el volumen y la cuenta de esencia no cuadran del todo, y bajo el suelo hay celdas que no se
## pueden golpear): si lo que queda fuera del Núcleo y por encima del suelo es menos de
## `core_reveal_leftover` (fracción de la esencia total), el Núcleo queda expuesto igual.
@export_range(0.0, 1.0) var core_reveal_scan_from: float = 0.95
@export_range(0.0, 1.0) var core_reveal_leftover: float = 0.006
## Cada cuántos segundos se mira (en otro hilo).
@export var core_reveal_scan_sec: float = 15.0
## Segundos de fiesta en el valle tras romper el Núcleo antes de la pantalla final.
@export var ending_screen_delay_sec: float = 13.0

@export_group("Depuración")
## Segundos desde que el cristal empieza a romperse hasta que se regenera (CrystalRegrowth, menú
## de depuración).
@export var crystal_regrow_sec: float = 5.0

@export_group("Nodos hito")
## Lanzamiento continuo (`autocast`): lo que hay que mantener un botón para que esa mano entre en
## ráfaga (antes, el clic de siempre). Corto para que se note, largo para no robar combinaciones.
@export var autocast_hold_sec: float = 0.28
## Vórtice (`vortex`): cada cuánto atrapa un fragmento, cuántos giran a la vez como mucho, lo que
## tienen que llevar en el mundo (ya caídos) y lo que tarda la espiral (de cerca y de lejos).
@export var vortex_interval_sec: float = 0.25
@export var vortex_max_in_flight: int = 10
@export var vortex_settle_sec: float = 0.5
@export var vortex_spiral_min_sec: float = 1.2
@export var vortex_spiral_max_sec: float = 2.8
## Rompefacetas (`facet_break`): la losa arranca `facet_mult` veces el daño del golpe resonante
## (en el Corazón, por `facet_heart_scale`, y sólo con combinados). Tope de su radio (m), su
## grosor respecto al radio y el hit-stop del golpe (más que el de un resonante normal, 0,09 s).
@export var facet_heart_scale: float = 0.4
@export var facet_max_radius: float = 16.25
@export_range(0.05, 1.0) var facet_depth_ratio: float = 0.3
@export var facet_hit_stop_sec: float = 0.16

@export_group("Renacer")
## Ecos del Cristal al renacer (`Legacy.echoes_for_run`): hasta `legacy_echoes_progress` por lo
## destruido (proporcional), `legacy_echoes_complete` por terminar la partida y, terminada, uno por
## cada `legacy_speed_step_min` minutos por debajo de `legacy_speed_par_min` (como mucho
## `legacy_speed_max`).
@export var legacy_echoes_progress: int = 10
@export var legacy_echoes_complete: int = 12
@export var legacy_speed_par_min: float = 150.0
@export var legacy_speed_step_min: float = 12.0
@export var legacy_speed_max: int = 6
## Ojo del Cristal (Don): radio del punto débil (m), segundos hasta que se abre en otro sitio tras
## acertarle, segundos que aguanta sin que le den antes de cambiar de sitio y alto en el que se
## busca (m sobre el suelo, desde / hasta).
@export var legacy_eye_radius: float = 2.2
@export var legacy_eye_respawn_sec: float = 2.5
@export var legacy_eye_wander_sec: float = 25.0
@export var legacy_eye_min_height: float = 2.0
@export var legacy_eye_max_height: float = 14.0
## Racha ardiente (Don): golpes seguidos para llegar al daño extra máximo.
@export var legacy_fury_full_streak: int = 30
## Estrella fugaz (Don): lo que valen sus fragmentos son los últimos `legacy_star_worth_sec` s de
## daño del mago (como poco `legacy_star_min_worth`); cae a esta distancia (m) de la cara del
## cristal y su columna de luz dura `legacy_star_beacon_sec` s.
@export var legacy_star_worth_sec: float = 30.0
@export var legacy_star_min_worth: float = 60.0
@export var legacy_star_ring_m: float = 9.0
@export var legacy_star_beacon_sec: float = 35.0
## Hucha encantada (Don): cada `legacy_interest_sec` s el maná guardado crece su fracción, como
## mucho `legacy_interest_cap` de una vez.
@export var legacy_interest_sec: float = 60.0
@export var legacy_interest_cap: int = 4000

@export_group("Sellos del Núcleo")
## Sellos que orbitan el Núcleo expuesto (`CoreSeals`): golpes que aguanta cada uno, segundos
## hasta que vuelven a formarse cuando se rompen todos y fragmentos grandes que suelta uno roto
## cuando ya no hacen falta Lágrimas.
@export var core_seal_hits: int = 3
@export var core_seal_respawn_sec: float = 20.0
@export var core_seal_shards: int = 6

@export_group("Mesa de Runas")
## Pilón (progreso real) al que se abre la Mesa de Runas con su primera ranura (GDD 4.3).
@export_range(0.0, 1.0) var rune_table_pylon: float = 0.1


## Lo que gasta de la Reserva un hechizo de coste `base` a nivel `level`.
func mana_cost(base: float, level: int) -> float:
	if mana_cost_by_level.is_empty():
		return base
	return base * mana_cost_by_level[clampi(level, 1, mana_cost_by_level.size()) - 1]


## Multiplicador de maná de los fragmentos con el Pilón en `pylon_ratio` (ver `mana_yield_at`).
func mana_yield(pylon_ratio: float) -> float:
	var n: int = mini(mana_yield_at.size(), mana_yield_mult.size())
	if n == 0:
		return 1.0
	if pylon_ratio <= mana_yield_at[0]:
		return mana_yield_mult[0]
	for i: int in range(1, n):
		if pylon_ratio <= mana_yield_at[i]:
			var t: float = inverse_lerp(mana_yield_at[i - 1], mana_yield_at[i], pylon_ratio)
			return lerpf(mana_yield_mult[i - 1], mana_yield_mult[i], t)
	return mana_yield_mult[n - 1]
