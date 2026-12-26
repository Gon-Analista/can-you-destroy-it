class_name HandsView3D
extends TextureRect
## Las manos del mago en 3D (`wizard_hand.glb`, hecho en Blender): un mundo aparte con su cámara y
## sus luces, dibujado sobre el valle a su misma resolución. `WizardHands` manda: le dice en píxeles
## de 640x360 dónde va cada muñeca y qué brillo tiene, y le pregunta dónde flota la llama.
## La mano derecha es la izquierda reflejada.

const MODEL: PackedScene = preload("res://player/hands/wizard_hand.glb")
const SHADER: Shader = preload("res://player/hands/wizard_hand.gdshader")
const OUTLINE: Shader = preload("res://player/hands/wizard_hand_outline.gdshader")
const SKIN_TEX: Texture2D = preload("res://player/hands/wizard_hand_skin.png")
## Material del modelo -> (tipo en el sombreador, color, color en sombra).
const LOOK: Dictionary[StringName, Array] = {
	&"Piel": [0, Color("fbb48c"), Color("b8573f")],
	&"Oro": [1, Color("f2ae2b"), Color("8a4a10")],
	&"Ribete": [1, Color("f2ae2b"), Color("8a4a10")],
	&"Gema": [2, Color("2f97e3"), Color("155da2")],
	&"Una": [3, Color("ffd2b8"), Color("c97a62")],
	&"Tela": [4, Color("5b1a5e"), Color("260b33")],
}
const FOV: float = 45.0
## Distancia de las manos a la cámara (m): a ésta, una mano abierta mide unos 145 px de 360.
const DEPTH: float = 0.58
const VIEW_H: float = 360.0
## Dónde flota la llama respecto a la muñeca, en ejes de la mano: sobre la palma y, si la mano está
## de espaldas, por encima de los dedos (la llama se dibuja siempre delante).
const FLAME_PALM := Vector3(-0.004, 0.118, 0.066)
const FLAME_BACK := Vector3(-0.006, 0.2, 0.0)
const NIGHT_LIGHT := Color(0.5, 0.56, 0.9)
## Vaivén de la boca de la manga: rigidez y freno del muelle, y tope en radianes.
const SLEEVE_STIFF: float = 90.0
const SLEEVE_DAMP: float = 9.0
const SLEEVE_MAX: float = 0.38

var animators: Array[HandAnimator] = []

var _viewport: SubViewport
var _camera: Camera3D
var _key: DirectionalLight3D
var _fill: DirectionalLight3D
var _env: Environment
var _models: Array[Node3D] = []
var _skeletons: Array[Skeleton3D] = []
## Materiales de cada mano: comparten el rango; el brillo del sello es de cada una.
var _mats: Array[Array] = [[], []]
var _lamps: Array[OmniLight3D] = []
var _charge_fx: Array[HandChargeFx] = []
var _hand_bone: int = -1
var _sleeve_bone: int = -1
var _last_wrist: Array[Vector2] = [Vector2.INF, Vector2.INF]
var _sway: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _sway_vel: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]


func _init() -> void:
	name = "HandsView3D"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = blend


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "HandsViewport"
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.audio_listener_enable_3d = false
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.fov = FOV
	_camera.near = 0.05
	_camera.far = 3.0
	_viewport.add_child(_camera)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_camera.environment = _env
	# Luz de arriba a la izquierda, como el resto del arte, y un relleno frío por la derecha.
	_key = _sun(Vector3(-44.0, -34.0, 0.0))
	_fill = _sun(Vector3(-8.0, 62.0, 0.0))
	for side: int in 2:
		_add_hand(side)
	for i: int in 3:
		var lamp := OmniLight3D.new()
		lamp.omni_attenuation = 1.2
		_viewport.add_child(lamp)
		_lamps.append(lamp)
	texture = _viewport.get_texture()
	set_night(0.0)
	_resize()


func _sun(angles: Vector3) -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = angles
	_viewport.add_child(sun)
	return sun


func _add_hand(side: int) -> void:
	var model := MODEL.instantiate() as Node3D
	model.name = "HandL" if side == 0 else "HandR"
	model.scale.x = 1.0 if side == 0 else -1.0
	_viewport.add_child(model)
	_models.append(model)
	var skeleton := model.find_children("*", "Skeleton3D")[0] as Skeleton3D
	_skeletons.append(skeleton)
	_hand_bone = skeleton.find_bone("hand")
	_sleeve_bone = skeleton.find_bone("sleeve")
	var mesh := model.find_children("*", "MeshInstance3D")[0] as MeshInstance3D
	# El esqueleto saca los dedos de la caja de la pose de reposo.
	mesh.custom_aabb = AABB(Vector3.ONE * -1.0, Vector3.ONE * 2.0)
	_mats[side].append_array(dress(mesh))
	var player := model.find_children("*", "AnimationPlayer")[0] as AnimationPlayer
	_free_sleeve(player, skeleton)
	animators.append(HandAnimator.new(player, side))
	var fx := HandChargeFx.new(skeleton)
	_viewport.add_child(fx)
	_charge_fx.append(fx)


