class_name SpellAftermath
extends Node3D
## Lo que queda tras el golpe de un combinado cargado (pool fijo, nada se instancia en caliente):
##
## - **Cascotes que se levantan**: trozos del cristal (los de la capa golpeada) que salen del
##   cráter, se quedan flotando girando como levitados por la magia y después caen y se deshacen.
## - **El elemento se queda ardiendo**: lenguas de su forma (`hd_fire.gdshader`, `style` de
##   `ImpactStyle`: fuego, arcano, hielo, rayo o viento) repartidas alrededor del golpe unos
##   segundos; la tierra deja sólo polvo y cascotes.
## - **Columna de polvo o humo** que sigue saliendo un rato.
##
## Sólo se ve: no hace daño ni suelta fragmentos. Crece con lo cargado (`SpellHit.fx_scale`).

const SLOTS: int = 3
const DEBRIS: int = 10
const FLAMES: int = 7
## Duración de todo (s) y momento en que los cascotes dejan de flotar y caen.
const LIFE: float = 4.6
const FLOAT_SEC: float = 2.2
## `fx_scale` mínimo (combinado algo cargado) para dejar secuelas.
const MIN_FX: float = 1.2
const ROCK_STYLE: int = 4

var _roots: Array[Node3D] = []
var _debris: Array[Array] = []
var _flames: Array[Array] = []
var _smoke: Array[GPUParticles3D] = []
## Por cascote: velocidad, giro y tamaño (planos, SLOTS * DEBRIS).
var _vel: PackedVector3Array = []
var _spin: PackedVector3Array = []
var _scale: PackedFloat32Array = []
var _flame_size: PackedFloat32Array = []
var _age: PackedFloat32Array = []
var _k: PackedFloat32Array = []
## Estilo de cada hueco (`ImpactStyle`): el fuego calienta el aire (`ScreenDistortion.heat`).
var _style: PackedInt32Array = [0, 0, 0]
var _next: int = 0
var _cast_pending: bool = false
var _fire_ramp: Gradient


func _ready() -> void:
	_fire_ramp = Gradient.new()
	_fire_ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 1.0])
	_fire_ramp.colors = PackedColorArray(
		[Color(2.0, 1.8, 1.2), Color(1.4, 0.8, 0.2), Color(0.9, 0.3, 0.06), Color(0.4, 0.06, 0.03)]
	)
	for i: int in SLOTS:
		var root := Node3D.new()
		root.name = "Aftermath%d" % i
		root.top_level = true
		root.visible = false
		add_child(root)
		_roots.append(root)
		var debris: Array[MeshInstance3D] = []
		for d: int in DEBRIS:
			var mi := MeshInstance3D.new()
			mi.top_level = true
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			root.add_child(mi)
			debris.append(mi)
			_vel.append(Vector3.ZERO)
			_spin.append(Vector3.ZERO)
			_scale.append(1.0)
		_debris.append(debris)
		var flames: Array[MeshInstance3D] = []
		for f: int in FLAMES:
			var q: MeshInstance3D = HdFx.quad(HdFx.FIRE_SHADER, 1.0, 5)
			q.top_level = true
			var m: ShaderMaterial = q.material_override
			m.set_shader_parameter("seed", randf() * 10.0)
			m.set_shader_parameter("turbulence", 0.55)
			m.set_shader_parameter("flow_strength", 2.0)
			m.set_shader_parameter("speed", 2.2)
			m.set_shader_parameter("ball", 0.2)
			root.add_child(q)
			flames.append(q)
			_flame_size.append(1.0)
		_flames.append(flames)
		var smoke: GPUParticles3D = HdFx.smoke(24, 3.0, Color(0.5, 0.46, 0.5))
		smoke.one_shot = false
		smoke.explosiveness = 0.0
		smoke.lifetime = 2.4
		smoke.emitting = false
		root.add_child(smoke)
		_smoke.append(smoke)
		_age.append(-1.0)
		_k.append(0.0)
	var events: Node = get_node_or_null(^"/root/Events")
	if events:
		events.connect(&"spell_impacted", _on_impacted)
		events.connect(&"spell_cast", _on_cast)
	set_process(false)


func _on_cast(_tier: SpellTier, side: int) -> void:
	if side >= 2:
		_cast_pending = true


func _on_impacted(hit: SpellHit) -> void:
	if hit.warmup or hit.echo or not hit.by_player or hit.recipe == null:
		return
	if hit.minor and not _cast_pending:
		return
	_cast_pending = false
	if hit.fx_scale < MIN_FX:
		return
	play(hit, ImpactStyle.of(hit))


## Secuelas de `hit` con la forma del elemento `style` (`ImpactStyle`).
func play(hit: SpellHit, style: int) -> void:
	var i: int = _next
	_next = (_next + 1) % SLOTS
	var s: float = clampf((hit.fx_scale - 1.0) / 0.8, 0.0, 1.0)
	var size: float = clampf(
		(hit.tier.crack_radius if hit.tier else 1.0) * hit.fx_scale * hit.size * 1.5, 2.0, 10.0
	)
	_k[i] = size
	_age[i] = 0.0
	var root: Node3D = _roots[i]
	root.visible = true
	var n: Vector3 = hit.normal.normalized() if hit.normal.length_squared() > 0.01 else Vector3.UP
	var t1: Vector3 = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var t2: Vector3 = n.cross(t1)
	root.global_position = hit.position
	_play_debris(i, hit, n, t1, t2, size, s)
	_style[i] = style
	_play_flames(i, hit, style, n, t1, t2, size)
	var smoke: GPUParticles3D = _smoke[i]
	smoke.global_position = hit.position + n * size * 0.4
	HdFx.set_smoke_size(smoke, size * 1.4)
	var pm: ParticleProcessMaterial = smoke.process_material
	pm.emission_sphere_radius = size * 0.5
	var dust: Color = (
		Color(0.55, 0.45, 0.36)
		if style == ROCK_STYLE
		else (Color(0.3, 0.27, 0.3) if style == 0 else Color(0.78, 0.8, 0.88))
	)
	pm.color_ramp = HdFx.color_ramp(PackedColorArray([Color(dust, 0.0), Color(dust, 0.25), dust]))
	smoke.restart()
	smoke.emitting = true
	set_process(true)


