class_name FireballFlight
extends Node3D
## La Bola de Fuego en vuelo (`SpellVisualDef.fireball_flight`), hija de un `SparkProjectile`:
## lo que hace que se lea como una bola de fuego y no como una gota plana.
## - Cuerpo en 3D (modelado en Blender, ver `SpellModel`): un núcleo que hierve dentro de una piel
##   de lenguas de fuego que giran y se escapan hacia atrás de la trayectoria.
## - Halo que tiñe el fondo (no lo quema a blanco) y luz cálida sobre el cristal (`FireGlow`).
## - Cola de cometa: bocanadas de fuego soltadas en el mundo (`hd_fire_puff.gdshader`) que se
##   enfrían de amarillo a rojo y acaban en una voluta de humo; las de cerca se ven más grandes.
## Con el nivel (0..1) es más grande, más caliente y más rabiosa; el color sale de la rampa del
## hechizo (el Eco de Fuego, rosa y violeta). Todo se crea una vez y se reutiliza.

const PUFF_SHADER: Shader = preload("res://fx/hd/hd_fire_puff.gdshader")
## Tamaño del halo respecto al cuerpo.
const GLOW_SIZE: float = 2.6
## Radio de la bola respecto a medio cuerpo.
const BODY_RADIUS: float = 0.34
## Vueltas por segundo sobre la trayectoria.
const SPIN: float = 0.7
## Metros en los que la bola se vuelve de "lenguas hacia arriba" (en las manos) a su trayectoria.
const TURN_IN: float = 5.0
## Lo que dura la llegada (se hincha y se deshace antes de que lo tape el estallido).
const RELEASE_SEC: float = 0.16
## Lo que tarda en apagarse la cola tras la llegada (el proyectil espera antes de volver al pool).
const TAIL_SEC: float = 0.5
## Distancia (m) al blanco a la que su luz empieza a teñir el cristal.
const GLOW_FROM: float = 26.0
## Cuánto crece la bola de nivel 1 a nivel 10.
const LEVEL_GROWTH: float = 0.35
## Cuerpo respecto al orbe de la mano (las lenguas y la corona lo agrandan).
const BODY_SCALE: float = 0.8
## Tamaño extra al salir de las manos para empalmar con la bola que había entre ellas (que lleva
## lenguas y destellos alrededor); se pierde al alejarse.
const HAND_MATCH: float = 1.8
## Tamaño extra lejos (a 50 m del cristal, sin él, la bola de nivel 1 llegaba como un punto).
const FAR_SCALE: float = 1.25

var _ball: Node3D
## Núcleo y piel, siempre mirando hacia donde va (la bola, sólo su escala).
var _body: Node3D
var _glow_mat: ShaderMaterial
## Materiales del núcleo y de la piel (se configuran igual).
var _mats: Array[ShaderMaterial] = []
var _puffs: GPUParticles3D
var _puff_pm: ParticleProcessMaterial
var _puff_mat: ShaderMaterial
var _base: float = 1.0
var _level: float = 0.0
var _color := Color(1.0, 0.5, 0.2)
var _glow_on: bool = false
var _puff_size: float = 0.0
var _release_t: float = -1.0
var _spin: float = 0.0


func _ready() -> void:
	_ball = Node3D.new()
	_ball.name = "Ball"
	add_child(_ball)
	var glow: MeshInstance3D = HdFx.quad(HdFx.GLOW_SHADER, GLOW_SIZE, 3)
	glow.name = "Glow"
	_glow_mat = glow.material_override
	_glow_mat.set_shader_parameter("falloff", 2.6)
	# Tiñe en vez de sumar: sobre el cielo y el cristal claros, un halo aditivo se lavaba a blanco.
	_glow_mat.set_shader_parameter("cover", 0.6)
	_ball.add_child(glow)
	_body = Node3D.new()
	_body.name = "Body"
	_ball.add_child(_body)
	for part: String in ["Core", "Shell"]:
		var mi: MeshInstance3D = SpellModel.flame(&"fireball", part, 5 if part == "Core" else 6)
		mi.name = part
		mi.scale = Vector3.ONE * BODY_RADIUS * 0.5
		_body.add_child(mi)
		_mats.append(mi.material_override as ShaderMaterial)
	_build_puffs()
	visible = false
	set_process(false)


