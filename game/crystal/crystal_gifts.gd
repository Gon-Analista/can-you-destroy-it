class_name CrystalGifts
extends Node3D
## Los Dones del Renacer que viven en el cristal (`LegacyPerk`, grupo GIFT). No son números: cada
## uno cambia a qué apuntas o adónde corres.
##
## - **Racha ardiente** (`legacy_fury`): el daño sube con la racha (`Legacy.fury_mult`).
## - **Estrella fugaz** (`legacy_star`): cada tanto cae una estrella del cielo junto al pie del
##   cristal, revienta y deja un montón de fragmentos dorados que valen los últimos segundos de
##   daño del mago.
## Los números viven en `BalanceConfig` (grupo "Renacer") y en los `.tres` de `data/legacy/`.

const GLOW_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
const WHISTLE_SFX: AudioStream = preload("res://audio/sfx/sfx_meteor_whistle_01.ogg")
const BOOM_SFX: AudioStream = preload("res://audio/sfx/sfx_meteor_boom_01.ogg")
const SPARK: ElementDef = preload("res://data/elements/spark.tres")
const C_STAR := Color(2.2, 1.7, 0.7)
const C_STAR_SHARD := Color(1.0, 0.8, 0.3, 1.0)
## Alto desde el que cae la estrella (m) y lo que tarda en caer (s).
const STAR_HEIGHT: float = 95.0
const STAR_FALL_SEC: float = 1.5
## Cubos de 1 s del daño del mago (para lo que vale la estrella).
const DAMAGE_BUCKETS: int = 64

var _crystal: MotherCrystal
var _shards: ShardPool
var _hd_fx: HdImpact
var _rng := RandomNumberGenerator.new()
var _player: Node3D

# Estrella fugaz.
var _star_root: Node3D
var _star_head: MeshInstance3D
var _star_trail: Array[MeshInstance3D] = []
var _star_burst: GPUParticles3D
var _star_player: AudioStreamPlayer3D
var _star_wait: float = -1.0
var _star_fall: float = -1.0
var _star_from := Vector3.ZERO
var _star_to := Vector3.ZERO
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
	_build_star()
	Events.crystal_hit.connect(_on_crystal_hit)


## Antes de cavar: la Racha ardiente cambia el golpe (sólo los del mago).
func apply(hit: SpellHit) -> void:
	if not hit.by_player or hit.warmup:
		return
	var legacy: Legacy = GameState.legacy
	var mult: float = legacy.fury_mult(hit.streak, GameState.BALANCE.legacy_fury_full_streak)
	if not hit.minor and mult > 1.0:
		hit.damage = roundi(float(hit.damage) * mult)


func _on_crystal_hit(removed: int, _at: Vector3) -> void:
	_damage[_bucket] += float(removed)


## Daño del mago de los últimos `sec` segundos.
func recent_damage(sec: float) -> float:
	var n: int = clampi(ceili(sec), 1, DAMAGE_BUCKETS)
	var sum: float = 0.0
	for k: int in n:
		sum += _damage[posmod(_bucket - k, DAMAGE_BUCKETS)]
	return sum


## Hace caer una Estrella fugaz ya (pruebas y capturas). False si no hay dónde.
func drop_star_now() -> bool:
	return _start_star()


func _process(delta: float) -> void:
	_bucket_t += delta
	if _bucket_t >= 1.0:
		_bucket_t -= 1.0
		_bucket = (_bucket + 1) % DAMAGE_BUCKETS
		_damage[_bucket] = 0.0
	var prog: Progression = GameState.progression
	var active: bool = prog.hut_door_open and not prog.game_complete
	_process_star(delta, active)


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
	_crystal.flash(0.3)
	Events.shooting_star_landed.emit(at)
	Events.hint.emit(tr("¡UNA ESTRELLA FUGAZ CAYÓ AL PIE DEL CRISTAL!"), Color("#ffdc6b"))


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