## Pinta la malla de una mano (también las que sujetan el libro, `TomeView`) y devuelve sus
## materiales.
static func dress(mesh: MeshInstance3D) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE
	for i: int in mesh.mesh.get_surface_count():
		var part := StringName(mesh.mesh.surface_get_material(i).resource_name)
		var look: Array = LOOK[part]
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_meta(&"part", part)
		mat.set_shader_parameter(&"kind", look[0])
		mat.set_shader_parameter(&"base_color", look[1])
		mat.set_shader_parameter(&"shade_color", look[2])
		mat.set_shader_parameter(&"skin_tex", SKIN_TEX)
		if part != &"Una":
			mat.next_pass = outline
		mesh.set_surface_override_material(i, mat)
		out.append(mat)
	return out


## La manga la mece este script: se quita de las animaciones (que comparten las dos manos).
func _free_sleeve(player: AnimationPlayer, skeleton: Skeleton3D) -> void:
	var bone: String = skeleton.get_bone_name(_sleeve_bone)
	for clip: StringName in player.get_animation_list():
		var anim: Animation = player.get_animation(clip)
		for t: int in range(anim.get_track_count() - 1, -1, -1):
			if anim.track_get_path(t).get_concatenated_subnames() == bone:
				anim.remove_track(t)


## Aspecto del rango: gema, ribete, runas y tela (ver HandRankStyle).
func set_rank(def: RankDef) -> void:
	for mats: Array in _mats:
		paint_rank(mats, def)


## Pone a unos materiales de `dress` el aspecto del rango.
static func paint_rank(mats: Array, def: RankDef) -> void:
	for m: ShaderMaterial in mats:
		match m.get_meta(&"part"):
			&"Gema":
				_tint(m, def.hand_gem, 0.5)
				m.set_shader_parameter(&"prismatic", 1.0 if def.hand_prismatic else 0.0)
			&"Tela":
				var plain: bool = def.hand_sleeve.is_equal_approx(Color.WHITE)
				var look: Array = LOOK[&"Tela"]
				var plain_color: Color = look[1]
				_tint(m, plain_color if plain else def.hand_sleeve.lightened(0.12), 0.42)
				m.set_shader_parameter(&"rune_color", def.hand_runes)
			&"Ribete":
				var gold: Color = LOOK[&"Ribete"][1]
				_tint(m, def.hand_trim if def.hand_trim.a > 0.0 else gold, 0.5)


static func _tint(m: ShaderMaterial, color: Color, dark: float) -> void:
	m.set_shader_parameter(&"base_color", color)
	m.set_shader_parameter(&"shade_color", color.darkened(1.0 - dark))


## Línea de luz de la subida de rango (1 = empieza, 0 = apagada).
func set_flash(k: float) -> void:
	for mats: Array in _mats:
		for m: ShaderMaterial in mats:
			m.set_shader_parameter(&"flash", k)


func set_night(k: float) -> void:
	_key.light_color = Color(1.0, 0.95, 0.88).lerp(NIGHT_LIGHT, k)
	_key.light_energy = lerpf(0.6, 0.32, k)
	_fill.light_color = Color(0.62, 0.74, 1.0)
	_fill.light_energy = lerpf(0.12, 0.08, k)
	_env.ambient_light_color = Color(0.86, 0.84, 0.95).lerp(NIGHT_LIGHT, k)
	_env.ambient_light_energy = lerpf(0.3, 0.2, k)


## Coloca la muñeca de la mano `side` en `wrist` (píxeles de pantalla) y mece su manga.
func place(side: int, wrist: Vector2, delta: float) -> void:
	_models[side].position = _to_world(wrist, DEPTH)
	if _last_wrist[side] == Vector2.INF:
		_last_wrist[side] = wrist
	var speed: Vector2 = (wrist - _last_wrist[side]) / maxf(delta, 0.001)
	_last_wrist[side] = wrist
	if side == 1:
		speed.x = -speed.x
	var pull := (Vector2(-speed.y, speed.x) * 0.0011).limit_length(SLEEVE_MAX)
	var steps: int = clampi(ceili(delta * 60.0), 1, 8)
	var dt: float = delta / float(steps)
	for i: int in steps:
		_sway_vel[side] += (
			((pull - _sway[side]) * SLEEVE_STIFF - _sway_vel[side] * SLEEVE_DAMP) * dt
		)
		_sway[side] += _sway_vel[side] * dt
	_sway[side] = _sway[side].limit_length(SLEEVE_MAX)
	var sk: Skeleton3D = _skeletons[side]
	var turn := Quaternion.from_euler(Vector3(_sway[side].x, 0.0, _sway[side].y))
	sk.set_bone_pose_rotation(
		_sleeve_bone, sk.get_bone_rest(_sleeve_bone).basis.get_rotation_quaternion() * turn
	)


