class_name StarFigures
extends RefCounted
## Las constelaciones que hace dibujar la Constelación: las del cielo de verdad, con sus estrellas
## donde están (ascensión recta y declinación, J2000) y su brillo. El norte queda arriba y el este
## a la izquierda, como se ven mirando al cielo. Cada una va en el orden de un solo trazo; donde las
## líneas se cruzan en una estrella, el trazo vuelve a pasar por ella.

## Las estrellas que tiene el trazo más largo.
const MAX_POINTS: int = 11

## Cada estrella: ascensión recta (horas), declinación (grados) y magnitud (menos, más brillante).
## Gacrux, Ácrux, Mimosa e Imai.
const CRUX: Array[Vector3] = [
	Vector3(12.519, -57.11, 1.6),
	Vector3(12.443, -63.10, 0.8),
	Vector3(12.795, -59.69, 1.3),
	Vector3(12.252, -58.75, 2.8)
]
## Caph, Schedar, Navi, Ruchbah y Segin.
const CASSIOPEIA: Array[Vector3] = [
	Vector3(0.153, 59.15, 2.3),
	Vector3(0.675, 56.54, 2.2),
	Vector3(0.945, 60.72, 2.5),
	Vector3(1.430, 60.24, 2.7),
	Vector3(1.907, 63.67, 3.4)
]
## El Carro: Alkaid, Mizar, Alioth, Megrez, Dubhe, Merak, Phecda y otra vez Megrez.
const URSA_MAJOR: Array[Vector3] = [
	Vector3(13.792, 49.31, 1.9),
	Vector3(13.399, 54.93, 2.2),
	Vector3(12.900, 55.96, 1.8),
	Vector3(12.257, 57.03, 3.3),
	Vector3(11.062, 61.75, 1.8),
	Vector3(11.031, 56.38, 2.4),
	Vector3(11.897, 53.69, 2.4),
	Vector3(12.257, 57.03, 3.3)
]
## Vega, Zeta, Sheliak, Sulafat, Delta y otra vez Zeta.
const LYRA: Array[Vector3] = [
	Vector3(18.616, 38.78, 0.0),
	Vector3(18.746, 37.61, 4.3),
	Vector3(18.835, 33.36, 3.5),
	Vector3(18.982, 32.69, 3.2),
	Vector3(18.908, 36.90, 4.2),
	Vector3(18.746, 37.61, 4.3)
]
## Deneb, Sadr, Aljanah, Sadr, Fawaris, Sadr y Albireo: la Cruz del Norte.
const CYGNUS: Array[Vector3] = [
	Vector3(20.690, 45.28, 1.3),
	Vector3(20.370, 40.26, 2.2),
	Vector3(20.770, 33.97, 2.5),
	Vector3(20.370, 40.26, 2.2),
	Vector3(19.749, 45.13, 2.9),
	Vector3(20.370, 40.26, 2.2),
	Vector3(19.512, 27.96, 3.1)
]
## Mintaka, Alnilam, Alnitak (el cinturón), Saiph, Rigel, Mintaka, Bellatrix, Meissa, Betelgeuse y
## Alnitak.
const ORION: Array[Vector3] = [
	Vector3(5.533, -0.30, 2.2),
	Vector3(5.604, -1.20, 1.7),
	Vector3(5.679, -1.94, 1.8),
	Vector3(5.796, -9.67, 2.1),
	Vector3(5.242, -8.20, 0.1),
	Vector3(5.533, -0.30, 2.2),
	Vector3(5.419, 6.35, 1.6),
	Vector3(5.585, 9.93, 3.5),
	Vector3(5.919, 7.41, 0.5),
	Vector3(5.679, -1.94, 1.8)
]
## La hoz (Épsilon, Mu, Zeta, Algieba), Zosma, Denébola, Chertan, Régulo, Eta y Algieba.
const LEO: Array[Vector3] = [
	Vector3(9.764, 23.77, 3.0),
	Vector3(9.879, 26.01, 3.9),
	Vector3(10.278, 23.42, 3.4),
	Vector3(10.333, 19.84, 2.0),
	Vector3(11.235, 20.52, 2.6),
	Vector3(11.818, 14.57, 2.1),
	Vector3(11.237, 15.43, 3.3),
	Vector3(10.139, 11.97, 1.4),
	Vector3(10.122, 16.76, 3.5),
	Vector3(10.333, 19.84, 2.0)
]
## Acrab, Dschubba, Antares, Tau, Épsilon, Mu, Zeta, Eta, Sargas, Kappa y Shaula.
const SCORPIUS: Array[Vector3] = [
	Vector3(16.091, -19.81, 2.6),
	Vector3(16.005, -22.62, 2.3),
	Vector3(16.490, -26.43, 1.0),
	Vector3(16.598, -28.22, 2.8),
	Vector3(16.836, -34.29, 2.3),
	Vector3(16.872, -38.05, 3.0),
	Vector3(16.910, -42.36, 3.6),
	Vector3(17.203, -43.24, 3.3),
	Vector3(17.622, -43.00, 1.9),
	Vector3(17.708, -39.03, 2.4),
	Vector3(17.560, -37.10, 1.6)
]
const SKY: Array[Array] = [CRUX, CASSIOPEIA, URSA_MAJOR, LYRA, CYGNUS, ORION, LEO, SCORPIUS]
# i18n
const NAMES: Array[String] = [
	"CRUZ DEL SUR", "CASIOPEA", "OSA MAYOR", "LIRA", "CISNE", "ORIÓN", "LEO", "ESCORPIO"
]
## Nivel desde el que sale cada una, de la más fácil a la más difícil.
const FROM: Array[int] = [1, 1, 1, 3, 4, 5, 8, 10]
## De cuántas se elige: a niveles altos ya no salen las primeras.
const CHOICES: int = 5
## Hueco (en radios de la figura) que necesita una estrella para verse a su tamaño.
const ROOM: float = 0.32


