class_name TomeShape
extends RefCounted
## Geometría del Libro de Hechizos: la curva de las hojas, el taco de páginas y las tapas. Todo en
## píxeles de la interfaz (una página mide `BookPage.PAGE`): x a lo ancho desde el lomo, y hacia
## arriba, z hacia quien lee.
##
## Una hoja se describe por el ángulo que lleva a cada distancia `s` del lomo: sube empinada en el
## lomo, se tumba con un poco de panza y, al pasarla, gira de la derecha a la izquierda con la
## punta por delante. Sumando esos pasos salen los puntos, y el papel nunca se estira.

const STEPS: int = 22
const ROWS: int = 6
const W: float = BookPage.PAGE.x
const H: float = BookPage.PAGE.y
## Grosor de cada mitad con el libro abierto.
const THICK: float = 13.0
## Cuánto se levantan las dos mitades hacia quien lee (rad).
const HINGE: float = 0.075
## Ángulo con el que la hoja sale del lomo.
const RISE: float = 1.13
const COVER_THICK: float = 5.0

## 0 cerrado (la tapa izquierda encima del taco) .. 1 abierto.
var open: float = 1.0


func thickness(left: bool) -> float:
	return lerpf(0.5, THICK, open) if left else lerpf(THICK * 2.0, THICK, open)


## Bisagra de la tapa: cerrado, la izquierda descansa encima del taco.
func pivot(left: bool) -> Vector2:
	return Vector2(0.0, lerpf(THICK * 2.0 + 2.0, 0.0, smoothstep(0.0, 0.8, open)) if left else 0.0)


## Hacia dónde va cada mitad desde el lomo (ángulo en el plano x-z).
func base_angle(left: bool) -> float:
	return lerpf(HINGE, PI - HINGE, open) if left else HINGE


## Cuánto se levanta el papel sobre la tapa a `s` del lomo.
func _bend(s: float, thick: float) -> float:
	return RISE * exp(-s * 1.05 / maxf(thick, 0.1)) + (0.09 - 0.17 * s / W) * open


## Ángulo de la hoja a `s` del lomo. `turn`: 0 a la derecha .. 1 a la izquierda; `row`: 0 la fila de
## arriba .. 1 la de abajo, que va un poco por delante (es la esquina de la que se tira).
func _angle(s: float, turn: float, row: float) -> float:
	var right: float = base_angle(false) + _bend(s, thickness(false))
	var left: float = base_angle(true) - _bend(s, thickness(true))
	if turn <= 0.0:
		return right
	if turn >= 1.0:
		return left
	var far: float = s / W
	var t: float = turn + 0.07 * sin(PI * turn) * (row - 0.5) * far
	# La punta tira primero y, al caer, se queda atrás: el aire la frena.
	t += 0.2 * sin(TAU * turn) * far * far
	return lerpf(right, left, clampf(t, 0.0, 1.0))


## Los `STEPS + 1` puntos (x, z) de una fila de la hoja.
func curve(turn: float, row: float = 0.5) -> PackedVector2Array:
	var out: PackedVector2Array = []
	var p: Vector2 = pivot(turn >= 1.0)
	out.append(p)
	for i: int in STEPS:
		# Pasos más cortos cerca del lomo, donde más se dobla.
		var a: float = at_step(i)
		var b: float = at_step(i + 1)
		p += Vector2.from_angle(_angle((a + b) * 0.5, turn, row)) * (b - a)
		out.append(p)
	return out


## Distancia al lomo del punto `i`.
static func at_step(i: int) -> float:
	return W * pow(float(i) / float(STEPS), 1.6)


## La cara de una hoja en `turn`. UV: la de la página que se ve (la de la izquierda va al revés).
## UV2.x: distancia al lomo (0..1), para la sombra del pliegue.
func sheet(mesh: ArrayMesh, turn: float, lift: float = 0.0) -> void:
	var verts: PackedVector3Array = []
	var normals: PackedVector3Array = []
	var uvs: PackedVector2Array = []
	var uv2: PackedVector2Array = []
	var index: PackedInt32Array = []
	var still: bool = turn <= 0.0 or turn >= 1.0
	var rows: int = 1 if still else ROWS
	for r: int in rows + 1:
		var row: float = float(r) / float(rows)
		var line: PackedVector2Array = curve(turn, row)
		for i: int in STEPS + 1:
			var along: Vector2 = line[mini(i + 1, STEPS)] - line[maxi(i - 1, 0)]
			var n: Vector2 = along.orthogonal().normalized() * -1.0
			var p: Vector2 = line[i] + n * lift
			verts.append(Vector3(p.x, H * (0.5 - row), p.y))
			normals.append(Vector3(n.x, 0.0, n.y))
			uvs.append(Vector2(at_step(i) / W, row))
			uv2.append(Vector2(at_step(i) / W, 0.0))
			if r < rows and i < STEPS:
				var k: int = r * (STEPS + 1) + i
				index.append_array([k, k + 1, k + STEPS + 1, k + 1, k + STEPS + 2, k + STEPS + 1])
	_commit(mesh, verts, normals, uvs, uv2, index)


