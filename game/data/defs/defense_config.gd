class_name DefenseConfig
extends Resource
## Todos los números del modo de defensa (`data/defense/defense_config.tres`). Las tablas por día
## empiezan en el día 1; pasada la última entrada siguen creciendo solas (`*_growth`).

@export var foes: Array[FoeDef] = []
@export var turrets: Array[TurretDef] = []
@export var dreams: Array[DreamDef] = []

@export_group("La horda")
## Días hasta la victoria; después se puede seguir sin fin.
@export var last_day: int = 15
## Vida de un gelatín cada día.
@export var foe_hp_by_day: PackedFloat32Array = PackedFloat32Array()
@export var foe_hp_growth: float = 1.3
## Vienen en tropel: por cada uno de las tablas salen `crowd`, y entre ellos se reparten la vida,
## los golpes y el maná. Los jefes, no.
@export var crowd: float = 2.4
## Cuánto pesa la horda de cada día (en trasgos, antes de multiplicarlos).
@export var weight_by_day: PackedFloat32Array = PackedFloat32Array()
@export var weight_growth: float = 1.06
## Lo que crece cada día el daño que hacen al castillo.
@export var foe_damage_growth: float = 1.05
@export var waves_by_day: PackedInt32Array = PackedInt32Array()
## Qué parte de la horda va suelta (culebrea y busca al mago): el primer día y el último.
@export_range(0.0, 1.0) var stray_first: float = 0.2
@export_range(0.0, 1.0) var stray_last: float = 0.5
## Cada cuántos días viene un gigante.
@export var boss_every: int = 5
## Lo que tarda en salir una oleada entera y el respiro como mucho entre dos.
@export var wave_spread_sec: float = 16.0
@export var wave_gap_sec: float = 26.0
## Con menos de esta parte de la oleada viva, llega ya la siguiente.
@export_range(0.0, 1.0) var next_wave_at: float = 0.25
@export var first_wave_sec: float = 6.0
## Lo que se acorta el respiro cuando la oleada ya está casi deshecha.
@export var early_gap_sec: float = 5.0
@export var max_alive: int = 110

@export_group("La campana")
## Lo que tardan en salir las oleadas llamadas desde la última campanada, y lo que hay que esperar
## entre dos.
@export var call_delay_sec: float = 3.0
@export var toll_sec: float = 0.8
## Maná de más de cada oleada llamada por cada una que salga con ella, y piedra al ganar el día.
@export var call_bounty: float = 0.2
@export var call_stone: int = 1
@export_group("El botín")
## Maná que suelta la horda entera de cada día.
@export var mana_by_day: PackedInt32Array = PackedInt32Array()
@export var mana_growth: float = 1.3
@export var start_mana: int = 40
@export var start_stone: int = 5
@export var stone_per_day: int = 6
## Piedra de más por acabar con el escudo en pie y por no recibir ni un golpe en el cristal.
@export var stone_shield: int = 2
## Los pedazos del cristal roto: algo de piedra para volver a intentarlo mejor.
@export var stone_fall: int = 5
@export var stone_untouched: int = 2
## Al perder se repite el día con esta parte del maná recogido.
@export_range(0.0, 1.0) var retry_mana: float = 0.6

@export_group("Las obras")
@export var shield_hp: PackedFloat32Array = PackedFloat32Array()
@export var shield_costs: PackedInt32Array = PackedInt32Array()
## El cristal de la azotea.
@export var keep_hp: PackedFloat32Array = PackedFloat32Array()
@export var keep_costs: PackedInt32Array = PackedInt32Array()
## Construir una torreta y sus mejoras; el daño y la cadencia de cada nivel.
@export var turret_costs: PackedInt32Array = PackedInt32Array()
@export var turret_power: PackedFloat32Array = PackedFloat32Array()
@export var turret_haste: PackedFloat32Array = PackedFloat32Array()
@export var trap_costs: PackedInt32Array = PackedInt32Array()
## La runa del campo: daño (en golpes de la mano), segundos entre estallidos y radio.
@export var trap_power: PackedFloat32Array = PackedFloat32Array()
@export var trap_sec: float = 7.0
@export var trap_radius: float = 4.2
## Levantar de día el escudo caído.
@export var rebuild_cost: int = 3
@export var rebuild_ratio: float = 0.5

