class_name CrystalCleaver
extends RefCounted
## Corta una pieza entera del Cristal Madre: lo que queda por encima de un plano (`Slash`) se separa
## con la cara de abajo limpia. Si el tajo atraviesa una punta y lo que hay encima cabe en el
## `budget`, cae entera; si no (el cristal es una montaña), una losa facetada que sale del tajo y
## gasta justo ese daño. Las capas que el hechizo no puede morder se quedan donde están.
##
## Todo es estático y no toca nada compartido: se llama desde otro hilo con una copia de la rejilla.
## Quien lo usa aplica el hueco (`apply`) y enseña la pieza (`mesh`). Ver FallingCrystal.

## Tamaño (m) mayor y menor de una losa; el ancho lo pone el tajo hasta `WIDE` veces ese tamaño.
const SIZE := Vector2(3.0, 40.0)
const WIDE: float = 2.6
## Alto y fondo de la losa respecto a su tamaño, y lo que se cierra hacia arriba.
const TALL: float = 1.2
const DEEP: float = 0.8
const TAPER: float = 0.55
## Una punta entera puede costar algo más que el tajo: que no se quede colgando por poco.
const WHOLE_SLACK: float = 1.6
## Celdas mínimas de una punta para que valga la pena.
const WHOLE_MIN: int = 60


## Un tajo, en el espacio del cristal.
class Slash:
	## Punto de la superficie en mitad del tajo.
	var at: Vector3
	## Normal del plano: hacia el lado que cae.
	var up: Vector3
	## Hacia dentro del cristal, sobre el plano.
	var inward: Vector3
	## Cuánto se mete la superficie por metro de alto (una ladera, > 0).
	var slope: float = 0.0
	var half_width: float = 5.0
	## Esencia que se puede llevar, y capas que ceden (bit = capa).
	var budget: float = 0.0
	## Lo que rinde el daño que sobre, que ya va contra capas más duras (0..1).
	var rest: float = 0.0
	var allowed: int = 0


## Lo que ha separado un tajo.
class Piece:
	var slash: Slash
	## Celdas que se vacían y su distancia nueva.
	var cells: PackedInt32Array
	var values: PackedFloat32Array
	## Como el de `CrystalVolume.carve`: essence, by_layer, chunks.
	var hole: Dictionary
	## Rejilla propia de la pieza (distancia y profundidad) para hacer su malla.
	var field: PackedFloat32Array
	var depth: PackedFloat32Array
	var dims: Vector3i
	var origin: Vector3
	var center: Vector3
	var extent: Vector3
	var arrays: Array = []
	## Es una punta entera.
	var whole: bool = false


## Corta `field` (una copia: se le quita la pieza) por `s`. null si ahí no hay nada que cortar.
static func cleave(v: CrystalVolume, field: PackedFloat32Array, s: Slash) -> Piece:
	if s.budget <= 0.0:
		return null
	var top: PackedInt32Array = _loose_top(v, field, s)
	if not top.is_empty():
		return _cut_top(v, field, s, top)
	return _cut_slab(v, field, s)


## Malla de la pieza (arrays de ArrayMesh, en el espacio del cristal).
static func mesh(p: Piece, cell: float) -> Array:
	var side: int = maxi(p.dims.x, maxi(p.dims.y, p.dims.z))
	return CrystalVolume.mesh_chunk(p.field, p.depth, p.dims, cell, p.origin, side, Vector3i.ZERO)


## Quita la pieza del volumen de verdad. Lo que se haya roto entretanto se respeta.
static func apply(v: CrystalVolume, p: Piece) -> void:
	for k: int in p.cells.size():
		var i: int = p.cells[k]
		v.sdf[i] = maxf(v.sdf[i], p.values[k])


# --- Una punta entera ----------------------------------------------------------------------------


## Celdas macizas por encima del tajo que sólo se sujetaban por él. Vacío si siguen agarradas por
## otro lado, si cuestan demasiado o si hay una capa que no cede.
static func _loose_top(v: CrystalVolume, field: PackedFloat32Array, s: Slash) -> PackedInt32Array:
	# Primero a ojo, mirando una de cada 8 celdas: casi siempre es montaña y no hay más que hablar.
	if _flood(v, field, s, 2).is_empty():
		return PackedInt32Array()
	return _flood(v, field, s, 1)


