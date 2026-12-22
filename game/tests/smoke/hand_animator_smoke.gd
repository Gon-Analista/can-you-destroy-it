extends SceneTree
## Manos animadas en Blender: la hoja está completa y cada estado lleva al clip que toca, sin
## salirse de sus cuadros.
## godot --headless --path game --script res://tests/smoke/hand_animator_smoke.gd

const DT: float = 1.0 / 60.0

var _failures: int = 0


func _initialize() -> void:
	var anims: HandAnimSet = load("res://player/hands/hand_l_blender.tres")
	var total: int = 0
	for name: StringName in anims.clips:
		var c: Vector3i = anims.clips[name]
		_check(c.x == total, "clip %s empieza donde acaba el anterior" % name)
		total += c.y
	_check(anims.flame.size() == total, "un punto de llama por cuadro")
	_check(total <= anims.columns * anims.rows, "los cuadros caben en la hoja")
	_check(anims.texture.get_width() == anims.columns * 192, "ancho de la hoja")
	_check(anims.texture.get_height() == anims.rows * 192, "alto de la hoja")
	_check(anims.normal_map.get_size() == anims.texture.get_size(), "normales del mismo tamaño")

	var a := HandAnimator.new(anims)
	_run(a, anims, 0.5, true, 0.0)
	_check(a.clip == &"hold", "con llama, la sujeta")
	a.gesture(&"cast")
	_check(a.clip == &"cast", "lanzar empuja")
	a.gesture(&"grab")
	_check(a.clip == &"cast", "recoger no corta el empujón")
	_run(a, anims, 1.0, false, 0.0)
	_check(a.clip == &"rest", "sin llama, acaba relajada")
	_run(a, anims, 0.6, true, 0.0)
	_check(a.clip == &"hold", "al recargar vuelve a la llama")
	_run(a, anims, 0.6, false, 0.0)
	_check(a.clip == &"rest", "si la pierde, baja")
	_run(a, anims, 0.1, true, 0.5)
	_check(a.clip == &"join", "juntando las manos")
	_run(a, anims, 0.5, true, 1.0)
	_check(a.clip == &"cradle", "juntas, rodean el hechizo")
	a.gesture(&"wind")
	_check(a.clip == &"cradle", "juntas no reúnen poder")
	a.gesture(&"cast")
	_check(a.clip == &"release", "juntas, lanzar suelta el combinado")
	_run(a, anims, 1.0, true, 0.0)
	_check(a.clip == &"hold", "tras soltar vuelve a la llama")
	for g: StringName in [&"wind", &"grab"]:
		a.gesture(g)
		_check(a.clip == g, "gesto %s" % g)
		_run(a, anims, 1.0, true, 0.0)
		_check(a.clip == &"hold", "%s vuelve a la llama" % g)
	print("hand_animator_smoke: %s" % ("OK" if _failures == 0 else "%d fallos" % _failures))
	quit(1 if _failures > 0 else 0)


func _run(a: HandAnimator, anims: HandAnimSet, secs: float, lifted: bool, join: float) -> void:
	for i: int in roundi(secs / DT):
		a.advance(DT, lifted, join)
		var c: Vector3i = anims.clips[a.clip]
		if a.frame() < c.x or a.frame() >= c.x + c.y:
			_check(false, "cuadro %d fuera del clip %s" % [a.frame(), a.clip])


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FALLO: ", what)
