class_name CrystalGifts
extends Node3D
## Los Dones del Renacer que viven en el cristal (`LegacyPerk`, grupo GIFT). No son números: cada
## uno cambia a qué apuntas o adónde corres.
##
## - **Ojo del Cristal** (`legacy_eye`): un punto débil (ojo de luz cian con rayos) abierto en la
##   cara del cristal que tienes delante. Darle multiplica el daño y el golpe siempre resuena;
##   estalla y se abre en otro sitio a los pocos segundos. Si nadie le da, cambia de sitio solo.
## - **Racha ardiente** (`legacy_fury`): el daño sube con la racha (`Legacy.fury_mult`).
## - **Estrella fugaz** (`legacy_star`): cada tanto cae una estrella del cielo junto al pie del
##   cristal, revienta y deja un montón de fragmentos dorados que valen los últimos segundos de
##   daño del mago; una columna de luz marca el sitio un rato.
## Los números viven en `BalanceConfig` (grupo "Renacer") y en los `.tres` de `data/legacy/`.

const GLOW_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
const RING_SHADER: Shader = preload("res://fx/hd/hd_ring.gdshader")
const PILLAR_SHADER: Shader = preload("res://pylon/pylon_pillar.gdshader")
const EYE_SFX: AudioStream = preload("res://audio/sfx/sfx_meteor_glint_01.ogg")
const OPEN_SFX: AudioStream = preload("res://audio/sfx/sfx_vein_chime_03.ogg")
const WHISTLE_SFX: AudioStream = preload("res://audio/sfx/sfx_meteor_whistle_01.ogg")
const BOOM_SFX: AudioStream = preload("res://audio/sfx/sfx_meteor_boom_01.ogg")
const SPARK: ElementDef = preload("res://data/elements/spark.tres")
const C_EYE := Color(0.55, 1.6, 2.0)
const C_EYE_CORE := Color(1.8, 2.0, 2.2)
const C_STAR := Color(2.2, 1.7, 0.7)
const C_STAR_SHARD := Color(1.0, 0.8, 0.3, 1.0)
## Alto desde el que cae la estrella (m) y lo que tarda en caer (s).
const STAR_HEIGHT: float = 95.0
const STAR_FALL_SEC: float = 1.5
const PILLAR_HEIGHT: float = 70.0
## Cubos de 1 s del daño del mago (para lo que vale la estrella).
const DAMAGE_BUCKETS: int = 64

var _crystal: MotherCrystal
var _shards: ShardPool
var _hd_fx: HdImpact
var _rng := RandomNumberGenerator.new()
var _player: Node3D
var _t: float = 0.0

# Ojo del Cristal.
var _eye_root: Node3D
var _eye_glow: MeshInstance3D
var _eye_glow_mat: ShaderMaterial
var _eye_ring: MeshInstance3D
var _eye_ring_mat: ShaderMaterial
var _eye_light: OmniLight3D
var _eye_burst: GPUParticles3D
var _eye_player: AudioStreamPlayer3D
var _eye_open: bool = false
var _eye_wait: float = 1.0
var _eye_age: float = 0.0
var _eye_pop: float = 0.0
## Punto de la superficie donde está abierto el Ojo (el dibujo flota un poco por delante).
var _eye_at := Vector3.ZERO

# Estrella fugaz.
var _star_root: Node3D
var _star_head: MeshInstance3D
var _star_trail: Array[MeshInstance3D] = []
var _star_burst: GPUParticles3D
var _star_player: AudioStreamPlayer3D
var _pillar: MeshInstance3D
var _pillar_mat: ShaderMaterial
var _star_wait: float = -1.0
var _star_fall: float = -1.0
var _star_from := Vector3.ZERO
var _star_to := Vector3.ZERO
var _beacon: float = 0.0
var _damage: PackedFloat32Array = PackedFloat32Array()
var _bucket_t: float = 0.0
var _bucket: int = 0