## El canto del taco de páginas de una mitad: arriba, abajo y el lado de fuera. UV.y: de la tapa
## (0) a la primera hoja (1), para dibujar las hojas apiladas.
func block(mesh: ArrayMesh, left: bool) -> void:
	var line: PackedVector2Array = curve(1.0 if left else 0.0)
	var dir := Vector2.from_angle(base_angle(left))
	var from: Vector2 = pivot(left)
	var verts: PackedVector3Array = []
	var normals: PackedVector3Array = []
	var uvs: PackedVector2Array = []
	var index: PackedInt32Array = []
	var foot := func(p: Vector2) -> Vector2: return from + dir * dir.dot(p - from)
	for side: float in [1.0, -1.0]:
		var first: int = verts.size()
		for i: int in STEPS + 1:
			var low: Vector2 = foot.call(line[i])
			for k: int in 2:
				var p: Vector2 = low if k == 0 else line[i]
				verts.append(Vector3(p.x, H * 0.5 * side, p.y))
				normals.append(Vector3(0.0, side, 0.0))
				uvs.append(Vector2(at_step(i) / W, float(k)))
			if i < STEPS:
				var q: int = first + i * 2
				index.append_array([q, q + 1, q + 2, q + 1, q + 3, q + 2])
	var start: int = verts.size()
	var tip: Vector2 = line[STEPS]
	var tip_low: Vector2 = foot.call(tip)
	for side: float in [1.0, -1.0]:
		for k: int in 2:
			var p: Vector2 = tip_low if k == 0 else tip
			verts.append(Vector3(p.x, H * 0.5 * side, p.y))
			normals.append(Vector3(dir.x, 0.0, dir.y))
			uvs.append(Vector2(0.5 + 0.5 * side, float(k)))
	index.append_array([start, start + 1, start + 2, start + 1, start + 3, start + 2])
	_commit(mesh, verts, normals, uvs, uvs, index)


## Una tapa: placa con la cara de dentro (superficie 0), la de fuera (1) y los cantos (2). En su
## propio sitio: la bisagra en el origen y tumbada hacia +x.
static func cover() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var x0: float = -3.0
	var x1: float = x0 + BookCover.COVER.x
	var y: float = BookCover.COVER.y * 0.5
	var z1: float = -0.5
	var z0: float = z1 - COVER_THICK
	_quad(mesh, [Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, -y, z1), Vector3(x0, -y, z1)])
	_quad(mesh, [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, -y, z0), Vector3(x0, -y, z0)])
	var edge := SurfaceTool.new()
	edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring: Array[Vector2] = [Vector2(x0, y), Vector2(x1, y), Vector2(x1, -y), Vector2(x0, -y)]
	for i: int in 4:
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % 4]
		var n: Vector2 = (b - a).orthogonal().normalized() * -1.0
		edge.set_normal(Vector3(n.x, n.y, 0.0))
		for p: Vector3 in [
			Vector3(a.x, a.y, z0),
			Vector3(b.x, b.y, z0),
			Vector3(b.x, b.y, z1),
			Vector3(a.x, a.y, z0),
			Vector3(b.x, b.y, z1),
			Vector3(a.x, a.y, z1)
		]:
			edge.add_vertex(p)
	edge.commit(mesh)
	return mesh


static func _quad(mesh: ArrayMesh, p: PackedVector3Array) -> void:
	var n: Vector3 = Vector3.BACK if mesh.get_surface_count() == 0 else Vector3.FORWARD
	var uv: PackedVector2Array = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	_commit(mesh, p, [n, n, n, n], uv, uv, [0, 1, 2, 0, 2, 3], false)


static func _commit(
	mesh: ArrayMesh,
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	uvs: PackedVector2Array,
	uv2: PackedVector2Array,
	index: PackedInt32Array,
	clear: bool = true
) -> void:
	if clear:
		mesh.clear_surfaces()
	var data: Array = []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = verts
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_TEX_UV2] = uv2
	data[Mesh.ARRAY_INDEX] = index
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)


## Punto de la página (px desde su esquina de arriba a la izquierda) que corta un rayo, ya en los
## ejes del libro, o Vector2.INF.
func pick(from: Vector3, dir: Vector3, left: bool) -> Vector2:
	var line: PackedVector2Array = curve(1.0 if left else 0.0)
	var o := Vector2(from.x, from.z)
	var d := Vector2(dir.x, dir.z)
	for i: int in range(STEPS - 1, -1, -1):
		var seg: Vector2 = line[i + 1] - line[i]
		var det: float = d.cross(seg)
		if absf(det) < 0.00001:
			continue
		var gap: Vector2 = line[i] - o
		var t: float = gap.cross(seg) / det
		var k: float = gap.cross(d) / det
		if t < 0.0 or k < 0.0 or k > 1.0:
			continue
		var y: float = from.y + dir.y * t
		if absf(y) > H * 0.5:
			return Vector2.INF
		var s: float = lerpf(at_step(i), at_step(i + 1), k)
		return Vector2(W - s if left else s, H * 0.5 - y)
	return Vector2.INF
