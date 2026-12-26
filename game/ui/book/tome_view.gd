class_name TomeView
extends TextureRect
## El Libro de Hechizos de verdad: un tomo 3D que el mago levanta con las dos manos, abre y hojea.
## Es un mundo aparte (SubViewport a la resolución de la pantalla) dibujado sobre el valle, como las
## manos (`HandsView3D`). Aquí sólo se ve y se mueve; qué hay en cada página lo decide `SpellBook`
## por `paint`, y las escribe `BookPage` en texturas que se pegan en las hojas (`TomeShape`).

## Las caras que pueden verse a la vez. INNER: las hojas de en medio cuando pasan varias.
enum Face { LEFT, RIGHT, LEAF_FRONT, LEAF_BACK, INNER }

## Número de una página que no existe: sale en blanco.
const NO_PAGE: int = 9999
const PAPER: Shader = preload("res://ui/book/tome_paper.gdshader")
const SOLID: Shader = preload("res://ui/book/tome_solid.gdshader")
const DUST: Shader = preload("res://ui/book/tome_dust.gdshader")
const FOV: float = 45.0
## Distancia del libro a la cámara (m) y tamaño en ella de un píxel de la interfaz (640x360).
const DEPTH: float = 0.62
const PX: float = 0.62 * 0.41421356 / 180.0
## Postura abierto (x: la cabeza del libro hacia atrás) y la de partida, abajo y de canto.
const TILT: float = -0.2
const LIFT := Vector3(0.0, 0.008, 0.0)
const FROM := Vector3(0.05, -0.5, 0.1)
const FROM_TURN := Vector3(-1.0, 0.35, -0.2)
## Segundos que tarda en llegar a las manos y abrirse, y en cerrarse.
const OPEN_SEC: float = 0.75
const CLOSE_SEC: float = 0.42
## Una hoja que pasa, y cuánto se retrasa cada una de las que pasan juntas.
const TURN_SEC: float = 0.42
const RIFFLE_GAP: float = 0.07
const LEAVES: int = 5
## Muñecas, desde el centro del libro (m), y giro de cada mano (grados); la derecha, reflejada.
const WRIST := Vector3(-0.338, -0.268, 0.014)
const WRIST_TURN := Vector3(4.0, 0.0, 4.0)
const NIGHT := Color(0.72, 0.76, 1.0)

## (BookPage, número de página): la deja lista para dibujarse.
var paint: Callable
## Ratón, de -1 a 1 desde el centro.
var mouse := Vector2.ZERO

var _viewport: SubViewport
var _camera: Camera3D
var _rig: Node3D
var _book: Node3D
var _shape := TomeShape.new()
var _pages: Array[BookPage] = []
var _ports: Array[SubViewport] = []
var _stills: Array[MeshInstance3D] = []
var _blocks: Array[MeshInstance3D] = []
var _covers: Array[MeshInstance3D] = []
var _leaves: Array[MeshInstance3D] = []
var _lit: Array[ShaderMaterial] = []
var _hands: Array[Node3D] = []
var _hand_mats: Array[ShaderMaterial] = []
var _dust: GPUParticles3D
var _cover_ports: Array[SubViewport] = []
var _key: DirectionalLight3D
var _t: float = 0.0
## 0 guardado .. 1 abierto en las manos.
var _k: float = 0.0
## Pliego a la vista (la página de la izquierda es el doble) y al que se va.
var _spread: int = 0
var _to: int = 0
## Hojas que pasan ahora, segundos que llevan y hacia dónde (1: adelante). 0 hojas: quieto.
var _flying: int = 0
var _turn_t: float = 0.0
var _dir: int = 1
var _look := Vector2.ZERO


func _init() -> void:
	name = "TomeView"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = blend


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport = SubViewport.new()
	_viewport.name = "TomeViewport"
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.audio_listener_enable_3d = false
	_viewport.positional_shadow_atlas_size = 0
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.fov = FOV
	_camera.near = 0.05
	_camera.far = 4.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.84, 0.95)
	env.ambient_light_energy = 0.4
	_camera.environment = env
	_viewport.add_child(_camera)
	# Luz de arriba a la izquierda, como el resto del arte; la hoja que pasa da sombra a las demás.
	_key = DirectionalLight3D.new()
	_key.rotation_degrees = Vector3(-38.0, -30.0, 0.0)
	_key.light_color = Color(1.0, 0.95, 0.86)
	_key.light_energy = 0.75
	_key.shadow_enabled = true
	_key.shadow_bias = 0.01
	_key.shadow_normal_bias = 0.6
	_key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_key.directional_shadow_max_distance = 1.6
	_viewport.add_child(_key)
	_rig = Node3D.new()
	_viewport.add_child(_rig)
	_book = Node3D.new()
	_book.scale = Vector3.ONE * PX
	_rig.add_child(_book)
	_build_pages()
	_build_book()
	_build_hands()
	_build_dust()
	texture = _viewport.get_texture()
	get_window().size_changed.connect(_resize)
	_resize()
	_pose()