## Recorre lo macizo desde justo encima del tajo, saltando de `stride` en `stride` celdas.
static func _flood(
	v: CrystalVolume, field: PackedFloat32Array, s: Slash, stride: int
) -> PackedInt32Array:
	var none := PackedInt32Array()
	var along: Vector3 = s.up.cross(s.inward)
	var hop: float = v.cell * float(stride)
	var start := Vector3i(-1, -1, -1)
	for k: int in 8:
		var p: Vector3 = s.at + s.up * hop * 1.2 + s.inward * hop * (0.5 + float(k) * 0.7)
		var g := Vector3i((v.to_grid(p) / float(stride)).round()) * stride
		var rel: Vector3 = v.origin + Vector3(g) * v.cell - s.at
		if _inside(v, g) and rel.dot(s.up) > 0.0 and field[v.index(g.x, g.y, g.z)] < 0.0:
			start = g
			break
	if start.x < 0:
		return none
	var seen := PackedByteArray()
	seen.resize(field.size())
	var found := PackedInt32Array([v.index(start.x, start.y, start.z)])
	seen[found[0]] = 1
	var vol: float = hop * hop * hop
	var left: float = s.budget * WHOLE_SLACK
	var reach: float = s.half_width + v.cell * 2.0
	var sx: int = v.size.x
	var sy: int = v.size.y
	var sxy: int = sx * sy
	var steps: Array[Vector3i] = [
		Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD
	]
	var next: int = 0
	while next < found.size():
		var i: int = found[next]
		next += 1
		@warning_ignore("integer_division")
		var at := Vector3i(i % sx, (i / sx) % sy, i / sxy)
		var layer: int = v.layer_of(v.depth[i], v.origin + Vector3(at) * v.cell)
		left -= vol * v.layer_density[layer]
		if left < 0.0 or (s.allowed >> layer) & 1 == 0:
			return none
		for step: Vector3i in steps:
			var to: Vector3i = at + step * stride
			if not _inside(v, to):
				continue
			var j: int = to.x + sx * to.y + sxy * to.z
			if seen[j] == 1 or field[j] >= 0.0:
				continue
			var rel: Vector3 = v.origin + Vector3(to) * v.cell - s.at
			if rel.dot(s.up) <= 0.0 and absf(rel.dot(along)) <= reach:
				continue  # por aquí pasa el tajo
			seen[j] = 1
			found.append(j)
	@warning_ignore("integer_division")
	return found if found.size() >= WHOLE_MIN / (stride * stride * stride) else none


static func _cut_top(
	v: CrystalVolume, field: PackedFloat32Array, s: Slash, top: PackedInt32Array
) -> Piece:
	var sx: int = v.size.x
	var sxy: int = v.size.x * v.size.y
	var lo := Vector3i(v.size)
	var hi := Vector3i.ZERO
	var mine: Dictionary[int, bool] = {}
	for i: int in top:
		mine[i] = true
		@warning_ignore("integer_division")
		var at := Vector3i(i % sx, (i / sx) % v.size.y, i / sxy)
		lo = lo.min(at)
		hi = hi.max(at)
	var p: Piece = _new_piece(v, s, lo - Vector3i.ONE * 2, hi + Vector3i.ONE * 2)
	p.whole = true
	var tally := Tally.new(v)
	var k: int = -1
	for z: int in p.dims.z:
		for y: int in p.dims.y:
			for x: int in p.dims.x:
				k += 1
				var g: Vector3i = lo - Vector3i.ONE * 2 + Vector3i(x, y, z)
				if not _inside(v, g):
					continue
				var i: int = g.x + sx * g.y + sxy * g.z
				var old: float = field[i]
				p.depth[k] = v.depth[i]
				if mine.has(i):
					var up: float = (v.origin + Vector3(g) * v.cell - s.at).dot(s.up)
					p.field[k] = maxf(old, minf(-up, -0.05))
					var new: float = maxf(up, v.cell * 0.3)
					tally.take(p, i, old, new, g)
					field[i] = new
				elif old >= 0.0:
					p.field[k] = old
				# Lo macizo que no es suyo se queda en `cell`: ahí acaba la pieza.
	return _finish(v, p, tally)


# --- Una losa ------------------------------------------------------------------------------------


## Las caras de una losa de tamaño `size`: dentro es `normal · p <= distancia` en todas.
static func _faces(
	s: Slash, size: float, norms: PackedVector3Array, ds: PackedFloat32Array
) -> void:
	var along: Vector3 = s.up.cross(s.inward)
	var half: float = minf(s.half_width, size * WIDE * 0.5)
	var tall: float = size * TALL
	var deep: float = size * DEEP
	var lean: float = s.slope - TAPER * deep / tall
	norms.clear()
	ds.clear()
	_face(-s.up, s.at, norms, ds)
	_face(s.inward - s.up * lean, s.at + s.inward * deep, norms, ds)
	_face(-s.inward + s.up * s.slope, s.at - s.inward * deep * 2.0, norms, ds)
	# Los lados se cierran hacia arriba, uno más que otro: que no sea una caja.
	_face(along + s.up * 0.3 * half / tall, s.at + along * half, norms, ds)
	_face(-along + s.up * 0.75 * half / tall, s.at - along * half, norms, ds)
	_face(s.up + along * 0.25 + s.inward * 0.2, s.at + s.up * tall, norms, ds)


