class_name SkyDome
extends TextureRect
## El cielo del Grimorio: un mundo 3D aparte (SubViewport a la resolución de la pantalla) con la
## nebulosa, miles de estrellas y las constelaciones de `StarChart` colgadas en un anillo alrededor
## de la cámara. Aquí sólo se ve; lo que se elige y se compra lo lleva `Grimoire`.
##
## Medidas: la constelación que se mira está a `RADIUS` y con el campo de visión normal (`FOV`)
## 1 px de su lienzo = 1 px de la interfaz (640x360), así que las letras pixel art caen a su lado.

## Lado de cada icono en la hoja de las estrellas.
const SHEET_PX: int = 128
const NEBULA: Texture2D = preload("res://ui/sky/nebula.webp")
const FIGURES: Dictionary[StringName, Texture2D] = {
	&"mage": preload("res://ui/sky/figure_mage.webp"),
	&"phoenix": preload("res://ui/sky/figure_phoenix.webp"),
	&"stag": preload("res://ui/sky/figure_stag.webp"),
	&"serpent": preload("res://ui/sky/figure_serpent.webp"),
	&"ship": preload("res://ui/sky/figure_ship.webp"),
	&"turtle": preload("res://ui/sky/figure_turtle.webp"),
	&"eye": preload("res://ui/sky/figure_eye.webp"),
	&"heart": preload("res://ui/sky/figure_heart.webp"),
	&"owl": preload("res://ui/sky/figure_owl.webp"),
}
const DUST_SHADER: Shader = preload("res://ui/sky/sky_dust.gdshader")
const RADIUS: float = 20.0
## Distancia focal en px de la interfaz: 40° (lo que separa dos constelaciones) son 480 px.
const FOCAL: float = 572.0
const UNIT: float = RADIUS / FOCAL
## Campo de visión vertical con esa focal, y el del principio de la mirada (gran angular).
const FOV: float = 34.93
const FOV_WIDE: float = 74.0
## Dónde queda el centro de la constelación en la pantalla (a la derecha va la ficha).
const CENTER := Vector2(220, 184)
const SCREEN := Vector2(640, 360)
## Con cuánta inclinación empieza la cámara (el mago aún mira al valle y levanta la cabeza).
const PITCH_FROM: float = -0.75
const STARS: int = 2600
const BRIGHT_STARS: int = 70
const MOTES: int = 130
const STAR_PX: float = 124.0
const LINK_PX: float = 14.0
## Cuánto desplaza la vista el ratón (px de la interfaz, de lado a lado).
const PARALLAX := Vector2(16.0, 10.0)


## Una constelación montada en el cielo.
class StarTree:
	extends RefCounted
	var page: int
	var stars: Array[StarChart.Star] = []
	var root: Node3D
	var figure: ShaderMaterial
	var points: Array[MeshInstance3D] = []
	## Trazo hasta cada estrella desde la que la sostiene (null para la raíz).
	var links: Array[MeshInstance3D] = []
	var states: PackedInt32Array = []
	var fill: PackedFloat32Array = []
	var wake: PackedFloat32Array = []
	var flash: PackedFloat32Array = []
	var hover: PackedFloat32Array = []
	var dim: float = 0.0
	var beat: float = 0.0
	var done: float = 0.0
	var done_to: float = 0.0
	var sealed: bool = false


var constellations: Array[StarTree] = []
## Estrella señalada en la constelación abierta (-1: ninguna).
var pointed: int = -1
## Ratón, de -1 a 1 desde el centro.
var mouse := Vector2.ZERO

