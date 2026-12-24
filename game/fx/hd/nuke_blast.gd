class_name NukeBlast
extends Node3D
## Estallido de las tres bombas (`ElementDef.NUKE_LEVEL` en adelante): sobre el golpe normal
## del hechizo, una cúpula de energía que lo cubre todo, un anillo que corre por el valle, una
## columna al cielo y un hongo del color del elemento que tarda en deshacerse. Cataclismo
## (13), Extinción (14) y Fin del Mundo (15) son cada vez más grandes. Escucha
## `Events.spell_impacted`; pool de `POOL`, y como mucho uno cada `WAIT` s (los hechizos de
## muchos golpes no apilan hongos).

const DOME_SHADER: Shader = preload("res://fx/hd/nuke_dome.gdshader")
const CLOUD_SHADER: Shader = preload("res://fx/hd/nuke_cloud.gdshader")
const RING_SHADER: Shader = preload("res://fx/hd/hd_ring.gdshader")
const PILLAR_SHADER: Shader = preload("res://fx/hd/hd_pillar.gdshader")
const BOOM_SFX: AudioStream = preload("res://audio/sfx/sfx_nuke_boom_01.ogg")
const BOOM_PITCH: PackedFloat32Array = [1.05, 0.9, 0.74]
const POOL: int = 3
const ART_UNDER_DB: float = -8.0
const WAIT: float = 0.45
## Radio (m) de la cúpula y alto (m) del hongo por nivel (13, 14, 15).
const RADIUS: Array[float] = [20.0, 31.0, 48.0]
const CLOUD: Array[float] = [32.0, 46.0, 64.0]
## Metros que se acerca el hongo al mago, para no quedar medio metido en el cristal.
const CLOUD_AHEAD: float = 15.0
const DOME_SEC: float = 1.15
const CLOUD_SEC: float = 5.5
const RISE_SEC: float = 1.7
const PILLAR_SEC: float = 0.9
const PILLAR_HEIGHT: float = 240.0


class Blast:
	var dome: MeshInstance3D
	var cloud: MeshInstance3D
	var ring: MeshInstance3D
	var pillar: MeshInstance3D
	var light: OmniLight3D
	var age: float = -1.0
	var rank: int = 0


var _blasts: Array[Blast] = []
var _next: int = 0
var _last: float = -10.0


func _ready() -> void:
	top_level = true
	for i: int in POOL:
		var b := Blast.new()
		b.dome = _mesh(DOME_SHADER, 3)
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 40
		ball.rings = 20
		b.dome.mesh = ball
		b.cloud = _mesh(CLOUD_SHADER, 1)
		var q := QuadMesh.new()
		q.size = Vector2(2.0, 1.0)
		q.center_offset = Vector3(0.0, 0.5, 0.0)
		b.cloud.mesh = q
		b.ring = HdFx.quad(RING_SHADER, 2.0, 5)
		b.ring.extra_cull_margin = 200.0
		b.ring.visible = false
		add_child(b.ring)
		b.pillar = _mesh(PILLAR_SHADER, 4)
		var pq := QuadMesh.new()
		pq.size = Vector2.ONE
		b.pillar.mesh = pq
		SpellArt.mat(b.pillar).set_shader_parameter(&"fade_bottom", 0.01)
		SpellArt.mat(b.pillar).set_shader_parameter(&"fade_top", 0.6)
		b.light = OmniLight3D.new()
		b.light.shadow_enabled = false
		b.light.light_energy = 0.0
		b.light.visible = false
		add_child(b.light)
		_blasts.append(b)
	Events.spell_impacted.connect(_on_impacted)
	set_process(false)


