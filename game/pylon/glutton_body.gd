class_name GluttonBody
extends Node3D
## El cuerpo del Tragón: una bola blandita, medio hámster (`tools/blender/glutton.py`), con toda su
## animación por código (como los bichos, `Critter`). La cabeza no se parte: la sonrisa se abre
## y con ella se estira toda la cara (`_bend`): baja la mandíbula, sube el hocico con la nariz y se
## apartan los mofletes y los ojos. Al masticar se le hinchan los mofletes. La panza
## transparente chapotea y el trasero da un respingo cada vez que suelta maná. No sabe nada de la
## bolsa ni del maná: `CrystalGlutton` le dice qué hacer.
## Delante es -Z y el origen está a ras del suelo.

const MODEL: PackedScene = preload("res://pylon/models/glutton.glb")
const SKIN_SHADER: Shader = preload("res://pylon/glutton_skin.gdshader")
const TOON_SHADER: Shader = preload("res://critters/critter_toon.gdshader")
const INSIDE_SHADER: Shader = preload("res://pylon/glutton_belly_inside.gdshader")
const EYE_SHADER: Shader = preload("res://pylon/glutton_eye.gdshader")
const LIP_SHADER: Shader = preload("res://pylon/glutton_lip.gdshader")
const MOUTH_SHADER: Shader = preload("res://pylon/glutton_mouth.gdshader")
const SHELL_SHADER: Shader = preload("res://pylon/glutton_belly_shell.gdshader")
## Medidas del modelo (m), las mismas que en `tools/blender/glutton.py`.
const BELLY_CENTER := Vector3(0.0, 1.12, -0.72)
const BELLY_RADII := Vector3(1.5, 0.98, 1.42)
const HEAD_CENTER := Vector3(0.0, 2.95, -0.1)
const HEAD_RADII := Vector3(1.78, 1.5, 1.66)
const BASE_CENTER := Vector3(0.0, 1.45, 0.1)
const BASE_RADII := Vector3(2.05, 1.5, 1.92)
const SHOULDER := Vector3(1.62, 2.0, -0.85)
const CHEEK := Vector3(0.98, 2.42, -1.18)
const EAR := Vector3(1.12, 3.98, 0.0)
const TAIL := Vector3(0.0, 2.02, 1.86)
## Sitio de los ojos y la nariz en la cara (grados: hacia el lado y hacia arriba).
const EYE_AT := Vector2(27.0, 8.0)
const NOSE_AT := Vector2(0.0, 0.0)
const EYE_R: float = 0.33
## Mira al cristal y muchas horas le da el sol por detrás: con esto no se apaga su color.
const SELF_LIGHT: float = 0.5
const VIVID: float = 1.35
## Por donde entran los cristales.
const MOUTH := Vector3(0.0, 2.72, -1.35)
## Centro de la boca de saludar y de la boca al máximo, y lo que se abre como mucho (media altura,
## m).
const MOUTH_SMALL := Vector3(0.0, 2.56, -1.6)
const MOUTH_WIDE := Vector3(0.0, 2.72, -1.45)
const OPEN_MAX: float = 0.85

## Hacia dónde mira (mundo) y si está despierto (con los ojos bien abiertos).
var look_at_point := Vector3.ZERO
var awake: bool = false
## Cuánto quiere abrir la boca (media altura, m) y lo llena que tiene la panza (0..1).
var mouth_open: float = 0.0
var fullness: float = 0.0
## Da palmaditas de ganas (ve venir comida).
var eager: bool = false