@export_group("El cañón")
@export var cannon_costs: PackedInt32Array = PackedInt32Array()
## De cada nivel (el primero, sin mejorar): radio del rayo (m), lo que dura (s) y la parte de su
## vida que le quita como mucho a un jefe. A los demás los deshace.
@export var cannon_radius: PackedFloat32Array = PackedFloat32Array()
@export var cannon_sec: PackedFloat32Array = PackedFloat32Array()
@export var cannon_boss: PackedFloat32Array = PackedFloat32Array()
@export_group("Los hechizos contra la horda")
## Alcance de un golpe suelto alrededor de donde cae (m).
@export var point_radius: float = 1.1
## Los de área, respecto a los del valle.
@export var blast_scale: float = 1.0
## Lo que llega al borde del estallido.
@export_range(0.0, 1.0) var edge_damage: float = 0.55
@export var burn_share: float = 0.35
@export var burn_sec: float = 3.0
@export var chill_slow: float = 0.55
@export var chill_sec: float = 2.4
@export var freeze_sec: float = 1.6
@export var stun_sec: float = 0.8
@export var gust_push: float = 2.6
@export var bolt_jumps: int = 2
@export var bolt_share: float = 0.5
@export var bolt_reach: float = 7.0
@export var arcane_share: float = 0.35

@export_group("Los escudos elementales")
## De cuántos elementos distintos son los escudos de cada día (con dos manos se llevan dos).
@export var ward_kinds_by_day: PackedInt32Array = PackedInt32Array()
## Por cuántos golpes vale un combinado que lleve el elemento, y uno de las torretas.
@export var ward_combo_hits: float = 3.0
@export var ward_castle_hits: float = 0.5
## Al romperse, el bicho se queda aturdido.
@export var ward_stun_sec: float = 1.0
## Y los pedazos le quitan esta parte de su vida (a los de mucho `control`; a un jefe, menos).
@export_range(0.0, 1.0) var ward_break_share: float = 0.4
## Reserva que devuelve cada golpe acertado del mago en un escudo.
@export var ward_refund: float = 2.0
## Hasta dónde llega el chamán para escudar a los suyos (m).
@export var bless_radius: float = 22.0

@export_group("El mago")
## Contra la horda sus hechizos pegan esto de más: la defensa es él; el castillo sólo ayuda.
@export var mage_power: float = 1.3
## Lo que le quita de la Reserva un golpe de la horda.
@export var player_drain: float = 12.0
## Reserva que devuelven los hechizos por cada vida de trasgo que quitan: acertar deja seguir
## lanzando. Lo que mata el castillo no devuelve nada.
@export var reserve_per_foe: float = 14.0


func at_day(table: PackedFloat32Array, day: int, growth: float) -> float:
	if table.is_empty():
		return 1.0
	var i: int = maxi(day, 1) - 1
	if i < table.size():
		return table[i]
	return table[table.size() - 1] * pow(growth, float(i - table.size() + 1))


func foe_hp(day: int) -> float:
	return at_day(foe_hp_by_day, day, foe_hp_growth)


func day_weight(day: int) -> float:
	return at_day(weight_by_day, day, weight_growth) * crowd


func day_mana(day: int) -> int:
	return roundi(at_day(PackedFloat32Array(Array(mana_by_day)), day, mana_growth))


func waves(day: int) -> int:
	return waves_by_day[clampi(day, 1, waves_by_day.size()) - 1]


func ward_kinds(day: int) -> int:
	if ward_kinds_by_day.is_empty():
		return 1
	return ward_kinds_by_day[clampi(day, 1, ward_kinds_by_day.size()) - 1]


func stray_share(day: int) -> float:
	return lerpf(stray_first, stray_last, clampf(float(day - 1) / float(last_day - 1), 0.0, 1.0))


func is_boss_day(day: int) -> bool:
	return boss_every > 0 and day % boss_every == 0


func foe(id: StringName) -> FoeDef:
	for f: FoeDef in foes:
		if f.id == id:
			return f
	return null