## Crea los Dones como hijo `Gifts` del cristal.
static func attach(crystal: MotherCrystal, shards: ShardPool, hd_fx: HdImpact) -> CrystalGifts:
	var g := CrystalGifts.new()
	g.name = "Gifts"
	g._crystal = crystal
	g._shards = shards
	g._hd_fx = hd_fx
	crystal.add_child(g)
	return g


func _ready() -> void:
	_rng.randomize()
	_damage.resize(DAMAGE_BUCKETS)
	_build_eye()
	_build_star()
	Events.crystal_hit.connect(_on_crystal_hit)


## Antes de cavar: el Ojo y la Racha ardiente cambian el golpe (sólo los del mago).
func apply(hit: SpellHit) -> void:
	if not hit.by_player or hit.warmup:
		return
	var legacy: Legacy = GameState.legacy
	var mult: float = legacy.fury_mult(hit.streak, GameState.BALANCE.legacy_fury_full_streak)
	if not hit.minor and mult > 1.0:
		hit.damage = roundi(float(hit.damage) * mult)
	if _eye_open and not hit.minor:
		var r: float = GameState.BALANCE.legacy_eye_radius * maxf(1.0, hit.size)
		if hit.position.distance_to(_eye_at) <= r:
			var eye: float = legacy.value(&"legacy_eye", 0.0)
			hit.damage = roundi(float(hit.damage) * maxf(eye, 1.0))
			hit.resonant = true
			_pop_eye(eye)


func _on_crystal_hit(removed: int, _at: Vector3) -> void:
	_damage[_bucket] += float(removed)


## Daño del mago de los últimos `sec` segundos.
func recent_damage(sec: float) -> float:
	var n: int = clampi(ceili(sec), 1, DAMAGE_BUCKETS)
	var sum: float = 0.0
	for k: int in n:
		sum += _damage[posmod(_bucket - k, DAMAGE_BUCKETS)]
	return sum


func eye_open() -> bool:
	return _eye_open


func eye_position() -> Vector3:
	return _eye_at


## Abre el Ojo ya (pruebas y capturas). False si no hay dónde.
func open_eye_now() -> bool:
	return _place_eye()


## Abre el Ojo justo donde mira la cámara (capturas: el modo demo lanza ahí). False si no da.
func open_eye_at_aim() -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return false
	var from: Vector3 = cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * 300.0, 1 << 1)
	var r: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return false
	var p: Vector3 = r["position"]
	_eye_at = p
	_eye_root.global_position = p + (r["normal"] as Vector3) * 1.5
	_eye_open = true
	_eye_age = 0.0
	_eye_root.visible = true
	return true


## Hace caer una Estrella fugaz ya (pruebas y capturas). False si no hay dónde.
func drop_star_now() -> bool:
	return _start_star()


func _process(delta: float) -> void:
	_t += delta
	_bucket_t += delta
	if _bucket_t >= 1.0:
		_bucket_t -= 1.0
		_bucket = (_bucket + 1) % DAMAGE_BUCKETS
		_damage[_bucket] = 0.0
	var prog: Progression = GameState.progression
	var active: bool = prog.hut_door_open and not prog.game_complete
	_process_eye(delta, active)
	_process_star(delta, active)


func _process_eye(delta: float, active: bool) -> void:
	var on: bool = active and GameState.legacy.level_of_stat(&"legacy_eye") > 0
	if not on:
		if _eye_open:
			_close_eye()
		_eye_root.visible = _eye_pop > 0.0
	elif not _eye_open:
		_eye_wait -= delta
		if _eye_wait <= 0.0 and not _place_eye():
			_eye_wait = 2.0
	else:
		_eye_age += delta
		if _eye_age >= GameState.BALANCE.legacy_eye_wander_sec:
			_close_eye()
			_eye_wait = 0.6
	# Late como un ojo que mira: escalones de 1/12 s (pixel art).
	var step: float = floorf(_t * 12.0) / 12.0
	var appear: float = clampf(_eye_age / 0.35, 0.0, 1.0) if _eye_open else 0.0
	var beat: float = 0.5 + 0.5 * sin(step * 4.2)
	var size: float = GameState.BALANCE.legacy_eye_radius * 1.5
	_eye_pop = maxf(0.0, _eye_pop - delta * 2.2)
	var s: float = size * (appear * (0.85 + 0.15 * beat) + _eye_pop * 1.6)
	_eye_glow.scale = Vector3.ONE * maxf(s, 0.001)
	_eye_glow_mat.set_shader_parameter("intensity", 0.9 * appear + 2.0 * _eye_pop)
	_eye_ring.visible = _eye_open
	_eye_ring.scale = Vector3.ONE * maxf(size * 1.1 * appear * (1.0 - 0.12 * beat), 0.001)
	_eye_ring_mat.set_shader_parameter("seed", step * 0.7)
	_eye_light.light_energy = (1.4 + beat * 0.8) * appear + _eye_pop * 6.0
	if _eye_open or _eye_pop > 0.0:
		_eye_root.visible = true