var _squash: Node3D
var _toon: ShaderMaterial
var _mouth: MeshInstance3D
var _mouth_mat: ShaderMaterial
var _lip: ShaderMaterial
var _smile: MeshInstance3D
var _nose: MeshInstance3D
var _tail: MeshInstance3D
var _cheeks: Array[MeshInstance3D] = []
var _ears: Array[MeshInstance3D] = []
var _belly: Array[MeshInstance3D] = []
var _arms: Array[MeshInstance3D] = []
var _skin: ShaderMaterial
var _inside: ShaderMaterial
var _shell: ShaderMaterial
var _eyes: Array[Node3D] = []
var _balls: Array[MeshInstance3D] = []
var _winks: Array[MeshInstance3D] = []
## Hacia dónde se le van los ojos (grados sobre la cara), con muelle.
var _gaze := Vector2.ZERO
var _gaze_v := Vector2.ZERO
var _gape: float = 0.0
var _gape_v: float = 0.0
var _shut_t: float = 0.0
## Muelle vertical (aplastarse y estirarse) y de cabeceo (respingos del trasero).
var _sq: float = 0.0
var _sq_v: float = 0.0
var _pitch: float = 0.0
var _pitch_v: float = 0.0
var _fill: float = 0.0
var _slosh: float = 0.0
var _pulse: float = 0.0
## Mofletes llenos (0..1) y cuánto dura la cara de contento (s).
var _puff: float = 0.0
var _happy: float = 0.0
var _open: float = 0.0
var _blink: float = 0.0
var _blink_t: float = 2.0
var _pat: float = 0.0
var _t: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_squash = Node3D.new()
	_squash.name = "Squash"
	add_child(_squash)
	_skin = ShaderMaterial.new()
	_skin.shader = SKIN_SHADER
	_skin.set_shader_parameter("self_light", SELF_LIGHT)
	_skin.set_shader_parameter("vivid", VIVID)
	_skin.set_shader_parameter("hole_center", BELLY_CENTER)
	_toon = ShaderMaterial.new()
	_toon.shader = TOON_SHADER
	_toon.set_shader_parameter("self_light", SELF_LIGHT)
	_toon.set_shader_parameter("vivid", VIVID)
	ModelKit.add(_squash, MODEL, &"Body", _skin)
	ModelKit.add(_squash, MODEL, &"Cup", _toon)
	_nose = ModelKit.add(_squash, MODEL, &"Nose", _toon)
	_lip = ShaderMaterial.new()
	_lip.shader = LIP_SHADER
	_smile = ModelKit.add(_squash, MODEL, &"Smile", _lip)
	_tail = ModelKit.add(_squash, MODEL, &"Tail", _toon, TAIL)
	for s: float in [-1.0, 1.0]:
		var side := Vector3(s, 1.0, 1.0)
		_arms.append(_mirrored(ModelKit.add(_squash, MODEL, &"Arm", _toon, SHOULDER * side), s))
		_ears.append(_mirrored(ModelKit.add(_squash, MODEL, &"Ear", _toon, EAR * side), s))
		_cheeks.append(ModelKit.add(_squash, MODEL, &"Cheek", _toon, CHEEK * side))
	_build_belly()
	_build_mouth()
	_build_eyes()
	_blink_t = _rng.randf_range(1.0, 3.0)


## Material de la piel sin hueco (lo usan también los aros del tubo).
func toon() -> Material:
	return _toon


## Dónde está la boca, en el mundo.
func mouth_position() -> Vector3:
	return to_global(MOUTH)


## Lo que tiene que abrir la boca (media altura, m) para que quepa un cristal de `radius` m.
static func open_for(radius: float) -> float:
	return clampf(radius * 1.1, 0.24, OPEN_MAX)


## Adónde van los cristales: los pequeños, al centro de la "o"; los grandes, al de la boca abierta.
static func way_in(radius: float) -> Vector3:
	var wide: float = smoothstep(0.32, OPEN_MAX, open_for(radius))
	return (
		MOUTH_SMALL.lerp(MOUTH_WIDE, wide)
		+ Vector3(0.0, lerpf(-0.24, 0.0, wide), lerpf(0.3, 0.95, wide))
	)


## Mastica: cierra la boca un instante y se le hinchan los mofletes. `power` 0..1 según lo grande
## que sea el bocado.
func chomp(power: float) -> void:
	_shut_t = lerpf(0.07, 0.45, power)
	_sq_v -= lerpf(0.5, 2.2, power)
	_slosh = minf(1.0, _slosh + lerpf(0.1, 0.9, power))
	_pulse = maxf(_pulse, lerpf(0.25, 1.0, power))
	_puff = maxf(_puff, lerpf(0.35, 1.0, power))
	_happy = maxf(_happy, lerpf(0.0, 0.9, power))


## El trasero suelta maná: respingo hacia delante.
func rump_kick(power: float) -> void:
	_pitch_v += lerpf(0.25, 1.5, power)
	_sq_v += lerpf(0.2, 1.1, power)
	_slosh = minf(1.0, _slosh + 0.1 + 0.3 * power)


