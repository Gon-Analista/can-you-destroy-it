class_name Sanctum
extends Node3D
## El Santuario (GDD 4.3): el templete del mago en el linde del claro. Empieza casi vacío (un atril
## con el Grimorio flotando sobre un orbe arcano) y crece con cada nivel comprado: aparece un
## objeto nuevo con un destello (velas, estantería, bola de cristal, pociones, estandarte, runas
## que orbitan, telescopio, mapa estelar...).
## Con F cerca del atril se abre el Grimorio (también se abre con Tab en cualquier sitio).
## Los modelos son de Blender (`tools/blender/sanctum.py`); aquí, dónde va cada uno y cómo se mueve.

const TOON_SHADER: Shader = preload("res://fx/toon.gdshader")
const SHARD_SHADER: Shader = preload("res://crystal/shard.gdshader")
const BOOK_ORB: SpellVisualDef = preload("res://data/spells/vfx_arcane_orb.tres")
const MODEL: PackedScene = preload("res://sanctum/models/sanctum.glb")
const C_CYAN := Color("#a5dae5")
const C_CANDLE := Color("#ffd27a")
const PILLARS: int = 6
const RADIUS: float = 3.0
## Altura del suelo del templete (los dos escalones) y hasta dónde llega la rampa invisible.
const FLOOR_TOP: float = 0.45
const FLOOR_RAMP_OUT: float = 1.4
## Orden en que aparecen los objetos al comprar (uno por nivel comprado).
const PROPS: Array[StringName] = [
	&"candles",
	&"bookshelf",
	&"crystal_ball",
	&"potions",
	&"banner",
	&"runes",
	&"telescope",
	&"star_map",
	&"candles_2",
	&"bookshelf_2",
	&"lanterns",
]

## Distancia al atril desde la que se puede abrir el Grimorio (m).
@export var interact_radius: float = 3.6

var _toon: ShaderMaterial
var _player: Node3D
var _book: Node3D
var _book_orb: SpellOrb
var _book_light: OmniLight3D
var _props: Dictionary[StringName, Node3D] = {}
var _shown: int = 0
var _runes: Node3D
var _poof: GPUParticles3D
var _t: float = 0.0
var _night: float = 0.0
var _mirror: ArchmageMirror
var _rune_table: RuneTable
var _vitrine: StaffVitrine


func _ready() -> void:
	add_to_group(&"sanctum")
	add_to_group(&"night_listeners")
	_toon = ShaderMaterial.new()
	_toon.shader = TOON_SHADER
	_toon.set_shader_parameter("rim", 0.3)
	_toon.set_shader_parameter("gloss_map", 1.0)
	_build_temple()
	_build_lectern()
	_build_props()
	_build_poof()
	# Trofeos de los nodos hito (Lanzamiento continuo, Vórtice, Rompefacetas).
	add_child(MilestoneTrophies.new())
	_shown = mini(GameState.total_upgrade_levels(), PROPS.size())
	for i: int in PROPS.size():
		_props[PROPS[i]].visible = i < _shown
	Events.upgrade_bought.connect(_on_upgrade_bought)
	_build_mirror.call_deferred()


func set_night(k: float) -> void:
	_night = k


## True si el jugador está lo bastante cerca del atril para comprar.
func player_in_range() -> bool:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	if _player == null:
		return false
	var d: Vector3 = _player.global_position - global_position
	d.y = 0.0
	return d.length() <= interact_radius


## Punto al que apunta el marcador del HUD (el Grimorio).
func marker_position() -> Vector3:
	return _book.global_position + Vector3.UP * 0.6


## Pantalla de carga: el destello de "objeto nuevo" una vez, para compilarlo antes de jugar.
func warm_up() -> void:
	_poof.global_position = marker_position()
	_poof.restart()


func _unhandled_input(event: InputEvent) -> void:
	if (
		event.is_action_pressed(&"interact")
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		and player_in_range()
	):
		get_viewport().set_input_as_handled()
		GameState.progression.learn(&"grimoire")
		Events.grimoire_requested.emit(true)


func _process(delta: float) -> void:
	_t += delta
	var step: float = floor(_t * 12.0) / 12.0
	_book.position.y = 1.55 + sin(step * 1.6) * 0.06
	_book.rotation.y = sin(step * 0.7) * 0.15
	_book_light.light_energy = (
		(1.2 + sin(step * 3.0) * 0.25 + (0.8 if player_in_range() else 0.0)) * (1.0 + _night)
	)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam:
		_book_orb.global_basis = cam.global_basis.scaled(Vector3.ONE * 2.2)
	if _runes.visible:
		_runes.rotation.y = step * 0.8
	for i: int in PROPS.size():
		var p: Node3D = _props[PROPS[i]]
		if p.visible and p.scale.x < 0.999:
			p.scale = Vector3.ONE * minf(1.0, p.scale.x + delta * 4.0)