## Brillo de una mano: el sello (color, fuerza y hasta dónde llega) y un destello general.
func set_glow(side: int, color: Color, power: float, reach: float, flare: float) -> void:
	for m: ShaderMaterial in _mats[side]:
		m.set_shader_parameter(&"sigil_color", Color(color.r, color.g, color.b))
		m.set_shader_parameter(&"sigil_power", power)
		m.set_shader_parameter(&"sigil_reach", reach)
		m.set_shader_parameter(&"glow", flare)


## Huesos de la mano `side`, para poner poses a mano (`HandRig`).
func skeleton(side: int) -> Skeleton3D:
	return _skeletons[side]


## Acerca y estira la mano `side` (1 = como siempre).
func stretch(side: int, size_k: float, long_k: float) -> void:
	_models[side].scale = Vector3(size_k if side == 0 else -size_k, size_k * long_k, size_k)


## Deshace las manos en brasas (0 enteras .. 1 nada; ver hand_burn.gdshaderinc).
func burn(k: float) -> void:
	for mats: Array in _mats:
		for m: ShaderMaterial in mats:
			m.set_shader_parameter(&"burned", k)
			if m.next_pass:
				(m.next_pass as ShaderMaterial).set_shader_parameter(&"burned", k)


## Efectos de carga de una mano (ver HandChargeFx); `orb`, en píxeles, es el hechizo que alimenta.
func set_charge(
	side: int, level: float, color: Color, orb: Vector2, feed: float, delta: float
) -> void:
	_charge_fx[side].update(level, color, _to_world(orb, DEPTH - 0.02), feed, delta)


## Se completa una etapa de la carga en las dos manos (`strength` 0..1).
func burst(strength: float) -> void:
	for fx: HandChargeFx in _charge_fx:
		fx.burst(strength)


## Luz de un hechizo (0 y 1, las llamas; 2, el combinado) en `at` (píxeles).
func set_lamp(index: int, at: Vector2, color: Color, energy: float, reach: float) -> void:
	var lamp: OmniLight3D = _lamps[index]
	lamp.visible = energy > 0.01
	lamp.position = _to_world(at, DEPTH - 0.05)
	lamp.light_color = Color(color.r, color.g, color.b)
	lamp.light_energy = energy
	lamp.omni_range = reach


## Dónde flota la llama de la mano `side`, en píxeles de pantalla.
func flame_position(side: int) -> Vector2:
	var sk: Skeleton3D = _skeletons[side]
	# Giro de la mano respecto a su reposo: los ejes de `FLAME_*` son los del modelo.
	var pose: Transform3D = sk.get_bone_global_pose(_hand_bone)
	var turn: Transform3D = pose * sk.get_bone_global_rest(_hand_bone).affine_inverse()
	var away: float = smoothstep(0.1, -0.6, turn.basis.z.normalized().z)
	return _to_screen(sk.global_transform * (turn * FLAME_PALM.lerp(FLAME_BACK, away)))


func view_texture() -> Texture2D:
	return _viewport.get_texture()


func _process(_delta: float) -> void:
	var on: bool = is_visible_in_tree()
	_viewport.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	)
	_resize()


## Del tamaño de la vista del valle y con su misma resolución (Opciones: detalle del valle).
func _resize() -> void:
	size = get_viewport().get_visible_rect().size
	var res := Vector2i((size * (float(Settings.world_resolution().y) / VIEW_H)).round())
	if _viewport.size != res:
		_viewport.size = res


func _to_world(px: Vector2, depth: float) -> Vector3:
	var k: float = depth * tan(deg_to_rad(FOV * 0.5)) / (VIEW_H * 0.5)
	var c: Vector2 = (px - size * 0.5) * k
	return Vector3(c.x, -c.y, -depth)


func _to_screen(at: Vector3) -> Vector2:
	var k: float = (VIEW_H * 0.5) / (tan(deg_to_rad(FOV * 0.5)) * maxf(-at.z, 0.05))
	return size * 0.5 + Vector2(at.x, -at.y) * k