## Los puntos de la constelación `i` (x a la derecha, y arriba, de -1 a 1), en el orden del trazo.
static func points(i: int) -> Array[Vector2]:
	var stars: Array[Vector3] = _stars(i)
	var middle := Vector3.ZERO
	for s: Vector3 in stars:
		middle += _toward(s)
	middle = middle.normalized()
	# Proyección gnomónica: el plano que toca la esfera del cielo en el centro de la figura.
	var east: Vector3 = Vector3.UP.cross(middle).normalized()
	var north: Vector3 = middle.cross(east)
	var out: Array[Vector2] = []
	var low := Vector2.INF
	var high := -Vector2.INF
	for s: Vector3 in stars:
		var d: Vector3 = _toward(s)
		var p := Vector2(-d.dot(east), d.dot(north)) / d.dot(middle)
		low = low.min(p)
		high = high.max(p)
		out.append(p)
	var center: Vector2 = (low + high) * 0.5
	var reach: float = 0.0
	for p: Vector2 in out:
		reach = maxf(reach, p.distance_to(center))
	for k: int in out.size():
		out[k] = (out[k] - center) / reach
	return out


## Lo grande que se ve cada estrella del trazo, según su brillo (1, una de magnitud 2). Las muy
## juntas se encogen para no ser una sola mancha, y la que se repite sólo se ve la primera vez (0).
static func sizes(i: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var stars: Array[Vector3] = _stars(i)
	var at: Array[Vector2] = points(i)
	for k: int in stars.size():
		var near: float = ROOM
		for j: int in stars.size():
			var apart: float = at[k].distance_to(at[j])
			if apart > 0.001:
				near = minf(near, apart)
		var first: bool = stars.find(stars[k]) == k
		out.append(clampf(1.4 - 0.2 * stars[k].z, 0.6, 1.4) * near / ROOM if first else 0.0)
	return out


## Una constelación para ese nivel, distinta de la última (`last`, -1 si es la primera).
static func pick(level: int, last: int) -> int:
	var known: int = FROM.size()
	while FROM[known - 1] > level:
		known -= 1
	if last < 0:
		return 0
	var out: Array[int] = []
	for i: int in range(maxi(known - CHOICES, 0), known):
		if i != last:
			out.append(i)
	return out.pick_random()


static func _stars(i: int) -> Array[Vector3]:
	return SKY[i]


## Dirección de una estrella en la esfera del cielo: el norte arriba.
static func _toward(star: Vector3) -> Vector3:
	var ra: float = star.x / 24.0 * TAU
	var dec: float = deg_to_rad(star.y)
	return Vector3(sin(ra) * cos(dec), sin(dec), cos(ra) * cos(dec))
