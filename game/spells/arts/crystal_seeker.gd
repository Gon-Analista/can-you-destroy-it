class_name CrystalSeeker
extends RefCounted
## Busca a la vista del mago la parte más grande que queda del Cristal Madre: ahí apunta sola la
## Constelación, sin que haya que mover la mirada.

## Rayos que se lanzan por el cristal: a lo ancho y a lo alto.
const ACROSS: int = 13
const UPWARD: int = 11
const REACH: float = 420.0
## Direcciones en las que se mira cuánto cristal hay alrededor de cada punto, y a qué distancias
## (partes del radio).
const AROUND: int = 14
const SHELLS: Array[float] = [0.45, 0.95]
## Lo que pierde un sitio por quedar a la espalda: a igual tamaño, el que ya se está mirando.
const TURN_COST: float = 0.22


## El mejor sitio para un golpe de `radius` m, como el resultado de `SpellArts.cast_ray` más `mass`
## (0..1, lo lleno que está). Vacío si no se ve cristal desde donde está el mago.
static func biggest(arts: SpellArts, radius: float) -> Dictionary:
	var crystal: MotherCrystal = arts.crystal()
	if crystal == null or crystal.volume == null:
		return {}
	if not crystal.cleaves():
		return crystal.seek_target(radius)
	var v: CrystalVolume = crystal.volume
	var eye: Vector3 = arts.camera.global_position
	var gaze: Vector3 = -arts.camera.global_basis.z
	var axis: Vector3 = crystal.global_position
	var flat: Vector3 = (axis - eye) * Vector3(1.0, 0.0, 1.0)
	var side: Vector3 = (
		flat.normalized().cross(Vector3.UP) if flat.length() > 1.0 else Vector3.RIGHT
	)
	var wide: float = float(maxi(v.size.x, v.size.z)) * v.cell * 0.5
	var best: Dictionary = {}
	for row: int in UPWARD:
		for col: int in ACROSS:
			var x: float = (float(col) / float(ACROSS - 1) * 2.0 - 1.0) * wide * 0.95
			var y: float = v.top * (float(row) + 0.35) / float(UPWARD)
			var to: Vector3 = axis + side * x + Vector3.UP * y
			var way: Vector3 = (to - eye).normalized()
			var ray: Dictionary = arts.cast_ray(eye, eye + way * REACH)
			if not SpellArts.on_crystal(ray):
				continue
			var at: Vector3 = ray["position"]
			var mass: float = _mass(v, crystal.to_local(at + way * radius * 0.6), radius)
			var score: float = mass * (1.0 - TURN_COST * gaze.angle_to(way) / PI)
			if best.is_empty() or score > best["score"]:
				best = ray
				best["mass"] = mass
				best["score"] = score
	return best


## Qué parte de la bola de centro `p` (local al cristal) y radio `radius` es cristal.
static func _mass(v: CrystalVolume, p: Vector3, radius: float) -> float:
	var full: int = 1 if v.sample(v.sdf, p, 1.0) < 0.0 else 0
	for i: int in AROUND:
		# Espiral de Fibonacci: direcciones repartidas por igual.
		var y: float = 1.0 - 2.0 * (float(i) + 0.5) / float(AROUND)
		var a: float = float(i) * 2.39996
		var dir := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		for k: float in SHELLS:
			if v.sample(v.sdf, p + dir * radius * k, 1.0) < 0.0:
				full += 1
	return float(full) / float(AROUND * SHELLS.size() + 1)
