extends SceneTree
## La toma de cine de los hechizos grandes (`SpellCinema`): un golpe cargado da el fotograma de
## tinta (normal y luego invertido) y la capa se esconde sola al acabar; con "reducir destellos"
## no hay tinta; la carga oscurece y al soltar vuelve; la Apoteosis da la ráfaga larga (con el
## fotograma del color del hechizo); sin nada activo no cuesta nada.
## godot --headless --path game --script res://tests/smoke/spell_cinema_smoke.gd

var _cinema: SpellCinema
var _frames: int = 0
var _step: int = 0
var _saw_ink: bool = false
var _saw_inverse: bool = false
var _errors: PackedStringArray = []


func _init() -> void:
	_cinema = SpellCinema.new()
	root.add_child(_cinema)


func _ink() -> float:
	var m: ShaderMaterial = (_cinema.get_child(0) as ColorRect).material
	return float(m.get_shader_parameter("ink"))


func _process(_delta: float) -> bool:
	_frames += 1
	match _step:
		0:
			_check(not _cinema.is_active(), "empieza escondida")
			HdFx.flash_scale = 1.0
			_cinema.play_impact(Vector2(0.5, 0.5), Color(1.0, 0.5, 0.2), 1.0, true)
			_check(_cinema.is_active(), "un golpe la enciende")
			_step = 1
		1:
			var ink: float = _ink()
			_saw_ink = _saw_ink or ink > 0.5
			_saw_inverse = _saw_inverse or ink < -0.5
			if not _cinema.is_active():
				_check(_saw_ink and _saw_inverse, "fotograma de tinta y su inverso")
				HdFx.flash_scale = 0.4
				_saw_ink = false
				# Pasado el enfriamiento de la tinta, con destellos reducidos no hay tinta.
				_cinema.play_impact(Vector2(0.5, 0.5), Color.WHITE, 1.0, true)
				_step = 2
			elif _frames > 400:
				_check(false, "se apaga sola tras el golpe")
				_step = 9
		2:
			_saw_ink = _saw_ink or absf(_ink()) > 0.0
			if not _cinema.is_active():
				_check(not _saw_ink, "sin tinta con destellos reducidos")
				HdFx.flash_scale = 1.0
				_cinema.set_charge(0.8, Color.WHITE)
				_frames = 0
				_step = 3
		3:
			if _frames == 30:
				_check(_cinema.is_active(), "la carga la mantiene encendida")
				_cinema.set_charge(-1.0, Color.WHITE)
			elif _frames > 30 and not _cinema.is_active():
				# Apoteosis: la ráfaga larga, con el fotograma del color del hechizo, aunque
				# acabe de haber otra tinta (no espera al enfriamiento).
				_cinema.play_impact(Vector2(0.5, 0.5), Color.ORANGE, 1.0, true, 1.0, false, false)
				_cinema.play_impact(Vector2(0.5, 0.5), Color.ORANGE, 1.0, true, 1.0, false, true)
				_saw_ink = false
				_frames = 0
				_step = 4
			elif _frames > 200:
				_check(false, "al soltar la carga se apaga")
				_step = 9
		4:
			_saw_ink = _saw_ink or _ink() > 2.5
			if not _cinema.is_active():
				_check(_saw_ink, "Apoteosis: fotograma del color del hechizo")
				_step = 9
			elif _frames > 600:
				_check(false, "la Apoteosis también se apaga sola")
				_step = 9
		9:
			var ok: bool = _errors.is_empty()
			print("spell_cinema_smoke: %s" % ("OK" if ok else "FALLO " + ", ".join(_errors)))
			quit(0 if ok else 1)
	return false


func _check(cond: bool, what: String) -> void:
	if not cond:
		_errors.append(what)
