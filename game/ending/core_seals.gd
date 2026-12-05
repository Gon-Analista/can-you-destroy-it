class_name CoreSeals
extends Node3D
## Sellos del Núcleo: con el Núcleo expuesto, cinco sellos (uno por elemento, de su color) giran a
## su alrededor. Antes, los golpes sólo rebotaban; ahora hay algo a lo que apuntar y que cede:
## - Cada sello aguanta `BalanceConfig.core_seal_hits` golpes. Cada golpe lo agrieta (destello,
##   chispas y una nota que sube) y el anillo pierde un tramo.
## - Al romperse estalla y el Núcleo se estremece; suelta una Lágrima del Núcleo si aún faltan para
##   la Gran Convergencia, y si no, una lluvia de fragmentos grandes (maná).
## - Cuantos menos quedan, más deprisa giran los que siguen en pie.
## - Rotos los cinco, el Núcleo descarga una tormenta de rayos y, al rato, los sellos vuelven a
##   formarse (`core_seal_respawn_sec`).
## Un golpe cuenta si el proyectil pasó cerca del sello antes de dar en el Núcleo (`try_hit`, lo
## llama CoreReveal al rebotar). Lo crea CoreReveal; pool fijo, nada se instancia al jugar.

const COUNT: int = 5
const TOON_SHADER: Shader = preload("res://fx/toon.gdshader")
const GLOW_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
const HIT_SFX: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_vein_chime_01.ogg"),
	preload("res://audio/sfx/sfx_vein_chime_02.ogg"),
	preload("res://audio/sfx/sfx_vein_chime_03.ogg"),
	preload("res://audio/sfx/sfx_vein_chime_04.ogg"),
	preload("res://audio/sfx/sfx_vein_chime_05.ogg"),
]
const BREAK_SFX: AudioStream = preload("res://audio/sfx/sfx_core_peel_01.ogg")
const ALL_BROKEN_SFX: AudioStream = preload("res://audio/sfx/sfx_core_crack_01.ogg")
## Chispa, Escarcha, Rayo, Tierra, Arcano (como la Gran Convergencia).
const COLORS: PackedColorArray = [
	Color(1.0, 0.42, 0.1),
	Color(0.35, 0.85, 1.0),
	Color(1.0, 0.86, 0.15),
	Color(0.7, 0.45, 0.2),
	Color(0.78, 0.35, 1.0)
]
## Separación del sello respecto a la superficie del Núcleo (m) y su tamaño.
const ORBIT_GAP: float = 4.0
const SEAL_SIZE: float = 2.4
## Velocidad de giro (rad/s) con los cinco en pie; sube un 30 % por cada sello roto.
const SPIN: float = 0.32
const SPIN_PER_BROKEN: float = 0.3
const APPEAR_SEC: float = 1.2

var reveal: CoreReveal
var active: bool = false

var _hp: PackedInt32Array = []
var _hit_flash: PackedFloat32Array = []
var _appear: PackedFloat32Array = []
var _roots: Array[Node3D] = []
var _gems: Array[MeshInstance3D] = []
var _rings: Array[MeshInstance3D] = []
var _ring_mats: Array[StandardMaterial3D] = []
var _glows: Array[MeshInstance3D] = []
var _glow_mats: Array[ShaderMaterial] = []
var _sparks: Array[GPUParticles3D] = []
var _player: AudioStreamPlayer3D
var _angle: float = 0.0
var _now: float = 0.0
var _respawn_t: float = -1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(&"core_seals")
	top_level = true
	_rng.randomize()
	var gem_mesh: ArrayMesh = _gem_mesh()
	for i: int in COUNT:
		var root := Node3D.new()
		root.name = "Seal%d" % i
		add_child(root)
		_roots.append(root)
		var gem := MeshInstance3D.new()
		gem.mesh = gem_mesh
		var m := ShaderMaterial.new()
		m.shader = TOON_SHADER
		m.set_shader_parameter("rim", 0.6)
		m.set_shader_parameter("rim_color", COLORS[i].lightened(0.4))
		m.set_shader_parameter("self_light", 0.55)
		m.set_shader_parameter("albedo", COLORS[i].lightened(0.25))
		gem.material_override = m
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(gem)
		_gems.append(gem)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = SEAL_SIZE * 0.78
		torus.outer_radius = SEAL_SIZE * 0.92
		torus.rings = 24
		torus.ring_segments = 4
		ring.mesh = torus
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.albedo_color = COLORS[i]
		rm.emission_enabled = true
		rm.emission = COLORS[i]
		rm.emission_energy_multiplier = 1.5
		ring.material_override = rm
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
		_rings.append(ring)
		_ring_mats.append(rm)
		var glow: MeshInstance3D = HdFx.quad(GLOW_SHADER, SEAL_SIZE * 4.0, 2)
		var gm: ShaderMaterial = glow.material_override
		gm.set_shader_parameter("color", Color(COLORS[i] * 1.6, 1.0))
		gm.set_shader_parameter("falloff", 2.2)
		gm.set_shader_parameter("rays", 0.5)
		gm.set_shader_parameter("ray_count", 6.0)
		gm.set_shader_parameter("seed", float(i) * 3.1)
		root.add_child(glow)
		_glows.append(glow)
		_glow_mats.append(gm)
		var sp: GPUParticles3D = HdFx.sparks(
			32, 10.0, 0.1, PackedColorArray([Color(2.2, 2.0, 2.2), Color(COLORS[i] * 1.8, 1.0)])
		)
		sp.name = "SealSparks%d" % i
		sp.top_level = true
		add_child(sp)
		_sparks.append(sp)
		_hp.append(0)
		_hit_flash.append(0.0)
		_appear.append(0.0)
	_player = AudioStreamPlayer3D.new()
	_player.name = "SealVoice"
	_player.bus = &"SFX"
	_player.unit_size = 40.0
	_player.max_polyphony = 4
	add_child(_player)
	_set_visible(false)
	set_process(false)


