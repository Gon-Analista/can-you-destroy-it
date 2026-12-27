class_name Fortress
extends Node3D
## El castillo del mago (modo de defensa): una muralla recta de acantilado a acantilado, con un
## baluarte en el centro y seis torres altas (los solares de las torretas), y detrás la torre del
## homenaje, con la alcoba abierta al frente y el cristal en la azotea. Monta los modelos de
## `tools/blender/bulwark.py` y `fortress.py`, sus colisiones, el escudo que lo cubre todo
## (`FortShield`), el cristal (`FortCrystal`), las torretas (`FortTurret`), las runas del campo
## (`FortTrap`), la campana (`HordeBell`) y el cañón (`FortCannon`), y lleva el aguante del cristal:
## si llega a cero, el día está perdido.

signal shield_changed
## Le han dado al escudo, en `at`.
signal shield_hit(at: Vector3)
signal shield_broken
signal keep_changed
signal keep_fallen

const PARTS: PackedScene = preload("res://defense/models/fortress.glb")
const BULWARK: PackedScene = preload("res://defense/models/bulwark.glb")
const ENGINES: PackedScene = preload("res://defense/models/engines.glb")
const TOON: Shader = preload("res://fx/toon.gdshader")
const FALL_SFX: AudioStream = preload("res://audio/sfx/sfx_titan_crumble_01.ogg")
## Los pretiles sólo paran al mago: hechizos y mira pasan por encima.
const RAIL_LAYER: int = 1 << 5
## Lo que entra el pretil desde el borde de la muralla: poco, para poder asomarse y disparar a lo
## que golpea el escudo justo debajo.
const RAIL_BACK: float = 0.05

var run: DefenseRun
var cfg: DefenseConfig
var target: HordeTarget
var horde: Horde
var shield: FortShield
var crystal: FortCrystal
var turrets: Array[FortTurret] = []
var traps: Array[FortTrap] = []
var keep_hp: float = 100.0
var keep_max: float = 100.0
## Hoy nadie ha tocado el cristal.
var untouched: bool = true
## Golpe de la mejor mano del mago: torretas y runas pegan en proporción.
var hand_damage: float = 3.0
var toon: ShaderMaterial
var glow: StandardMaterial3D
var works: FortWorks
var bell: HordeBell
var cannon: FortCannon

var _body: StaticBody3D
var _rails: StaticBody3D
var _smoke: GPUParticles3D
var _fallen: bool = false


func bind(p_run: DefenseRun, p_cfg: DefenseConfig, p_target: HordeTarget, p_horde: Horde) -> void:
	run = p_run
	cfg = p_cfg
	target = p_target
	horde = p_horde


func _ready() -> void:
	add_to_group(&"fortress")
	toon = ShaderMaterial.new()
	toon.shader = TOON
	toon.set_shader_parameter("rim", 0.2)
	toon.set_shader_parameter("gloss_map", 1.0)
	glow = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.vertex_color_is_srgb = true
	glow.albedo_color = Color(1.8, 1.7, 1.6)
	_body = _make_body("Walls", 1)
	_body.set_meta(&"mother_crystal", target)
	_rails = _make_body("Rails", RAIL_LAYER)
	_build_wall()
	for i: int in FortLayout.TOWERS:
		_build_tower(i)
	_build_keep()
	shield = FortShield.new()
	shield.name = "Shield"
	add_child(shield)
	shield.broken.connect(shield_broken.emit)
	for r: int in FortLayout.SECTORS:
		var t := FortTrap.new()
		t.name = "Trap%d" % r
		add_child(t)
		t.setup(self, r)
		traps.append(t)
	for i: int in DefenseRun.TURRETS:
		var t := FortTurret.new()
		t.name = "Turret%d" % i
		add_child(t)
		t.setup(self, i)
		turrets.append(t)
	bell = HordeBell.new()
	bell.name = "Bell"
	add_child(bell)
	bell.setup(self)
	cannon = FortCannon.new()
	cannon.name = "Cannon"
	add_child(cannon)
	cannon.setup(self)
	works = FortWorks.new()
	works.name = "Works"
	add_child(works)
	works.setup(horde)
	refresh(true)


func _process(delta: float) -> void:
	crystal.set_shielded(shield.is_up(), delta)
	var regen: float = run.dream(&"regen", 0.0)
	if regen > 0.0 and not run.night and shield.is_up() and shield.ratio() < 1.0:
		shield.heal(shield.max_hp * regen * delta)
		shield_changed.emit()


