class_name ApprenticeHut
extends Node3D
## La casucha del aprendiz: donde empieza el juego. Por dentro, acogedora y llena de trastos
## mágicos (cama, mesa con el libro abierto y una vela, estante de pociones, caldero que borbotea,
## chimenea, cristalitos colgando). Sin ventanas hacia el cristal: no se ve hasta que abres la
## puerta (F junto a ella). Entonces cruje, entra el viento y aparece el Cristal Madre, enorme.
## La puerta (lado -z local) mira al cristal. Casa y muebles son un modelo de Blender
## (`tools/blender/hut.py`, con estas mismas medidas); aquí van la colisión, las luces, la
## puerta que gira, las llamas y los cristalitos que se mecen.

signal door_opened

const TOON_SHADER: Shader = preload("res://world/hut_toon.gdshader")
const DOOR_SFX: AudioStream = preload("res://audio/sfx/sfx_door_open_01.ogg")
const WIND_SFX: AudioStream = preload("res://audio/sfx/sfx_wind_gust_01.ogg")
const REVEAL_SFX: AudioStream = preload("res://audio/sfx/sfx_reveal_01.ogg")
const AMBIENCE: AudioStream = preload("res://audio/sfx/amb_hut_loop.ogg")
const MODEL: PackedScene = preload("res://world/models/hut.glb")
const C_GREEN := Color("#7be36b")
const C_LANTERN := Color("#ffd48a")
const FLAME_COLORS: Array[Color] = [Color("#ff7a2e"), Color("#ffb347"), Color("#ffe08a")]
## Medidas por dentro (m).
const W: float = 4.6
const D: float = 4.2
const H: float = 2.7
const DOOR_W: float = 1.2
const DOOR_H: float = 2.15
## Centro del caldero, en el suelo (como en `hut.py`).
const CAULDRON := Vector3(-W * 0.5 + 0.8, 0.15, -0.64)
## Distancia a la puerta desde la que se puede abrir.
const REACH: float = 2.2

var is_open: bool = false

var _toon: ShaderMaterial
var _door: Node3D
var _door_body: StaticBody3D
var _fire_light: OmniLight3D
var _candle_light: OmniLight3D
var _flames: Array[MeshInstance3D] = []
var _hanging: Array[Node3D] = []
var _ambience: AudioStreamPlayer3D
var _t: float = 0.0


func _ready() -> void:
	add_to_group(&"apprentice_hut")
	_toon = ShaderMaterial.new()
	_toon.shader = TOON_SHADER
	_toon.set_shader_parameter("rim", 0.15)
	# Dos bandas: con tres, la luz del fuego pintaba anillos en las paredes.
	_toon.set_shader_parameter("bands", 2.0)
	_toon.set_shader_parameter("gloss_map", 1.0)
	_build_house()
	_build_collision()
	_build_furniture_collision()
	_build_outside_collision()
	_build_door()
	_build_lights()
	_ambience = AudioStreamPlayer3D.new()
	_ambience.name = "Ambience"
	_ambience.bus = &"Ambience"
	_ambience.stream = AMBIENCE  # bucle activado en la importación
	_ambience.unit_size = 3.0
	_ambience.volume_db = -4.0
	_ambience.position = Vector3(0.0, 1.0, D * 0.4)
	_ambience.autoplay = true
	add_child(_ambience)
	if GameState.progression.hut_door_open:
		_set_open_now()


## Centro de la puerta (global): donde se mira para abrirla.
func door_position() -> Vector3:
	return to_global(Vector3(0.0, 1.1, -D * 0.5 - 0.1))


## Sitio para empezar dentro, de cara a la puerta.
func start_position() -> Vector3:
	return to_global(Vector3(0.0, 0.2, D * 0.5 - 1.3))


func player_can_open() -> bool:
	if is_open:
		return false
	var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	return player != null and player.global_position.distance_to(door_position()) < REACH + 1.1


## Texto del aviso del HUD junto a la puerta ("" si no toca).
func prompt() -> String:
	return tr("[F] ABRIR LA PUERTA") if player_can_open() else ""


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and FreeMouse.playing() and player_can_open():
		get_viewport().set_input_as_handled()
		open_door()