func _play_debris(
	i: int, hit: SpellHit, n: Vector3, t1: Vector3, t2: Vector3, size: float, s: float
) -> void:
	var pool: ShardPool = get_tree().get_first_node_in_group(&"shard_pool") as ShardPool
	var count: int = roundi(lerpf(5.0, float(DEBRIS), s))
	for d: int in DEBRIS:
		var mi: MeshInstance3D = _debris[i][d]
		var j: int = i * DEBRIS + d
		if pool == null or d >= count:
			mi.visible = false
			continue
		mi.mesh = pool.debris_mesh(d)
		mi.material_override = pool.debris_material(hit.layer)
		mi.visible = true
		var a: float = randf() * TAU
		var side: Vector3 = (t1 * cos(a) + t2 * sin(a)) * randf_range(0.2, 0.9) * size
		mi.global_position = hit.position + n * 0.6 + side * 0.4
		mi.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		_vel[j] = (
			n * randf_range(6.0, 11.0) * (0.6 + 0.2 * size)
			+ side * 1.4
			+ Vector3.UP * randf_range(5.0, 9.0)
		)
		_spin[j] = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
		_scale[j] = randf_range(0.6, 1.3) * (0.8 + 0.3 * size)
		mi.scale = Vector3.ONE * _scale[j]


func _play_flames(
	i: int, hit: SpellHit, style: int, n: Vector3, t1: Vector3, t2: Vector3, size: float
) -> void:
	var ramp: Gradient = hit.tier.trail_ramp if hit.tier and hit.tier.trail_ramp else _fire_ramp
	if style == 0:
		ramp = _fire_ramp
	for f: int in FLAMES:
		var q: MeshInstance3D = _flames[i][f]
		if style == ROCK_STYLE:
			q.visible = false
			continue
		q.visible = true
		var a: float = TAU * float(f) / float(FLAMES) + randf_range(-0.3, 0.3)
		var r: float = size * randf_range(0.5, 1.3) if f > 0 else 0.0
		var h: float = size * randf_range(1.0, 1.8)
		_flame_size[i * FLAMES + f] = h
		q.global_position = hit.position + (t1 * cos(a) + t2 * sin(a)) * r + n * h * 0.35
		q.scale = Vector3.ONE * 0.01
		var m: ShaderMaterial = q.material_override
		m.set_shader_parameter("ramp", HdFx.smooth_ramp(ramp))
		m.set_shader_parameter("style", style)
		m.set_shader_parameter("fade", 0.0)


func _process(delta: float) -> void:
	var busy: bool = false
	for i: int in SLOTS:
		if _age[i] < 0.0:
			continue
		busy = true
		_age[i] += delta
		var age: float = _age[i]
		if age >= LIFE:
			_age[i] = -1.0
			_roots[i].visible = false
			_smoke[i].emitting = false
			continue
		if age > 2.6:
			_smoke[i].emitting = false
		_step_debris(i, age, delta)
		# El elemento arde: crece en 0,25 s, se sostiene y se apaga en el último segundo y medio.
		var grow: float = smoothstep(0.0, 0.25, age)
		var fade: float = grow * (1.0 - smoothstep(LIFE - 1.5, LIFE, age))
		for f: int in FLAMES:
			var q: MeshInstance3D = _flames[i][f]
			if not q.visible:
				continue
			var h: float = _flame_size[i * FLAMES + f]
			var flicker: float = 0.85 + 0.15 * sin(age * 9.0 + float(f) * 1.7)
			q.scale = Vector3.ONE * maxf(h * grow * flicker * (0.6 + 0.4 * fade), 0.01)
			(q.material_override as ShaderMaterial).set_shader_parameter("fade", fade)
		if _style[i] == ImpactStyle.FIRE:
			ScreenDistortion.heat(_roots[i].global_position, 3.0 * _k[i], 0.8 * fade)
	if not busy:
		set_process(false)


## Los cascotes salen disparados, frenan y flotan girando (levitados) y luego caen y se encogen.
func _step_debris(i: int, age: float, delta: float) -> void:
	for d: int in DEBRIS:
		var mi: MeshInstance3D = _debris[i][d]
		if not mi.visible:
			continue
		var j: int = i * DEBRIS + d
		var v: Vector3 = _vel[j]
		if age < FLOAT_SEC:
			# Frenan en seco y suben despacio, como si la magia los sostuviera.
			v = v * exp(-2.6 * delta) + Vector3.UP * 1.5 * delta
		else:
			v += Vector3(0.0, -22.0, 0.0) * delta
		_vel[j] = v
		mi.global_position += v * delta
		mi.rotation += _spin[j] * delta * (0.5 if age < FLOAT_SEC else 1.4)
		var shrink: float = 1.0 - smoothstep(LIFE - 1.2, LIFE - 0.2, age)
		mi.scale = Vector3.ONE * maxf(_scale[j] * shrink, 0.001)
		if shrink <= 0.0:
			mi.visible = false
