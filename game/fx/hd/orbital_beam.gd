class_name OrbitalBeam
extends Node3D
## El Cañón Orbital (capa de magia HD): un láser fino de puntería baja del cielo sobre el blanco
## y, cuando llega el golpe (`delay`), un haz enorme lo arrasa: núcleo blanco, cuerpo del color
## del hechizo y un halo ancho, que se ensancha de golpe, late y se cierra. Mira a la cámara
## girando sólo en vertical (`hd_pillar.gdshader`). Lo que hace daño es el golpe del hechizo, que
## cae a la vez (`SpellDelivery.deliver_sky`); esto es lo que se ve.

const SHADER: Shader = preload("res://fx/hd/hd_pillar.gdshader")
## Altura (m) de la que baja el haz: tan alto que se pierde en el cielo.
const HEIGHT: float = 160.0
## Lo que dura el haz grande (s) y lo que tarda en abrirse y en cerrarse.
const BEAM_SEC: float = 0.95
const OPEN_SEC: float = 0.07
const CLOSE_SEC: float = 0.3

var _laser: MeshInstance3D
var _beam: MeshInstance3D
var _halo: MeshInstance3D
var _t: float = -1.0
var _delay: float = 0.4
var _power: float = 1.0
var _shook: bool = false


func _ready() -> void:
	_laser = _make(1)
	_halo = _make(2)
	_beam = _make(3)
	set_process(false)


func _make(priority: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mi.mesh = q
	mi.layers = MagicLayer.MAGIC_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = HEIGHT
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = priority
	m.set_shader_parameter("seed", randf() * 10.0)
	m.set_shader_parameter("fade_bottom", 0.004)
	m.set_shader_parameter("fade_top", 0.5)
	mi.material_override = m
	mi.visible = false
	mi.top_level = true
	add_child(mi)
	return mi


## Dispara sobre `target`: láser de puntería `delay` s y luego el haz. `power`: `fx_scale` del
## golpe (1 sin cargar, ~2 cargado a tope en nivel alto).
func fire(target: Vector3, col: Color, hot: Color, power: float, delay: float) -> void:
	_t = 0.0
	_delay = maxf(delay, 0.05)
	_power = clampf(power, 1.0, 2.5)
	_shook = false
	var mid: Vector3 = target + Vector3.UP * (HEIGHT * 0.5 - 1.0)
	for mi: MeshInstance3D in [_laser, _beam, _halo]:
		mi.global_position = mid
		mi.visible = mi == _laser
		var m: ShaderMaterial = mi.material_override
		m.set_shader_parameter("color", col)
		m.set_shader_parameter("color_hot", hot)
		m.set_shader_parameter("flash", 0.0)
	_laser.scale = Vector3(0.35 * _power, HEIGHT, 1.0)
	set_process(true)


func is_firing() -> bool:
	return _t >= 0.0


func _process(delta: float) -> void:
	_t += delta
	var flash: float = HdFx.flash_scale
	if _t < _delay:
		# Puntería: un láser fino que se enciende y tiembla.
		var a: float = _t / _delay
		(_laser.material_override as ShaderMaterial).set_shader_parameter(
			"intensity", (0.5 + 1.2 * a) * flash
		)
		return
	var bt: float = _t - _delay
	if not _shook:
		_shook = true
		_laser.visible = false
		_beam.visible = true
		_halo.visible = true
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam is CameraRig:
			(cam as CameraRig).add_trauma(0.45 + 0.25 * _power)
	if bt >= BEAM_SEC:
		_beam.visible = false
		_halo.visible = false
		_t = -1.0
		set_process(false)
		return
	var open: float = smoothstep(0.0, OPEN_SEC, bt)
	var close: float = 1.0 - smoothstep(BEAM_SEC - CLOSE_SEC, BEAM_SEC, bt)
	var pulse: float = 1.0 + 0.08 * sin(bt * 40.0)
	var w: float = (2.4 + 1.6 * _power) * open * pulse * lerpf(0.15, 1.0, close)
	_beam.scale = Vector3(maxf(w, 0.01), HEIGHT, 1.0)
	_halo.scale = Vector3(maxf(w * 1.8, 0.01), HEIGHT, 1.0)
	var burst: float = maxf(0.0, 1.0 - bt / 0.12)
	var bm: ShaderMaterial = _beam.material_override
	bm.set_shader_parameter("intensity", (1.1 + burst * 0.7) * close * flash)
	bm.set_shader_parameter("flash", burst * 0.35)
	(_halo.material_override as ShaderMaterial).set_shader_parameter(
		"intensity", 0.22 * close * flash
	)