## Eructo: boquita en "o", temblor y palmaditas en la panza.
func burp(power: float) -> void:
	_shut_t = 0.0
	_gape_v += lerpf(5.0, 9.0, power)
	_happy = 1.2
	_sq_v += lerpf(1.0, 3.0, power)
	_pat = lerpf(0.7, 1.6, power)


## Se sobresalta contento (el mago se acerca).
func perk() -> void:
	_sq_v += 1.8
	_happy = 0.0
	_blink_t = 0.5


func _process(delta: float) -> void:
	_t += delta
	# Pasos cortos: con tirones de fotograma los muelles no deben dispararse.
	var dt: float = minf(delta, 0.033)
	_tick_mouth(dt)
	_tick_body(dt)
	_tick_belly(dt)
	_tick_eyes(dt)


func _tick_mouth(dt: float) -> void:
	_shut_t = maxf(0.0, _shut_t - dt)
	var want: float = 0.0 if _shut_t > 0.0 else mouth_open
	_gape_v += ((want - _gape) * 300.0 - _gape_v * 24.0) * dt
	_gape = clampf(_gape + _gape_v * dt, 0.0, OPEN_MAX)
	var wide: float = _wide()
	var small: float = _small()
	# Se abre desde la raya de la sonrisa: hacia arriba la corta la raya negra
	# (`lip_top`), salvo a lo grande.
	var size := Vector4(
		lerpf(lerpf(0.28, 0.42, small), 1.02, wide),
		lerpf(0.3, 0.78, wide) * small,
		_gape * 1.15,
		0.6 + _gape * 0.5
	)
	_mouth.visible = size.z > 0.004
	_smile.visible = wide < 0.08
	for mat: ShaderMaterial in [_skin, _lip, _mouth_mat]:
		mat.set_shader_parameter("gape", small)
		mat.set_shader_parameter("gape_wide", wide)
		mat.set_shader_parameter("mouth_center", MOUTH_SMALL.lerp(MOUTH_WIDE, wide))
		mat.set_shader_parameter("mouth_size", size)
	# Mofletes: llenos mientras mastica (ñam, ñam), recogidos si la boca necesita sitio.
	_puff = lerpf(_puff, 0.0, 1.0 - exp(-dt * 2.6))
	var chew: float = sin(_t * 19.0) * 0.07 * minf(1.0, _puff * 2.0)
	for i: int in 2:
		var s: float = -1.0 if i == 0 else 1.0
		var puffed: float = 1.0 + _puff * 0.45 + chew * s
		# Al abrir se estiran a lo alto y se aplanan.
		var pull := Vector3(1.0 - 0.14 * small, 1.0 + 0.14 * small, 1.0 - 0.14 * small)
		_cheeks[i].scale = pull * puffed * lerpf(1.0, 0.6, wide)
		var at: Vector3 = CHEEK * Vector3(s, 1.0, 1.0)
		at += Vector3(s * 0.3, 0.0, 0.25) * wide + Vector3(s * 0.05, -0.1, 0.0) * small
		_cheeks[i].position = at + _bend(at, small, wide)
		_cheeks[i].rotation.y = -s * 0.62


## Cuánto pasa la boca de la "o" de saludar (0) a abierta del todo (1): los ojos y la nariz se
## apartan a la vez.
func _wide() -> float:
	return smoothstep(0.32, OPEN_MAX, _gape)


## Cuánto ha abierto la boca de saludar (0..1).
func _small() -> float:
	return clampf(_gape / 0.4, 0.0, 1.0)


## Lo que se mueve un punto de la cara al abrir la boca: la misma cuenta que `bend_face`
## (glutton_face.gdshaderinc), que estira la piel.
static func _bend(p: Vector3, small: float, wide: float) -> Vector3:
	var x: float = p.x
	var y: float = p.y - 2.55
	var front: float = 1.0 - smoothstep(-0.9, 0.2, p.z)
	var up: float = exp(-(x * x / 0.9 + (y - 0.4) * (y - 0.4) / 0.55)) * front
	var down: float = exp(-(x * x / 0.6 + (y + 0.45) * (y + 0.45) / 0.3)) * front
	var ax: float = absf(x)
	var side: float = exp(-(y * y / 0.6 + (ax - 0.7) * (ax - 0.7) / 0.5)) * front
	return Vector3(
		signf(x) * smoothstep(0.0, 0.4, ax) * side * (0.05 * small + 0.35 * wide),
		up * (0.16 * small + 0.62 * wide) - down * (0.34 * small + 0.25 * wide),
		-up * 0.1 * small - down * (0.2 * small + 0.15 * wide)
	)