var _viewport: SubViewport
var _camera: Camera3D
var _env: Environment
var _nebula: ShaderMaterial
var _star_mat: ShaderMaterial
var _reveal: ShaderMaterial
var _burst: GPUParticles3D
var _page: int = 0
## Giro del anillo, en constelaciones (sin envolver: 9 = una vuelta entera).
var _turn: float = 0.0
var _turn_to: float = 0.0
var _turn_vel: float = 0.0
var _look := Vector2.ZERO
var _open: float = 0.0
var _kick: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_reveal = ShaderMaterial.new()
	_reveal.shader = preload("res://ui/sky/sky_reveal.gdshader")
	_reveal.set_shader_parameter(&"noise", _soft_noise())
	material = _reveal
	_viewport = SubViewport.new()
	_viewport.name = "SkyViewport"
	_viewport.own_world_3d = true
	_viewport.audio_listener_enable_3d = false
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.near = 0.1
	_camera.far = 200.0
	_env = _make_environment()
	_camera.environment = _env
	_viewport.add_child(_camera)
	_camera.make_current()
	_build_backdrop()
	_build_constellations()
	_build_burst()
	texture = _viewport.get_texture()
	get_window().size_changed.connect(_resize)
	_resize()


## Enciende o apaga el dibujo del cielo (cerrado no cuesta nada).
func set_live(on: bool) -> void:
	visible = on
	_star_mat.set_shader_parameter(&"flash_scale", HdFx.flash_scale)
	_viewport.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	)


## Dibuja unos fotogramas sin enseñarse, chispas incluidas (compila los sombreadores al cargar).
func warm_up() -> void:
	sync(false)
	set_open(1.0)
	tick(0.01)
	_burst.global_position = current().points[0].global_position
	_burst.restart()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i: int in 6:
		await get_tree().process_frame
	if not visible or not is_visible_in_tree():
		set_live(false)


## 0 = el valle, 1 = el cielo entero. Mueve la entrada: la noche que cae y la cabeza que sube.
func set_open(k: float) -> void:
	_open = k
	_reveal.set_shader_parameter(&"open", k)


## Mira a la constelación `page` por el lado más corto. `now`: sin girar.
func look_at_page(page: int, now: bool = false) -> void:
	_page = page
	var n: float = float(StarChart.PAGES.size())
	_turn_to = _turn + wrapf(float(page) - _turn, -n * 0.5, n * 0.5)
	if now:
		_turn = _turn_to
		_turn_vel = 0.0


func current() -> StarTree:
	return constellations[_page]


## Velocidad del giro (0 quieto .. 1 a tope), para apagar los textos mientras se gira.
func turning() -> float:
	return clampf(absf(_turn_to - _turn) * 3.0, 0.0, 1.0)


## Dónde cae en la pantalla (640x360) la estrella `i` de la constelación abierta.
func screen_of(i: int) -> Vector2:
	return _camera.unproject_position(current().points[i].global_position) / _scale()


## Estrella de la constelación abierta bajo `p` (640x360), o -1. Los medallones tienen más radio.
func star_at(p: Vector2) -> int:
	var best: int = -1
	var best_d: float = INF
	var c: StarTree = current()
	for i: int in c.stars.size():
		if not c.points[i].visible or c.stars[i].node == null:
			continue
		var d: float = screen_of(i).distance_to(p)
		var reach: float = 11.0 if c.stars[i].is_trunk() else 18.0
		if d <= reach and d < best_d:
			best = i
			best_d = d
	return best


## Pone cada estrella en el estado de la partida. `animate`: lo que cambia se ve cambiar (la luz
## corre por la rama y las que se abren despiertan); si no, de golpe.
func sync(animate: bool) -> void:
	var prog: Progression = GameState.progression
	for c: StarTree in constellations:
		c.sealed = StarChart.is_sealed(c.page, prog)
		var t: Vector2i = StarChart.tally(c.stars, prog)
		c.done_to = 0.0 if c.sealed else float(t.x) / float(maxi(t.y, 1))
		if not animate:
			c.done = c.done_to
		for i: int in c.stars.size():
			var s: StarChart.Star = c.stars[i]
			var st: int = StarChart.state_of(s, prog)
			if c.sealed or (s.node != null and not prog.is_revealed(s.node)):
				st = StarChart.State.ASLEEP
			var was: int = c.states[i]
			c.states[i] = st
			c.points[i].visible = s.node == null or prog.is_revealed(s.node)
			if c.links[i]:
				c.links[i].visible = c.points[i].visible
			var lit: bool = _is_lit(c, i, prog)
			if not animate:
				c.fill[i] = 1.0 if lit else 0.0
				c.wake[i] = 1.0
			elif was == StarChart.State.ASLEEP and st != StarChart.State.ASLEEP:
				# Despierta cuando le llega la luz de la que la sostiene.
				c.wake[i] = -0.35
			_paint(c, i)