## Abre la puerta: pestillo, crujido, ráfaga de viento y la revelación del cristal.
func open_door() -> void:
	if is_open:
		return
	is_open = true
	GameState.progression.hut_door_open = true
	AudioDirector.play_sfx(DOOR_SFX, -2.0)
	AudioDirector.muffle_music(false, 4.0)
	var tw := create_tween()
	tw.tween_interval(0.28)
	tw.tween_callback(
		func() -> void:
			_door_body.collision_layer = 0
			AudioDirector.play_sfx(WIND_SFX, -8.0)
	)
	(
		tw
		. tween_property(_door, "rotation:y", deg_to_rad(108.0), 1.5)
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_OUT)
	)
	(
		tw
		. parallel()
		. tween_callback(func() -> void: AudioDirector.play_sfx(REVEAL_SFX, -3.0))
		. set_delay(0.25)
	)
	tw.tween_callback(
		func() -> void:
			Events.hint.emit(tr("EL CRISTAL MADRE"), Color("#a5f0ff"))
			door_opened.emit()
	)
	var ambience_tw := create_tween()
	ambience_tw.tween_property(_ambience, "volume_db", -14.0, 3.0)


## Puerta ya abierta, sin ceremonia (partida guardada o demo).
func set_open() -> void:
	_set_open_now()
	GameState.progression.hut_door_open = true
	AudioDirector.muffle_music(false, 0.01)


func _set_open_now() -> void:
	is_open = true
	_door.rotation.y = deg_to_rad(108.0)
	_door_body.collision_layer = 0


func _process(delta: float) -> void:
	_t += delta
	# Llama y velas: parpadeo a saltos (12 fps, como el resto del pixel art).
	var step: float = floor(_t * 12.0) / 12.0
	var flick: float = sin(step * 13.0) * 0.5 + sin(step * 7.3) * 0.5
	_fire_light.light_energy = 1.6 + flick * 0.25
	_candle_light.light_energy = 0.45 + sin(step * 17.0) * 0.06
	for i: int in _flames.size():
		var f: MeshInstance3D = _flames[i]
		f.scale = Vector3(1.0, 1.0 + sin(step * 11.0 + i * 1.7) * 0.18, 1.0)
	for i: int in _hanging.size():
		_hanging[i].rotation.y = step * (0.4 + i * 0.07)
		_hanging[i].position.y = 2.25 - 0.18 * float(i % 3) + sin(step * 1.3 + i) * 0.03


func _glow_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


## Casa, tejado, chimenea, muebles, caldero y lo que se mueve (llamas y cristalitos).
func _build_house() -> void:
	for part: StringName in [&"Shell", &"Roof", &"Chimney", &"Outside"]:
		ModelKit.add(self, MODEL, part, _toon)
	# Lo de dentro no hace sombra: el sol no entra y eran 18.000 triángulos por cascada para nada.
	for part: StringName in [&"Furniture", &"Cauldron"]:
		var inside: MeshInstance3D = ModelKit.add(self, MODEL, part, _toon)
		inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var brew: StandardMaterial3D = _glow_material(Color.WHITE)
	brew.vertex_color_use_as_albedo = true
	brew.vertex_color_is_srgb = true
	ModelKit.add(self, MODEL, &"Brew", brew)
	ModelKit.add(self, MODEL, &"Lantern", _glow_material(C_LANTERN))
	var hearth := Vector3(1.3, 0.0, D * 0.5 - 0.24)
	ModelKit.add(self, MODEL, &"Embers", brew, hearth)
	for i: int in FLAME_COLORS.size():
		var at: Vector3 = hearth + Vector3((float(i) - 1.0) * 0.13, 0.3, -0.03 * float(i))
		var flame: MeshInstance3D = ModelKit.add(
			self, MODEL, StringName("Flame%d" % i), _glow_material(FLAME_COLORS[i]), at
		)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flames.append(flame)
	# Cristalitos colgados del techo con un hilo, en los lados: nada delante de la puerta.
	for i: int in 5:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		@warning_ignore("integer_division")
		var row: int = i / 2
		var at := Vector3(side * (1.25 + 0.3 * float(row)), 2.2, 0.2 + 0.55 * float(row))
		_hanging.append(ModelKit.add(self, MODEL, StringName("Hanging%d" % i), _toon, at))