## El Núcleo queda a la vista: aparecen los cinco sellos.
func activate() -> void:
	if active:
		return
	active = true
	_respawn_t = -1.0
	_reform_all()
	set_process(true)


## Fin (la Gran Convergencia lo rompe) o Núcleo oculto: fuera sellos.
func deactivate() -> void:
	active = false
	_set_visible(false)
	set_process(false)


func alive_count() -> int:
	var n: int = 0
	for h: int in _hp:
		if h > 0:
			n += 1
	return n


func hp_of(i: int) -> int:
	return _hp[i]


func position_of(i: int) -> Vector3:
	return _roots[i].global_position


## Un golpe rebota en el Núcleo: si el proyectil pasó cerca de un sello en pie antes de llegar,
## el sello se lleva el golpe. Devuelve true si ha dado a alguno.
func try_hit(hit: SpellHit) -> bool:
	if not active or hit.warmup:
		return false
	var dir: Vector3 = (
		hit.direction.normalized() if hit.direction.length_squared() > 0.01 else -hit.normal
	)
	var reach: float = SEAL_SIZE * 1.1 + 0.6 * maxf(hit.size, 1.0) + (1.0 if hit.recipe else 0.0)
	var best: int = -1
	var best_d: float = INF
	for i: int in COUNT:
		if _hp[i] <= 0 or _appear[i] < 0.6:
			continue
		var to: Vector3 = _roots[i].global_position - hit.position
		var along: float = to.dot(dir)
		# El sello tiene que quedar antes del impacto (o casi encima de él).
		if along > 1.5 or along < -ORBIT_GAP * 4.0:
			continue
		var d: float = (to - dir * along).length()
		if d < reach and d < best_d:
			best = i
			best_d = d
	if best < 0:
		return false
	_damage(best, hit)
	return true


func _damage(i: int, hit: SpellHit) -> void:
	_hp[i] -= 1
	_hit_flash[i] = 1.0
	var p: Vector3 = _roots[i].global_position
	_sparks[i].global_position = p
	_sparks[i].restart()
	var max_hp: int = maxi(1, GameState.BALANCE.core_seal_hits)
	_player.global_position = p
	if _hp[i] > 0:
		# La nota sube con cada grieta.
		_player.stream = HIT_SFX[i]
		_player.pitch_scale = 1.0 + 0.12 * float(max_hp - _hp[i])
		_player.volume_db = -2.0
		_player.play()
		if hit.by_player:
			HitStop.trigger(get_tree(), 0.05)
		return
	_break(i, hit)


func _break(i: int, _hit: SpellHit) -> void:
	var p: Vector3 = _roots[i].global_position
	_player.stream = BREAK_SFX
	_player.pitch_scale = 1.15 + 0.08 * float(COUNT - alive_count())
	_player.volume_db = 2.0
	_player.play()
	# Estallido doble (chispas de su color) y el Núcleo se estremece.
	_sparks[(i + 2) % COUNT].global_position = p
	_sparks[(i + 2) % COUNT].restart()
	HitStop.trigger(get_tree(), 0.1)
	_trauma(0.35)
	if reveal:
		reveal.flinch()
	var n: Vector3 = (p - reveal.core_position()).normalized() if reveal else Vector3.UP
	var tears: CoreTears = get_tree().get_first_node_in_group(&"core_tears") as CoreTears
	if tears and CoreTears.tears_missing_for_final(GameState.progression) > 0:
		tears.drop(p, n)
	else:
		var pool: ShardPool = get_tree().get_first_node_in_group(&"shard_pool") as ShardPool
		if pool:
			pool.spawn(p, n, ShardPool.CHUNK, GameState.BALANCE.core_seal_shards, 1.6, 3)
	var left: int = alive_count()
	Events.core_seal_broken.emit(p, left)
	if left == 0:
		_all_broken()