func _build_pages() -> void:
	for i: int in Face.size():
		var page := BookPage.new()
		_ports.append(_canvas(page, BookPage.PAGE))
		_pages.append(page)


## Un lienzo 2D del que sale una textura. Se dibuja sólo cuando cambia (`UPDATE_ONCE`).
func _canvas(content: Control, area: Vector2) -> SubViewport:
	var port := SubViewport.new()
	port.disable_3d = true
	port.size_2d_override = Vector2i(area)
	port.size_2d_override_stretch = true
	port.canvas_item_default_texture_filter = (Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST)
	port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	port.set_meta(&"area", area)
	port.add_child(content)
	_viewport.add_child(port)
	return port


func _build_book() -> void:
	for outside: bool in [false, true]:
		var art := BookCover.new()
		art.outside = outside
		_cover_ports.append(_canvas(art, BookCover.COVER))
	var cover: ArrayMesh = TomeShape.cover()
	for side: int in 2:
		var c := MeshInstance3D.new()
		c.mesh = cover
		for face: int in 2:
			c.set_surface_override_material(
				face, _solid(Color.WHITE, 0.0, _cover_ports[face].get_texture())
			)
		c.set_surface_override_material(2, _solid(BookCover.C_GOLD_DARK))
		_book.add_child(c)
		_covers.append(c)
		var block: MeshInstance3D = _dynamic(_solid(BookPage.C_PAPER, 9.0))
		_blocks.append(block)
		var face_of: int = Face.LEFT if side == 0 else Face.RIGHT
		var tex: Texture2D = _ports[face_of].get_texture()
		_stills.append(_dynamic(_paper(tex, tex)))
	for i: int in LEAVES:
		var leaf: MeshInstance3D = _dynamic(
			_paper(_ports[Face.LEAF_FRONT].get_texture(), _ports[Face.LEAF_BACK].get_texture())
		)
		leaf.visible = false
		_leaves.append(leaf)


func _dynamic(mat: ShaderMaterial) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = ArrayMesh.new()
	m.material_override = mat
	_book.add_child(m)
	return m