## Busca sitio para el Ojo en la cara del cristal que mira el mago (o cualquiera).
func _place_eye() -> bool:
	var b: BalanceConfig = GameState.BALANCE
	var base: float = _crystal.global_position.y
	for attempt: int in 6:
		var dir: Vector3 = _toward_player(deg_to_rad(12.0))
		var h: float = _rng.randf_range(b.legacy_eye_min_height, b.legacy_eye_max_height)
		var from: Vector3 = (
			_crystal.global_position + dir * WorldLayout.CRYSTAL_FOOTPRINT * 1.6 + Vector3.UP * h
		)
		from.y = base + h
		var s: Dictionary = _crystal.surface_toward(from)
		if s.is_empty():
			continue
		var p: Vector3 = s["position"]
		var n: Vector3 = s["normal"]
		_eye_at = p
		_eye_root.global_position = p + n * 1.5
		_eye_open = true
		_eye_age = 0.0
		_eye_root.visible = true
		_eye_player.global_position = p
		_eye_player.stream = SoundTakes.of(OPEN_SFX)
		_eye_player.pitch_scale = _rng.randf_range(1.1, 1.3)
		_eye_player.volume_db = -10.0
		_eye_player.play()
		return true
	return false


func _close_eye() -> void:
	_eye_open = false
	_eye_age = 0.0


func _pop_eye(mult: float) -> void:
	var at: Vector3 = _eye_root.global_position
	_eye_pop = 1.0
	_close_eye()
	_eye_wait = GameState.BALANCE.legacy_eye_respawn_sec
	_eye_burst.global_position = at
	_eye_burst.restart()
	_eye_player.global_position = at
	_eye_player.stream = SoundTakes.of(EYE_SFX)
	_eye_player.pitch_scale = _rng.randf_range(0.95, 1.1)
	_eye_player.volume_db = -2.0
	_eye_player.play()
	Events.crystal_eye_hit.emit(at, mult)
	Events.hint.emit(tr("¡EN EL OJO! x%d") % roundi(mult), Color("#6af5ff"))


## Dirección horizontal del cristal al mago, girada al azar hasta `spread` rad.
func _toward_player(spread: float) -> Vector3:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	var dir := Vector3(0, 0, 1)
	if _player:
		dir = _player.global_position - _crystal.global_position
		dir.y = 0.0
		dir = dir.normalized() if dir.length_squared() > 0.01 else Vector3(0, 0, 1)
	return dir.rotated(Vector3.UP, _rng.randf_range(-spread, spread))


