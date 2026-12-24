class_name GluttonBody
extends Node3D
## El cuerpo del Tragón: malla de `tools/blender/glutton.py` y toda su animación por código (como
## los bichos, `Critter`): la boca se abre por la nuca, los ojos bailan con muelles y siguen al mago
## o al bocado, la panza transparente se hincha y chapotea, y el trasero da un respingo cada vez que
## suelta maná. No sabe nada de la bolsa ni del maná: `CrystalGlutton` le dice qué hacer.
## Delante es -Z y el origen está a ras del suelo.

const MODEL: PackedScene = preload("res://pylon/models/glutton.glb")
const SKIN_SHADER: Shader = preload("res://pylon/glutton_skin.gdshader")
const TOON_SHADER: Shader = preload("res://critters/critter_toon.gdshader")
const INSIDE_SHADER: Shader = preload("res://pylon/glutton_belly_inside.gdshader")
const SHELL_SHADER: Shader = preload("res://pylon/glutton_belly_shell.gdshader")
## Medidas del modelo (m), las mismas que en `tools/blender/glutton.py`.
const BELLY_CENTER := Vector3(0.0, 1.12, -0.72)
const BELLY_RADII := Vector3(1.5, 0.98, 1.42)
const HINGE := Vector3(0.0, 2.72, 1.2)
const EYES: PackedVector3Array = [Vector3(-0.62, 3.6, -1.02), Vector3(0.6, 3.68, -0.98)]
const EYE_R: PackedFloat32Array = [0.47, 0.4]
## Mira al cristal y muchas horas le da el sol por detrás: con esto no se apaga su color.
const SELF_LIGHT: float = 0.36
const TONGUE_ROOT := Vector3(0.0, 2.47, 0.0)
const SHOULDER := Vector3(1.6, 2.02, -0.75)
## Por donde entran los cristales (con la boca abierta).
const MOUTH := Vector3(0.0, 2.95, -0.75)
## Largo de la nuca a los labios: con él se calcula cuánto abrir para que quepa un cristal.
const JAW_REACH: float = 2.5
const JAW_MAX_DEG: float = 58.0
const LID_CLOSED_DEG: float = 12.0
const PUPIL_MAX: float = 0.52

## Hacia dónde mira (mundo) y si está despierto (con los ojos bien abiertos).
var look_at_point := Vector3.ZERO
var awake: bool = false
## Cuánto quiere abrir la boca (grados) y lo llena que tiene la panza (0..1).
var jaw_deg: float = 0.0
var fullness: float = 0.0
## Babea y saca la lengua (ve venir comida).
var eager: bool = false

var _squash: Node3D
var _head: Node3D
var _tongue: MeshInstance3D
var _belly: Array[MeshInstance3D] = []
var _arms: Array[MeshInstance3D] = []
var _skin: ShaderMaterial
var _inside: ShaderMaterial
var _shell: ShaderMaterial
var _eyes: Array[Node3D] = []
var _pupils: Array[MeshInstance3D] = []
var _glints: Array[MeshInstance3D] = []
var _lids: Array[MeshInstance3D] = []
var _pupil := PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
var _pupil_v := PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
var _jaw: float = 0.0
var _jaw_v: float = 0.0
var _shut_t: float = 0.0
## Muelle vertical (aplastarse y estirarse) y de cabeceo (respingos del trasero).
var _sq: float = 0.0
var _sq_v: float = 0.0
var _pitch: float = 0.0
var _pitch_v: float = 0.0
var _fill: float = 0.0
var _slosh: float = 0.0
var _pulse: float = 0.0
var _bulge: float = 1.0
var _bulge_to: float = 1.0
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
	_skin.set_shader_parameter("vivid", 1.55)
	_skin.set_shader_parameter("hole_center", BELLY_CENTER)
	var toon_mat := ShaderMaterial.new()
	toon_mat.shader = TOON_SHADER
	toon_mat.set_shader_parameter("self_light", SELF_LIGHT)
	toon_mat.set_shader_parameter("vivid", 1.55)
	ModelKit.add(_squash, MODEL, &"Body", _skin)
	ModelKit.add(_squash, MODEL, &"Throat", toon_mat)
	ModelKit.add(_squash, MODEL, &"Cup", toon_mat)
	_tongue = ModelKit.add(_squash, MODEL, &"Tongue", toon_mat, TONGUE_ROOT)
	_head = ModelKit.add(_squash, MODEL, &"Head", toon_mat, HINGE)
	for s: float in [-1.0, 1.0]:
		var arm: MeshInstance3D = ModelKit.add(
			_squash, MODEL, &"Arm", toon_mat, SHOULDER * Vector3(s, 1.0, 1.0)
		)
		arm.scale.x = s
		_arms.append(arm)
	_build_belly()
	_build_eyes(toon_mat)
	_blink_t = _rng.randf_range(1.0, 3.0)