func _make_body(node_name: String, layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = node_name
	b.collision_layer = layer
	b.collision_mask = 0
	add_child(b)
	return b


# --- Construcción ---------------------------------------------------------------------------


func _part(kit: PackedScene, part: StringName, at := Vector3.ZERO) -> MeshInstance3D:
	return ModelKit.add(self, kit, part, toon, at)


static func _shape(body: StaticBody3D, shape: Shape3D, at: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = at
	body.add_child(c)


static func _box(body: StaticBody3D, frame: Transform3D, low: Vector3, high: Vector3) -> void:
	var b := BoxShape3D.new()
	b.size = high - low
	_shape(body, b, frame * Transform3D(Basis.IDENTITY, (low + high) * 0.5))


func _build_wall() -> void:
	var at := Vector3(0.0, 0.0, FortLayout.WALL_Z)
	var f := Transform3D(Basis.IDENTITY, at)
	_part(BULWARK, &"Rampart", at)
	var w: float = FortLayout.WALL_HALF + 3.0
	var b: float = FortLayout.BASTION_HALF
	var h: float = FortLayout.WALK_Y
	var z: float = FortLayout.WALL_FRONT
	var far: float = FortLayout.BASTION_FRONT
	_box(_body, f, Vector3(-w, -1.0, FortLayout.WALL_BACK), Vector3(w, h, z))
	_box(_body, f, Vector3(-b, -1.0, z - 0.1), Vector3(b, h, far))
	for s: float in [-1.0, 1.0]:
		var part: StringName = &"StairsL" if s < 0.0 else &"StairsR"
		_part(BULWARK, part, Vector3(FortLayout.STAIR_X * s, 0.0, FortLayout.STAIR_Z))
		_shape(_body, _stair_ramp(s), Transform3D.IDENTITY)
		# Pretil de fuera: para al mago, no a los hechizos.
		var x0: float = minf(b * s, w * s)
		_box(_rails, f, Vector3(x0, h, z - RAIL_BACK), Vector3(x0 + w - b, h + 1.0, z + 0.3))
		var x1: float = b * s - 0.15
		_box(_rails, f, Vector3(x1, h, z), Vector3(x1 + 0.3, h + 1.0, far + 0.2))
	_box(_rails, f, Vector3(-b, h, far - RAIL_BACK), Vector3(b, h + 1.0, far + 0.3))


## La escalera, como rampa: sube hacia el centro de la muralla.
func _stair_ramp(side: float) -> ConvexPolygonShape3D:
	var x0: float = (FortLayout.STAIR_X + FortLayout.STAIR_RUN * 0.5 + 0.35) * side
	var x1: float = (FortLayout.STAIR_X - FortLayout.STAIR_RUN * 0.5) * side
	var z0: float = FortLayout.STAIR_Z - FortLayout.STAIR_W * 0.5
	var z1: float = FortLayout.STAIR_Z + FortLayout.STAIR_W * 0.5
	var pts := PackedVector3Array()
	for z: float in [z0, z1]:
		pts.append(Vector3(x0, 0.0, z))
		pts.append(Vector3(x1, 0.0, z))
		pts.append(Vector3(x1 + 1.5 * side, FortLayout.WALK_Y, z))
		pts.append(Vector3(x1, FortLayout.WALK_Y, z))
	var c := ConvexPolygonShape3D.new()
	c.points = pts
	return c


func _build_tower(i: int) -> void:
	var tall: float = FortLayout.TOWER_H[i]
	# Tres modelos: bajas a los lados, altas junto al baluarte.
	var part := StringName("Tower%d" % mini(i, FortLayout.TOWERS - 1 - i))
	var at := Vector3(FortLayout.TOWER_X[i], 0.0, FortLayout.TOWER_Z)
	_part(BULWARK, part, at)
	var shaft := CylinderShape3D.new()
	shaft.radius = FortLayout.TOWER_R
	shaft.height = tall
	_shape(_body, shaft, Transform3D(Basis.IDENTITY, at + Vector3.UP * tall * 0.5))
	var top := CylinderShape3D.new()
	top.radius = FortLayout.TOWER_R * 1.3
	top.height = 1.8
	_shape(_body, top, Transform3D(Basis.IDENTITY, at + Vector3.UP * (tall - 0.9)))


func _build_keep() -> void:
	_part(PARTS, &"Keep")
	_part(PARTS, &"Furniture")
	ModelKit.add(self, ENGINES, &"Bed", toon).position = FortLayout.BED
	var k: float = FortLayout.KEEP_HALF
	var hall: float = FortLayout.HALL_HALF
	var top: float = FortLayout.KEEP_H
	var id := Transform3D.IDENTITY
	_box(_body, id, Vector3(-k, -1.0, -k), Vector3(-hall, top, k))
	_box(_body, id, Vector3(hall, -1.0, -k), Vector3(k, top, k))
	_box(_body, id, Vector3(-hall, -1.0, -k), Vector3(hall, top, FortLayout.HALL_BACK))
	_box(_body, id, Vector3(-hall, FortLayout.HALL_H, FortLayout.HALL_BACK), Vector3(hall, top, k))
	for x: float in [-k, k]:
		for z: float in [-k, k]:
			var c := CylinderShape3D.new()
			c.radius = 2.1
			c.height = top + 4.0
			_shape(_body, c, Transform3D(Basis.IDENTITY, Vector3(x, top * 0.5, z)))
	for x: float in [-3.9, 3.9]:
		_box(_body, id, Vector3(x - 0.45, 0.0, -0.8), Vector3(x + 0.45, 2.4, 1.9))
	var at := Transform3D(Basis.IDENTITY, FortLayout.BED)
	_box(_body, at, Vector3(-1.05, -0.2, -1.4), Vector3(1.05, 0.8, 1.4))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#ffc27a")
	lamp.light_energy = 1.3
	lamp.omni_range = 9.5
	lamp.shadow_enabled = false
	lamp.position = Vector3(0.0, 3.4, 2.6)
	add_child(lamp)
	_build_terrace()
	_smoke = HdFx.smoke(18, 3.0, Color(0.25, 0.22, 0.28))
	_smoke.one_shot = false
	_smoke.explosiveness = 0.0
	_smoke.lifetime = 2.6
	_smoke.position = Vector3(0.0, FortLayout.KEEP_H + 1.0, 0.0)
	_smoke.emitting = false
	add_child(_smoke)


## La azotea: el altar y el cristal, el pretil y las runas que suben hasta ella; y abajo, los dos
## obeliscos desde los que se refuerzan el escudo y el cristal.
func _build_terrace() -> void:
	crystal = FortCrystal.new()
	crystal.name = "Crystal"
	add_child(crystal)
	crystal.setup(toon)
	var top: float = FortLayout.KEEP_H
	# El altar, como un cono truncado: se sube andando.
	var pts := PackedVector3Array()
	for k: int in 12:
		var a: float = TAU * float(k) / 12.0
		var d := Vector3(cos(a), 0.0, sin(a))
		pts.append(d * (FortLayout.ALTAR_R + 0.1))
		pts.append(d * 1.9 + Vector3.UP * 0.74)
	var altar := ConvexPolygonShape3D.new()
	altar.points = pts
	_shape(_body, altar, Transform3D(Basis.IDENTITY, Vector3.UP * top))
	# El cristal para al mago, no a sus hechizos.
	var heart := CylinderShape3D.new()
	heart.radius = 1.5
	heart.height = 7.0
	_shape(_rails, heart, Transform3D(Basis.IDENTITY, FortLayout.CRYSTAL))
	var k: float = FortLayout.KEEP_HALF
	for i: int in 4:
		var side := Transform3D(Basis(Vector3.UP, TAU * float(i) / 4.0), Vector3.ZERO)
		_box(_rails, side, Vector3(-k, top, k - 0.45), Vector3(k, top + 0.9, k + 0.2))
	for at: Vector3 in FortLayout.LIFTS:
		var lift := FortLift.new()
		lift.position = at
		add_child(lift)
	var gem := ShaderMaterial.new()
	gem.shader = FortCrystal.SHARD
	for at: Vector3 in [FortLayout.SHIELD_POST, FortLayout.CRYSTAL_POST]:
		ModelKit.add(self, FortCrystal.HEART, &"Obelisk", toon, at)
		var g: MeshInstance3D = ModelKit.add(
			self, FortCrystal.HEART, &"ObeliskGem", gem, at + Vector3.UP * 3.25
		)
		g.set_instance_shader_parameter(
			&"vein_glow", Color("#9d8bff") if at.x < 0.0 else FortCrystal.C_FULL
		)
		_box(
			_body,
			Transform3D(Basis.IDENTITY, at),
			Vector3(-0.75, -0.2, -0.75),
			Vector3(0.75, 2.6, 0.75)
		)


# --- Estado ---------------------------------------------------------------------------------


## Todo entero y según las obras hechas (al empezar la noche o al comprar una).
func refresh(quiet: bool = false) -> void:
	var before: float = shield.max_hp
	var hp: float = run.shield_max_hp()
	shield.raise(hp, run.shield_level, 1.0, not quiet and hp > before)
	for r: int in FortLayout.SECTORS:
		traps[r].refresh(run.trap_levels[r])
	for i: int in turrets.size():
		turrets[i].refresh(run.turret_types[i], run.turret_levels[i])
	cannon.refresh(run.cannon_level)
	keep_max = run.keep_max_hp()
	keep_hp = keep_max
	untouched = true
	_fallen = false
	_smoke.emitting = false
	crystal.restore()
	shield_changed.emit()
	keep_changed.emit()


## Una obra de día: sólo cambia eso (nada se cura solo) y lo que gana de aguante, lo gana ya.
func improve(kind: FortSites.Kind, index: int) -> void:
	match kind:
		FortSites.Kind.TURRET:
			turrets[index].refresh(run.turret_types[index], run.turret_levels[index])
		FortSites.Kind.TRAP:
			traps[index].refresh(run.trap_levels[index])
		FortSites.Kind.CANNON:
			cannon.refresh(run.cannon_level)
		FortSites.Kind.SHIELD:
			var more: float = run.shield_max_hp()
			shield.raise(more, run.shield_level, (shield.hp + more - shield.max_hp) / more)
			shield_changed.emit()
		FortSites.Kind.KEEP:
			keep_hp += run.keep_max_hp() - keep_max
			keep_max = run.keep_max_hp()
			crystal.set_health(keep_ratio())
			keep_changed.emit()


## La obra que se acaba de pagar, a la vista: el efecto común y las piezas de cada cosa.
func show_work(kind: FortSites.Kind, index: int) -> void:
	match kind:
		FortSites.Kind.TURRET:
			var t: FortTurret = turrets[index]
			works.play(t.global_position, 1.9, 3.2, t.def.color)
			t.raise_up()
		FortSites.Kind.TRAP:
			var t: FortTrap = traps[index]
			works.play(t.global_position, cfg.trap_radius * 0.62, 1.0, t.color(), false)
			t.raise_up()
		FortSites.Kind.SHIELD:
			works.play(FortLayout.SHIELD_POST, 1.6, 4.0, shield.color())
			shield.raise_up()
		FortSites.Kind.KEEP:
			works.play(FortLayout.CRYSTAL_POST, 1.6, 4.0, crystal.color())
			crystal.shine()
		FortSites.Kind.CANNON:
			works.play(FortLayout.CANNON + Vector3.DOWN * 2.0, 2.6, 4.5, cannon.color())
			cannon.raise_up()


func shield_up() -> bool:
	return shield.is_up()


## Ahí el escudo tapa de la horda (que está fuera).
func shelters(p: Vector3) -> bool:
	return shield.is_up() and FortLayout.under_dome(p)


func keep_ratio() -> float:
	return clampf(keep_hp / maxf(keep_max, 1.0), 0.0, 1.0)


func hurt_shield(damage: float, at: Vector3) -> void:
	shield.hurt(damage, at)
	shield_hit.emit(at)
	shield_changed.emit()


## Levantar de día el escudo caído (a medias).
func rebuild_shield() -> void:
	shield.raise(run.shield_max_hp(), run.shield_level, cfg.rebuild_ratio, true)
	shield_changed.emit()


func hurt_keep(damage: float, at: Vector3) -> void:
	if _fallen:
		return
	untouched = false
	keep_hp = maxf(0.0, keep_hp - damage)
	_smoke.emitting = keep_ratio() < 0.5
	crystal.set_health(keep_ratio())
	crystal.hit()
	horde.dust(at, 0.7)
	keep_changed.emit()
	if keep_hp <= 0.0:
		_fallen = true
		AudioDirector.play_sfx(FALL_SFX, 0.0, 0.8)
		crystal.shatter()
		ScreenDistortion.shock(FortLayout.CRYSTAL, 34.0, 1.0, 1.0)
		keep_fallen.emit()


## El bramido de un jefe: las torretas se quedan mudas un momento.
func hush_turrets(sec: float) -> void:
	for t: FortTurret in turrets:
		t.hush(sec)


func heal(amount: float) -> void:
	keep_hp = minf(keep_max, keep_hp + amount)
	crystal.set_health(keep_ratio())
	keep_changed.emit()


## Hace daño a la horda desde el castillo (torretas, runas y sueños; `castle` a false si es de un
## hechizo).
func smite(
	foe: Foe,
	amount: float,
	flavor: Critter.Flavor,
	element: StringName,
	push: Vector3,
	castle: bool = true
) -> void:
	horde.count_damage(foe.hurt(amount, flavor, element, true, push, castle))
