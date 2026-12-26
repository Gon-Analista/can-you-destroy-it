class_name DoomHands
extends RefCounted
## Las manos del mago conjurando DOOM: una coreografía de poses (`HandRig`) sobre las manos 3D, con
## los tiempos de `Doom`. Cada clave dice dónde está la muñeca (píxeles de 640x360, contados desde
## el lado de esa mano: la derecha va reflejada) y en qué pose.

## Poses en el formato de `HandRig`: brazo (giro, lejos, dentro), muñeca (flexión, desvío), dedos
## del índice al meñique, pulgar, ahuecar y mover.
const POSES: Dictionary[StringName, String] = {
	# Relajadas: flotan.
	&"rest":
	"96 14 4  10 4  20 26 12 4  24 30 16 0  30 36 18 -3  36 40 20 -8  10 4 8 12  0.2 0 0 0",
	# Cruzadas sobre el pecho, dorso fuera.
	&"cross":
	"152 8 42  14 6  14 18 10 6  14 18 10 0  16 20 10 -4  20 22 12 -9  6 8 4 8  0.2 0 0 0",
	# Palmas al mundo, dedos abiertos al máximo.
	&"open":
	"172 20 -14  -38 0  -10 6 4 17  -12 6 4 4  -9 8 4 -9  -5 10 5 -21  -2 16 -4 -6  0 0 0 0",
	# Dos dedos en alto que trazan.
	&"trace":
	"158 26 10  -10 0  -6 4 2 5  -4 5 3 -2  74 92 50 0  78 94 50 0  40 -8 28 46  0.6 0 0 0",
	# Garra que sostiene algo que quema.
	&"claw":
	"140 28 18  -24 0  6 56 36 13  4 58 38 2  8 58 36 -9  14 54 34 -19  10 22 10 28  0.55 0 0 0",
	# La misma garra girada, como una llave.
	&"key":
	"42 30 24  -20 -8  8 60 40 12  6 62 40 2  10 62 38 -9  16 58 36 -18  12 20 12 30  0.7 0 0 0",
	# Palmas enfrentadas, dedos juntos hacia arriba.
	&"pray": "92 6 9  0 0  0 4 2 -2  0 4 2 0  1 5 2 1  3 6 3 3  4 -6 4 6  0 0 0 0",
	# Comprimiendo una esfera entre las dos.
	&"squeeze":
	"96 22 26  -30 0  14 40 28 14  16 42 28 3  22 42 28 -8  28 42 26 -18  18 20 6 18  0.9 0 0 0",
	&"fist":
	"104 22 14  8 0  86 110 74 0  87 110 74 0  88 110 74 0  88 110 74 0  46 -14 46 58  0.8 0 0 0",
	# Golpe al suelo: brazos estirados, palmas abajo.
	&"slam": "178 66 6  -50 0  -8 6 4 12  -10 6 4 3  -8 7 4 -7  -5 8 5 -16  4 10 -2 -4  0 0 0 0",
	# Estiradas hacia el centro: algo tira de ellas.
	&"reach": "150 58 30  -14 0  -4 10 6 10  -6 9 5 2  -4 11 6 -6  0 14 8 -14  2 14 0 4  0.1 0 0 0",
}
## [segundo, muñeca, pose]. Mano izquierda y mano derecha.
const LEFT: Array[Array] = [
	[0.0, Vector2(120, 304), &"rest"],
	[0.6, Vector2(272, 326), &"cross"],
	[Doom.SEAL_1, Vector2(74, 262), &"open"],
	[1.75, Vector2(112, 312), &"trace"],
	[Doom.SEAL_2, Vector2(226, 232), &"trace"],
	[2.7, Vector2(96, 240), &"claw"],
	[Doom.SEAL_3, Vector2(92, 252), &"claw"],
	[3.7, Vector2(70, 238), &"open"],
	[Doom.CLAP, Vector2(296, 306), &"pray"],
	[5.0, Vector2(294, 316), &"pray"],
	[Doom.JUMP, Vector2(128, 352), &"slam"],
	[6.0, Vector2(60, 372), &"slam"],
	[7.4, Vector2(176, 262), &"reach"],
	[Doom.SPACE + 0.6, Vector2(112, 330), &"rest"],
	[10.2, Vector2(130, 304), &"rest"],
	[11.7, Vector2(126, 322), &"rest"],
	[Doom.RING_1 - 0.35, Vector2(282, 312), &"cross"],
	[Doom.RING_1 + 0.1, Vector2(76, 254), &"open"],
	[13.1, Vector2(150, 306), &"key"],
	[Doom.RING_2, Vector2(196, 240), &"claw"],
	[14.2, Vector2(84, 250), &"open"],
	[Doom.RING_3, Vector2(88, 262), &"claw"],
	[Doom.SQUEEZE, Vector2(196, 288), &"squeeze"],
	[17.4, Vector2(250, 288), &"squeeze"],
	[Doom.BORN - 0.35, Vector2(284, 296), &"fist"],
	[Doom.BORN, Vector2(278, 292), &"fist"],
	[Doom.BORN + 0.14, Vector2(70, 238), &"open"],
	[19.4, Vector2(74, 300), &"claw"],
	[20.4, Vector2(48, 278), &"open"],
	[21.0, Vector2(66, 288), &"claw"],
	[22.4, Vector2(196, 326), &"fist"],
	[23.2, Vector2(70, 296), &"open"],
	[24.6, Vector2(112, 300), &"claw"],
	[26.0, Vector2(140, 262), &"open"],
	[Doom.BREAK, Vector2(140, 262), &"open"],
	[Doom.BREAK + 0.25, Vector2(48, 316), &"open"],
	[27.8, Vector2(150, 282), &"reach"],
	[29.2, Vector2(214, 252), &"reach"],
	[31.0, Vector2(284, 224), &"reach"],
]
const RIGHT: Array[Array] = [
	[0.0, Vector2(120, 304), &"rest"],
	[0.6, Vector2(280, 318), &"cross"],
	[Doom.SEAL_1, Vector2(74, 262), &"open"],
	[1.8, Vector2(94, 252), &"claw"],
	[2.7, Vector2(112, 312), &"trace"],
	[Doom.SEAL_3, Vector2(226, 226), &"trace"],
	[3.7, Vector2(70, 238), &"open"],
	[Doom.CLAP, Vector2(296, 306), &"pray"],
	[5.0, Vector2(294, 316), &"pray"],
	[Doom.JUMP, Vector2(128, 352), &"slam"],
	[6.0, Vector2(60, 372), &"slam"],
	[7.4, Vector2(150, 240), &"reach"],
	[Doom.SPACE + 0.8, Vector2(104, 322), &"rest"],
	[10.4, Vector2(118, 312), &"rest"],
	[11.7, Vector2(122, 326), &"rest"],
	[Doom.RING_1 - 0.35, Vector2(290, 304), &"cross"],
	[Doom.RING_1 + 0.1, Vector2(76, 254), &"open"],
	[Doom.RING_2, Vector2(90, 258), &"claw"],
	[14.4, Vector2(150, 306), &"key"],
	[Doom.RING_3, Vector2(196, 240), &"claw"],
	[15.4, Vector2(84, 250), &"open"],
	[Doom.SQUEEZE, Vector2(196, 288), &"squeeze"],
	[17.4, Vector2(250, 288), &"squeeze"],
	[Doom.BORN - 0.35, Vector2(284, 296), &"fist"],
	[Doom.BORN, Vector2(278, 292), &"fist"],
	[Doom.BORN + 0.14, Vector2(70, 238), &"open"],
	[19.4, Vector2(80, 268), &"claw"],
	[21.8, Vector2(92, 276), &"claw"],
	[23.2, Vector2(84, 240), &"key"],
	[24.6, Vector2(146, 262), &"claw"],
	[26.0, Vector2(134, 256), &"open"],
	[Doom.BREAK, Vector2(134, 256), &"open"],
	[Doom.BREAK + 0.25, Vector2(44, 326), &"open"],
	[28.1, Vector2(136, 290), &"reach"],
	[29.2, Vector2(206, 262), &"reach"],
	[31.0, Vector2(282, 230), &"reach"],
]
const C_SIGIL := Color(1.0, 0.13, 0.05)