## Material de la piel sin hueco (lo usan también los aros del tubo).
func toon() -> Material:
	return _head.get(&"material_override")


## Dónde está la boca, en el mundo.
func mouth_position() -> Vector3:
	return to_global(MOUTH)


## Lo que tiene que abrir la boca (grados) para que quepa un cristal de `radius` m.
static func jaw_for(radius: float) -> float:
	return clampf(rad_to_deg(asin(clampf(radius * 2.3 / JAW_REACH, 0.0, 0.85))), 24.0, JAW_MAX_DEG)


## Muerde: cierra la boca un instante. `power` 0..1 según lo grande que sea el bocado.
func chomp(power: float) -> void:
	_shut_t = lerpf(0.05, 0.3, power)
	_jaw_v -= lerpf(220.0, 420.0, power)
	_sq_v -= lerpf(0.5, 2.2, power)
	_slosh = minf(1.0, _slosh + lerpf(0.1, 0.9, power))
	_pulse = maxf(_pulse, lerpf(0.25, 1.0, power))
	# Los bocados grandes le sacan los ojos.
	_bulge = maxf(_bulge, lerpf(1.0, 1.35, power))
	_kick_pupils(lerpf(0.3, 2.0, power))


## El trasero suelta maná: respingo hacia delante.
func rump_kick(power: float) -> void:
	_pitch_v += lerpf(0.25, 1.5, power)
	_sq_v += lerpf(0.2, 1.1, power)
	_slosh = minf(1.0, _slosh + 0.1 + 0.3 * power)


## Eructo: boca de par en par, temblor y palmaditas en la panza.
func burp(power: float) -> void:
	_shut_t = 0.0
	_jaw_v += lerpf(260.0, 620.0, power)
	_sq_v += lerpf(1.0, 3.0, power)
	_pat = lerpf(0.7, 1.6, power)
	_kick_pupils(1.5)


## Se sobresalta contento (el mago se acerca).
func perk() -> void:
	_sq_v += 1.8
	_jaw_v += 160.0
	_kick_pupils(1.2)


func _process(delta: float) -> void:
	_t += delta
	# Pasos cortos: con tirones de fotograma los muelles no deben dispararse.
	var dt: float = minf(delta, 0.033)
	_tick_jaw(dt)
	_tick_body(dt)
	_tick_belly(dt)
	_tick_eyes(dt)


func _tick_jaw(dt: float) -> void:
	_shut_t = maxf(0.0, _shut_t - dt)
	var want: float = 0.0 if _shut_t > 0.0 else jaw_deg
	if eager and want > 0.0:
		want += sin(_t * 9.0) * 1.6
	_jaw_v += ((want - _jaw) * 320.0 - _jaw_v * 21.0) * dt
	_jaw += _jaw_v * dt
	if _jaw < 0.0:
		# Los labios chocan: rebota un poco.
		_jaw = 0.0
		_jaw_v = absf(_jaw_v) * 0.18
	_jaw = minf(_jaw, JAW_MAX_DEG + 6.0)
	_head.rotation.x = deg_to_rad(_jaw)
	# La lengua se asoma al abrir y jadea si viene comida.
	var out: float = clampf(_jaw / 30.0, 0.0, 1.0)
	var pant: float = sin(_t * 9.0) * 0.06 if eager else sin(_t * 2.0) * 0.02
	_tongue.scale = Vector3(1.0, 1.0, lerpf(0.86, 1.14, out) + pant * out)
	_tongue.rotation.x = deg_to_rad(lerpf(0.0, -5.0, out)) + pant * out