func _on_upgrade_bought(_id: StringName, _level: int) -> void:
	var total: int = mini(GameState.total_upgrade_levels(), PROPS.size())
	while _shown < total:
		var p: Node3D = _props[PROPS[_shown]]
		p.visible = true
		p.scale = Vector3.ONE * 0.05
		_poof.global_position = p.global_position + Vector3.UP * 0.6
		_poof.restart()
		_shown += 1


## El Espejo del Archimago, la Mesa de Runas y la Vitrina del Báculo, alrededor del templete
## (en `WorldLayout`, a ras del suelo). Diferido: Main coloca el Santuario después de su _ready.
func _build_mirror() -> void:
	_mirror = ArchmageMirror.new()
	_mirror.name = "ArchmageMirror"
	_mirror.top_level = true
	add_child(_mirror)
	var at: Vector3 = WorldLayout.ARCHMAGE_MIRROR
	_mirror.global_position = Vector3(at.x, Valley.ground_height(at.x, at.z) - 0.05, at.z)
	_mirror.rotation.y = deg_to_rad(WorldLayout.ARCHMAGE_MIRROR_YAW_DEG)
	# La Mesa de Runas, al otro lado (sellada hasta el 10 % del Pilón).
	_rune_table = RuneTable.new()
	_rune_table.name = "RuneTable"
	_rune_table.top_level = true
	add_child(_rune_table)
	var rt: Vector3 = WorldLayout.RUNE_TABLE
	_rune_table.global_position = Vector3(rt.x, Valley.ground_height(rt.x, rt.z) - 0.05, rt.z)
	_rune_table.rotation.y = deg_to_rad(WorldLayout.RUNE_TABLE_YAW_DEG)
	# La Vitrina del Báculo, junto al final del camino (sólo con el báculo encendido).
	if not StaffCombos.ENABLED:
		return
	_vitrine = StaffVitrine.new()
	_vitrine.name = "StaffVitrine"
	_vitrine.top_level = true
	add_child(_vitrine)
	var sv: Vector3 = WorldLayout.STAFF_VITRINE
	_vitrine.global_position = Vector3(sv.x, Valley.ground_height(sv.x, sv.z) - 0.05, sv.z)
	_vitrine.rotation.y = deg_to_rad(WorldLayout.STAFF_VITRINE_YAW_DEG)


func _build_temple() -> void:
	ModelKit.add(self, MODEL, &"Temple", _toon)
	# Colisión: el suelo de dos escalones, el atril y las columnas (el jugador entra en el templete).
	var sb := StaticBody3D.new()
	sb.name = "Collision"
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.add_child(_floor_collision())
	var lectern := BoxShape3D.new()
	lectern.size = Vector3(0.6, 1.0, 0.5)
	var lectern_col := CollisionShape3D.new()
	lectern_col.name = "Lectern"
	lectern_col.shape = lectern
	lectern_col.position = Vector3.UP * (FLOOR_TOP + 0.5)
	sb.add_child(lectern_col)
	for i: int in PILLARS:
		var a: float = TAU * (float(i) + 0.5) / float(PILLARS)
		var shape := CylinderShape3D.new()
		shape.radius = 0.25
		shape.height = 3.5
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = Vector3(cos(a), 0.0, sin(a)) * RADIUS + Vector3.UP * 2.0
		sb.add_child(col)
	add_child(sb)


## El suelo del templete como un tronco de cono: rampa suave por fuera (se sube andando, sin
## tropezar con los escalones) y plano arriba, a la altura del segundo escalón. Empieza un palmo
## por debajo del terreno para que no quede rendija si el suelo ondula.
func _floor_collision() -> CollisionShape3D:
	var pts := PackedVector3Array()
	var sides: int = 16
	var bottom_r: float = RADIUS + FLOOR_RAMP_OUT
	for i: int in sides:
		var a: float = TAU * float(i) / float(sides)
		var dir := Vector3(cos(a), 0.0, sin(a))
		pts.append(dir * bottom_r + Vector3.UP * -0.3)
		pts.append(dir * bottom_r)
		pts.append(dir * (RADIUS + 0.2) + Vector3.UP * FLOOR_TOP)
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var col := CollisionShape3D.new()
	col.name = "Floor"
	col.shape = shape
	return col


