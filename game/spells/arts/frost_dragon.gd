class_name FrostDragon
extends SpellArt
## Dragón de Escarcha: sale de un círculo a tu espalda, te pasa por encima y persigue tu
## mirada durante unos segundos. Se zambulle en el cristal a dentelladas (cada una congela la
## zona), sale por donde entró y vuelve a entrar donde apuntes; mientras, las manos siguen
## libres. Al acabarse el tiempo se lanza de cabeza y estalla en púas. Volver a pulsar la
## tecla lo lanza antes.

const ROAR_SFX: AudioStream = preload("res://audio/sfx/sfx_dragon_roar_01.ogg")
const BITE_SFX: AudioStream = preload("res://audio/sfx/sfx_dragon_bite_01.ogg")
const FLY_LOOP: AudioStream = preload("res://audio/sfx/amb_dragon_fly_loop.ogg")
const BOOM_SFX: AudioStream = preload("res://audio/sfx/sfx_dragon_burst_01.ogg")
const GLOW_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
const MAX_BODY: int = 18
## Anillos a nivel 1 y cada cuántos niveles sale otro.
const BODY_BASE: int = 8
## Escala a nivel 1 y a nivel 15, y separación de los anillos (en escalas).
const SCALE := Vector2(3.0, 7.0)
const GAP: float = 1.15
## Velocidad (m/s), dentro del cristal, y giro (rad/s) en vuelo.
const SPEED: float = 46.0
const DRILL_SPEED: float = 18.0
const TURN: float = 2.4
## Un mordisco cada tantos segundos dentro del cristal.
const BITE_SEC: float = 0.16
## Dentelladas de cada zambullida y segundos que luego se aleja para tomar carrera: se le ve
## entrar y salir, en vez de perderse por dentro.
const DIVE_BITES: int = 3
const CLIMB_SEC: float = 0.75
const CLIMB_TURN: float = 2.2
## Parte del daño de los mordiscos (repartida como si mordiera la mitad del tiempo) y del final.
const BITES_SHARE: float = 0.65
const END_SHARE: float = 0.35
## Con el tiempo cumplido, lo máximo que tarda en llegar a su último blanco.
const DIVE_MAX: float = 3.0
const FADE_SEC: float = 0.7

var flying: bool = false
var _parts: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _eyes: Array[MeshInstance3D] = []
var _mist: GPUParticles3D
var _loop: AudioStreamPlayer3D
var _path: PackedVector3Array = PackedVector3Array()
var _pos: Vector3
var _dir: Vector3 = Vector3.FORWARD
var _age: float = 0.0
var _life: float = 5.0
var _bite: float = 0.0
var _size: float = 2.0
var _rings: int = 8
var _dive: float = -1.0
var _gone: float = -1.0
var _inside: bool = false
var _wave: float = 0.0
var _bites: int = 0
var _climb: float = 0.0
var _side: float = 1.0


func _ready() -> void:
	top_level = true
	var ramp: GradientTexture1D = HdFx.smooth_ramp(def.recipe.tier.trail_ramp)
	for i: int in MAX_BODY + 2:
		var model: StringName = &"dragon_body"
		if i == 0:
			model = &"dragon_head"
		elif i == MAX_BODY + 1:
			model = &"dragon_tail"
		var mi: MeshInstance3D = SpellModel.ice(model)
		mi.top_level = true
		mi.visible = false
		var m: ShaderMaterial = mi.material_override
		m.set_shader_parameter(&"ramp", ramp)
		m.set_shader_parameter(&"intensity", 1.1)
		m.set_shader_parameter(&"seed", float(i) * 0.7)
		add_child(mi)
		_parts.append(mi)
		_mats.append(m)
	for i: int in 2:
		var eye: MeshInstance3D = HdFx.quad(GLOW_SHADER, 1.0, 9)
		(eye.material_override as ShaderMaterial).set_shader_parameter(&"color", def.hot)
		(eye.material_override as ShaderMaterial).set_shader_parameter(&"intensity", 2.4)
		(eye.material_override as ShaderMaterial).set_shader_parameter(&"rays", 0.7)
		eye.top_level = true
		eye.visible = false
		add_child(eye)
		_eyes.append(eye)
	var cols := PackedColorArray(
		[Color(1.6, 2.0, 2.4), Color(0.6, 1.1, 1.8), Color(0.25, 0.4, 1.0)]
	)
	_mist = HdFx.embers(220, 0.5, cols)
	_mist.lifetime = 1.4
	_mist.emitting = false
	add_child(_mist)
	_loop = AudioStreamPlayer3D.new()
	_loop.bus = &"SFX"
	_loop.stream = FLY_LOOP
	_loop.unit_size = 30.0
	_loop.top_level = true
	add_child(_loop)
	set_process(false)


## No ocupa las manos: la canalización acaba en el acto y él vuela solo.
func begin() -> bool:
	return not flying


func channel(_dt: float) -> bool:
	return false