## Fogonazo de la estrella `i` de la constelación abierta y la figura que late con ella.
func celebrate(i: int, big: bool) -> void:
	var c: StarTree = current()
	c.flash[i] = 1.0
	c.beat = 1.0
	_kick = 1.0 if big else 0.55
	_burst.global_position = c.points[i].global_position
	_burst.amount_ratio = 1.0 if big else 0.55
	(_burst.process_material as ParticleProcessMaterial).color = StarChart.color_of(c.page)
	_burst.restart()


## Lo mueve `Grimoire` (con el juego parado o a cámara lenta sigue igual).
func tick(delta: float) -> void:
	# Giro del anillo: muelle con freno crítico, sin pasarse.
	var w: float = 9.0
	_turn_vel += ((_turn_to - _turn) * w * w - 2.0 * w * _turn_vel) * minf(delta, 0.03)
	_turn += _turn_vel * minf(delta, 0.03)
	_look = _look.lerp(mouse, 1.0 - exp(-delta * 5.0))
	_kick = maxf(0.0, _kick - delta * 2.6)
	_aim()
	for c: StarTree in constellations:
		_tick_constellation(c, delta)


func _aim() -> void:
	var e: float = 1.0 - pow(1.0 - _open, 3.0)
	var swing: float = clampf(absf(_turn_vel) * 0.16, 0.0, 1.0)
	_camera.fov = lerpf(FOV_WIDE, FOV, e) + swing * 9.0 - _kick * _kick * 1.6
	# La constelación queda a la izquierda: la cámara apunta un poco a su derecha y abajo.
	var off := (SCREEN * 0.5 - CENTER) * Vector2(1.0, 1.0)
	off += _look * PARALLAX
	var yaw: float = PI - _turn * _step() - atan(off.x / FOCAL)
	var pitch: float = -atan(off.y / FOCAL) + lerpf(PITCH_FROM, 0.0, e)
	_camera.rotation = Vector3(pitch, yaw, -clampf(_turn_vel * 0.012, -0.07, 0.07))


func _step() -> float:
	return TAU / float(StarChart.PAGES.size())


func _tick_constellation(c: StarTree, delta: float) -> void:
	# Las de al lado se ven a media luz; las de detrás ni se dibujan.
	var n: float = float(StarChart.PAGES.size())
	var away: float = absf(wrapf(float(c.page) - _turn, -n * 0.5, n * 0.5))
	c.root.visible = away < 2.6
	if not c.root.visible:
		return
	c.dim = lerpf(1.0, 0.4, smoothstep(0.15, 0.9, away))
	c.beat = maxf(0.0, c.beat - delta * 0.75)
	c.done = lerpf(c.done, c.done_to, 1.0 - exp(-delta * 3.0))
	c.figure.set_shader_parameter(&"dim", c.dim * (0.45 if c.sealed else 1.0))
	c.figure.set_shader_parameter(&"beat", c.beat)
	c.figure.set_shader_parameter(&"done", c.done)
	var prog: Progression = GameState.progression
	for i: int in c.stars.size():
		var on: float = 1.0 if c.page == _page and i == pointed else 0.0
		c.hover[i] = lerpf(c.hover[i], on, 1.0 - exp(-delta * 14.0))
		c.flash[i] = maxf(0.0, c.flash[i] - delta * 1.1)
		c.fill[i] = move_toward(c.fill[i], 1.0 if _is_lit(c, i, prog) else 0.0, delta * 2.6)
		c.wake[i] = minf(1.0, c.wake[i] + delta * 1.8)
		var p: MeshInstance3D = c.points[i]
		p.set_instance_shader_parameter(&"hover", c.hover[i])
		p.set_instance_shader_parameter(&"flash", c.flash[i])
		p.set_instance_shader_parameter(&"wake", c.wake[i])
		p.set_instance_shader_parameter(&"dim", c.dim)
		if c.links[i]:
			c.links[i].set_instance_shader_parameter(&"fill", c.fill[i])
			c.links[i].set_instance_shader_parameter(&"dim", c.dim)