func _build_lectern() -> void:
	ModelKit.add(self, MODEL, &"Lectern", _toon)
	# El Grimorio: dos páginas abiertas que flotan sobre el atril, con un orbe arcano encima.
	_book = Node3D.new()
	_book.name = "Grimoire"
	add_child(_book)
	var book_mat: ShaderMaterial = _toon.duplicate()
	book_mat.set_shader_parameter("self_light", 0.5)
	ModelKit.add(_book, MODEL, &"Book", book_mat).rotation.x = -0.35
	_book_orb = SpellOrb.new()
	_book_orb.name = "BookOrb"
	_book_orb.def = BOOK_ORB
	_book_orb.charge = 0.6
	_book_orb.position = Vector3.UP * 0.55
	_book.add_child(_book_orb)
	_book_light = OmniLight3D.new()
	_book_light.light_color = Color("#c79bff")
	_book_light.omni_range = 4.5
	_book_light.shadow_enabled = false
	_book_light.position = Vector3.UP * 0.5
	_book.add_child(_book_light)


func _build_props() -> void:
	for i: int in PROPS.size():
		var id: StringName = PROPS[i]
		var holder := Node3D.new()
		holder.name = String(id)
		# Repartidos por dentro del templete, detrás del atril (el lado del cristal queda libre)
		# y mirando hacia él.
		var a: float = PI * 0.15 + TAU * 0.7 * float(i) / float(PROPS.size())
		holder.position = Vector3(cos(a), 0.0, sin(a)) * (RADIUS - 0.75) + Vector3.UP * 0.45
		holder.rotation.y = -a - PI * 0.5
		add_child(holder)
		_build_prop(id, holder)
		_props[id] = holder


func _build_prop(id: StringName, holder: Node3D) -> void:
	match id:
		&"candles", &"candles_2":
			ModelKit.add(holder, MODEL, &"Candles", _toon)
			_add_glow(holder, &"CandlesGlow", C_CANDLE)
			_add_light(holder, C_CANDLE, 0.6, Vector3(0.0, 1.25, 0.25))
		&"bookshelf":
			ModelKit.add(holder, MODEL, &"Bookshelf", _toon)
		&"bookshelf_2":
			ModelKit.add(holder, MODEL, &"Bookshelf2", _toon)
		&"crystal_ball":
			ModelKit.add(holder, MODEL, &"BallStand", _toon)
			var sm := ShaderMaterial.new()
			sm.shader = SHARD_SHADER
			ModelKit.add(holder, MODEL, &"Ball", sm)
			_add_light(holder, C_CYAN, 0.5, Vector3(0.0, 1.1, 0.4))
		&"potions":
			ModelKit.add(holder, MODEL, &"Potions", _toon)
		&"banner":
			ModelKit.add(holder, MODEL, &"Banner", _toon)
		&"runes":
			_runes = holder
			holder.position = Vector3(0.0, 1.2, 0.0)
			ModelKit.add(holder, MODEL, &"Runes", _toon)
			_add_glow(holder, &"RunesGlow", C_CYAN)
		&"telescope":
			ModelKit.add(holder, MODEL, &"Telescope", _toon)
		&"star_map":
			ModelKit.add(holder, MODEL, &"StarMap", _toon)
		&"lanterns":
			ModelKit.add(holder, MODEL, &"Lanterns", _toon)
			_add_glow(holder, &"LanternsGlow", C_CANDLE)
			_add_light(holder, C_CANDLE, 0.7, Vector3(0.0, 1.4, 0.3))


## Llamas, vidrios encendidos y signos: color liso que no apaga la noche.
func _add_glow(holder: Node3D, part: StringName, color: Color) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	var mi: MeshInstance3D = ModelKit.add(holder, MODEL, part, m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_light(holder: Node3D, color: Color, energy: float, at: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = 2.5
	l.shadow_enabled = false
	l.position = at
	holder.add_child(l)


## Destello al aparecer un objeto nuevo.
func _build_poof() -> void:
	_poof = GPUParticles3D.new()
	_poof.name = "Poof"
	_poof.one_shot = true
	_poof.emitting = false
	_poof.amount = 28
	_poof.lifetime = 0.9
	_poof.explosiveness = 0.95
	_poof.fixed_fps = 24
	_poof.local_coords = false
	_poof.top_level = true
	_poof.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.5
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.5
	pm.damping_min = 2.0
	pm.damping_max = 3.0
	pm.gravity = Vector3(0, 0.6, 0)
	var colors := Gradient.new()
	colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colors.offsets = PackedFloat32Array([0.0, 0.4, 0.7])
	colors.colors = PackedColorArray([Color("#ffd27a"), Color("#ff7ad9"), Color("#c79bff")])
	var ctex := GradientTexture1D.new()
	ctex.gradient = colors
	pm.color_initial_ramp = ctex
	_poof.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = PixelTextures.star()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	q.material = m
	_poof.draw_pass_1 = q
	add_child(_poof)