## Suelo y paredes (la de delante, con el hueco de la puerta).
func _build_collision() -> void:
	var hw: float = W * 0.5
	var hd: float = D * 0.5
	var t: float = 0.2
	var side_w: float = hw + t - DOOR_W * 0.5
	var body := StaticBody3D.new()
	body.name = "Walls"
	add_child(body)
	_box_shape(body, Vector3(0.0, 0.07, 0.0), Vector3(W + 2 * t, 0.14, D + 2 * t))
	_box_shape(body, Vector3(0.0, H * 0.5, hd + t * 0.5), Vector3(W + 2 * t, H, t))
	for sx: float in [-1.0, 1.0]:
		_box_shape(body, Vector3(sx * (hw + t * 0.5), H * 0.5, 0.0), Vector3(t, H, D))
		_box_shape(
			body,
			Vector3(sx * (DOOR_W + side_w) * 0.5, H * 0.5, -hd - t * 0.5),
			Vector3(side_w, H, t)
		)
	_box_shape(
		body, Vector3(0.0, (DOOR_H + H) * 0.5, -hd - t * 0.5), Vector3(DOOR_W, H - DOOR_H, t)
	)


## Muebles y trastos de dentro, con formas simples algo más grandes que el modelo: la cámara no
## llega a meterse. La alfombra, las hierbas y los cristalitos (por encima de la cabeza) no chocan.
func _build_furniture_collision() -> void:
	var hw: float = W * 0.5
	var hd: float = D * 0.5
	var body := StaticBody3D.new()
	body.name = "FurnitureBody"
	add_child(body)
	# Cama y cabecero.
	_box_shape(body, Vector3(-hw + 0.58, 0.44, hd - 1.12), Vector3(1.16, 0.6, 1.96))
	_box_shape(body, Vector3(-hw + 0.58, 0.62, hd - 0.15), Vector3(1.16, 1.24, 0.3))
	# El caldero, hasta el cucharón: nadie se sube a la poción.
	_cylinder_shape(body, CAULDRON, 0.5, 1.05)
	# Mesa con sus trastos y taburete.
	_box_shape(body, Vector3(hw - 0.75, 0.52, -hd + 1.1), Vector3(1.16, 0.76, 0.8))
	_box_shape(body, Vector3(hw - 0.75, 1.0, -hd + 1.1), Vector3(1.05, 0.3, 0.66))
	_cylinder_shape(body, Vector3(hw - 0.97, 0.14, -hd + 1.76), 0.22, 0.42)
	# Baldas con los frascos y los libros.
	_box_shape(body, Vector3(hw - 0.18, 1.68, 0.62), Vector3(0.36, 1.14, 1.54))
	# Chimenea: hogar con la repisa, lo que hay encima y el tiro.
	_box_shape(body, Vector3(1.3, 0.66, hd - 0.33), Vector3(1.66, 1.32, 0.66))
	_box_shape(body, Vector3(1.3, 1.45, hd - 0.28), Vector3(1.4, 0.3, 0.4))
	_box_shape(body, Vector3(1.3, 2.0, hd - 0.21), Vector3(1.04, 1.4, 0.42))
	# Montón de libros del suelo.
	_box_shape(body, Vector3(0.4, 0.3, hd - 0.42), Vector3(0.4, 0.34, 0.48))
	# Escoba, capa y gorro del perchero.
	_cylinder_shape(body, Vector3(-DOOR_W * 0.5 - 0.51, 0.14, -hd + 0.2), 0.18, 1.65)
	_box_shape(body, Vector3(-hw + 0.13, 1.25, -1.62), Vector3(0.26, 1.24, 0.9))
	_box_shape(body, Vector3(-hw + 0.21, 1.93, -1.15), Vector3(0.42, 0.5, 0.44))


