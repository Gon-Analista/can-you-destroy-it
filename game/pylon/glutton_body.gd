class_name GluttonBody
extends Node3D
## El cuerpo del Tragón: una bola blandita, medio hámster (`tools/blender/glutton.py`), con toda su
## animación por código (como los bichos, `Critter`). La cabeza no se parte: la sonrisa se abre
## y con ella se estira toda la cara (`_bend`): baja la mandíbula, sube el hocico con la nariz y se
## apartan los mofletes y los ojos. Los mofletes son de la misma piel: se le van llenando con la
## comilona (`stuffed`) y se vacían de un gran trago (`gulp`) que baja como un bulto hasta la panza.
## Lleva pelaje por capas (`_add_fur`), que de lejos no se dibuja. La panza transparente chapotea y
## el trasero da un respingo cada vez que suelta maná. No sabe nada de la
## bolsa ni del maná: `CrystalGlutton` le dice qué hacer.
## Delante es -Z y el origen está a ras del suelo.

## El trago ha llegado a la panza, y ha caído al suelo tras un salto (fuerza, 0..1).
signal gulped(power: float)
signal landed(power: float)

const MODEL: PackedScene = preload("res://pylon/models/glutton.glb")
const SKIN_SHADER: Shader = preload("res://pylon/glutton_skin.gdshader")
const TOON_SHADER: Shader = preload("res://critters/critter_toon.gdshader")
const INSIDE_SHADER: Shader = preload("res://pylon/glutton_belly_inside.gdshader")
const EYE_SHADER: Shader = preload("res://pylon/glutton_eye.gdshader")
const FUR_SHADER: Shader = preload("res://pylon/glutton_fur.gdshader")
const FUR_LIMB_SHADER: Shader = preload("res://pylon/glutton_fur_limb.gdshader")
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
const CHEEK := Vector3(0.96, 2.4, -1.12)
const EAR := Vector3(1.12, 3.98, 0.0)
const TAIL := Vector3(0.0, 2.02, 1.86)
## Sitio de los ojos y la nariz en la cara (grados: hacia el lado y hacia arriba).
const EYE_AT := Vector2(27.0, 8.0)
const NOSE_AT := Vector2(0.0, 0.0)
const EYE_R: float = 0.36
const BROW_AT := Vector2(25.0, 27.0)
## Capas de pelo del cuerpo y de cada bracito, oreja y cola con el valle en ultra (con menos
## detalle, `FUR_SHARE` de ellas), y desde qué distancia no se dibujan (m; el shader las acorta
## antes, ver FUR_FAR).
const FUR_LAYERS: int = 9
const FUR_LIMB_LAYERS: int = 5
const FUR_SHARE: PackedFloat32Array = [0.4, 0.7, 1.0]
const FUR_RANGE: float = 25.0
## Lo que abultan los mofletes a reventar (m) y lo que tarda el trago en bajar (s).
const PUFF_MAX: float = 0.85
const GULP_SEC: float = 0.42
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
## Lo llenos que lleva los mofletes con esta comilona (0..1).
var stuffed: float = 0.0

