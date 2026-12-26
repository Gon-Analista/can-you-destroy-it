class_name SpellArt
extends Node3D
## Base de un Arte (ver `ArtDef`). `SpellArts` lo empieza, le pasa el ratón mientras se canaliza y
## lo termina; lo que queda después (cortes en vuelo, el sol que baja, el dragón) lo anima él solo
## en su `_process`. Los tiempos de la canalización son reales: el juego puede estar parado.

var def: ArtDef
var arts: SpellArts
## Nivel (1..15) con el que se lanzó.
var level: int = 1
## Segundos reales que lleva la canalización.
var elapsed: float = 0.0
## Cursor propio en la pantalla (0..1), en las Artes que dibujan con el ratón.
var _cursor: Vector2 = Vector2(0.5, 0.5)


## Empieza. Devuelve false si no puede (no se cobra).
func begin() -> bool:
	return true


## Un fotograma de la canalización (`dt` real). Devuelve false cuando ya ha terminado.
func channel(_dt: float) -> bool:
	return false


## Evento del ratón durante la canalización. Devuelve true si se lo queda (el mago no mira ni
## lanza con él).
func input(_event: InputEvent) -> bool:
	return false


## Se acabó la canalización: por tiempo, por la tecla o porque `channel` devolvió false.
func release() -> void:
	pass


## Se deshace sin lanzar (menú, Grimorio, foco perdido).
func cancel() -> void:
	pass


## Ya sale, pero espera a que el jugador lo ponga en marcha: su tiempo no corre, y dejarlo así es
## gratis.
func is_waiting() -> bool:
	return false


## Cosas hechas de las posibles, para el HUD: (hechas, total). Total 0 = sin cuenta.
func pips() -> Vector2i:
	return Vector2i.ZERO


## Cursor propio en la pantalla (0..1) o `Vector2.INF` si apunta la mira de siempre.
func cursor_uv() -> Vector2:
	return Vector2.INF


## Qué hacer ahora mismo, sin traducir, para el HUD (por defecto, cómo se maneja).
func guide() -> String:
	return def.how


## Lo que se está haciendo, si tiene nombre propio, sin traducir (rótulo arriba).
func subject() -> String:
	return ""


## Punto (global) que el HUD señala con una flecha y su rótulo, o `Vector3.INF`.
func pointer() -> Vector3:
	return Vector3.INF


## Rótulo de esa flecha, sin traducir.
func pointer_text() -> String:
	return ""


## Color y color encendido con los que se pinta ahora mismo (el Huracán los cambia sobre la marcha).
func tone() -> Color:
	return def.color


func tone_hot() -> Color:
	return def.hot


## Se dibuja o crece algo delante de la mira: el HUD aparta hacia abajo lo que tapa.
func needs_view() -> bool:
	return false


## Mueve el cursor lo que se mueve el ratón. Devuelve lo que se ha salido de la pantalla (píxeles).
func _slide_cursor(relative: Vector2) -> Vector2:
	var size: Vector2 = arts.camera.get_viewport().get_visible_rect().size
	var to: Vector2 = _cursor + relative * Settings.mouse_sensitivity * 1.1 / size
	_cursor = to.clamp(Vector2(0.06, 0.08), Vector2(0.94, 0.92))
	return (to - _cursor) * size


## Hacia dónde apunta el cursor desde el ojo.
func _cursor_dir() -> Vector3:
	var size: Vector2 = arts.camera.get_viewport().get_visible_rect().size
	return arts.camera.project_ray_normal(_cursor * size)


## Pantalla de carga: enseña sus efectos en `at` para compilar los shaders.
func warm_up(_at: Vector3) -> void:
	pass


## Quad de cintas compartido por los Artes (cortes, líneas entre estrellas, tajos en el cristal).
static func ribbon(mode: int, priority: int = 7) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = ImmediateMesh.new()
	mi.layers = MagicLayer.MAGIC_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	mi.visible = false
	# La malla cambia de tamaño cada fotograma: nunca se descarta por fuera de cámara.
	mi.custom_aabb = AABB(Vector3(-400, -200, -400), Vector3(800, 600, 800))
	var m := ShaderMaterial.new()
	m.shader = preload("res://spells/arts/art_ribbon.gdshader")
	m.render_priority = priority
	m.set_shader_parameter(&"mode", mode)
	mi.material_override = m
	return mi


## Rehace la cinta por `pts` (globales) con medio ancho `half` (m), afilada en las puntas si
## `taper`; de cara a `eye`. `start`: lo ancha que nace respecto a como acaba. UV.x a lo largo
## (0..1), UV.y a lo ancho.
static func draw_ribbon(
	mi: MeshInstance3D,
	pts: PackedVector3Array,
	half: float,
	eye: Vector3,
	taper: bool = true,
	start: float = 1.0
) -> void:
	var mesh: ImmediateMesh = mi.mesh
	mesh.clear_surfaces()
	var n: int = pts.size()
	if n < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in n:
		var along: Vector3 = pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		var side: Vector3 = along.cross(eye - pts[i])
		side = side.normalized() if side.length_squared() > 1e-8 else Vector3.UP
		var u: float = float(i) / float(n - 1)
		var w: float = half * (pow(sin(PI * clampf(u, 0.02, 0.98)), 0.6) if taper else 1.0)
		w *= lerpf(start, 1.0, u)
		mesh.surface_set_uv(Vector2(u, 0.0))
		mesh.surface_add_vertex(pts[i] + side * w)
		mesh.surface_set_uv(Vector2(u, 1.0))
		mesh.surface_add_vertex(pts[i] - side * w)
	mesh.surface_end()


## Rehace la cinta como una tela tendida entre `lead` (UV.y = 0) y `trail` (UV.y = 1): puntos
## globales, los mismos en las dos. Para el modo 3.
static func draw_cloth(
	mi: MeshInstance3D, lead: PackedVector3Array, trail: PackedVector3Array
) -> void:
	var mesh: ImmediateMesh = mi.mesh
	mesh.clear_surfaces()
	var n: int = mini(lead.size(), trail.size())
	if n < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in n:
		var u: float = float(i) / float(n - 1)
		mesh.surface_set_uv(Vector2(u, 0.0))
		mesh.surface_add_vertex(lead[i])
		mesh.surface_set_uv(Vector2(u, 1.0))
		mesh.surface_add_vertex(trail[i])
	mesh.surface_end()


static func mat(mi: MeshInstance3D) -> ShaderMaterial:
	return mi.material_override