## Lo que hay arrimado a la casa por fuera, y el tejado (por dentro hace de techo).
func _build_outside_collision() -> void:
	var hw: float = W * 0.5
	var hd: float = D * 0.5
	var body := StaticBody3D.new()
	body.name = "OutsideBody"
	add_child(body)
	# Tejado: un cono truncado que envuelve el ala y el sombrero.
	var points := PackedVector3Array()
	# Altura y radio de cada anillo (el de abajo, algo bajo: la cámara no llega a las vigas).
	for ring: Vector2 in [Vector2(H - 0.05, 3.9), Vector2(H + 0.4, 3.3), Vector2(H + 3.5, 0.6)]:
		for k: int in 16:
			var a: float = TAU * float(k) / 16.0
			points.append(Vector3(cos(a) * ring.y, ring.x, sin(a) * ring.y))
	var roof := ConvexPolygonShape3D.new()
	roof.points = points
	_add_shape(body, roof, Vector3.ZERO)
	# Jardineras de las ventanas.
	for sx: float in [-1.0, 1.0]:
		_box_shape(body, Vector3(sx * (hw + 0.4), 1.05, 0.0), Vector3(0.4, 0.5, 1.24))
	# Barril de lluvia, leña apilada, calabaza y farol.
	_cylinder_shape(body, Vector3(-hw - 0.62, 0.0, hd - 0.55), 0.36, 0.82)
	_box_shape(body, Vector3(-1.15, 0.27, hd + 0.62), Vector3(1.02, 0.54, 0.6))
	_cylinder_shape(body, Vector3(-DOOR_W * 0.5 - 0.62, 0.0, -hd - 0.62), 0.24, 0.42)
	_cylinder_shape(body, Vector3(DOOR_W * 0.5 + 0.78, 0.0, -hd - 0.7), 0.13, 2.6)
	_cylinder_shape(body, Vector3(DOOR_W * 0.5 + 0.55, 1.78, -hd - 0.7), 0.18, 0.55)


func _box_shape(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_add_shape(body, shape, center)


## Cilindro de pie, con la base en `base`.
func _cylinder_shape(body: StaticBody3D, base: Vector3, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	_add_shape(body, shape, base + Vector3(0.0, height * 0.5, 0.0))


func _add_shape(body: StaticBody3D, shape: Shape3D, center: Vector3) -> void:
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = center
	body.add_child(col)


## La puerta gira sobre la bisagra izquierda (vista desde dentro) hacia fuera.
func _build_door() -> void:
	_door = Node3D.new()
	_door.name = "Door"
	_door.position = Vector3(-DOOR_W * 0.5, 0.14, -D * 0.5 - 0.1)
	add_child(_door)
	ModelKit.add(_door, MODEL, &"Door", _toon)
	_door_body = StaticBody3D.new()
	_door_body.name = "Body"
	_door.add_child(_door_body)
	_box_shape(_door_body, Vector3(DOOR_W * 0.5, DOOR_H * 0.5, 0.0), Vector3(DOOR_W, DOOR_H, 0.1))


func _add_light(color: Color, energy: float, light_range: float, at: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.position = at
	add_child(l)
	return l


func _build_lights() -> void:
	var hd: float = D * 0.5
	_fire_light = _add_light(Color("#ffb36b"), 1.6, 7.5, Vector3(1.3, 0.9, hd - 0.9))
	_fire_light.name = "Fire"
	_fire_light.shadow_enabled = true
	_candle_light = _add_light(Color("#ffd48a"), 0.45, 2.4, Vector3(W * 0.5 - 0.4, 1.25, -hd + 0.9))
	_candle_light.name = "Candle"
	# Farol de la entrada y resplandor de la poción.
	_add_light(Color("#ffc878"), 0.8, 4.0, Vector3(DOOR_W * 0.5 + 0.55, 1.96, -hd - 0.9))
	_add_light(C_GREEN, 0.25, 1.6, CAULDRON + Vector3(0.0, 0.9, 0.0))
	# Velas: la de la mesa y la de la repisa de la chimenea.
	for at: Vector3 in [Vector3(W * 0.5 - 0.39, 1.085, -hd + 0.9), Vector3(0.7, 1.495, hd - 0.37)]:
		var flame: MeshInstance3D = ModelKit.add(
			self, MODEL, &"CandleFlame", _glow_material(FLAME_COLORS[2]), at
		)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flames.append(flame)