var _squash: Node3D
var _toon: ShaderMaterial
var _mouth: MeshInstance3D
var _mouth_mat: ShaderMaterial
var _lip: ShaderMaterial
var _smile: MeshInstance3D
var _nose: MeshInstance3D
var _tail: MeshInstance3D
## Mofletes (izquierdo, derecho): cuánto abultan (m), con muelle, y a cuál le toca el bocado.
var _cheek := Vector2.ZERO
var _cheek_v := Vector2.ZERO
var _cheek_side: int = 0
var _brows: Array[MeshInstance3D] = []
var _eye_mat: ShaderMaterial
var _fur: ShaderMaterial
var _fur_coats: Array[Array] = []
## El trago que baja (s; negativo: ninguno) y lo gordo que es (0..1).
var _gulp_t: float = -1.0
var _gulp_power: float = 0.0
## Salto (m y m/s) y baile de contento (s).
var _hop: float = 0.0
var _hop_v: float = 0.0
var _dance: float = 0.0
var _squeeze: float = 0.0
## Lo que queda de eructo (s) y su fuerza (0..1).
var _burp_t: float = 0.0
var _burp_power: float = 0.0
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
## Ilusión (0..1): pupilas grandes y chiribitas cuando ve comida.
var _glee: float = 0.0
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
	_fur = _fur_material(FUR_SHADER, 0.11)
	_fur.set_shader_parameter("hole_center", BELLY_CENTER)
	_add_fur(_squash, &"Body", _fur, FUR_LAYERS)
	var limb: ShaderMaterial = _fur_material(FUR_LIMB_SHADER, 0.05)
	ModelKit.add(_squash, MODEL, &"Cup", _toon)
	_nose = ModelKit.add(_squash, MODEL, &"Nose", _toon)
	_lip = ShaderMaterial.new()
	_lip.shader = LIP_SHADER
	_smile = ModelKit.add(_squash, MODEL, &"Smile", _lip)
	ModelKit.add(_squash, MODEL, &"Whiskers", _lip).cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	_tail = ModelKit.add(_squash, MODEL, &"Tail", _toon, TAIL)
	_add_fur(_tail, &"Tail", limb, FUR_LIMB_LAYERS)
	for s: float in [-1.0, 1.0]:
		var side := Vector3(s, 1.0, 1.0)
		_arms.append(_mirrored(ModelKit.add(_squash, MODEL, &"Arm", _toon, SHOULDER * side), s))
		_ears.append(_mirrored(ModelKit.add(_squash, MODEL, &"Ear", _toon, EAR * side), s))
		_brows.append(_mirrored(ModelKit.add(_squash, MODEL, &"Brow", _toon), s))
		_add_fur(_arms[-1], &"Arm", limb, FUR_LIMB_LAYERS)
		_add_fur(_ears[-1], &"Ear", limb, FUR_LIMB_LAYERS)
	_build_belly()
	_build_mouth()
	_build_eyes()
	_blink_t = _rng.randf_range(1.0, 3.0)
	Settings.changed.connect(_apply_detail)
	_apply_detail()