func _paper(front: Texture2D, back: Texture2D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = PAPER
	mat.set_shader_parameter(&"front_tex", front)
	mat.set_shader_parameter(&"back_tex", back)
	_lit.append(mat)
	return mat


func _solid(color: Color, sheets: float = 0.0, art: Texture2D = null) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SOLID
	mat.set_shader_parameter(&"color", color)
	mat.set_shader_parameter(&"sheets", sheets)
	if art:
		mat.set_shader_parameter(&"art", art)
	_lit.append(mat)
	return mat


## Las manos del mago, las mismas de siempre, agarrando el libro por las esquinas de abajo.
func _build_hands() -> void:
	for side: int in 2:
		var hand := HandsView3D.MODEL.instantiate() as Node3D
		var mirror: float = 1.0 if side == 0 else -1.0
		hand.position = WRIST * Vector3(mirror, 1.0, 1.0)
		hand.rotation_degrees = WRIST_TURN * Vector3(1.0, mirror, mirror)
		hand.scale.x = mirror
		_rig.add_child(hand)
		_hands.append(hand)
		var mesh := hand.find_children("*", "MeshInstance3D")[0] as MeshInstance3D
		mesh.custom_aabb = AABB(Vector3.ONE * -1.0, Vector3.ONE * 2.0)
		# Su sombra caería encima de las letras.
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hand_mats.append_array(HandsView3D.dress(mesh))
		var player := hand.find_children("*", "AnimationPlayer")[0] as AnimationPlayer
		player.get_animation(&"book").loop_mode = Animation.LOOP_LINEAR
		player.play(&"book")


## Motas de luz que se escapan de las páginas.
func _build_dust() -> void:
	_dust = GPUParticles3D.new()
	_dust.amount = 34
	_dust.lifetime = 2.6
	_dust.emitting = false
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	move.emission_box_extents = Vector3(0.32, 0.2, 0.01)
	move.direction = Vector3(0.0, 1.0, 0.35)
	move.spread = 30.0
	move.initial_velocity_min = 0.02
	move.initial_velocity_max = 0.07
	move.gravity = Vector3.ZERO
	move.scale_min = 0.5
	move.scale_max = 1.2
	_dust.process_material = move
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.0042
	var glow := ShaderMaterial.new()
	glow.shader = DUST
	quad.material = glow
	_dust.draw_pass_1 = quad
	_dust.position = Vector3(0.0, 0.0, 0.03)
	_rig.add_child(_dust)


# --- Mandos ---------------------------------------------------------------------------------


## Lo pone delante, cerrado y abriéndose por el pliego `spread`.
func begin(spread: int, night: float) -> void:
	visible = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_dust.emitting = true
	_spread = spread
	_to = spread
	_flying = 0
	_k = 0.0
	for port: SubViewport in _cover_ports:
		port.render_target_update_mode = SubViewport.UPDATE_ONCE
	HandsView3D.paint_rank(_hand_mats, WizardRanks.def_of(GameState.progression.rank))
	for mat: ShaderMaterial in _lit:
		mat.set_shader_parameter(&"tint", Color.WHITE.lerp(NIGHT, night * 0.6))
	_key.light_color = Color(1.0, 0.95, 0.86).lerp(NIGHT, night)
	repaint()
	_write(Face.INNER, NO_PAGE)
	for leaf: MeshInstance3D in _leaves:
		leaf.visible = false


## Pantalla de carga: lo dibuja unos fotogramas sin enseñarse, para compilar sus sombreadores (la
## primera vez que se pulsa la B no da tirón).
func warm_up() -> void:
	begin(0, 0.0)
	visible = false
	tick(0.01, 1.0)
	turn_to(1)
	tick(TURN_SEC * 0.5, 1.0)
	for i: int in 6:
		await get_tree().process_frame
	if not visible:
		end()


func end() -> void:
	visible = false
	_dust.emitting = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Pliego al que se va (o en el que se está).
func spread() -> int:
	return _to


func turning() -> bool:
	return _flying > 0


## Pasa las hojas hasta el pliego `to`: una por pliego, hasta `LEAVES` a la vez.
func turn_to(to: int) -> void:
	if to == _to:
		return
	if turning():
		_land()
	_dir = signi(to - _spread)
	_to = to
	_turn_t = 0.0
	_flying = mini(absi(to - _spread), LEAVES)
	# La primera lleva delante lo que se deja; la última, detrás, lo que llega.
	for i: int in _flying:
		var first: int = 0 if _dir > 0 else _flying - 1
		var front: Face = Face.LEAF_FRONT if i == first else Face.INNER
		var back: Face = Face.LEAF_BACK if i == _flying - 1 - first else Face.INNER
		var mat: ShaderMaterial = _leaves[i].material_override
		mat.set_shader_parameter(&"front_tex", _ports[front].get_texture())
		mat.set_shader_parameter(&"back_tex", _ports[back].get_texture())
	# Bajo las hojas que vuelan ya está lo que van a destapar.
	var ahead: bool = _dir > 0
	_write(Face.LEAF_FRONT, (_spread if ahead else to) * 2 + 1)
	_write(Face.LEAF_BACK, (to if ahead else _spread) * 2)
	_write(Face.RIGHT if ahead else Face.LEFT, to * 2 + (1 if ahead else 0))


## Vuelve a escribir las páginas a la vista (idioma, algo recién aprendido o el nombre señalado).
func repaint() -> void:
	if turning():
		return
	_write(Face.LEFT, _spread * 2)
	_write(Face.RIGHT, _spread * 2 + 1)


## Página de la izquierda (0) o la derecha (1) del pliego a la vista.
func page(side: int) -> BookPage:
	return _pages[side]


func _write(face: Face, number: int) -> void:
	paint.call(_pages[face], number)
	_pages[face].queue_redraw()
	_ports[face].render_target_update_mode = SubViewport.UPDATE_ONCE


## Se posan las hojas que volaban.
func _land() -> void:
	_flying = 0
	_spread = _to
	for leaf: MeshInstance3D in _leaves:
		leaf.visible = false
	repaint()


## Lo mueve `SpellBook`; `open` va de 0 (guardado) a 1 (abierto en las manos).
func tick(delta: float, open: float) -> void:
	_t += delta
	_k = open
	_look = _look.lerp(mouse, 1.0 - exp(-delta * 6.0))
	if turning():
		_turn_t += delta
		if _turn_t >= TURN_SEC + RIFFLE_GAP * float(_flying - 1):
			_land()
	_pose()


func _pose() -> void:
	# Primero sube, y a medio camino se abre.
	var rise: float = 1.0 - pow(1.0 - clampf(_k / 0.65, 0.0, 1.0), 3.0)
	var spread_k: float = smoothstep(0.3, 1.0, _k)
	var sway := Vector3(sin(_t * 1.1) * 0.0016, sin(_t * 1.7) * 0.0022, 0.0)
	_rig.position = FROM.lerp(LIFT, rise) + sway + Vector3(0.0, 0.0, -DEPTH)
	# Cerrado, el lomo no está en el centro: se corre para que el libro lo esté.
	_rig.position.x -= (1.0 - spread_k) * BookPage.PAGE.x * PX * 0.5
	_rig.rotation = (
		FROM_TURN.lerp(Vector3.ZERO, rise)
		+ Vector3(TILT - _look.y * 0.025, _look.x * 0.035, sin(_t * 0.9) * 0.004)
	)
	var moving: bool = not is_equal_approx(_shape.open, spread_k)
	_shape.open = spread_k
	if moving or (_stills[0].mesh as ArrayMesh).get_surface_count() == 0:
		_reshape()
	_fly()


func _reshape() -> void:
	for side: int in 2:
		var left: bool = side == 0
		_shape.sheet(_stills[side].mesh as ArrayMesh, 1.0 if left else 0.0)
		_shape.block(_blocks[side].mesh as ArrayMesh, left)
		var at: Vector2 = _shape.pivot(left)
		var angle: float = _shape.base_angle(left)
		_covers[side].position = Vector3(at.x, 0.0, at.y)
		_covers[side].rotation.y = -angle
		# Con la bisagra girada media vuelta, la cara de fuera de la izquierda sigue siendo la de atrás.
		_covers[side].scale.z = -1.0 if left else 1.0
	# La mano izquierda espera a que la tapa llegue a ella.
	_hands[0].position.x = lerpf(-0.02, WRIST.x, smoothstep(0.35, 1.0, _shape.open))


func _fly() -> void:
	for i: int in _flying:
		var t: float = clampf((_turn_t - RIFFLE_GAP * float(i)) / TURN_SEC, 0.0, 1.0)
		var e: float = t * t * (3.0 - 2.0 * t)
		var leaf: MeshInstance3D = _leaves[i]
		leaf.visible = true
		var turn: float = clampf(e if _dir > 0 else 1.0 - e, 0.002, 0.998)
		# La primera en salir va encima al despegar y debajo al posarse. La cara de delante mira
		# hacia abajo cuando la hoja ya está a la izquierda: ahí se separa hacia el otro lado.
		var rank: float = lerpf(float(_flying - i), float(i + 1), e)
		_shape.sheet(leaf.mesh as ArrayMesh, turn, 0.3 * rank * (1.0 - 2.0 * turn))


# --- Ratón ----------------------------------------------------------------------------------


## Qué toca `at` (640x360): x, y en px de la página y en z su lado (0 izquierda, 1 derecha), o
## z = -1 si no toca ninguna.
func pick(at: Vector2) -> Vector3:
	var to_book: Transform3D = _book.global_transform.affine_inverse()
	var px: Vector2 = at * (Vector2(_viewport.size) / size)
	var from: Vector3 = to_book * _camera.project_ray_origin(px)
	var dir: Vector3 = (to_book.basis * _camera.project_ray_normal(px)).normalized()
	for side: int in 2:
		var hit: Vector2 = _shape.pick(from, dir, side == 0)
		if hit != Vector2.INF:
			return Vector3(hit.x, hit.y, float(side))
	return Vector3(0.0, 0.0, -1.0)


## Dónde cae en la pantalla (640x360) el punto `at` de la página de ese lado.
func screen_of(side: int, at: Vector2) -> Vector2:
	var line: PackedVector2Array = _shape.curve(1.0 if side == 0 else 0.0)
	var s: float = BookPage.PAGE.x - at.x if side == 0 else at.x
	var p: Vector2 = line[0]
	for i: int in TomeShape.STEPS:
		if TomeShape.at_step(i + 1) >= s:
			var k: float = inverse_lerp(TomeShape.at_step(i), TomeShape.at_step(i + 1), s)
			p = line[i].lerp(line[i + 1], k)
			break
	var world: Vector3 = _book.global_transform * Vector3(p.x, BookPage.PAGE.y * 0.5 - at.y, p.y)
	return _camera.unproject_position(world) * (size / Vector2(_viewport.size))


func _resize() -> void:
	var area_ui: Vector2 = get_viewport().get_visible_rect().size
	var win: Vector2 = Vector2(get_window().size)
	var k: float = clampf(minf(win.x / area_ui.x, win.y / area_ui.y), 1.0, 4.0)
	_viewport.size = Vector2i((area_ui * k).round())
	# Las letras se dibujan al doble de lo que se ven y se reducen: así no bailan con la perspectiva.
	var fine: int = clampi(ceili(k) * 2, 3, 6)
	for port: SubViewport in _ports + _cover_ports:
		var area: Vector2 = port.get_meta(&"area")
		port.size = Vector2i(area) * fine
		if visible:
			port.render_target_update_mode = SubViewport.UPDATE_ONCE
