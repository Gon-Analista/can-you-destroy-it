class_name ScreenDistortion
extends Node
## Deforma la vista del valle (`screen_distortion.gdshader`, como material del
## `SubViewportContainer` del mundo): la magia y las manos se dibujan encima sin deformar, así que
## el hechizo se ve nítido y es el aire de detrás el que reacciona.
##
## - **Burbuja de choque** (`shock`): esfera que crece desde un golpe, en metros del mundo (se
##   proyecta cada fotograma, así que sigue al punto aunque gires). Sale sola con los golpes
##   grandes (`spell_impacted`, ver `AudioDirector.heaviness`) y los resonantes de nivel alto.
## - **Calor** (`heat`): el que tiene fuego lo pide cada fotograma que arde (Bola de Fuego en
##   vuelo, fuego sobre el cristal, Meteoro cayendo y su cráter).
## - **Vacío** (`pinch`): la Gravedad y la Supernova, cada fotograma que tiran.
##
## Las fuentes llaman a las funciones estáticas; sin instancia (tests) no hacen nada. Escala con
## `Settings.screen_shake` (accesibilidad): a 0 no hay distorsión. Sin nada activo, el material
## se quita (cero coste).

const SHADER: Shader = preload("res://fx/screen_distortion.gdshader")
const MAX_SHOCKS: int = 4
const MAX_HEAT: int = 6
const MAX_PINCH: int = 2

static var _inst: ScreenDistortion

## Cámara del valle (para proyectar los puntos del mundo).
var camera: Camera3D

var _view: CanvasItem
var _mat: ShaderMaterial
## El material que tenía la vista (el de PixelSnapCamera): vuelve al apagarse la distorsión.
var _base_material: Material
## Burbujas en curso: centro (mundo), radio final (m), fuerza, edad y duración (s).
var _shock_pos: PackedVector3Array = []
var _shock_data: Array[Vector4] = []
var _next_shock: int = 0
## Lo pedido este fotograma (mundo + radio m, fuerza).
var _heat_q: Array[Vector4] = []
var _heat_k: PackedFloat32Array = []
var _pinch_q: Array[Vector4] = []
var _pinch_k: PackedFloat32Array = []
var _clock: float = 0.0
var _on: bool = false


## `view`: el `SubViewportContainer` del valle.
func setup(view: CanvasItem, cam: Camera3D) -> void:
	_view = view
	_base_material = view.material
	camera = cam
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	for i: int in MAX_SHOCKS:
		_shock_pos.append(Vector3.ZERO)
		_shock_data.append(Vector4.ZERO)


func _enter_tree() -> void:
	_inst = self


func _exit_tree() -> void:
	if _inst == self:
		_inst = null


func _ready() -> void:
	# Después de los hechizos: lo que pidan este fotograma ya está en la cola.
	process_priority = 100
	var events: Node = get_node_or_null(^"/root/Events")
	if events:
		events.connect(&"spell_impacted", _on_impacted)


## Burbuja de choque en `pos` que crece hasta `radius` m en `sec` s con fuerza `strength` (0..1).
static func shock(pos: Vector3, radius: float, strength: float, sec: float = 0.6) -> void:
	if _inst:
		_inst._add_shock(pos, radius, strength, sec)


## Aire caliente en `pos` (radio `radius` m, fuerza 0..1) este fotograma.
static func heat(pos: Vector3, radius: float, strength: float) -> void:
	if _inst and strength > 0.01 and _inst._heat_q.size() < 24:
		_inst._heat_q.append(Vector4(pos.x, pos.y, pos.z, radius))
		_inst._heat_k.append(strength)


## Vacío que tira de la imagen hacia `pos` (radio `radius` m, fuerza 0..1) este fotograma.
static func pinch(pos: Vector3, radius: float, strength: float) -> void:
	if _inst and absf(strength) > 0.01 and _inst._pinch_q.size() < 8:
		_inst._pinch_q.append(Vector4(pos.x, pos.y, pos.z, radius))
		_inst._pinch_k.append(strength)


func _add_shock(pos: Vector3, radius: float, strength: float, sec: float) -> void:
	_shock_pos[_next_shock] = pos
	_shock_data[_next_shock] = Vector4(radius, clampf(strength, 0.0, 1.0), 0.0, maxf(sec, 0.05))
	_next_shock = (_next_shock + 1) % MAX_SHOCKS