## Un punto de la cara, en grados desde el morro: hacia el lado y hacia arriba.
static func _on_face(deg: Vector2, lift: float = 1.0) -> Vector3:
	var a: float = deg_to_rad(deg.x)
	var b: float = deg_to_rad(deg.y)
	var d := Vector3(sin(a) * cos(b), sin(b), -cos(a) * cos(b))
	return HEAD_CENTER + d * HEAD_RADII * lift


func _tick_body(dt: float) -> void:
	_sq_v += (-_sq * 150.0 - _sq_v * 9.0) * dt
	_sq = clampf(_sq + _sq_v * dt, -0.16, 0.16)
	_pitch_v += (-_pitch * 130.0 - _pitch_v * 10.0) * dt
	_pitch = clampf(_pitch + _pitch_v * dt, -0.08, 0.08)
	# Respira: despacio dormido, más vivo despierto.
	var breath: float = sin(_t * (2.4 if awake else 1.3)) * (0.012 if awake else 0.02)
	var y: float = 1.0 + _sq + breath
	_squash.scale = Vector3(1.0 / sqrt(y), y, 1.0 / sqrt(y))
	# Al abrir la boca echa la cabeza un poco atrás.
	_squash.rotation.x = -_pitch + 0.045 * _small()
	_squash.rotation.z = sin(_t * 1.1) * 0.012
	# Bracitos: cuelgan, se agitan de ganas o dan palmadas en la panza tras el eructo.
	_pat = maxf(0.0, _pat - dt)
	for i: int in 2:
		var s: float = -1.0 if i == 0 else 1.0
		var ph: float = _t * 13.0 + float(i) * PI
		var swing: float = sin(_t * 1.6 + float(i)) * 0.07
		var hug: float = 0.0
		if _pat > 0.0:
			hug = 0.35 + absf(sin(ph)) * 0.4
		elif eager:
			swing = sin(ph) * 0.35 + 0.35
		_arms[i].rotation = Vector3(swing, s * hug, 0.0)
		# Las orejas se quedan atrás en cada bote y dan un tirón de vez en cuando.
		var twitch: float = maxf(0.0, sin(_t * 1.7 + float(i) * 2.1) - 0.93) * sin(_t * 34.0) * 3.0
		_ears[i].rotation = Vector3(
			-0.12 + 0.3 * _small(), 0.0, -s * (0.52 + _sq * 2.2 + twitch * 0.5)
		)
	_tail.rotation.z = sin(_t * (16.0 if eager else 3.0)) * (0.4 if eager else 0.12)


func _tick_belly(dt: float) -> void:
	_fill = lerpf(_fill, fullness, 1.0 - exp(-dt * 5.0))
	_slosh = lerpf(_slosh, 0.0, 1.0 - exp(-dt * 1.6))
	_pulse = lerpf(_pulse, 0.0, 1.0 - exp(-dt * 7.0))
	var radii: Vector3 = belly_radii()
	for m: MeshInstance3D in _belly:
		m.scale = radii
	_skin.set_shader_parameter("hole_radii", radii * 0.99)
	var level: float = lerpf(-0.62, 0.42, _fill)
	for mat: ShaderMaterial in [_inside, _shell]:
		mat.set_shader_parameter("level", level)
		mat.set_shader_parameter("slosh", _slosh)
	_shell.set_shader_parameter("pulse", _pulse)


## Semiejes de la panza ahora mismo: se hincha con lo que lleva dentro.
func belly_radii() -> Vector3:
	return BELLY_RADII * (1.0 + 0.13 * _fill)


