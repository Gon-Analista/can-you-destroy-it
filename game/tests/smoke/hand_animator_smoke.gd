extends SceneTree
## Manos 3D: el modelo trae todas las animaciones, cada estado lleva a la que toca y el modelo se
## queda entero (sin huesos perdidos ni la llama fuera de la pantalla).
## godot --headless --path game --script res://tests/smoke/hand_animator_smoke.gd

const DT: float = 1.0 / 60.0

var _failures: int = 0
var _view: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	# `load` y no la clase: los autoloads no existen al compilar un --script.
	_view = (load("res://player/hands/hands_view_3d.gd") as GDScript).new()
	root.add_child(_view)
	await process_frame
	var a: HandAnimator = _view.get(&"animators")[0]
	_go(a, 0.5, true, false)
	_check(a.clip == &"hold", "con llama, la sujeta")
	var seen: Array[StringName] = []
	for i: int in HandAnimator.CASTS.size():
		a.gesture(&"cast")
		seen.append(a.clip)
		a.gesture(&"grab")
		_check(a.clip == seen[i], "recoger no corta el lanzamiento")
		_go(a, 1.0, true, false)
		_check(a.clip == &"hold", "tras lanzar vuelve a la llama")
	for c: StringName in HandAnimator.CASTS:
		_check(c in seen, "los lanzamientos se turnan: %s" % c)
	a.gesture(&"cast")
	_go(a, 1.5, false, false)
	_check(a.clip == &"rest", "sin llama, acaba relajada")
	_go(a, 1.0, true, false)
	_check(a.clip == &"hold", "al recargar vuelve a la llama")
	_go(a, 1.0, false, false)
	_check(a.clip == &"rest", "si la pierde, baja")
	_go(a, 0.5, true, true)
	_check(a.clip == &"cradle", "juntas, amasan el hechizo")
	a.gesture(&"snap")
	_check(a.clip == &"cradle", "juntas no chasquean")
	a.gesture(&"cast")
	_check(a.clip == &"release", "juntas, lanzar suelta el combinado")
	_go(a, 1.5, true, false)
	_check(a.clip == &"hold", "tras soltar vuelve a la llama")
	for g: StringName in [&"snap", &"grab", &"power"]:
		a.gesture(g)
		_check(a.clip == g, "gesto %s" % g)
		_go(a, 2.0, true, false)
		_check(a.clip == &"hold", "%s vuelve a la llama" % g)
	var idled: bool = false
	for i: int in 200:
		_go(a, 0.1, true, false)
		idled = idled or a.clip in HandAnimator.IDLES
	_check(idled, "quieta un rato, hace un gesto suelto")
	_check_charge()
	print("hand_animator_smoke: %s" % ("OK" if _failures == 0 else "%d fallos" % _failures))
	quit(1 if _failures > 0 else 0)


## Los efectos de carga crecen con ella y se apagan al soltar.
func _check_charge() -> void:
	var fx: HandChargeFx = _view.get(&"_charge_fx")[0]
	var sizes: Array[int] = []
	for level: float in [0.05, 0.4, 0.8]:
		for i: int in 40:
			_view.call(&"set_charge", 0, level, Color.ORANGE, Vector2(320, 200), 1.0, DT)
		sizes.append(fx.shapes)
	_check(fx.visible, "cargando, hay efectos")
	for i: int in sizes.size() - 1:
		_check(sizes[i + 1] > sizes[i], "más carga, más efectos: %s" % [sizes])
	_view.call(&"burst", 1.0)
	for i: int in 120:
		_view.call(&"set_charge", 0, 0.0, Color.ORANGE, Vector2(320, 200), 0.0, DT)
	_check(not fx.visible, "al soltar se apagan")


func _go(a: HandAnimator, secs: float, lifted: bool, joining: bool) -> void:
	for i: int in roundi(secs / DT):
		_view.call(&"place", 0, Vector2(180, 300), DT)
		a.advance(DT, lifted, joining)
		var at: Vector2 = _view.call(&"flame_position", 0)
		if not Rect2(0, 0, 640, 420).has_point(at):
			_check(false, "la llama se va a %s en %s" % [at, a.clip])


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FALLO: ", what)