var _view: HandsView3D
var _rigs: Array[HandRig] = []
var _poses: Dictionary[StringName, PackedFloat32Array] = {}
var _t: float = 0.0


func _init(view: HandsView3D) -> void:
	_view = view
	for name: StringName in POSES:
		_poses[name] = PackedFloat32Array(Array(POSES[name].split_floats(" ", false)))
	for side: int in 2:
		_rigs.append(HandRig.new(view.skeleton(side)))


## Pone las dos manos en el segundo `t` del conjuro.
func play(t: float, delta: float) -> void:
	_t += delta
	var strain: float = _strain(t)
	for side: int in 2:
		var keys: Array[Array] = LEFT if side == 0 else RIGHT
		var i: int = 0
		while i < keys.size() - 2 and t >= (keys[i + 1][0] as float):
			i += 1
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		var t0: float = a[0]
		var t1: float = b[0]
		var u: float = clampf((t - t0) / maxf(t1 - t0, 0.001), 0.0, 1.0)
		# Los gestos cortos salen disparados y llegan pasándose un poco; los largos, suaves.
		var k: float = smoothstep(0.0, 1.0, u)
		if t1 - t0 < 0.6:
			k = 1.0 + 2.4 * pow(u - 1.0, 3.0) + 1.4 * pow(u - 1.0, 2.0)
		var pa: Vector2 = a[1]
		var pb: Vector2 = b[1]
		var wrist: Vector2 = pa.lerp(pb, k)
		# Se mueven por un arco, no en línea recta.
		wrist += (pb - pa).orthogonal() * 0.14 * sin(clampf(k, 0.0, 1.0) * PI)
		var phase: float = _t * 1.3 + side * 1.9
		wrist += Vector2(sin(phase * 0.7) * 2.0, sin(phase) * 3.0)
		wrist += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * strain * 2.2
		if side == 1:
			wrist.x = 640.0 - wrist.x
		_rigs[side].apply(
			_blend(a[2] as StringName, b[2] as StringName, clampf(k, 0.0, 1.1), strain)
		)
		_view.place(side, wrist, delta)
	var gone: float = clampf((t - Doom.TAKEN) / 2.7, 0.0, 1.0)
	_view.burn(gone * gone * (3.0 - 2.0 * gone))
	var glow: float = _glow(t)
	for side: int in 2:
		_view.stretch(side, 1.0 - 0.3 * gone, 1.0 + 0.7 * gone * gone)
		_view.set_glow(side, C_SIGIL, glow, 1.1, 0.1 * strain)
	# La luz del conjuro, desde el centro, por encima de las manos.
	_view.set_lamp(2, Vector2(320.0, 150.0), Color(1.0, 0.42, 0.16), 0.5 + 1.6 * glow, 0.9)


