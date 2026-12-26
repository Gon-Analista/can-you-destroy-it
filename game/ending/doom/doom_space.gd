class_name DoomSpace
extends Node
## La segunda parte de DOOM, en el espacio: el vacío y la Tierra, los tres sellos que abres con las
## manos, el agujero negro que nace de ellos, se come el planeta, rompe los sellos y te traga. Todo
## lo dibuja `doom_space.gdshader` en una ventana propia; aquí van los tiempos y la cámara.

const SHADER: Shader = preload("res://ending/doom/doom_space.gdshader")
const SIZE := Vector2i(960, 540)
## Fotogramas clave de la cámara: [segundo, dónde, a dónde mira]. El agujero nace en el origen.
const SHOTS: Array[Array] = [
	[Doom.SPACE, Vector3(-2.7, 1.5, 2.1), Vector3(-2.9, -0.15, 0.0)],
	[10.4, Vector3(-2.1, 0.75, 3.1), Vector3(-2.55, 0.0, 0.0)],
	[Doom.RING_1, Vector3(-0.35, 0.5, 4.3), Vector3(-0.95, 0.0, 0.0)],
	[Doom.RING_3, Vector3(0.3, 0.55, 4.2), Vector3(-0.55, 0.0, 0.0)],
	[Doom.BORN, Vector3(0.35, 0.6, 3.7), Vector3(-0.45, 0.0, 0.0)],
	[19.5, Vector3(0.4, 0.85, 4.6), Vector3(-0.7, 0.0, 0.0)],
	[23.0, Vector3(0.6, 1.1, 4.7), Vector3(-0.75, 0.0, 0.0)],
	[Doom.BREAK, Vector3(0.6, 1.15, 5.0), Vector3(-0.1, 0.0, 0.0)],
	[Doom.TAKEN, Vector3(0.55, 0.95, 4.5), Vector3.ZERO],
	[31.0, Vector3(0.35, 0.5, 2.5), Vector3.ZERO],
	[Doom.BLACK, Vector3(0.0, 0.02, 0.1), Vector3.ZERO],
]
## [segundo, comido, radio del horizonte].
const MEAL: Array[Array] = [
	[Doom.BORN, 0.0, 0.0],
	[Doom.BORN + 0.3, 0.0, 0.17],
	[19.6, 0.03, 0.15],
	[21.0, 0.14, 0.2],
	[23.0, 0.52, 0.32],
	[25.0, 0.86, 0.44],
	[Doom.BREAK, 1.0, 0.52],
	[Doom.TAKEN, 1.0, 0.62],
	[Doom.BLACK, 1.0, 0.8],
]
const RING_AT: Array[float] = [Doom.RING_1, Doom.RING_2, Doom.RING_3]
const RING_SIZE: Array[float] = [1.45, 1.12, 0.84]
## El cuarto sello, grande, detrás del agujero: su luz da la vuelta alrededor.
const BACK_SIZE: float = 3.3

var _view: SubViewport
var _mat: ShaderMaterial
var _rect: TextureRect


## `world`: la ventana del valle, para ponerse encima de él y debajo de las manos.
func build(world: SubViewport) -> void:
	_view = SubViewport.new()
	_view.name = "SpaceViewport"
	_view.size = SIZE
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var canvas := ColorRect.new()
	canvas.size = Vector2(SIZE)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	canvas.material = _mat
	_view.add_child(canvas)
	var layer := CanvasLayer.new()
	layer.name = "SpaceLayer"
	layer.layer = -1
	layer.custom_viewport = world
	add_child(layer)
	_rect = TextureRect.new()
	_rect.texture = _view.get_texture()
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false
	layer.add_child(_rect)


func set_on(on: bool) -> void:
	_rect.visible = on
	_view.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	)


## Pantalla de carga: compila el sombreador (sin verse).
func warm_up() -> void:
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func play(t: float) -> void:
	var i: int = 0
	while i < SHOTS.size() - 2 and t > (SHOTS[i + 1][0] as float):
		i += 1
	var t0: float = SHOTS[i][0]
	var t1: float = SHOTS[i + 1][0]
	var u: float = clampf((t - t0) / (t1 - t0), 0.0, 1.0)
	var pos: Vector3 = _spline(1, i, u)
	var look: Vector3 = _spline(2, i, u)
	var fall: float = clampf((t - Doom.TAKEN) / (Doom.BLACK - Doom.TAKEN), 0.0, 1.0)
	var eye := Basis.looking_at((look - pos).normalized(), Vector3.UP)
	eye = eye.rotated(eye.z, 0.07 * sin(t * 0.45) + 2.6 * fall * fall * fall)
	# El vacío tiembla al nacer el agujero y al romperse los sellos.
	var jolt: float = _kick(t, Doom.BORN) + _kick(t, Doom.BREAK) + 0.25 * smoothstep(22.0, 26.0, t)
	jolt *= Settings.screen_shake
	pos += eye.x * randf_range(-0.03, 0.03) * jolt + eye.y * randf_range(-0.03, 0.03) * jolt
	var meal: Vector2 = _meal(t)
	_mat.set_shader_parameter(&"clock", t)
	_mat.set_shader_parameter(&"eaten", meal.x)
	_mat.set_shader_parameter(&"rs", meal.y)
	_mat.set_shader_parameter(&"cam_pos", pos)
	_mat.set_shader_parameter(&"cam_x", eye.x)
	_mat.set_shader_parameter(&"cam_y", eye.y)
	_mat.set_shader_parameter(&"cam_z", eye.z)
	_mat.set_shader_parameter(&"zoom", lerpf(1.3, 0.72, fall * fall))
	var near: float = smoothstep(20.0, Doom.BREAK, t)
	_mat.set_shader_parameter(&"planet", Vector3(-2.9 + 0.6 * near, 0.0, 0.0))
	var seed: float = smoothstep(Doom.RING_2, Doom.BORN - 0.25, t) * float(t < Doom.BORN - 0.12)
	_mat.set_shader_parameter(&"seed", seed + 4.0 * _kick(t, Doom.BORN) * HdFx.flash_scale)
	var since: float = t - Doom.BORN
	_mat.set_shader_parameter(&"wave", since * 5.5 if since > 0.0 and since < 2.2 else 0.0)
	_seals(t, pos)


