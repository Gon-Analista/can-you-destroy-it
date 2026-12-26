class_name StormLooks
extends RefCounted
## De qué se viste el Ojo del Huracán con cada elemento (ver `HurricaneEye.charm`).

## Por elemento: `style` del embudo, color, encendido, sombra, lo que ruge y si sus lanzas son peñas
## (`rock`: 0 no, 1 frías, 2 al rojo). `sky`: el del cielo, si no es el mismo. Su nombre, en `NAMES`
## (en el orden de `style`, desde 1).
const ALL: Dictionary[StringName, Dictionary] = {
	&"spark":
	{
		"style": 1,
		"color": Color(1.0, 0.42, 0.1),
		"hot": Color(1.0, 0.86, 0.45),
		"shade": Color(0.2, 0.02, 0.015),
		"rock": 2,
		"loop": preload("res://audio/sfx/amb_charge_firestorm_loop.ogg"),
	},
	&"frost":
	{
		"style": 2,
		"color": Color(0.42, 0.78, 1.0),
		"hot": Color(0.95, 1.0, 1.0),
		"shade": Color(0.03, 0.12, 0.32),
		"rock": 0,
		"loop": preload("res://audio/sfx/amb_charge_blizzard_loop.ogg"),
	},
	&"bolt":
	{
		"style": 3,
		"color": Color(1.0, 0.82, 0.3),
		"hot": Color(1.0, 1.0, 0.88),
		"shade": Color(0.09, 0.06, 0.22),
		"rock": 0,
		"loop": preload("res://audio/sfx/amb_charge_thunder_loop.ogg"),
		"sky": Color(0.5, 0.42, 0.95),
	},
	&"earth":
	{
		"style": 4,
		"color": Color(0.9, 0.6, 0.3),
		"hot": Color(1.0, 0.88, 0.62),
		"shade": Color(0.17, 0.09, 0.05),
		"rock": 1,
		"loop": preload("res://audio/sfx/amb_charge_sandstorm_loop.ogg"),
	},
	&"arcane":
	{
		"style": 5,
		"color": Color(0.74, 0.36, 1.0),
		"hot": Color(1.0, 0.86, 1.0),
		"shade": Color(0.07, 0.02, 0.17),
		"rock": 0,
		"loop": preload("res://audio/sfx/amb_charge_gravity_loop.ogg"),
	},
}
# i18n
const NAMES: Array[String] = [
	"¡TORNADO DE FUEGO!",
	"¡VENTISCA!",
	"¡TORMENTA ELÉCTRICA!",
	"¡TORMENTA DE ARENA!",
	"¡VÓRTICE ARCANO!",
]
const WIND_SHADE := Color(0.02, 0.07, 0.13)


## El `SpellTier` del Arte con los colores de `el`: el golpe es el mismo, pintado de otro.
static func tier(base: SpellTier, el: ElementDef) -> SpellTier:
	var from: SpellTier = el.tiers[mini(4, el.tiers.size() - 1)]
	var t: SpellTier = base.duplicate()
	t.color_core = from.color_core
	t.color_glow = from.color_glow
	t.impact_tint = ALL[el.id]["color"]
	t.trail_ramp = from.trail_ramp
	return t


## Un relámpago quebrado de `from` a `to`.
static func bolt(from: Vector3, to: Vector3) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var jag: float = from.distance_to(to) * 0.07
	for k: int in 11:
		var u: float = float(k) / 10.0
		var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
		pts.append(from.lerp(to, u) + off * jag * sin(u * PI))
	return pts


## Cilindro abierto con UV.x = ángulo, UV.y = altura; el shader le da la forma.
static func tube(sides: int, steps: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y: int in steps + 1:
		for x: int in sides + 1:
			# Más anillos abajo, donde se ve de cerca.
			var h: float = pow(float(y) / float(steps), 1.6)
			st.set_uv(Vector2(float(x) / float(sides), h))
			st.add_vertex(Vector3(0.0, h, 0.0))
	for y: int in steps:
		for x: int in sides:
			var a: int = y * (sides + 1) + x
			var b: int = a + sides + 1
			for k: int in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(k)
	return st.commit()