func release() -> void:
	var cam: Camera3D = arts.camera
	var grow: float = float(level - 1) / 14.0
	_size = lerpf(SCALE.x, SCALE.y, grow)
	@warning_ignore("integer_division")
	_rings = mini(BODY_BASE + level * 2 / 3, MAX_BODY)
	_life = def.amount(level)
	_age = 0.0
	_bite = 0.0
	_dive = -1.0
	_gone = -1.0
	_inside = false
	_bites = 0
	_climb = 0.0
	flying = true
	# Nace detrás y por encima del mago: la primera vez que se ve, le pasa por encima.
	var back: Vector3 = cam.global_basis.z
	_pos = cam.global_position + back * 20.0 + Vector3.UP * (9.0 + _size * 1.6)
	_dir = (-back + Vector3.UP * 0.05).normalized()
	_path.clear()
	for i: int in 400:
		_path.append(_pos - _dir * 0.35 * float(i))
	for i: int in _parts.size():
		_parts[i].visible = i <= _rings or i == MAX_BODY + 1
		_mats[i].set_shader_parameter(&"dissolve", 0.0)
	for e: MeshInstance3D in _eyes:
		e.visible = true
	_mist.emitting = true
	_loop.play()
	if arts.circles():
		var gate: Vector3 = cam.global_position - back * 7.0 + Vector3.UP * 7.5
		arts.circles().stamp(gate, _dir, _size * 1.7, def.color, def.hot, 1.3, 4.0)
	if arts.hands:
		arts.hands.play_cast(0)
		arts.hands.play_cast(1)
	AudioDirector.play_sfx(ROAR_SFX, 0.0, lerpf(1.15, 0.85, grow), AudioDirector.VALLEY_BUS)
	arts.shake(0.5)
	set_process(true)


## Punto al que va: lo que se mira, un poco por dentro del cristal para que perfore.
func _goal() -> Vector3:
	var a: Dictionary = arts.aim()
	var at: Vector3 = a["position"]
	var look: Vector3 = (at - arts.camera.global_position).normalized()
	if _climb > 0.0 and _dive < 0.0:
		# Sale hacia el mago, por arriba y cada vez por un lado.
		var side: Vector3 = look.cross(Vector3.UP).normalized() * _side
		return at - look * 18.0 + Vector3.UP * 12.0 + side * 14.0
	if SpellArts.on_crystal(a):
		return at + look * 5.0
	return at + Vector3.UP * 5.0


func _process(delta: float) -> void:
	_age += delta
	if _gone >= 0.0:
		_dissolve(delta)
		return
	_steer(delta)
	var crystal: MotherCrystal = arts.crystal()
	_inside = crystal != null and crystal.volume.is_solid(crystal.to_local(_pos))
	_bite -= delta
	if _inside and _bite <= 0.0:
		_bite = BITE_SEC
		_do_bite()
		_bites += 1
		if _bites >= DIVE_BITES:
			_bites = 0
			_climb = CLIMB_SEC
			_side = -_side
	if not _inside:
		_climb = maxf(0.0, _climb - delta)
	if _dive < 0.0 and _age >= _life:
		_dive = 0.0
		AudioDirector.play_sfx(ROAR_SFX, -3.0, 1.3, AudioDirector.VALLEY_BUS)
	elif _dive >= 0.0:
		_dive += delta
		if _inside or _dive >= DIVE_MAX or _pos.distance_to(_goal()) < _size * 2.0:
			_burst()
	_place(delta)


## Vuela hacia el blanco con un giro limitado: si se pasa, describe un arco y vuelve a entrar.
func _steer(delta: float) -> void:
	var to: Vector3 = _goal() - _pos
	var speed: float = DRILL_SPEED if _inside else SPEED
	if to.length() > 1.0:
		var want: Vector3 = to.normalized()
		var angle: float = _dir.angle_to(want)
		# Cerca del blanco gira más cerrado (si no, uno a pocos metros lo orbitaría sin tocarlo);
		# si ya lo ha pasado, sigue de largo y vuelve.
		var turn: float = TURN * lerpf(2.2, 1.0, clampf(to.length() / 45.0, 0.0, 1.0))
		if to.length() < 9.0 and angle > 1.2:
			turn = TURN * 0.45
		if _dive >= 0.0:
			turn = TURN * 5.0
		elif _climb > 0.0:
			turn = TURN * CLIMB_TURN
		if angle > 0.001:
			var axis: Vector3 = _dir.cross(want)
			if axis.length_squared() < 1e-6:
				axis = Vector3.UP
			_dir = _dir.rotated(axis.normalized(), minf(angle, turn * delta)).normalized()
	# Ondula al volar, como una serpiente.
	_wave += delta * 7.0
	var side: Vector3 = _dir.cross(Vector3.UP).normalized()
	var step: Vector3 = _dir * speed * delta
	if not _inside:
		step += (side * sin(_wave) + Vector3.UP * cos(_wave * 0.7) * 0.6) * delta * 7.0
	_pos += step
	# Nunca bajo el suelo del valle.
	var floor_y: float = Valley.ground_height(_pos.x, _pos.z) + _size * 0.8
	if _pos.y < floor_y:
		_pos.y = floor_y
		_dir = (_dir + Vector3.UP * 0.4).normalized()
	if _path.is_empty() or _path[0].distance_to(_pos) > 0.3:
		_path.insert(0, _pos)
		if _path.size() > 420:
			_path.resize(400)