## Colores del hechizo (la rampa del núcleo) y su luz.
func setup(def: SpellVisualDef) -> void:
	var ramp: GradientTexture1D = HdFx.smooth_ramp(def.core_ramp)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("ramp", ramp)
	_puff_mat.set_shader_parameter("ramp", ramp)
	_color = def.light_color
	_glow_mat.set_shader_parameter("color", def.light_color)
	# El humo, del color más frío de la rampa, apagado: gris rojizo (o violeta en el Eco).
	var cold: Color = def.core_ramp.sample(1.0)
	_puff_mat.set_shader_parameter(
		"smoke_color", Color(cold.r * 0.35 + 0.1, cold.g * 0.35 + 0.08, cold.b * 0.35 + 0.09)
	)


## Sale de la mano: `size` es el diámetro del cuerpo (m) a escala 1; `level` 0..1.
func launch(size: float, level: float) -> void:
	_base = size * BODY_SCALE
	_level = level
	_release_t = -1.0
	var seed_f: float = randf() * 10.0
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("seed", seed_f)
		m.set_shader_parameter("heat", level)
		m.set_shader_parameter("speed", lerpf(1.0, 1.6, level))
		m.set_shader_parameter("burst", 0.0)
		m.set_shader_parameter("intensity", lerpf(1.0, 1.1, level))
	_puff_mat.set_shader_parameter("heat", level)
	_glow_mat.set_shader_parameter("intensity", lerpf(0.22, 0.36, level))
	_puffs.amount_ratio = lerpf(0.6, 1.0, level)
	_puffs.emitting = false
	_ball.visible = true
	_body.basis = SpellModel.aim(Vector3.DOWN)
	_ball.scale = Vector3.ONE * size
	visible = true
	# Sólo procesa la llegada (ver `release`).
	set_process(false)


## Escala en vuelo (la que tendría el orbe: igual en la mano y crece al alejarse).
func set_view_scale(s: float, final_scale: float) -> void:
	# Con el nivel, hasta un tercio más grande.
	var lv: float = 1.0 + _level * LEVEL_GROWTH
	# Sale del tamaño de la bola de las manos (sin el salto al soltar) y se ajusta a su tamaño de
	# vuelo mientras se aleja.
	var far: float = smoothstep(1.0, maxf(final_scale * 0.5, 1.5), s)
	_ball.scale = Vector3.ONE * _base * s * lerpf(HAND_MATCH, lv * FAR_SCALE, far)
	# Las bocanadas nacen casi del tamaño de la bola ya lejos y menguan: la cola se afila.
	var puff: float = _base * final_scale * lv * FAR_SCALE * BODY_RADIUS * 2.0
	# Sólo si cambia (al salir de la mano): tocar el material cada fotograma lo rehace.
	if absf(puff - _puff_size) > _puff_size * 0.02:
		_puff_size = puff
		_puff_pm.scale_min = puff * 0.4
		_puff_pm.scale_max = puff * 0.6


## Vuela hacia `dir` (unitario, en el mundo), a `dist` metros de donde salió: las lenguas quedan
## detrás y se alargan al coger velocidad.
func fly(dir: Vector3, dist: float, delta: float) -> void:
	_spin = wrapf(_spin + TAU * SPIN * delta * (1.0 + _level), 0.0, TAU)
	var k: float = smoothstep(0.0, TURN_IN, dist)
	# Una pizca hacia arriba: casi siempre se aleja de frente y así se le ven las lenguas por
	# debajo, hacia la mano, en vez de quedar todas detrás.
	var head: Vector3 = Vector3.DOWN.slerp((dir + Vector3.UP * 0.35).normalized(), k)
	_body.basis = SpellModel.aim(head) * Basis(Vector3.BACK, _spin)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("stretch", lerpf(0.9, lerpf(1.5, 2.0, _level), k))