static func _kick(t: float, beat: float) -> float:
	return exp((beat - t) * 3.0) if t >= beat else 0.0


func _meal(t: float) -> Vector2:
	if t <= (MEAL[0][0] as float):
		return Vector2.ZERO
	for i: int in MEAL.size() - 1:
		var t1: float = MEAL[i + 1][0]
		if t < t1 or i == MEAL.size() - 2:
			var t0: float = MEAL[i][0]
			var u: float = clampf((t - t0) / (t1 - t0), 0.0, 1.0)
			var a := Vector2(MEAL[i][1] as float, MEAL[i][2] as float)
			return a.lerp(Vector2(MEAL[i + 1][1] as float, MEAL[i + 1][2] as float), u)
	return Vector2.ONE


## Los sellos: tres aros que giran unos dentro de otros, como un giroscopio, y el grande de detrás.
## Se aprietan hasta reventar, sujetan el agujero y al final se rompen uno a uno.
func _seals(t: float, eye: Vector3) -> void:
	var xs := PackedVector3Array()
	var ys := PackedVector3Array()
	var ats := PackedVector3Array()
	var spins := PackedFloat32Array()
	var looks := PackedVector4Array()
	var squeeze: float = pow(clampf((t - Doom.SQUEEZE) / (Doom.BORN - Doom.SQUEEZE), 0.0, 1.0), 1.6)
	var born: float = clampf((t - Doom.BORN) / 0.7, 0.0, 1.0)
	var out: float = 1.0 - pow(1.0 - born, 3.0)
	# Giran cada vez más deprisa al apretarlos.
	var turn: float = (t - Doom.RING_1) * 0.55 + 7.0 * squeeze * squeeze * (1.0 - born) + born * 2.0
	var fight: float = smoothstep(22.5, Doom.BREAK, t)
	for i: int in 3:
		var k: float = clampf((t - RING_AT[i]) / 0.8, 0.0, 1.0)
		var axis: Vector3 = [Vector3(0.2, 1, 0.1), Vector3(1, 0.25, 0), Vector3(0.3, 0.2, 1)][i]
		var b := Basis.looking_at(eye.normalized(), Vector3.UP)
		b = b.rotated(axis.normalized(), turn * (1.0 - 0.22 * i) * (1.0 if i != 1 else -1.0))
		b = b.rotated(b.x.normalized(), 0.35 * (i - 1))
		var size: float = RING_SIZE[i] * (1.0 + 0.4 * pow(1.0 - k, 2.0))
		size *= lerpf(lerpf(1.0, 0.16, squeeze), 1.18, out)
		# Se rompen de dentro a fuera: saltan hacia fuera y se apagan.
		var snap: float = clampf((t - Doom.BREAK - 0.28 * (2 - i)) / 0.7, 0.0, 1.0)
		size *= 1.0 + 2.6 * snap * snap
		var flick: float = 1.0 - 0.6 * fight * float(randf() < 0.35 * fight)
		var power: float = 0.8 + 0.9 * _kick(t, RING_AT[i] + 0.5) + 0.8 * _kick(t, Doom.BORN)
		# Con el agujero abierto se atenúan: el que manda es él.
		power *= flick * (1.0 - snap) * lerpf(1.0, 0.5, out)
		xs.append(b.x)
		ys.append(b.y)
		ats.append(Vector3.ZERO)
		spins.append(t * (0.5 + 0.25 * i) * (1.0 if i % 2 == 0 else -1.0) + 9.0 * squeeze)
		looks.append(
			Vector4(size, k, clampf(0.25 + squeeze * (1.0 - born) + 0.6 * fight, 0.0, 1.0), power)
		)
	var back := Basis.looking_at(eye.normalized(), Vector3.UP)
	back = back.rotated(back.y, 0.5).rotated(back.x, -0.45)
	var shown: float = clampf((t - Doom.RING_3 - 0.5) / 1.2, 0.0, 1.0)
	var gone: float = smoothstep(Doom.BREAK + 0.5, Doom.BREAK + 1.6, t)
	xs.append(back.x)
	ys.append(back.y)
	ats.append(-eye.normalized() * 1.1)
	spins.append(-t * 0.22)
	looks.append(Vector4(BACK_SIZE * (1.0 + gone), shown, 0.15 + 0.6 * fight, 0.6 * (1.0 - gone)))
	_mat.set_shader_parameter(&"seal_x", xs)
	_mat.set_shader_parameter(&"seal_y", ys)
	_mat.set_shader_parameter(&"seal_at", ats)
	_mat.set_shader_parameter(&"seal_spin", spins)
	_mat.set_shader_parameter(&"seal_look", looks)


## Curva suave por los fotogramas clave de `SHOTS` (columna `col`).
func _spline(col: int, i: int, u: float) -> Vector3:
	var p0: Vector3 = SHOTS[maxi(i - 1, 0)][col]
	var p1: Vector3 = SHOTS[i][col]
	var p2: Vector3 = SHOTS[i + 1][col]
	var p3: Vector3 = SHOTS[mini(i + 2, SHOTS.size() - 1)][col]
	return p1.cubic_interpolate(p2, p0, p3, u)
