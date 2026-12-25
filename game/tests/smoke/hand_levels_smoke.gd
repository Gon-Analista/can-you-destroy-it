extends SceneTree
## Mejorar un hechizo no le cambia el color y sí lo hace más espectacular en la mano:
## godot --headless --path game --script res://tests/smoke/hand_levels_smoke.gd

const ELEMENTS: Array[String] = ["spark", "frost", "bolt", "wind", "earth", "arcane"]
## Lo que puede variar el tono entre niveles (vueltas de la rueda de color): del ámbar al rojo.
const MAX_HUE_SHIFT: float = 0.08

var _failed: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	for id: String in ELEMENTS:
		var el: ElementDef = load("res://data/elements/%s.tres" % id)
		el.ensure_levels()
		var first: SpellTier = el.tiers[0]
		for i: int in el.tiers.size():
			var t: SpellTier = el.tiers[i]
			var at: String = "%s nivel %d" % [id, i + 1]
			_check(_near(t.color_glow, first.color_glow), at + ": el brillo cambia de color")
			_check(
				_near(t.visual.light_color, first.visual.light_color),
				at + ": la luz cambia de color"
			)
			var mid: Color = t.visual.core_ramp.sample(0.45)
			_check(
				_near(mid, first.visual.core_ramp.sample(0.45)), at + ": el cuerpo cambia de color"
			)
			_check(t.visual.style == first.visual.style, at + ": cambia de forma de elemento")
	var before := Vector2i(-1, -1)
	for level: int in range(1, ElementDef.MAX_LEVEL + 1):
		var now := Vector2i(HandAura.satellites_at(level), HandAura.rings_at(level))
		_check(now.x >= before.x and now.y >= before.y, "el aura mengua a nivel %d" % level)
		before = now
	_check(before.x == HandAura.MAX_SATELLITES and before.y == 3, "al máximo lleva todo")
	await _check_orb()
	print("hand_levels_smoke: %s" % ("OK" if _failed == 0 else "%d FALLOS" % _failed))
	quit(1 if _failed > 0 else 0)


## El orbe de la mano lleva el aura; el que vuela (sin nivel), no.
func _check_orb() -> void:
	var cam := Camera3D.new()
	root.add_child(cam)
	for level: int in [0, 1, 15]:
		var orb := SpellOrb.new()
		orb.def = load("res://data/spells/vfx_solar_fire.tres")
		orb.level = level
		root.add_child(orb)
		await process_frame
		var aura: Node = orb.get_node_or_null(^"HandAura")
		_check((aura != null) == (level > 1), "aura a nivel %d" % level)
		if aura:
			_check(aura.get_child_count() == 2 + HandAura.MAX_SATELLITES, "aura entera")
			orb.release()
			await process_frame
			orb.appear()
			await process_frame
			_check((aura as Node3D).visible, "el aura vuelve con la recarga")
		orb.free()
	cam.free()


func _near(a: Color, b: Color) -> bool:
	var d: float = absf(a.h - b.h)
	return minf(d, 1.0 - d) <= MAX_HUE_SHIFT


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("FALLO: ", what)