func _process_star(delta: float, active: bool) -> void:
	var every: float = GameState.legacy.value(&"legacy_star", 0.0)
	if active and every > 0.0 and _star_fall < 0.0:
		if _star_wait < 0.0:
			_star_wait = every
		_star_wait -= delta
		if _star_wait <= 0.0:
			_star_wait = every
			_start_star()
	if _star_fall >= 0.0:
		_star_fall += delta / STAR_FALL_SEC
		var k: float = minf(_star_fall, 1.0)
		# Cae acelerando, con la estela detrás.
		var e: float = k * k
		_star_head.global_position = _star_from.lerp(_star_to, e)
		var m: ShaderMaterial = _star_head.material_override
		m.set_shader_parameter("intensity", 1.6)
		for i: int in _star_trail.size():
			var back: float = maxf(0.0, e - 0.035 * float(i + 1))
			_star_trail[i].global_position = _star_from.lerp(_star_to, back)
		if _star_fall >= 1.0:
			_star_fall = -1.0
			_land_star()
	if _beacon > 0.0:
		_beacon = maxf(0.0, _beacon - delta / GameState.BALANCE.legacy_star_beacon_sec)
		var rise: float = clampf((1.0 - _beacon) / 0.04, 0.0, 1.0)
		_pillar_mat.set_shader_parameter("reach", rise)
		_pillar_mat.set_shader_parameter("intensity", minf(1.0, _beacon * 4.0) * 0.7)
		_pillar.visible = _beacon > 0.0


## Empieza a caer una estrella hacia el pie del cristal, del lado del mago.
func _start_star() -> bool:
	var b: BalanceConfig = GameState.BALANCE
	for attempt: int in 6:
		var dir: Vector3 = _toward_player(deg_to_rad(30.0))
		var far: Vector3 = _crystal.global_position + dir * WorldLayout.CRYSTAL_FOOTPRINT * 1.6
		far.y = _crystal.global_position.y + 1.5
		var s: Dictionary = _crystal.surface_toward(far)
		if s.is_empty():
			continue
		var foot: Vector3 = s["position"]
		var land: Vector3 = foot + dir * b.legacy_star_ring_m
		land.y = Valley.ground_height(land.x, land.z)
		_star_to = land
		var side: Vector3 = dir.cross(Vector3.UP) * (30.0 if _rng.randf() < 0.5 else -30.0)
		_star_from = land + Vector3.UP * STAR_HEIGHT + side - dir * 20.0
		_star_fall = 0.0
		_star_root.visible = true
		_star_player.global_position = land
		_star_player.stream = SoundTakes.of(WHISTLE_SFX)
		_star_player.volume_db = 0.0
		_star_player.play()
		return true
	return false


func _land_star() -> void:
	var b: BalanceConfig = GameState.BALANCE
	var at: Vector3 = _star_to
	_star_root.visible = false
	_star_burst.global_position = at + Vector3.UP * 0.5
	_star_burst.restart()
	_star_player.stream = SoundTakes.of(BOOM_SFX)
	_star_player.volume_db = 2.0
	_star_player.play()
	var tier: SpellTier = SPARK.tiers[SPARK.tiers.size() - 1]
	_hd_fx.play(at + Vector3.UP * 0.3, Vector3.UP, tier, true, true, 2.4)
	# Fragmentos dorados (con halo) que valen los últimos segundos de daño del mago.
	var worth: float = maxf(recent_damage(b.legacy_star_worth_sec), b.legacy_star_min_worth)
	for piece: Vector2i in ShardPool.pieces_for(worth):
		_shards.spawn(
			at + Vector3.UP * 0.6,
			Vector3.UP,
			ShardPool.TYPES[piece.x],
			piece.y,
			1.4,
			-1,
			C_STAR_SHARD
		)
	_pillar.global_position = at + Vector3.UP * PILLAR_HEIGHT * 0.5
	_pillar.visible = true
	_beacon = 1.0
	_crystal.flash(0.3)
	Events.shooting_star_landed.emit(at)
	Events.hint.emit(tr("¡UNA ESTRELLA FUGAZ CAYÓ AL PIE DEL CRISTAL!"), Color("#ffdc6b"))