func _mesh(shader: Shader, priority: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = priority
	mi.material_override = m
	mi.layers = MagicLayer.MAGIC_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 300.0
	mi.top_level = true
	mi.visible = false
	add_child(mi)
	return mi


func _on_impacted(hit: SpellHit) -> void:
	if hit.warmup or hit.minor or hit.echo or not hit.by_player or hit.recipe == null:
		return
	if hit.level >= ElementDef.NUKE_LEVEL:
		# Las Artes tienen su propio final: la bomba suena por debajo, sin taparlo.
		var under: float = ART_UNDER_DB if hit.recipe.id.begins_with("art_") else 0.0
		blast(hit.position, hit.recipe.circle_color, hit.recipe.circle_hot, hit.level, under)


## Bomba de nivel `level` (13 a 15) en `at`. `db`: cuánto más baja o alta suena.
func blast(at: Vector3, color: Color, hot: Color, level: int, db: float = 0.0) -> void:
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	if now - _last < WAIT:
		return
	_last = now
	var b: Blast = _blasts[_next]
	_next = (_next + 1) % POOL
	b.age = 0.0
	b.rank = clampi(level - ElementDef.NUKE_LEVEL, 0, RADIUS.size() - 1)
	var base: Color = _tame(color)
	var core: Color = _tame(hot)
	b.dome.global_position = at
	b.ring.global_position = at
	b.pillar.global_position = at + Vector3.UP * PILLAR_HEIGHT * 0.48
	b.light.global_position = at + Vector3.UP * 6.0
	var ground := Vector3(at.x, minf(at.y, Valley.ground_height(at.x, at.z) + 30.0), at.z)
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye:
		var near: Vector3 = (eye.global_position - ground) * Vector3(1.0, 0.0, 1.0)
		ground += near.limit_length(minf(CLOUD_AHEAD, near.length() * 0.4))
		ground.y = Valley.ground_height(ground.x, ground.z) - 0.5
	b.cloud.global_position = ground
	for mi: MeshInstance3D in [b.dome, b.cloud, b.ring, b.pillar]:
		mi.visible = true
		SpellArt.mat(mi).set_shader_parameter(&"color", base)
		SpellArt.mat(mi).set_shader_parameter(&"seed", randf() * 10.0)
	for mi: MeshInstance3D in [b.dome, b.cloud]:
		SpellArt.mat(mi).set_shader_parameter(&"hot", core)
	SpellArt.mat(b.pillar).set_shader_parameter(&"color_hot", core)
	SpellArt.mat(b.ring).set_shader_parameter(&"cover", 0.7)
	# El humo tira al color contrario en sombra: se recorta contra el cielo y contra el cristal.
	SpellArt.mat(b.cloud).set_shader_parameter(
		&"smoke", Color(0.13, 0.09, 0.17).lerp(base.darkened(0.8), 0.45)
	)
	b.light.light_color = base
	b.light.omni_range = RADIUS[b.rank] * 2.2
	b.light.visible = true
	AudioDirector.play_sfx(
		BOOM_SFX, 1.0 + float(b.rank) + db, BOOM_PITCH[b.rank], AudioDirector.VALLEY_BUS
	)
	ScreenDistortion.shock(at, RADIUS[b.rank] * 1.6, 1.0, 1.0 + 0.25 * float(b.rank))
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam is CameraRig:
		(cam as CameraRig).add_trauma(1.0)
		(cam as CameraRig).punch_fov(-3.0 - 2.0 * float(b.rank))
	set_process(true)


## El color HDR de la receta sin pasar de 1 (la cúpula y el hongo tiñen, no lavan a blanco).
static func _tame(c: Color) -> Color:
	var top: float = maxf(1.0, maxf(c.r, maxf(c.g, c.b)))
	return Color(c.r / top, c.g / top, c.b / top)


func is_busy() -> bool:
	return is_processing()


func _process(delta: float) -> void:
	var busy: bool = false
	for b: Blast in _blasts:
		if b.age < 0.0:
			continue
		b.age += delta
		_animate(b)
		busy = busy or b.age >= 0.0
	if not busy:
		set_process(false)


func _animate(b: Blast) -> void:
	var flash: float = HdFx.flash_scale
	var r: float = RADIUS[b.rank]
	# Cúpula: se abre de golpe, se frena y se rasga.
	var k: float = clampf(b.age / DOME_SEC, 0.0, 1.0)
	b.dome.visible = k < 1.0
	b.dome.scale = Vector3.ONE * r * maxf(1.0 - pow(1.0 - k, 4.0), 0.02)
	SpellArt.mat(b.dome).set_shader_parameter(&"gone", smoothstep(0.3, 1.0, k))
	SpellArt.mat(b.dome).set_shader_parameter(
		&"energy", lerpf(1.25, 0.8, k) * lerpf(0.6, 1.0, flash)
	)
	b.ring.visible = k < 1.0
	b.ring.scale = Vector3.ONE * r * 1.9
	SpellArt.mat(b.ring).set_shader_parameter(&"progress", k)
	SpellArt.mat(b.ring).set_shader_parameter(&"intensity", 2.0 * flash)
	# Columna de luz al cielo: abre, late y se cierra.
	var pk: float = clampf(b.age / PILLAR_SEC, 0.0, 1.0)
	b.pillar.visible = pk < 1.0
	var width: float = r * 0.5 * smoothstep(0.0, 0.1, pk) * (1.0 - pow(pk, 3.0))
	b.pillar.scale = Vector3(maxf(width, 0.01), PILLAR_HEIGHT, 1.0)
	SpellArt.mat(b.pillar).set_shader_parameter(&"intensity", 1.1 * (1.0 - pk) * flash)
	SpellArt.mat(b.pillar).set_shader_parameter(&"flash", maxf(0.0, 1.0 - pk * 5.0) * 0.4)
	b.light.light_energy = 9.0 * pow(1.0 - clampf(b.age / 1.6, 0.0, 1.0), 2.0) * flash
	# Hongo: sube enseguida, sigue creciendo despacio y se deshace.
	var rise: float = 1.0 - pow(1.0 - clampf(b.age / RISE_SEC, 0.0, 1.0), 2.5)
	var fade: float = smoothstep(CLOUD_SEC * 0.35, CLOUD_SEC, b.age)
	b.cloud.scale = Vector3.ONE * CLOUD[b.rank] * (0.9 + 0.14 * b.age / CLOUD_SEC)
	SpellArt.mat(b.cloud).set_shader_parameter(&"grow", rise)
	SpellArt.mat(b.cloud).set_shader_parameter(&"gone", fade)
	SpellArt.mat(b.cloud).set_shader_parameter(&"heat", exp(-b.age * 0.75))
	if b.age >= CLOUD_SEC:
		b.age = -1.0
		b.light.visible = false
		b.cloud.visible = false


func warm_up(at: Vector3) -> void:
	var b: Blast = _blasts[0]
	for mi: MeshInstance3D in [b.dome, b.cloud, b.ring, b.pillar]:
		mi.global_position = at
		mi.scale = Vector3.ONE * 0.5
		mi.visible = true
	get_tree().create_timer(0.4).timeout.connect(
		func() -> void:
			if b.age < 0.0:
				for mi: MeshInstance3D in [b.dome, b.cloud, b.ring, b.pillar]:
					mi.visible = false
	)
