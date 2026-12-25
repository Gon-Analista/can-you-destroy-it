class_name StationIcons
extends Control
## Iconos de las estaciones del valle (Pilón, Tragón, Santuario, Jaula): sólo salen de lejos, para
## saber hacia dónde volver, y se apagan al acercarse, cuando la estación ya se ve (sin rótulos:
## pedido del jugador). Lo del Santuario (Mesa de Runas, Espejo, Vitrina) queda bajo el suyo. Si
## la guía ya señala una, su icono sobra. Si dos se pisan, la lejana sube.
## Main le pasa el mundo con `bind_world`.

## Distancias (m): por debajo de NEAR_M no hay icono; desde FAR_M se ve del todo.
const NEAR_M: float = 32.0
const FAR_M: float = 42.0
const C_PLATE := Color("#14183a")
const C_RIM := Color("#ffd27a")
const C_ICON := Color("#ffd27a")
const C_HOT := Color("#f2f6ff")
const ALPHA: float = 0.9
## Placa (px) con la punta que señala el sitio debajo.
const PLATE := Vector2(14.0, 14.0)
const TIP: float = 3.0
const SIDE: float = 6.0
const PYLON_ICON: PackedStringArray = [
	"...##...", "..#++#..", "...##...", ".######.", ".#.++.#.", ".#.++.#.", ".#++++#.", "########"
]
const GLUTTON_ICON: PackedStringArray = [
	".#....#.", "########", "#+#..#+#", "########", "##....##", "##....##", ".##..##.", "..####.."
]
const SANCTUM_ICON: PackedStringArray = [
	"........", ".##..##.", "#++##++#", "#++##++#", "#++##++#", "#++##++#", ".##..##.", "...##..."
]

## Oculto todo (dentro de la casucha, como la guía).
var suppressed: bool = false
var camera: Camera3D
## Lo que señala ahora la guía de objetivos.
var guide: ObjectiveGuide

var _stations: Array[Station] = []
var _shown: Array[Station] = []


class Station:
	extends RefCounted
	var node: Node3D
	var at: Callable
	var icon: PackedStringArray
	## Objetivo de la guía que es esta misma estación (`Guidance.Kind`).
	var kind: int = Guidance.Kind.NONE
	var screen := Vector2.ZERO
	var dist: float = 0.0
	var alpha: float = 0.0
	var box := Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Busca las estaciones en el mundo y las registra (las que no estén, se saltan).
func bind_world(world: Node) -> void:
	var pylon := world.get_node_or_null(^"ManaPylon") as ManaPylon
	if pylon:
		var top := func() -> Vector3: return pylon.mouth_position() + Vector3.UP * 1.4
		add(pylon, top, PYLON_ICON, Guidance.Kind.NONE)
	var glutton := world.get_node_or_null(^"ManaPylon/Glutton") as CrystalGlutton
	if glutton:
		add(glutton, glutton.marker_position, GLUTTON_ICON, Guidance.Kind.GLUTTON)
	var sanctum := world.get_node_or_null(^"Sanctum") as Sanctum
	if sanctum:
		add(sanctum, sanctum.marker_position, SANCTUM_ICON, Guidance.Kind.SANCTUM)
	var nest := world.get_node_or_null(^"FamiliarFlock/FamiliarNest") as Node3D
	if nest:
		var over := func() -> Vector3: return nest.global_position + Vector3.UP * 3.2
		add(nest, over, GrimoireIcons.ICONS[&"familiar"], Guidance.Kind.NONE)


## Registra una estación. `at` devuelve el punto del mundo sobre el que va el icono; `kind`, el
## objetivo de la guía que le corresponde (NONE si la guía nunca la señala).
func add(node: Node3D, at: Callable, icon: PackedStringArray, kind: int) -> void:
	var s := Station.new()
	s.node = node
	s.at = at
	s.icon = icon
	s.kind = kind
	_stations.append(s)


func _process(_delta: float) -> void:
	var had: bool = not _shown.is_empty()
	_shown.clear()
	for s: Station in _stations:
		_measure(s)
		if s.alpha > 0.01:
			_shown.append(s)
	if _shown.is_empty():
		if had:
			queue_redraw()
		return
	_shown.sort_custom(func(a: Station, b: Station) -> bool: return a.dist < b.dist)
	for i: int in _shown.size():
		_place(i)
	queue_redraw()


## Proyecta la estación y calcula su alfa (0: no se ve).
func _measure(s: Station) -> void:
	s.alpha = 0.0
	if suppressed or camera == null or not is_instance_valid(s.node):
		return
	if not s.node.is_visible_in_tree():
		return
	if guide and s.kind != Guidance.Kind.NONE and guide.kind == s.kind:
		return
	var world: Vector3 = s.at.call()
	s.dist = camera.global_position.distance_to(world)
	if s.dist <= NEAR_M or camera.is_position_behind(world):
		return
	s.screen = camera.unproject_position(world)
	if not Rect2(Vector2.ZERO, size).has_point(s.screen):
		return
	s.alpha = smoothstep(NEAR_M, FAR_M, s.dist) * ALPHA


## De la más cercana a la más lejana: si pisa a otra ya puesta, sube hasta quedar libre.
func _place(i: int) -> void:
	var s: Station = _shown[i]
	var full := Vector2(PLATE.x, PLATE.y + TIP)
	var at := Vector2(s.screen.x - full.x * 0.5, s.screen.y - full.y).round()
	at.x = clampf(at.x, SIDE, size.x - SIDE - full.x)
	s.box = Rect2(at, full)
	for _try: int in i:
		for j: int in i:
			if _shown[j].box.grow(1.0).intersects(s.box):
				s.box.position.y = _shown[j].box.position.y - full.y - 1.0


func _draw() -> void:
	for s: Station in _shown:
		_draw_station(s)


func _draw_station(s: Station) -> void:
	var p: Vector2 = s.box.position
	var plate := Rect2(p, PLATE)
	var rim := Color(C_RIM, s.alpha)
	var back := Color(C_PLATE, s.alpha * 0.85)
	draw_rect(plate.grow(-1.0), back)
	# Marco con las esquinas recortadas y la punta hacia el sitio.
	draw_rect(Rect2(p + Vector2(1, 0), Vector2(PLATE.x - 2, 1)), rim)
	draw_rect(Rect2(p + Vector2(1, PLATE.y - 1), Vector2(PLATE.x - 2, 1)), rim)
	draw_rect(Rect2(p + Vector2(0, 1), Vector2(1, PLATE.y - 2)), rim)
	draw_rect(Rect2(p + Vector2(PLATE.x - 1, 1), Vector2(1, PLATE.y - 2)), rim)
	for y: int in int(TIP):
		var half: float = TIP - y
		draw_rect(Rect2(p + Vector2(PLATE.x * 0.5 - half, PLATE.y + y), Vector2(half * 2, 1)), rim)
	for y: int in s.icon.size():
		var row: String = s.icon[y]
		for x: int in row.length():
			var ch: String = row[x]
			if ch != ".":
				var col: Color = C_HOT if ch == "+" else C_ICON
				draw_rect(Rect2(p + Vector2(3 + x, 3 + y), Vector2.ONE), Color(col, s.alpha))