func _blend(a: StringName, b: StringName, k: float, strain: float) -> PackedFloat32Array:
	var from: PackedFloat32Array = _poses[a]
	var to: PackedFloat32Array = _poses[b]
	var out := PackedFloat32Array()
	out.resize(HandRig.LENGTH)
	for i: int in HandRig.LENGTH:
		var u: float = k
		if i >= 5 and i < 21:
			# El meñique llega más tarde que el índice.
			var late: float = 0.07 * floorf((i - 5) / 4.0)
			u = clampf((k - late) / (1.0 - late), 0.0, 1.1)
		out[i] = lerpf(from[i], to[i], u)
		if i >= 5 and i < 25:
			# Los dedos nunca están quietos del todo, y tiemblan con el esfuerzo.
			out[i] += sin(_t * (1.1 + 0.13 * i) + i * 1.7) * 2.2 + randf_range(-3.0, 3.0) * strain
	return out


## 0..1: cuánto les cuesta (tiemblan).
func _strain(t: float) -> float:
	var s: float = smoothstep(Doom.CLAP + 0.1, Doom.JUMP, t) * float(t < Doom.JUMP) * 0.8
	s += smoothstep(Doom.SQUEEZE, Doom.BORN - 0.2, t) * float(t < Doom.BORN)
	s += smoothstep(22.5, Doom.BREAK, t) * float(t < Doom.BREAK)
	return s + smoothstep(27.6, 29.0, t) * 0.7


## Fuerza del sello grabado en las palmas.
func _glow(t: float) -> float:
	var g: float = (
		smoothstep(0.3, Doom.SEAL_1, t) * (1.0 - smoothstep(Doom.SPACE - 0.6, Doom.SPACE, t))
	)
	g += smoothstep(Doom.RING_1 - 0.4, Doom.RING_1, t)
	for beat: float in [Doom.SEAL_1, Doom.SEAL_2, Doom.SEAL_3, Doom.JUMP, Doom.RING_1, Doom.RING_2]:
		g += exp(-maxf(t - beat, 0.0) * 4.0) * float(t >= beat) * 0.5
	return minf(g, 1.6)
