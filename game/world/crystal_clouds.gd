class_name CrystalClouds
extends Node3D
## Nubes de verdad a la altura de la punta del Cristal Madre: unas pocas abrazan la punta y otras
## forman un techo lejano que da escala. El cielo (sky.gdshader) pinta las del fondo; éstas son
## las que se ven pasar por delante del cristal. Son carteles que miran a la cámara con las nubes
## esculpidas de tools/sky_clouds.py: el sol y la luna las iluminan igual que a las del cielo
## (DayNight.light_clouds) y se funden donde rozan el cristal (cloud.gdshader).
## Cada fotograma sólo gira el conjunto muy despacio alrededor del cristal.
## Las de fuera quedan lejos de la columna del Pilón (radio ~69 m), que agujerea las del cielo.

const CLOUD_SHADER: Shader = preload("res://world/cloud.gdshader")
const CLOUDS_A: Texture2D = preload("res://world/sky/clouds_a.webp")
const CLOUDS_B: Texture2D = preload("res://world/sky/clouds_b.webp")
## Nubes sueltas que hay en la textura (la fila de abajo) y proporción alto / ancho.
const CARDS: int = 4
const CARD_ASPECT: float = 0.5
## Vuelta completa alrededor del cristal (s).
const ORBIT_SEC: float = 1500.0
## Nubes que rodean la punta: (ángulo en grados, radio al eje, altura de la base, largo de la
## nube). La punta principal mide ~44 m de radio en el hombro (~139 m) y se afila hasta ~210 m.
const TIP: Array[Vector4] = [
	Vector4(0.0, 62.0, 150.0, 92.0),
	Vector4(74.0, 58.0, 172.0, 70.0),
	Vector4(140.0, 64.0, 144.0, 98.0),
	Vector4(212.0, 58.0, 178.0, 66.0),
	Vector4(285.0, 62.0, 154.0, 88.0),
]
## Techo lejano: cuántas nubes, entre qué radios y alturas.
const FAR_COUNT: int = 7
const FAR_RADIUS := Vector2(170.0, 300.0)
const FAR_HEIGHT := Vector2(140.0, 215.0)
const FAR_LENGTH := Vector2(80.0, 150.0)

var material := ShaderMaterial.new()

var _rng := RandomNumberGenerator.new()
var _count: int = 0


func _ready() -> void:
	_rng.seed = 2611
	material.shader = CLOUD_SHADER
	material.set_shader_parameter(&"clouds_a", CLOUDS_A)
	material.set_shader_parameter(&"clouds_b", CLOUDS_B)
	# Antes que la magia y las partículas, que se dibujan encima.
	material.render_priority = -50
	for t: Vector4 in TIP:
		_add_cloud(t.x, t.y, t.z, t.w)
	for i: int in FAR_COUNT:
		_add_cloud(
			360.0 * (float(i) + _rng.randf_range(-0.3, 0.3)) / float(FAR_COUNT),
			_rng.randf_range(FAR_RADIUS.x, FAR_RADIUS.y),
			_rng.randf_range(FAR_HEIGHT.x, FAR_HEIGHT.y),
			_rng.randf_range(FAR_LENGTH.x, FAR_LENGTH.y)
		)


func _process(delta: float) -> void:
	rotation.y = fposmod(rotation.y + delta * TAU / ORBIT_SEC, TAU)


func _add_cloud(ang_deg: float, radius: float, h: float, length: float) -> void:
	var a: float = deg_to_rad(ang_deg)
	var quad := QuadMesh.new()
	quad.center_offset = Vector3(0.0, 0.5, 0.0)
	# El cartel gira en el shader: la caja vale para cualquier ángulo.
	quad.custom_aabb = AABB(Vector3(-0.5, -1.0, -0.5), Vector3(1.0, 2.0, 1.0))
	var mi := MeshInstance3D.new()
	mi.name = "Cloud%d" % _count
	mi.mesh = quad
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(cos(a) * radius, h, sin(a) * radius)
	mi.scale = Vector3(length, length * CARD_ASPECT, length)
	add_child(mi)
	var card: float = float(_count % CARDS) / CARDS
	mi.set_instance_shader_parameter(&"region", Vector4(card, 0.75, 1.0 / CARDS, 0.25))
	mi.set_instance_shader_parameter(&"mirror", -1.0 if _rng.randf() < 0.5 else 1.0)
	_count += 1