func _do_bite() -> void:
	var expected: float = maxf(_life * 0.5 / BITE_SEC, 1.0)
	var hit: SpellHit = arts.make_hit(self, _pos, -_dir, BITES_SHARE / expected, true)
	hit.direction = _dir
	var crystal: MotherCrystal = arts.crystal()
	crystal.receive_hit(hit)
	crystal.add_weak_zone(_pos, 3.0 * _size * 0.5, 1.6, 5.0)
	arts.shake(0.22)
	if randf() < 0.5:
		AudioDirector.play_sfx(BITE_SFX, -5.0, randf_range(0.85, 1.15), AudioDirector.VALLEY_BUS)


func _burst() -> void:
	var a: Dictionary = arts.cast_ray(_pos - _dir * 20.0, _pos + _dir * 20.0)
	var at: Vector3 = a["position"] if not a.is_empty() else _pos
	var n: Vector3 = a["normal"] if not a.is_empty() else -_dir
	var hit: SpellHit = arts.make_hit(self, at, n, END_SHARE, false)
	hit.size = 1.3
	var crystal: MotherCrystal = arts.crystal()
	if crystal and (_inside or (not a.is_empty() and SpellArts.on_crystal(a))):
		crystal.receive_hit(hit)
	else:
		WorldReactions.ground_hit(hit)
	AudioDirector.play_sfx(BOOM_SFX, 1.0, 1.0, AudioDirector.VALLEY_BUS)
	_gone = 0.0
	_mist.emitting = false
	for e: MeshInstance3D in _eyes:
		e.visible = false


## El cuerpo se deshace en escarcha, de la cabeza a la cola.
func _dissolve(delta: float) -> void:
	_gone += delta
	for i: int in _parts.size():
		var late: float = float(i) / float(_parts.size()) * FADE_SEC
		var k: float = clampf((_gone - late) / FADE_SEC, 0.0, 1.0)
		_mats[i].set_shader_parameter(&"dissolve", k)
		if k >= 1.0:
			_parts[i].visible = false
	_loop.volume_db = lerpf(-4.0, -40.0, clampf(_gone / FADE_SEC, 0.0, 1.0))
	if _gone >= FADE_SEC * 2.0:
		_end()


func _end() -> void:
	flying = false
	_gone = -1.0
	_loop.stop()
	for p: MeshInstance3D in _parts:
		p.visible = false
	for e: MeshInstance3D in _eyes:
		e.visible = false
	_mist.emitting = false
	set_process(false)


## Cada anillo va a su distancia por el camino que ha hecho la cabeza.
func _place(_delta: float) -> void:
	var gap: float = _size * GAP
	var idx: int = 0
	var gone: float = 0.0
	var want: float = 0.0
	var count: int = _rings + 2
	var ahead: Vector3 = _pos + _dir
	for k: int in count:
		var at: Vector3 = _pos
		want = gap * (0.0 if k == 0 else float(k) + 0.25)
		while idx < _path.size() - 1:
			var seg: float = _path[idx].distance_to(_path[idx + 1])
			if gone + seg >= want:
				at = _path[idx].lerp(_path[idx + 1], (want - gone) / maxf(seg, 0.001))
				break
			gone += seg
			idx += 1
		if k == 0:
			at = _pos
		var part: int = k if k <= _rings else MAX_BODY + 1
		var face: Vector3 = _dir if k == 0 else (ahead - at)
		if face.length_squared() < 1e-6:
			face = _dir
		# De más ancho en el pecho a fino en la cola.
		var u: float = float(k) / float(count - 1)
		var s: float = _size * (1.15 if k == 0 else lerpf(0.95, 0.55, u))
		var roll: float = 0.18 * sin(_age * 5.0 - float(k) * 0.7)
		_parts[part].global_transform = Transform3D(
			(SpellModel.aim(face) * Basis(Vector3.FORWARD, roll)).scaled(Vector3.ONE * s), at
		)
		ahead = at
	var head: Transform3D = _parts[0].global_transform
	for i: int in 2:
		var x: float = 0.33 if i == 0 else -0.33
		_eyes[i].global_position = head * Vector3(x, 0.3, -0.12)
		_eyes[i].scale = Vector3.ONE * _size * 0.75
	_mist.global_position = _pos
	(_mist.process_material as ParticleProcessMaterial).emission_sphere_radius = _size
	_loop.global_position = _pos
	_loop.volume_db = -4.0
	ScreenDistortion.pinch(_pos, _size * 2.0, 0.2)


func warm_up(at: Vector3) -> void:
	for i: int in [0, 1, MAX_BODY + 1]:
		_parts[i].visible = true
		_parts[i].global_position = at
	_mist.global_position = at
	_mist.restart()
	get_tree().create_timer(0.4).timeout.connect(
		func() -> void:
			if not flying:
				_end()
	)