## El trazo hasta la estrella `i` está encendido: ella tiene algún nivel (y la que la sostiene).
func _is_lit(c: StarTree, i: int, prog: Progression) -> bool:
	var s: StarChart.Star = c.stars[i]
	if s.node == null or c.sealed:
		return false
	return prog.get_level(s.node.id) > maxi(s.level, 0)


func _paint(c: StarTree, i: int) -> void:
	var s: StarChart.Star = c.stars[i]
	var p: MeshInstance3D = c.points[i]
	p.set_instance_shader_parameter(&"state", float(c.states[i]))
	if s.node and not s.is_trunk():
		p.set_instance_shader_parameter(&"level", float(GameState.progression.get_level(s.node.id)))
	if c.links[i]:
		c.links[i].set_instance_shader_parameter(
			&"open", 0.0 if c.states[i] == StarChart.State.ASLEEP else 1.0
		)


# --- Montaje --------------------------------------------------------------------------------


func _resize() -> void:
	var win: Vector2i = get_window().size
	var k: float = maxf(1.0, minf(float(win.x) / SCREEN.x, float(win.y) / SCREEN.y))
	_viewport.size = Vector2i((SCREEN * k).round())


func _scale() -> float:
	return float(_viewport.size.x) / SCREEN.x


func _make_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.95
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var levels: PackedFloat32Array = [0.0, 1.0, 0.8, 0.6, 0.35, 0.0, 0.0]
	for i: int in levels.size():
		env.set_glow_level(i, levels[i])
	return env


static func _soft_noise() -> NoiseTexture2D:
	var fast := FastNoiseLite.new()
	fast.frequency = 0.012
	fast.fractal_octaves = 5
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = fast
	return tex


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, priority: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	mat.render_priority = priority
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


func _build_backdrop() -> void:
	var ball := SphereMesh.new()
	ball.radius = 100.0
	ball.height = 200.0
	ball.radial_segments = 48
	ball.rings = 24
	_nebula = ShaderMaterial.new()
	_nebula.shader = preload("res://ui/sky/sky_nebula.gdshader")
	_nebula.set_shader_parameter(&"panorama", NEBULA)
	_add_mesh(_viewport_root(), ball, _nebula, -100)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var far: MultiMesh = _dust(STARS)
	for i: int in STARS:
		var bright: bool = i < BRIGHT_STARS
		# Más estrellas cerca del anillo (la Vía Láctea) y algunas por todo el cielo.
		var y: float = (
			clampf(rng.randfn(0.0, 0.32), -0.95, 0.95) if i % 4 else rng.randf() * 1.9 - 0.95
		)
		var a: float = rng.randf() * TAU
		var flat: float = sqrt(1.0 - y * y)
		var px: float = rng.randf_range(16.0, 30.0) if bright else 2.6 + pow(rng.randf(), 4.0) * 7.0
		var size_m: float = px * UNIT * 3.0
		far.set_instance_transform(
			i,
			Transform3D(
				Basis.from_scale(Vector3.ONE * size_m),
				Vector3(cos(a) * flat, y, sin(a) * flat) * RADIUS * 3.0
			)
		)
		far.set_instance_color(
			i, _star_color(rng) * (1.0 if bright else rng.randf_range(0.35, 1.0))
		)
		far.set_instance_custom_data(i, Color(rng.randf(), 1.0 if bright else 0.0, 0.0))
	# Motas cercanas: con el vaivén de la cámara dan profundidad.
	var near: MultiMesh = _dust(MOTES)
	for i: int in MOTES:
		var a: float = rng.randf() * TAU
		var d: float = rng.randf_range(5.0, 14.0)
		near.set_instance_transform(
			i,
			Transform3D(
				Basis.from_scale(Vector3.ONE * d / FOCAL * rng.randf_range(4.0, 11.0)),
				Vector3(cos(a) * d, rng.randf_range(-0.4, 0.4) * d, sin(a) * d)
			)
		)
		near.set_instance_color(i, _star_color(rng) * rng.randf_range(0.1, 0.35))
		near.set_instance_custom_data(i, Color(rng.randf(), 0.0, 0.0))