## Rotos los cinco: el Núcleo descarga y los sellos vuelven a formarse al rato.
func _all_broken() -> void:
	_respawn_t = maxf(1.0, GameState.BALANCE.core_seal_respawn_sec)
	_player.stream = ALL_BROKEN_SFX
	_player.pitch_scale = 1.2
	_player.volume_db = 0.0
	_player.play()
	_trauma(0.6)
	if reveal:
		reveal.flinch(1.0)
		var crystal: Node = reveal.get_parent()
		var arcs: CrystalArcs = crystal.get_node_or_null(^"Arcs") as CrystalArcs
		if arcs:
			arcs.storm(reveal.core_position(), 24.0, 18.0, Color(1.4, 0.6, 2.0))


func _reform_all() -> void:
	var hp: int = maxi(1, GameState.BALANCE.core_seal_hits)
	for i: int in COUNT:
		_hp[i] = hp
		_appear[i] = 0.0
		_hit_flash[i] = 0.0
	_set_visible(true)


func _process(delta: float) -> void:
	if not active or reveal == null:
		return
	_now += delta
	if _respawn_t > 0.0:
		_respawn_t -= delta
		if _respawn_t <= 0.0:
			_respawn_t = -1.0
			_reform_all()
	var broken: int = COUNT - alive_count()
	_angle += delta * SPIN * (1.0 + SPIN_PER_BROKEN * float(broken))
	var center: Vector3 = reveal.core_position()
	var r: float = reveal.core_radius() + ORBIT_GAP
	var max_hp: float = float(maxi(1, GameState.BALANCE.core_seal_hits))
	for i: int in COUNT:
		var root: Node3D = _roots[i]
		var alive: bool = _hp[i] > 0
		root.visible = alive
		if not alive:
			continue
		_appear[i] = minf(1.0, _appear[i] + delta / APPEAR_SEC)
		_hit_flash[i] = maxf(0.0, _hit_flash[i] - delta * 4.0)
		var a: float = _angle + TAU * float(i) / float(COUNT)
		# Cada uno en su órbita inclinada: suben y bajan alrededor del Núcleo.
		var tilt: float = 0.55 * sin(a * 2.0 + float(i) * 1.7)
		var dir := Vector3(cos(a), tilt, sin(a)).normalized()
		var grow: float = _appear[i] * _appear[i] * (3.0 - 2.0 * _appear[i])
		root.global_position = center + dir * lerpf(reveal.core_radius() * 0.6, r, grow)
		var health: float = float(_hp[i]) / max_hp
		var shake: float = _hit_flash[i] * 0.25
		_gems[i].position = Vector3(
			_rng.randf_range(-shake, shake),
			sin(_now * 2.2 + i) * 0.2,
			_rng.randf_range(-shake, shake)
		)
		_gems[i].rotation.y = _now * 1.4 + i
		_gems[i].scale = Vector3.ONE * grow * lerpf(0.7, 1.0, health) * (1.0 + 0.3 * _hit_flash[i])
		# El anillo mira al Núcleo y gira; pierde brillo con cada grieta.
		_rings[i].look_at(center, Vector3.UP)
		_rings[i].rotate_object_local(Vector3.RIGHT, PI * 0.5)
		_rings[i].rotate_object_local(Vector3.UP, _now * 2.0 + i)
		_rings[i].scale = Vector3.ONE * grow * (1.0 + 0.2 * _hit_flash[i])
		_ring_mats[i].emission_energy_multiplier = 0.6 + 1.4 * health + 4.0 * _hit_flash[i]
		_ring_mats[i].albedo_color = COLORS[i].lerp(Color.WHITE, _hit_flash[i])
		_glow_mats[i].set_shader_parameter(
			"intensity",
			grow * (0.35 + 0.35 * health + 1.2 * _hit_flash[i] + 0.1 * sin(_now * 5.0 + i))
		)


func _set_visible(v: bool) -> void:
	for root: Node3D in _roots:
		root.visible = v


func _trauma(amount: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam is CameraRig:
		(cam as CameraRig).add_trauma(amount)


## Octaedro alargado de cristal (dos pirámides), con color por vértice.
func _gem_mesh() -> ArrayMesh:
	var st: SurfaceTool = MeshKit.begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var light := Color(0.95, 0.9, 1.0)
	var dark := Color(0.45, 0.3, 0.75)
	MeshKit.add_prism(
		st, Vector3.ZERO, Vector3.UP, SEAL_SIZE * 0.42, 0.05, SEAL_SIZE * 0.75, 4, dark, light, rng
	)
	MeshKit.add_prism(
		st, Vector3.ZERO, Vector3.DOWN, SEAL_SIZE * 0.42, 0.05, SEAL_SIZE * 0.6, 4, dark, light, rng
	)
	return MeshKit.commit(st)