func _fur_material(shader: Shader, length: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("self_light", SELF_LIGHT)
	mat.set_shader_parameter("vivid", VIVID)
	mat.set_shader_parameter("fur_length", length)
	return mat


## Capas de pelo sobre la pieza `part`: copias de su malla que el shader hincha y agujerea.
func _add_fur(parent: Node3D, part: StringName, mat: ShaderMaterial, layers: int) -> void:
	var coat: Array[MeshInstance3D] = []
	for i: int in layers:
		var m: MeshInstance3D = ModelKit.add(parent, MODEL, part, mat)
		m.name = "%sFur%d" % [part, i]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = FUR_RANGE
		coat.append(m)
	_fur_coats.append(coat)


## Menos capas (más separadas) cuanto menos detalle del valle.
func _apply_detail() -> void:
	var share: float = FUR_SHARE[clampi(Settings.world_detail, 0, 2)]
	for coat: Array in _fur_coats:
		var used: int = ceili(float(coat.size()) * share)
		for i: int in coat.size():
			var m: MeshInstance3D = coat[i]
			m.visible = i < used
			m.set_instance_shader_parameter(&"layer", float(i + 1) / float(used))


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
	# Cada bocado va a un moflete; los grandes, a los dos.
	var kick: float = lerpf(2.2, 5.0, power)
	_cheek_side = 1 - _cheek_side
	_cheek_v[_cheek_side] += kick
	_cheek_v[1 - _cheek_side] += kick * power
	_happy = maxf(_happy, lerpf(0.0, 0.9, power))


## Se lo traga todo de golpe: aprieta los ojos, los mofletes se vacían y el bulto baja a la panza.
func gulp(power: float) -> void:
	_gulp_t = 0.0
	_gulp_power = power
	_shut_t = GULP_SEC + 0.1
	_squeeze = GULP_SEC
	stuffed = 0.0
	# Coge impulso: se estira hacia arriba.
	_sq_v += lerpf(0.8, 2.0, power)


## Lo que está del suelo ahora mismo (m).
func lift() -> float:
	return _hop


## Bota de contento y baila un poco.
func celebrate(power: float) -> void:
	_hop_v = lerpf(2.2, 5.2, power)
	_happy = lerpf(0.8, 2.4, power)
	_dance = lerpf(0.0, 2.2, smoothstep(0.25, 1.0, power))


## El trasero suelta maná: respingo hacia delante.
func rump_kick(power: float) -> void:
	_pitch_v += lerpf(0.25, 1.5, power)
	_sq_v += lerpf(0.2, 1.1, power)
	_slosh = minf(1.0, _slosh + 0.1 + 0.3 * power)


## Eructo: abre la boca y le vibran los mofletes tanto y tanto rato como diga `power` (0..1); al
## final, palmaditas en la panza.
func burp(power: float) -> void:
	_shut_t = 0.0
	_burp_t = burp_sec(power)
	_burp_power = power
	_happy = _burp_t + 0.9
	_sq_v += lerpf(1.0, 3.4, power)
	_pat = _burp_t + lerpf(0.5, 1.2, power)


## Lo que dura un eructo de esa fuerza (s): como su sonido.
static func burp_sec(power: float) -> float:
	return lerpf(0.22, 2.3, power * power)


## Se sobresalta contento (el mago se acerca).
func perk() -> void:
	_sq_v += 1.8
	_happy = 0.0
	_blink_t = 0.5


func _process(delta: float) -> void:
	_t += delta
	# Pasos cortos: con tirones de fotograma los muelles no deben dispararse.
	var dt: float = minf(delta, 0.033)
	_tick_gulp(dt)
	_tick_mouth(dt)
	_tick_body(dt)
	_tick_belly(dt)
	_tick_eyes(dt)


## El trago: un bulto que baja de la garganta a la panza y la hace rebotar.
func _tick_gulp(dt: float) -> void:
	_squeeze = maxf(0.0, _squeeze - dt)
	if _gulp_t < 0.0:
		return
	_gulp_t += dt
	var k: float = _gulp_t / GULP_SEC
	if k >= 1.0:
		_gulp_t = -1.0
		_slosh = 1.0
		_pulse = 1.0
		_sq_v -= lerpf(1.2, 3.0, _gulp_power)
		_set_face("gulp", Vector2(3.0, 0.0))
		gulped.emit(_gulp_power)
		return
	var fat: float = sin(k * PI) * lerpf(0.12, 0.34, _gulp_power)
	_set_face("gulp", Vector2(lerpf(2.7, 1.35, k * k), fat))


## Un valor del shader que comparten la piel, el pelo, los labios y el hueco de la boca.
func _set_face(key: StringName, value: Variant) -> void:
	for mat: ShaderMaterial in [_skin, _fur, _lip, _mouth_mat]:
		mat.set_shader_parameter(key, value)


func _tick_mouth(dt: float) -> void:
	_shut_t = maxf(0.0, _shut_t - dt)
	var want: float = 0.0 if _shut_t > 0.0 else mouth_open
	_burp_t = maxf(0.0, _burp_t - dt)
	if _burp_t > 0.0:
		# La boca, más grande cuanto más fuerte, y tiembla con él.
		want = lerpf(0.26, OPEN_MAX, _burp_power) * (0.93 + 0.07 * sin(_t * 41.0))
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
	_set_face("gape", small)
	_set_face("gape_wide", wide)
	_set_face("mouth_center", MOUTH_SMALL.lerp(MOUTH_WIDE, wide))
	_set_face("mouth_size", size)
	# Mofletes: se van llenando con la comilona, tiemblan al masticar y se recogen si la boca
	# necesita sitio. Con muelle: cada bocado da un empujón al suyo.
	_puff = lerpf(_puff, 0.0, 1.0 - exp(-dt * 2.6))
	var full: float = maxf(stuffed, _puff * 0.45) * PUFF_MAX * lerpf(1.0, 0.35, wide)
	for i: int in 2:
		var s: float = -1.0 if i == 0 else 1.0
		var flap: float = sin(_t * 46.0 + s) * 0.16 * _burp_power * minf(1.0, _burp_t * 5.0)
		var goal: float = full + flap + sin(_t * 19.0) * 0.05 * minf(1.0, _puff * 2.0) * s
		_cheek_v[i] += ((goal - _cheek[i]) * 210.0 - _cheek_v[i] * 13.0) * dt
		_cheek[i] = clampf(_cheek[i] + _cheek_v[i] * dt, 0.0, PUFF_MAX * 1.25)
	_set_face("puff", _cheek)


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
static func _on_face(deg: Vector2, out: float = 1.0) -> Vector3:
	var a: float = deg_to_rad(deg.x)
	var b: float = deg_to_rad(deg.y)
	var d := Vector3(sin(a) * cos(b), sin(b), -cos(a) * cos(b))
	return HEAD_CENTER + d * HEAD_RADII * out


func _tick_body(dt: float) -> void:
	_sq_v += (-_sq * 150.0 - _sq_v * 9.0) * dt
	_sq = clampf(_sq + _sq_v * dt, -0.16, 0.16)
	_pitch_v += (-_pitch * 130.0 - _pitch_v * 10.0) * dt
	_pitch = clampf(_pitch + _pitch_v * dt, -0.08, 0.08)
	# Respira: despacio dormido, más vivo despierto.
	var breath: float = sin(_t * (2.4 if awake else 1.3)) * (0.012 if awake else 0.02)
	# Salto: en el aire se estira y al caer se aplasta.
	if _hop > 0.0 or _hop_v > 0.0:
		_hop_v -= 17.0 * dt
		_hop += _hop_v * dt
		if _hop <= 0.0:
			var hit: float = clampf(-_hop_v / 5.2, 0.0, 1.0)
			_hop = 0.0
			_hop_v = 0.0
			_sq_v -= hit * 3.4
			_slosh = 1.0
			landed.emit(hit)
	_squash.position.y = _hop
	var y: float = 1.0 + _sq + breath + minf(_hop * 0.12, 0.08)
	_squash.scale = Vector3(1.0 / sqrt(y), y, 1.0 / sqrt(y))
	# Al abrir la boca echa la cabeza un poco atrás.
	_squash.rotation.x = -_pitch + 0.045 * _small()
	_dance = maxf(0.0, _dance - dt)
	var beat: float = minf(1.0, _dance * 1.5)
	_squash.rotation.z = sin(_t * 1.1) * 0.012 + sin(_t * 11.0) * 0.07 * beat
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
		if beat > 0.0 or _hop > 0.0:
			# ¡Bieeen!: los brazos arriba.
			swing = lerpf(swing, 1.5 + sin(ph) * 0.3, maxf(beat, minf(1.0, _hop * 3.0)))
		elif _squeeze > 0.0:
			swing = 0.7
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
	for mat: ShaderMaterial in [_skin, _fur]:
		mat.set_shader_parameter("hole_radii", radii * 0.99)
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
		_blink = 0.16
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
	var arcs: bool = _happy > 0.0 or _squeeze > 0.0 or _open < 0.4 or wide > 0.55
	# Párpados: bajan suave al pestañear y el de abajo sube cuando mastica a gusto.
	var shut: float = sin(clampf(_blink / 0.16, 0.0, 1.0) * PI) if _blink > 0.0 else 0.0
	_glee = lerpf(_glee, 1.0 if eager else 0.0, 1.0 - exp(-dt * 7.0))
	_eye_mat.set_shader_parameter("lid_top", maxf(shut, 0.16 * (1.0 - _glee)))
	_eye_mat.set_shader_parameter("lid_low", maxf(shut, 0.42 * minf(1.0, _puff * 1.3)))
	_eye_mat.set_shader_parameter("look", Vector2(-_gaze.x, _gaze.y) * 0.016)
	_eye_mat.set_shader_parameter("pupil", lerpf(0.4, 0.56, _glee))
	_eye_mat.set_shader_parameter("sparkle", _glee)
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
		var big: float = EYE_R * (1.0 + 0.1 * _glee)
		_balls[i].scale = Vector3(big, big * 1.12, big * 0.5)
		_winks[i].scale = Vector3.ONE * EYE_R
		# Cejas: suben de ilusión y se arrugan con el esfuerzo.
		var brow := Vector2(BROW_AT.x * s, BROW_AT.y + 5.0 * _glee) + _gaze
		brow += Vector2(s * 5.0, 8.0) * wide - Vector2(0.0, 6.0) * minf(1.0, _squeeze * 6.0)
		var b: Vector3 = _on_face(brow, 1.045)
		var out: Vector3 = (b - HEAD_CENTER) / (HEAD_RADII * HEAD_RADII)
		var face := Basis.looking_at(out.normalized(), Vector3.UP)
		var frown: float = 0.45 * minf(1.0, _squeeze * 6.0) - 0.2 * _glee
		_brows[i].transform = Transform3D(
			face * Basis(Vector3.BACK, s * frown) * Basis.from_scale(Vector3(s, 1.0, 1.0)),
			b + _bend(b, small, wide)
		)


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
	_eye_mat = ShaderMaterial.new()
	_eye_mat.shader = EYE_SHADER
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
		m.material_override = _eye_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.add_child(m)
		_balls.append(m)
		_winks.append(ModelKit.add(eye, MODEL, &"Wink", _toon, Vector3(0.0, 0.0, -0.05)))


static func _mirrored(m: MeshInstance3D, side: float) -> MeshInstance3D:
	m.scale.x = side
	return m