## Color de estrella de verdad: casi todas blancas o azuladas, alguna dorada o rojiza.
static func _star_color(rng: RandomNumberGenerator) -> Color:
	var k: float = rng.randf()
	if k < 0.5:
		return Color(0.78, 0.86, 1.0)
	if k < 0.78:
		return Color(1.0, 0.97, 0.92)
	return Color(1.0, 0.82, 0.58) if k < 0.93 else Color(1.0, 0.62, 0.5)


func _viewport_root() -> Node3D:
	var r: Node3D = _viewport.get_node_or_null(^"Sky") as Node3D
	if r == null:
		r = Node3D.new()
		r.name = "Sky"
		_viewport.add_child(r)
	return r


func _dust(count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = count
	var mat := ShaderMaterial.new()
	mat.shader = DUST_SHADER
	mat.render_priority = -90
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.extra_cull_margin = 1000.0
	_viewport_root().add_child(node)
	return mm


func _build_constellations() -> void:
	var icons: Array[StringName] = []
	var icon_at: Dictionary[int, int] = {}
	for i: int in GameState.UPGRADES.size():
		icon_at[i] = icons.size()
		icons.append(GrimoireIcons.of(GameState.UPGRADES[i].id))
	_star_mat = ShaderMaterial.new()
	_star_mat.shader = preload("res://ui/sky/sky_star.gdshader")
	_star_mat.set_shader_parameter(&"icons", _icon_sheet(icons))
	_star_mat.set_shader_parameter(&"icon_grid", _grid(icons.size()))
	_star_mat.set_shader_parameter(&"extent", STAR_PX)
	var link_mat := ShaderMaterial.new()
	link_mat.shader = preload("res://ui/sky/sky_link.gdshader")
	link_mat.set_shader_parameter(&"width", LINK_PX)
	var star_quad := QuadMesh.new()
	star_quad.size = Vector2.ONE * STAR_PX * UNIT
	var link_quad := QuadMesh.new()
	link_quad.size = Vector2(1.0, LINK_PX * UNIT)
	var figure_quad := QuadMesh.new()
	figure_quad.size = StarChart.CANVAS * UNIT
	for page: int in StarChart.PAGES.size():
		var c := StarTree.new()
		c.page = page
		c.stars = StarChart.build(page, GameState.UPGRADES)
		c.root = Node3D.new()
		var lon: float = -float(page) * _step()
		c.root.position = Vector3(sin(lon), 0.0, cos(lon)) * RADIUS
		# Mira al centro: su derecha es la de la pantalla.
		c.root.rotation.y = lon + PI
		_viewport_root().add_child(c.root)
		c.figure = ShaderMaterial.new()
		c.figure.shader = preload("res://ui/sky/sky_figure.gdshader")
		var name_id: StringName = StarChart.PAGES[page][3]
		c.figure.set_shader_parameter(&"art", FIGURES[name_id])
		c.figure.set_shader_parameter(&"tint", StarChart.color_of(page))
		_add_mesh(c.root, figure_quad, c.figure, 0)
		for i: int in c.stars.size():
			_add_star(c, i, icon_at, star_quad, link_quad, link_mat)
		constellations.append(c)


func _add_star(
	c: StarTree,
	i: int,
	icon_at: Dictionary[int, int],
	star_quad: Mesh,
	link_quad: Mesh,
	link_mat: ShaderMaterial
) -> void:
	var s: StarChart.Star = c.stars[i]
	var tint: Color = StarChart.color_of(c.page)
	var at: Vector3 = _spot(s.pos)
	var link: MeshInstance3D = null
	if s.parent >= 0:
		var from: Vector3 = _spot(c.stars[s.parent].pos)
		var d: Vector3 = at - from
		link = _add_mesh(c.root, link_quad, link_mat, 1)
		link.position = (from + at) * 0.5
		link.basis = (
			Basis(Vector3.BACK, atan2(d.y, d.x)) * Basis.from_scale(Vector3(d.length(), 1.0, 1.0))
		)
		link.set_instance_shader_parameter(&"tint", tint)
		link.set_instance_shader_parameter(&"span", d.length() / UNIT)
		link.set_instance_shader_parameter(&"seed", fposmod(float(i) * 0.37, 1.0))
	c.links.append(link)
	var p: MeshInstance3D = _add_mesh(c.root, star_quad, _star_mat, 2)
	p.position = at
	p.set_instance_shader_parameter(&"tint", tint)
	p.set_instance_shader_parameter(&"seed", fposmod(float(i) * 0.61 + float(c.page) * 0.17, 1.0))
	if s.node == null:
		p.set_instance_shader_parameter(&"core", 4.0)
	elif s.is_trunk():
		p.set_instance_shader_parameter(&"core", _core_of(s))
	else:
		p.set_instance_shader_parameter(&"icon", float(icon_at[s.index]))
		p.set_instance_shader_parameter(&"max_level", float(s.node.get_max_level()))
	c.points.append(p)
	c.states.append(StarChart.State.ASLEEP)
	c.fill.append(0.0)
	c.wake.append(1.0)
	c.flash.append(0.0)
	c.hover.append(0.0)


## Tamaño de una estrella del tronco: crecen, y más en los hitos (círculos, Ascensión, Apoteosis
## y las tres bombas).
static func _core_of(s: StarChart.Star) -> float:
	if s.node.is_nuke_purchase(s.level):
		return 6.6
	if s.node.is_apotheosis_purchase(s.level):
		return 6.0
	if s.level + 2 == ElementDef.APEX_LEVEL:
		return 5.4
	if s.level + 2 == ElementDef.ASCENDED_LEVEL:
		return 4.4
	return 3.0 + float(s.level) * 0.08


## Del lienzo de la figura a la constelación.
static func _spot(p: Vector2) -> Vector3:
	var q: Vector2 = (p - StarChart.CANVAS * 0.5) * UNIT
	return Vector3(q.x, -q.y, 0.0)


## Casillas por lado de la hoja de iconos.
static func _grid(count: int) -> float:
	return ceilf(sqrt(float(count)))


## Los iconos de las mejoras en una hoja cuadrada, para el sombreador de las estrellas.
static func _icon_sheet(icons: Array[StringName]) -> ImageTexture:
	var side: int = int(_grid(icons.size()))
	var sheet := Image.create(side * SHEET_PX, side * SHEET_PX, false, Image.FORMAT_RGBA8)
	for k: int in icons.size():
		var img: Image = GameIcons.image(icons[k]).duplicate() as Image
		img.convert(Image.FORMAT_RGBA8)
		img.resize(SHEET_PX, SHEET_PX, Image.INTERPOLATE_LANCZOS)
		@warning_ignore("integer_division")
		var cell := Vector2i(k % side, k / side)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), cell * SHEET_PX)
	sheet.generate_mipmaps()
	return ImageTexture.create_from_image(sheet)


## Chispas que salen de la estrella al inscribir.
func _build_burst() -> void:
	_burst = GPUParticles3D.new()
	_burst.amount = 90
	_burst.lifetime = 1.3
	_burst.one_shot = true
	_burst.explosiveness = 0.95
	_burst.emitting = false
	_burst.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 6.0 * UNIT
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.flatness = 0.6
	pm.initial_velocity_min = 25.0 * UNIT
	pm.initial_velocity_max = 150.0 * UNIT
	pm.damping_min = 60.0 * UNIT
	pm.damping_max = 110.0 * UNIT
	pm.gravity = Vector3(0, 14.0 * UNIT, 0)
	pm.scale_min = 0.35
	pm.scale_max = 1.0
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	var fade_tex := CurveTexture.new()
	fade_tex.curve = fade
	pm.scale_curve = fade_tex
	_burst.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 9.0 * UNIT
	_burst.draw_pass_1 = quad
	var mat := ShaderMaterial.new()
	mat.shader = DUST_SHADER
	mat.render_priority = 3
	_burst.material_override = mat
	_viewport_root().add_child(_burst)