static func _face(
	normal: Vector3, point: Vector3, norms: PackedVector3Array, ds: PackedFloat32Array
) -> void:
	var n: Vector3 = normal.normalized()
	norms.append(n)
	ds.append(n.dot(point))


## Caja (celdas) que envuelve la losa de tamaño `size`.
static func _box(v: CrystalVolume, s: Slash, size: float) -> Array[Vector3i]:
	var along: Vector3 = s.up.cross(s.inward)
	var half: float = minf(s.half_width, size * WIDE * 0.5)
	var tall: float = size * TALL * 1.25
	var box := AABB(v.to_grid(s.at), Vector3.ZERO)
	for w: float in [-half, half]:
		for a: float in [0.0, tall]:
			for b: float in [-size * DEEP, size * DEEP]:
				var p: Vector3 = s.at + along * w + s.up * a + s.inward * (b + a * s.slope)
				box = box.expand(v.to_grid(p))
	return [Vector3i(box.position.floor()), Vector3i(box.end.ceil())]


## Tramo de x (celdas, `Vector2i(desde, hasta)`) de la fila `y`, `z` que cae en la losa, con
## `margin` metros de más. Vacío si desde > hasta.
static func _span(
	v: CrystalVolume,
	norms: PackedVector3Array,
	ds: PackedFloat32Array,
	y: int,
	z: int,
	margin: float
) -> Vector2i:
	var p: Vector3 = v.origin + Vector3(0, y, z) * v.cell
	var from: float = 0.0
	var to: float = float(v.size.x - 1)
	for k: int in norms.size():
		var n: Vector3 = norms[k]
		var room: float = ds[k] + margin - n.dot(p)
		var slope: float = n.x * v.cell
		if absf(slope) < 1e-5:
			if room < 0.0:
				return Vector2i(1, 0)
		elif slope > 0.0:
			to = minf(to, room / slope)
		else:
			from = maxf(from, room / slope)
	return Vector2i(ceili(from), floori(to))


## Esencia que se llevaría la losa de tamaño `size` (mirando una celda de cada `stride`).
static func _cost(v: CrystalVolume, field: PackedFloat32Array, s: Slash, size: float) -> float:
	var norms := PackedVector3Array()
	var ds := PackedFloat32Array()
	_faces(s, size, norms, ds)
	var box: Array[Vector3i] = _box(v, s, size)
	var stride: int = 3 if size > 14.0 else (2 if size > 6.0 else 1)
	var lo: Vector3i = box[0].max(Vector3i.ZERO)
	var hi: Vector3i = box[1].min(v.size - Vector3i.ONE)
	var unit: float = pow(v.cell * float(stride), 3.0)
	var total: float = 0.0
	for z: int in range(lo.z, hi.z + 1, stride):
		for y: int in range(lo.y, hi.y + 1, stride):
			var row: int = v.size.x * (y + v.size.y * z)
			var span: Vector2i = _span(v, norms, ds, y, z, 0.0)
			for x: int in range(span.x, span.y + 1, stride):
				var old: float = field[row + x]
				if old > v.cell * 0.5:
					continue
				var p: Vector3 = v.origin + Vector3(x, y, z) * v.cell
				var layer: int = v.layer_of(v.depth[row + x], p)
				if (s.allowed >> layer) & 1 == 1:
					total += v.fill(old) * unit * v.layer_density[layer]
	return total


