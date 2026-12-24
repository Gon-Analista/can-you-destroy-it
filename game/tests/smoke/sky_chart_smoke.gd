extends SceneTree
## El mapa del cielo (`StarChart`), sin dibujar nada: cada mejora sale una vez, cada nivel de una
## Potencia tiene su estrella, todas cuelgan de una anterior y ninguna se pisa ni se sale.
## godot --headless --path game --script res://tests/smoke/sky_chart_smoke.gd

var _failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var ups: Array[UpgradeNode] = root.get_node(^"GameState").get(&"UPGRADES")
	var seen: Dictionary[StringName, int] = {}
	for page: int in StarChart.PAGES.size():
		var stars: Array[StarChart.Star] = StarChart.build(page, ups)
		var where: String = str(StarChart.PAGES[page][4])
		_check(stars.size() > 2, "%s tiene estrellas" % where)
		for i: int in stars.size():
			var s: StarChart.Star = stars[i]
			var label: String = "%s, estrella %d" % [where, i]
			_check(s.parent < i, "%s cuelga de una anterior" % label)
			_check(i == 0 or s.parent >= 0, "%s está unida al árbol" % label)
			_check(Rect2(Vector2.ZERO, StarChart.CANVAS).has_point(s.pos), "%s dentro" % label)
			if s.node:
				seen[s.node.id] = seen.get(s.node.id, 0) + 1
			for j: int in i:
				var need: float = 11.0 if s.is_trunk() and stars[j].is_trunk() else 20.0
				var d: float = s.pos.distance_to(stars[j].pos)
				# La raíz es sólo un punto de luz: el tronco nace pegado a ella.
				if stars[j].node == null:
					need = 11.0
				_check(d >= need, "%s no pisa a la %d (%.0f px)" % [label, j, d])
	for n: UpgradeNode in ups:
		var want: int = n.get_max_level() if StarChart.TRUNKS.has(n.id) else 1
		var times: int = seen.get(n.id, 0)
		_check(times == want, "%s sale %d veces" % [n.id, want])
	print("sky_chart_smoke: %s" % ("OK" if _failures == 0 else "%d fallos" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, label: String) -> void:
	if not cond:
		_failures += 1
		printerr("FALLO: " + label)