func _build_eye() -> void:
	_eye_root = Node3D.new()
	_eye_root.name = "CrystalEye"
	_eye_root.top_level = true
	_eye_root.visible = false
	add_child(_eye_root)
	_eye_glow = HdFx.quad(GLOW_SHADER, 1.0, 4)
	_eye_glow_mat = _eye_glow.material_override
	_eye_glow_mat.set_shader_parameter("color", C_EYE)
	_eye_glow_mat.set_shader_parameter("rays", 1.4)
	_eye_glow_mat.set_shader_parameter("ray_count", 6.0)
	_eye_glow_mat.set_shader_parameter("falloff", 1.8)
	_eye_glow_mat.set_shader_parameter("cover", 0.35)
	_eye_root.add_child(_eye_glow)
	# Iris: un aro que gira y late alrededor del núcleo (sin sprite: a esta distancia el glifo
	# saldría con píxeles de otro tamaño que el resto).
	_eye_ring = HdFx.quad(RING_SHADER, 1.0, 5)
	_eye_ring_mat = _eye_ring.material_override
	_eye_ring_mat.set_shader_parameter("color", Color(0.4, 1.2, 1.8))
	_eye_ring_mat.set_shader_parameter("intensity", 1.4)
	_eye_ring_mat.set_shader_parameter("progress", 0.35)
	_eye_root.add_child(_eye_ring)
	_eye_light = OmniLight3D.new()
	_eye_light.light_color = Color("#6af5ff")
	_eye_light.omni_range = 9.0
	_eye_light.shadow_enabled = false
	_eye_root.add_child(_eye_light)
	_eye_burst = HdFx.sparks(
		60, 14.0, 0.07, PackedColorArray([C_EYE_CORE, C_EYE, Color(0.3, 0.6, 1.4)])
	)
	_eye_burst.top_level = true
	add_child(_eye_burst)
	_eye_player = AudioStreamPlayer3D.new()
	_eye_player.bus = &"SFX"
	_eye_player.unit_size = 25.0
	_eye_player.max_polyphony = 2
	_eye_player.top_level = true
	add_child(_eye_player)


func _build_star() -> void:
	_star_root = Node3D.new()
	_star_root.name = "ShootingStar"
	_star_root.visible = false
	add_child(_star_root)
	_star_head = _glow(5.0, C_STAR, 1.0, 8.0)
	for i: int in 7:
		var c: Color = C_STAR.lerp(Color(1.6, 0.6, 1.2), float(i) / 6.0)
		_star_trail.append(_glow(4.2 - 0.5 * i, c, 0.0, 6.0))
	_star_burst = HdFx.sparks(
		90, 22.0, 0.1, PackedColorArray([Color(2.4, 2.1, 1.4), C_STAR, Color(1.4, 0.5, 1.2)])
	)
	_star_burst.top_level = true
	add_child(_star_burst)
	_star_player = AudioStreamPlayer3D.new()
	_star_player.bus = &"SFX"
	_star_player.unit_size = 60.0
	_star_player.max_polyphony = 2
	_star_player.top_level = true
	add_child(_star_player)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.6
	cyl.bottom_radius = 1.0
	cyl.height = PILLAR_HEIGHT
	cyl.radial_segments = 12
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	_pillar = MeshInstance3D.new()
	_pillar.name = "StarBeacon"
	_pillar.mesh = cyl
	_pillar_mat = ShaderMaterial.new()
	_pillar_mat.shader = PILLAR_SHADER
	_pillar_mat.render_priority = 3
	_pillar_mat.set_shader_parameter("height", PILLAR_HEIGHT)
	_pillar_mat.set_shader_parameter("color_core", Color(1.0, 0.92, 0.6))
	_pillar_mat.set_shader_parameter("color_edge", Color(1.0, 0.72, 0.25))
	_pillar_mat.set_shader_parameter("color_top", Color(1.0, 0.6, 0.9))
	_pillar.material_override = _pillar_mat
	_pillar.layers = MagicLayer.MAGIC_LAYER
	_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pillar.top_level = true
	_pillar.visible = false
	add_child(_pillar)


func _glow(size: float, col: Color, rays: float, falloff: float) -> MeshInstance3D:
	var q: MeshInstance3D = HdFx.quad(GLOW_SHADER, size, 5)
	q.top_level = true
	var m: ShaderMaterial = q.material_override
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("rays", rays)
	m.set_shader_parameter("ray_count", 5.0)
	m.set_shader_parameter("falloff", falloff * 0.3)
	m.set_shader_parameter("intensity", 1.2)
	_star_root.add_child(q)
	return q