func _tick_eyes(dt: float) -> void:
	_open = lerpf(_open, 1.0 if awake else 0.0, 1.0 - exp(-dt * 6.0))
	_happy = maxf(0.0, _happy - dt)
	_blink_t -= dt
	if _blink_t <= 0.0:
		_blink = 0.14
		_blink_t = _rng.randf_range(1.8, 4.5)
	_blink = maxf(0.0, _blink - dt)
	var target := Vector2(sin(_t * 0.4) * 2.0, -1.0)
	if awake:
		var d: Vector3 = _squash.to_local(look_at_point) - HEAD_CENTER
		target.x = clampf(rad_to_deg(atan2(d.x, -d.z)) * 0.16, -7.0, 7.0)
		var flat: float = Vector2(d.x, d.z).length()
		target.y = clampf(rad_to_deg(atan2(d.y, flat)) * 0.16, -5.0, 6.0)
	_gaze_v += ((target - _gaze) * 120.0 - _gaze_v * 15.0) * dt
	_gaze += _gaze_v * dt
	var wide: float = _wide()
	var small: float = _small()
	var snout: Vector3 = _on_face(NOSE_AT + _gaze * 0.6, 1.03)
	_nose.position = snout + _bend(snout, small, wide)
	_nose.rotation.x = deg_to_rad(16.0 * small + 20.0 * wide)
	# Dormido, contento o con la boca llena, dos arquitos; si no, ojazos que pestañean.
	var arcs: bool = _happy > 0.0 or _open < 0.4 or wide > 0.55
	for i: int in 2:
		var s: float = -1.0 if i == 0 else 1.0
		var at := Vector2(EYE_AT.x * s, EYE_AT.y) + _gaze
		at += Vector2(s * 7.0, 10.0) * wide
		var eye: Node3D = _eyes[i]
		var spot: Vector3 = _on_face(at, 0.985)
		var n: Vector3 = (spot - HEAD_CENTER) / (HEAD_RADII * HEAD_RADII)
		eye.position = spot + _bend(spot, small, wide)
		eye.basis = Basis.looking_at(n.normalized(), Vector3.UP)
		_winks[i].visible = arcs
		_balls[i].visible = not arcs
		# Con comida a la vista se le agrandan.
		var big: float = EYE_R * (1.12 if eager else 1.0)
		var shut: float = 0.12 if _blink > 0.0 else 1.0
		_balls[i].scale = Vector3(big, big * 1.14 * shut, big * 0.5)
		_winks[i].scale = Vector3.ONE * EYE_R


func _build_belly() -> void:
	_inside = ShaderMaterial.new()
	_inside.shader = INSIDE_SHADER
	_shell = ShaderMaterial.new()
	_shell.shader = SHELL_SHADER
	for mat: ShaderMaterial in [_inside, _shell]:
		var m: MeshInstance3D = ModelKit.add(_squash, MODEL, &"Belly", mat, BELLY_CENTER)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_belly.append(m)


func _build_mouth() -> void:
	_mouth_mat = ShaderMaterial.new()
	_mouth_mat.shader = MOUTH_SHADER
	_mouth_mat.set_shader_parameter("head_center", HEAD_CENTER)
	_mouth_mat.set_shader_parameter("head_radii", HEAD_RADII)
	_mouth_mat.set_shader_parameter("base_center", BASE_CENTER)
	_mouth_mat.set_shader_parameter("base_radii", BASE_RADII)
	_mouth = ModelKit.add(_squash, MODEL, &"Belly", _mouth_mat)
	_mouth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Ojazos oscuros y brillantes: bola aplastada con dos destellos, y el arquito de contento.
func _build_eyes() -> void:
	var dark := ShaderMaterial.new()
	dark.shader = EYE_SHADER
	var ball := SphereMesh.new()
	ball.radial_segments = 28
	ball.rings = 16
	ball.radius = 1.0
	ball.height = 2.0
	for i: int in 2:
		var eye := Node3D.new()
		eye.name = "Eye%d" % i
		_squash.add_child(eye)
		_eyes.append(eye)
		var m := MeshInstance3D.new()
		m.mesh = ball
		m.material_override = dark
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.add_child(m)
		_balls.append(m)
		_winks.append(ModelKit.add(eye, MODEL, &"Wink", _toon, Vector3(0.0, 0.0, -0.05)))


static func _mirrored(m: MeshInstance3D, side: float) -> MeshInstance3D:
	m.scale.x = side
	return m