## Burbuja de choque de un golpe (si pesa lo bastante, ver `AudioDirector.heaviness`).
static func react(hit: SpellHit) -> void:
	if _inst:
		_inst._on_impacted(hit)


func _on_impacted(hit: SpellHit) -> void:
	if hit.warmup or not hit.by_player:
		return
	var k: float = AudioDirector.heaviness(hit)
	if k < 0.2:
		return
	shock(hit.position + hit.normal * 0.5, lerpf(4.0, 22.0, k) * hit.size, 0.45 + 0.55 * k)


func _process(delta: float) -> void:
	_clock += delta
	var amount: float = Settings.screen_shake
	var shocks: Array[Vector4] = []
	var heats: Array[Vector4] = []
	var pinches: Array[Vector4] = []
	var vs: Vector2 = Vector2(640.0, 360.0)
	var ok: bool = camera != null and camera.is_inside_tree() and amount > 0.01
	if ok:
		vs = camera.get_viewport().get_visible_rect().size
	for i: int in MAX_SHOCKS:
		var s: Vector4 = _shock_data[i]
		if s.y <= 0.0:
			shocks.append(Vector4.ZERO)
			continue
		s.z += delta
		_shock_data[i] = s
		var u: float = s.z / s.w
		if u >= 1.0:
			_shock_data[i] = Vector4.ZERO
			shocks.append(Vector4.ZERO)
			continue
		var grow: float = 1.0 - pow(1.0 - u, 2.6)
		var fade: float = (1.0 - u) * (1.0 - u) * smoothstep(0.0, 0.08, u)
		shocks.append(
			_screen(_shock_pos[i], s.x * grow, s.y * fade * amount, vs) if ok else Vector4.ZERO
		)
	_pack(_heat_q, _heat_k, MAX_HEAT, heats, amount, vs, ok)
	_pack(_pinch_q, _pinch_k, MAX_PINCH, pinches, amount, vs, ok)
	_heat_q.clear()
	_heat_k.clear()
	_pinch_q.clear()
	_pinch_k.clear()
	var any: bool = false
	for v: Vector4 in shocks + heats + pinches:
		if v.w != 0.0:
			any = true
			break
	if any != _on and _view:
		_on = any
		_view.material = _mat if any else _base_material
	if not any:
		return
	_mat.set_shader_parameter(&"shocks", shocks)
	_mat.set_shader_parameter(&"heats", heats)
	_mat.set_shader_parameter(&"pinches", pinches)
	_mat.set_shader_parameter(&"aspect", vs.x / maxf(vs.y, 1.0))
	_mat.set_shader_parameter(&"clock", _clock)


## Las `cap` fuentes más fuertes de la cola, en pantalla.
func _pack(
	q: Array[Vector4],
	k: PackedFloat32Array,
	cap: int,
	out: Array[Vector4],
	amount: float,
	vs: Vector2,
	ok: bool
) -> void:
	var order: Array[int] = []
	for i: int in q.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return absf(k[a]) > absf(k[b]))
	for j: int in cap:
		if ok and j < order.size():
			var v: Vector4 = q[order[j]]
			out.append(_screen(Vector3(v.x, v.y, v.z), v.w, k[order[j]] * amount, vs))
		else:
			out.append(Vector4.ZERO)


## `pos` (mundo) con radio `radius` m en pantalla: centro en UV, radio en alturas de pantalla.
func _screen(pos: Vector3, radius: float, strength: float, vs: Vector2) -> Vector4:
	if camera.is_position_behind(pos):
		return Vector4.ZERO
	var c: Vector2 = camera.unproject_position(pos)
	var right: Vector3 = camera.global_basis.x
	var e: Vector2 = camera.unproject_position(pos + right * radius)
	var r: float = c.distance_to(e) / maxf(vs.y, 1.0)
	var uv: Vector2 = c / vs
	if uv.x < -0.5 - r or uv.x > 1.5 + r or uv.y < -0.5 - r or uv.y > 1.5 + r:
		return Vector4.ZERO
	return Vector4(uv.x, uv.y, minf(r, 2.5), strength)