func _tick_body(dt: float) -> void:
	_sq_v += (-_sq * 150.0 - _sq_v * 9.0) * dt
	_sq = clampf(_sq + _sq_v * dt, -0.16, 0.16)
	_pitch_v += (-_pitch * 130.0 - _pitch_v * 10.0) * dt
	_pitch = clampf(_pitch + _pitch_v * dt, -0.08, 0.08)
	# Respira: despacio dormido, más vivo despierto.
	var breath: float = sin(_t * (2.4 if awake else 1.3)) * (0.012 if awake else 0.02)
	var y: float = 1.0 + _sq + breath
	_squash.scale = Vector3(1.0 / sqrt(y), y, 1.0 / sqrt(y))
	_squash.rotation.x = -_pitch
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
	_bulge = lerpf(_bulge, _bulge_to, 1.0 - exp(-dt * 5.0))
	_blink_t -= dt
	if _blink_t <= 0.0:
		_blink = 0.13
		_blink_t = _rng.randf_range(1.8, 4.5)
	_blink = maxf(0.0, _blink - dt)
	for i: int in 2:
		var eye: Node3D = _eyes[i]
		var target := Vector2(sin(_t * 0.4) * 0.15, -0.25)
		if awake:
			var gb: Basis = eye.global_basis.orthonormalized()
			var local: Vector3 = ((look_at_point - eye.global_position) * gb).normalized()
			target = Vector2(local.x, local.y).limit_length(PUPIL_MAX)
			if local.z > 0.0:
				target = target.normalized() * PUPIL_MAX
		_pupil_v[i] += ((target - _pupil[i]) * 170.0 - _pupil_v[i] * 11.0) * dt
		_pupil[i] = (_pupil[i] + _pupil_v[i] * dt).limit_length(PUPIL_MAX + 0.08)
		var p: Vector2 = _pupil[i]
		var n := Vector3(p.x, p.y, -sqrt(maxf(0.0, 1.0 - p.length_squared())))
		# Con hambre se le dilatan; con un bocado enorme, se le quedan en un punto.
		var ratio: float = (0.62 if eager else 0.52) / (_bulge * _bulge)
		Critter.place_pupil(_pupils[i], _glints[i], n, EYE_R[i], EYE_R[i] * ratio)
		eye.scale = Vector3.ONE * _bulge
		# Adormilado, los párpados a media asta (uno más que otro).
		var lazy: float = 14.0 if i == 0 else 24.0
		var up: float = lerpf(lazy, 62.0 if i == 0 else 48.0, _open)
		if _bulge > 1.08:
			up = 86.0
		var closed: bool = _blink > 0.0 and _bulge < 1.08
		_lids[i].rotation = Vector3(
			deg_to_rad(LID_CLOSED_DEG if closed else 90.0 + up),
			0.0,
			0.0 if closed else deg_to_rad(9.0 if i == 0 else -7.0)
		)
		_glints[i].visible = not closed


func _kick_pupils(power: float) -> void:
	for i: int in 2:
		_pupil_v[i] += Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 3.0 * power


func _build_belly() -> void:
	_inside = ShaderMaterial.new()
	_inside.shader = INSIDE_SHADER
	_shell = ShaderMaterial.new()
	_shell.shader = SHELL_SHADER
	for mat: ShaderMaterial in [_inside, _shell]:
		var m: MeshInstance3D = ModelKit.add(_squash, MODEL, &"Belly", mat, BELLY_CENTER)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_belly.append(m)


func _build_eyes(toon_mat: Material) -> void:
	var white := ShaderMaterial.new()
	white.shader = TOON_SHADER
	white.set_shader_parameter("use_vertex_color", false)
	white.set_shader_parameter("uv_data", false)
	white.set_shader_parameter("albedo", Color("#efe4cc"))
	white.set_shader_parameter("self_light", 0.34)
	white.set_shader_parameter("paint", 0.35)
	white.set_shader_parameter("rim", 0.0)
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.vertex_color_use_as_albedo = true
	dark.vertex_color_is_srgb = true
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.albedo_color = Color(1.4, 1.4, 1.4)
	var ball := SphereMesh.new()
	ball.radial_segments = 24
	ball.rings = 14
	ball.radius = 1.0
	ball.height = 2.0
	var iris: ArrayMesh = CritterRig.pupil_mesh(Color("#35b8a6"))
	for i: int in 2:
		var eye := Node3D.new()
		eye.name = "Eye%d" % i
		eye.position = EYES[i] - HINGE
		_head.add_child(eye)
		_eyes.append(eye)
		_eye_part(eye, ball, white).scale = Vector3.ONE * EYE_R[i]
		_pupils.append(_eye_part(eye, iris, dark))
		_glints.append(_eye_part(eye, ball, shine))
		var lid: MeshInstance3D = ModelKit.add(eye, MODEL, &"Lid", toon_mat)
		lid.scale = Vector3.ONE * EYE_R[i]
		_lids.append(lid)


func _eye_part(eye: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eye.add_child(m)
	return m