## Cola de cometa: bocanadas mientras vuela lejos del origen `from`. Salen hacia atrás y, en el
## plano de la pantalla, hacia donde se ve el origen: casi siempre se aleja de frente (de la mano
## a la mira) y así la cola cae hacia la mano en vez de quedarse escondida detrás de la bola.
func set_tail(on: bool, from: Vector3) -> void:
	if on and not _puffs.emitting:
		var back: Vector3 = (from - global_position).normalized()
		var cam: Camera3D = get_viewport().get_camera_3d()
		var fwd: Vector3 = -cam.global_basis.z if cam else Vector3.FORWARD
		var side: Vector3 = back - fwd * back.dot(fwd)
		if side.length_squared() > 0.000001:
			side = side.normalized()
		_puff_pm.direction = (back + side).normalized()
	_puffs.emitting = on


## Luz cálida en el cristal: crece al acercarse a `target`.
func glow_crystal(target: Vector3) -> void:
	var d: float = global_position.distance_to(target)
	var k: float = 1.0 - smoothstep(2.0, GLOW_FROM, d)
	# Unos 12 m de radio a nivel 1 (el cristal mide ~135 m): con menos, la mancha naranja quedaba
	# escondida detrás de la propia bola y no se veía.
	var radius: float = _base * lerpf(28.0, 40.0, _level)
	FireGlow.put(self, global_position, radius, _color, k * lerpf(0.85, 1.0, _level))
	_glow_on = true


## Llega al blanco: se hincha y se deshace (el estallido lo pone `HdImpact`).
func release() -> void:
	_puffs.emitting = false
	_release_t = 0.0
	_glow_off()
	set_process(true)


func stop() -> void:
	_puffs.emitting = false
	_ball.visible = false
	_release_t = -1.0
	_glow_off()
	visible = false
	set_process(false)


func _exit_tree() -> void:
	# Al reiniciar la escena con la bola en vuelo, el cristal nuevo no debe quedarse naranja.
	_glow_off()


func _process(delta: float) -> void:
	if _release_t < 0.0:
		return
	_release_t += delta
	var k: float = clampf(_release_t / RELEASE_SEC, 0.0, 1.0)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("burst", k)
	_glow_mat.set_shader_parameter("intensity", lerpf(0.5, 0.0, k) * (1.0 + _level))
	if k >= 1.0:
		_ball.visible = false
		_release_t = -1.0
		set_process(false)


func _glow_off() -> void:
	if _glow_on:
		FireGlow.clear(self)
		_glow_on = false


func _build_puffs() -> void:
	_puffs = GPUParticles3D.new()
	_puffs.name = "Tail"
	_puffs.amount = 72
	_puffs.lifetime = 0.38
	_puffs.local_coords = false
	_puffs.emitting = false
	_puffs.fixed_fps = 0
	_puffs.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	_puffs.layers = MagicLayer.MAGIC_LAYER
	_puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_puffs.visibility_aabb = AABB(Vector3(-80, -80, -80), Vector3(160, 160, 160))
	_puff_pm = ParticleProcessMaterial.new()
	_puff_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_puff_pm.emission_sphere_radius = 0.25
	_puff_pm.direction = Vector3.BACK
	_puff_pm.spread = 30.0
	_puff_pm.initial_velocity_min = 5.0
	_puff_pm.initial_velocity_max = 9.0
	# El calor sube: la cola se curva un poco hacia arriba.
	_puff_pm.gravity = Vector3(0.0, 2.5, 0.0)
	_puff_pm.damping_min = 1.0
	_puff_pm.damping_max = 3.0
	# El ángulo al azar hace de semilla del ruido de cada bocanada (CUSTOM.x).
	_puff_pm.angle_min = -180.0
	_puff_pm.angle_max = 180.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.85))
	curve.add_point(Vector2(0.15, 1.0))
	curve.add_point(Vector2(1.0, 0.3))
	var ct := CurveTexture.new()
	ct.curve = curve
	_puff_pm.scale_curve = ct
	_puffs.process_material = _puff_pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_puff_mat = ShaderMaterial.new()
	_puff_mat.shader = PUFF_SHADER
	_puff_mat.render_priority = 2
	q.material = _puff_mat
	_puffs.draw_pass_1 = q
	add_child(_puffs)