static func _cut_slab(v: CrystalVolume, field: PackedFloat32Array, s: Slash) -> Piece:
	# El tamaño que gasta el daño del tajo: por mitades.
	var size: float = SIZE.x
	var over: float = SIZE.y
	for i: int in 7:
		var mid: float = (size + over) * 0.5
		if _cost(v, field, s, mid) < s.budget:
			size = mid
		else:
			over = mid
	var norms := PackedVector3Array()
	var ds := PackedFloat32Array()
	_faces(s, size, norms, ds)
	var box: Array[Vector3i] = _box(v, s, size)
	var lo: Vector3i = box[0] - Vector3i.ONE * 2
	var p: Piece = _new_piece(v, s, lo, box[1] + Vector3i.ONE * 2)
	var tally := Tally.new(v)
	for z: int in range(maxi(lo.z, 0), mini(lo.z + p.dims.z, v.size.z)):
		for y: int in range(maxi(lo.y, 0), mini(lo.y + p.dims.y, v.size.y)):
			var row: int = v.size.x * (y + v.size.y * z)
			var own: int = p.dims.x * ((y - lo.y) + p.dims.y * (z - lo.z)) - lo.x
			var span: Vector2i = _span(v, norms, ds, y, z, v.cell * 2.0)
			for x: int in range(maxi(span.x, lo.x), mini(span.y, lo.x + p.dims.x - 1) + 1):
				var i: int = row + x
				var old: float = field[i]
				p.depth[own + x] = v.depth[i]
				if old > v.cell:
					continue  # aire
				var at: Vector3 = v.origin + Vector3(x, y, z) * v.cell
				if (s.allowed >> v.layer_of(v.depth[i], at)) & 1 == 0:
					continue
				var out: float = -INF
				for f: int in norms.size():
					out = maxf(out, norms[f].dot(at) - ds[f])
				p.field[own + x] = maxf(old, out)
				if -out > old:
					tally.take(p, i, old, -out, Vector3i(x, y, z))
					field[i] = -out
	return _finish(v, p, tally)


# --- Común ---------------------------------------------------------------------------------------


static func _inside(v: CrystalVolume, g: Vector3i) -> bool:
	if g.x < 0 or g.y < 0 or g.z < 0:
		return false
	return g.x < v.size.x and g.y < v.size.y and g.z < v.size.z


static func _new_piece(v: CrystalVolume, s: Slash, lo: Vector3i, hi: Vector3i) -> Piece:
	var p := Piece.new()
	p.slash = s
	p.dims = hi - lo + Vector3i.ONE
	p.origin = v.origin + Vector3(lo) * v.cell
	p.field.resize(p.dims.x * p.dims.y * p.dims.z)
	p.field.fill(v.cell)
	p.depth.resize(p.field.size())
	return p


static func _finish(v: CrystalVolume, p: Piece, tally: Tally) -> Piece:
	if tally.essence < 0.5:
		return null
	p.hole = {"essence": tally.essence, "by_layer": tally.by_layer, "chunks": tally.touched.keys()}
	_crop(v, p, tally)
	p.center = v.origin + (Vector3(tally.lo) + Vector3(tally.hi)) * 0.5 * v.cell
	p.extent = Vector3(tally.hi - tally.lo + Vector3i.ONE) * v.cell
	return p


## Deja la rejilla de la pieza en lo justo: la malla recorre todas sus celdas.
static func _crop(v: CrystalVolume, p: Piece, tally: Tally) -> void:
	var first := Vector3i(((p.origin - v.origin) / v.cell).round())
	var lo: Vector3i = (tally.lo - Vector3i.ONE * 2 - first).max(Vector3i.ZERO)
	var hi: Vector3i = (tally.hi + Vector3i.ONE * 2 - first).min(p.dims - Vector3i.ONE)
	var dims: Vector3i = hi - lo + Vector3i.ONE
	var field := PackedFloat32Array()
	var depth := PackedFloat32Array()
	for z: int in range(lo.z, hi.z + 1):
		for y: int in range(lo.y, hi.y + 1):
			var from: int = lo.x + p.dims.x * (y + p.dims.y * z)
			field.append_array(p.field.slice(from, from + dims.x))
			depth.append_array(p.depth.slice(from, from + dims.x))
	p.field = field
	p.depth = depth
	p.dims = dims
	p.origin += Vector3(lo) * v.cell


## La cuenta de lo que se lleva una pieza.
class Tally:
	var essence: float = 0.0
	var by_layer := PackedFloat32Array()
	var touched: Dictionary[int, bool] = {}
	var lo: Vector3i
	var hi: Vector3i = Vector3i.ZERO
	var _v: CrystalVolume
	var _vol: float

	func _init(v: CrystalVolume) -> void:
		_v = v
		_vol = v.cell * v.cell * v.cell
		by_layer.resize(v.layer_density.size())
		lo = v.size

	func take(p: Piece, i: int, old: float, new: float, g: Vector3i) -> void:
		p.cells.append(i)
		p.values.append(new)
		_v.touch(touched, g.x, g.y, g.z)
		var lost: float = _v.fill(old) - _v.fill(new)
		if lost <= 0.0:
			return
		var layer: int = _v.layer_of(_v.depth[i], _v.origin + Vector3(g) * _v.cell)
		var e: float = lost * _vol * _v.layer_density[layer]
		by_layer[layer] += e
		essence += e
		lo = lo.min(g)
		hi = hi.max(g)
