class_name FrostDragon
extends SpellArt
## Dragón de Escarcha: sale de un círculo a tu espalda, te pasa por encima y persigue tu
## mirada durante unos segundos. Se zambulle en el cristal a dentelladas (cada una congela la
## zona), sale por donde entró y vuelve a entrar donde apuntes; mientras, las manos siguen
## libres. Al acabarse el tiempo sube por encima del cristal, se abre un sello en el cielo y se
## lanza en picado: estalla en una corona de púas de hielo. Volver a pulsar la tecla lo lanza antes.
## Lleva alas de aurora que baten y dejan estela, y mientras vuela es de noche y hay aurora.

const ROAR_SFX: AudioStream = preload("res://audio/sfx/sfx_dragon_roar_01.ogg")
const BITE_SFX: AudioStream = preload("res://audio/sfx/sfx_dragon_bite_01.ogg")
const FLY_LOOP: AudioStream = preload("res://audio/sfx/amb_dragon_fly_loop.ogg")
const PLUNGE_SFX: AudioStream = preload("res://audio/sfx/sfx_dragon_plunge_01.ogg")
const BOOM_SFX: AudioStream = preload("res://audio/sfx/sfx_dragon_burst_01.ogg")
const GLOW_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
const MAX_BODY: int = 18
## Metros mínimos entre los puntos que recuerda del camino (400 puntos: cabe el cuerpo más largo).
const PATH_STEP: float = 0.7
## Anillos a nivel 1 y cada cuántos niveles sale otro.
const BODY_BASE: int = 8
## Escala a nivel 1 y a nivel 15, y separación de los anillos (en escalas).
const SCALE := Vector2(3.0, 7.0)
## Lo que se ve de más respecto a la escala con la que golpea.
const SHOW: float = 1.4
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
const DIVE_MAX: float = 4.2
const FADE_SEC: float = 0.7
## Despedida: altura (m) mínima y máxima a la que sube, tope de segundos subiendo y velocidad del
## picado (m/s).
const RISE_UP := Vector2(22.0, 52.0)
const RISE_MAX: float = 2.0
const RISE_SPEED: float = 60.0
const PLUNGE_SPEED: float = 84.0
## Alas: envergadura de cada una (en escalas), varillas, y aleteos (rad/s).
const WING_SPAN: float = 5.6
const WING_STEPS: int = 14
const WING_BEAT: float = 5.5
const TRAIL: int = 26
## Corona de púas del final: cuántas, largo (m) a nivel 1 y a nivel 15, y lo que dura.
const SPIKES: int = 15
const SPIKE_LONG := Vector2(9.0, 22.0)
const CROWN_SEC: float = 3.4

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
var _wings: Array[MeshInstance3D] = []
var _trails: Array[MeshInstance3D] = []
var _tips: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
## 0 plegadas (dentro del cristal, en picado), 1 abiertas.
var _spread: float = 0.0
var _plunging: bool = false
var _spikes: Array[MeshInstance3D] = []
var _spike_dirs: Array[Vector3] = []
var _spike_size: PackedFloat32Array = PackedFloat32Array()
var _crown_at: Vector3
var _crown: float = -1.0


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
	for i: int in 2:
		var wing: MeshInstance3D = SpellArt.ribbon(3, 6)
		wing.sorting_offset = -1.0
		var trail: MeshInstance3D = SpellArt.ribbon(2, 5)
		for mi: MeshInstance3D in [wing, trail]:
			SpellArt.mat(mi).set_shader_parameter(&"color", def.color)
			SpellArt.mat(mi).set_shader_parameter(&"hot", def.hot)
			SpellArt.mat(mi).set_shader_parameter(&"seed", float(i) * 5.0)
			add_child(mi)
		_wings.append(wing)
		_trails.append(trail)
	for i: int in SPIKES:
		var spike: MeshInstance3D = SpellModel.ice(&"ice_shard" if i % 3 else &"ice_lance")
		spike.top_level = true
		spike.visible = false
		var sm: ShaderMaterial = spike.material_override
		sm.set_shader_parameter(&"ramp", ramp)
		sm.set_shader_parameter(&"seed", float(i) * 1.3)
		add_child(spike)
		_spikes.append(spike)
	_spike_dirs.resize(SPIKES)
	_spike_size.resize(SPIKES)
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
	_size = lerpf(SCALE.x, SCALE.y, grow) * SHOW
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
	_spread = 0.0
	_plunging = false
	flying = true
	_hide_crown()
	arts.stage.enter(self, ArtStage.Backdrop.AURORA, cam.global_position + Vector3.UP * 80.0, 0.45)
	# Nace detrás y por encima del mago: la primera vez que se ve, le pasa por encima.
	var back: Vector3 = cam.global_basis.z
	_pos = cam.global_position + back * 20.0 + Vector3.UP * (9.0 + _size * 1.6)
	_dir = (-back + Vector3.UP * 0.05).normalized()
	_path.clear()
	for i: int in 400:
		_path.append(_pos - _dir * PATH_STEP * float(i))
	for i: int in _parts.size():
		_parts[i].visible = i <= _rings or i == MAX_BODY + 1
		_mats[i].set_shader_parameter(&"dissolve", 0.0)
	for mi: MeshInstance3D in _eyes + _wings + _trails:
		mi.visible = true
	_tips[0].clear()
	_tips[1].clear()
	_mist.emitting = true
	_loop.play()
	if arts.circles():
		var gate: Vector3 = cam.global_position - back * 7.0 + Vector3.UP * 7.5
		arts.circles().stamp(gate, _dir, _size * 1.5, def.color, def.hot, 1.3, 4.0)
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
	if _dive >= 0.0 and not _plunging:
		return _summit(at)
	if _climb > 0.0 and _dive < 0.0:
		# Sale hacia el mago, por arriba y cada vez por un lado.
		var side: Vector3 = look.cross(Vector3.UP).normalized() * _side
		return at - look * 22.0 + Vector3.UP * 15.0 + side * 19.0
	if SpellArts.on_crystal(a):
		return at + look * 5.0
	return at + Vector3.UP * 5.0


## Lo alto desde donde se lanza: por delante del cristal (es una montaña: justo encima del blanco
## estaría dentro) y a la vista del mago sin levantar la cabeza.
func _summit(at: Vector3) -> Vector3:
	var near: Vector3 = (arts.camera.global_position - at) * Vector3(1.0, 0.0, 1.0)
	var up: float = clampf(near.length() * 0.45, RISE_UP.x, RISE_UP.y)
	return at + Vector3.UP * up + near * 0.45


func _process(delta: float) -> void:
	_age += delta
	if _crown >= 0.0:
		_grow_crown(delta)
	if not flying:
		return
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
		var far: float = _pos.distance_to(_goal())
		if not _plunging:
			if far < _size * 1.5 or _dive >= RISE_MAX:
				_start_plunge()
		elif _inside or _dive >= DIVE_MAX or far < _size * 1.5:
			_burst()
	_place(delta)


## Arriba del todo: el sello se abre bajo él y se tira de cabeza.
func _start_plunge() -> void:
	_plunging = true
	var down: Vector3 = (_goal() - _pos).normalized()
	_dir = down
	AudioDirector.play_sfx(PLUNGE_SFX, 0.0, 1.0, AudioDirector.VALLEY_BUS)
	ScreenDistortion.shock(_pos, _size * 5.0, 0.8, 0.6)
	if arts.circles():
		for i: int in 3:
			arts.circles().stamp(
				_pos + down * (4.0 + 11.0 * float(i)),
				down,
				_size * (3.4 - 0.8 * float(i)),
				def.color,
				def.hot,
				1.4,
				3.0 + 2.0 * float(i)
			)


## Vuela hacia el blanco con un giro limitado: si se pasa, describe un arco y vuelve a entrar.
func _steer(delta: float) -> void:
	var to: Vector3 = _goal() - _pos
	var speed: float = DRILL_SPEED if _inside else SPEED
	if _dive >= 0.0:
		speed = PLUNGE_SPEED if _plunging else RISE_SPEED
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
	if _path.is_empty() or _path[0].distance_to(_pos) > PATH_STEP:
		_path.insert(0, _pos)
		if _path.size() > 420:
			_path.resize(400)


func _do_bite() -> void:
	var expected: float = maxf(_life * 0.5 / BITE_SEC, 1.0)
	var hit: SpellHit = arts.make_hit(self, _pos, -_dir, BITES_SHARE / expected, true)
	hit.direction = _dir
	var crystal: MotherCrystal = arts.crystal()
	crystal.receive_hit(hit)
	crystal.add_weak_zone(_pos, 1.5 * _size / SHOW, 1.6, 5.0)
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
	_raise_crown(at, n)
	arts.stage.finale(self, at, n)
	arts.stage.rain(self, at, ArtStage.finale_radius(level) * 1.4, 2.6)
	arts.stage.leave(self, 2.6)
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
	for mi: MeshInstance3D in _wings + _trails:
		SpellArt.mat(mi).set_shader_parameter(
			&"fade", 1.0 - clampf(_gone / (FADE_SEC * 0.6), 0.0, 1.0)
		)
	_loop.volume_db = lerpf(-4.0, -40.0, clampf(_gone / FADE_SEC, 0.0, 1.0))
	if _gone >= FADE_SEC * 2.0:
		_end()


func _end() -> void:
	flying = false
	_gone = -1.0
	_loop.stop()
	for p: MeshInstance3D in _parts:
		p.visible = false
	for mi: MeshInstance3D in _eyes + _wings + _trails:
		mi.visible = false
	_mist.emitting = false
	set_process(_crown >= 0.0)


## Púas de hielo enormes que brotan del golpe en abanico, unas detrás de otras.
func _raise_crown(at: Vector3, normal: Vector3) -> void:
	_crown = 0.0
	_crown_at = at - normal * 2.0
	var long: float = lerpf(SPIKE_LONG.x, SPIKE_LONG.y, float(level - 1) / 14.0)
	var axis: Vector3 = (normal + Vector3.UP * 0.35).normalized()
	var side: Vector3 = axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.UP).normalized()
	for i: int in SPIKES:
		var ring: float = 0.0 if i == 0 else (0.55 if i < 6 else 1.05)
		var dir: Vector3 = axis.rotated(side, ring + randf_range(-0.12, 0.12))
		dir = dir.rotated(axis, TAU * float(i) * 0.382 + randf_range(-0.2, 0.2))
		_spike_dirs[i] = dir.normalized()
		_spike_size[i] = long * lerpf(1.25, 0.7, ring) * randf_range(0.8, 1.15) * 0.5
		_spikes[i].visible = true


func _grow_crown(delta: float) -> void:
	_crown += delta
	for i: int in SPIKES:
		var late: float = 0.012 * float(i)
		var up: float = clampf((_crown - late) / 0.22, 0.0, 1.0)
		up = 1.0 - pow(1.0 - up, 3.0)
		var s: float = _spike_size[i]
		var thin: float = s * 0.75
		var basis_to: Basis = SpellModel.aim(_spike_dirs[i])
		_spikes[i].global_transform = Transform3D(
			basis_to * Basis.from_scale(Vector3(thin, thin, s) * maxf(up, 0.01)),
			_crown_at + _spike_dirs[i] * s * 0.8 * up
		)
		(_spikes[i].material_override as ShaderMaterial).set_shader_parameter(
			&"dissolve", smoothstep(CROWN_SEC * 0.55, CROWN_SEC, _crown + late * 4.0)
		)
	if _crown >= CROWN_SEC:
		_hide_crown()
		if not flying:
			set_process(false)


func _hide_crown() -> void:
	_crown = -1.0
	for s: MeshInstance3D in _spikes:
		s.visible = false


## Alas de aurora: salen del segundo anillo, baten con retraso hacia la punta y se pliegan al
## perforar y en el picado. Cada punta deja un hilo de luz.
func _flap(delta: float) -> void:
	var open: float = 0.45 if _inside or _plunging else 1.0
	_spread = lerpf(_spread, open, 1.0 - exp(-delta * 5.0))
	var root: Transform3D = _parts[1].global_transform
	var fwd: Vector3 = (_parts[0].global_position - _parts[2].global_position).normalized()
	var right: Vector3 = fwd.cross(Vector3.UP)
	right = right.normalized() if right.length_squared() > 0.01 else root.basis.x.normalized()
	var up: Vector3 = right.cross(fwd).normalized()
	var span: float = _size * WING_SPAN * _spread
	var eye: Vector3 = arts.camera.global_position
	for w: int in 2:
		var out: float = 1.0 if w == 0 else -1.0
		var lead := PackedVector3Array()
		var back := PackedVector3Array()
		var at: Vector3 = root.origin + right * out * _size * 0.35 + up * _size * 0.3
		var step: float = span / float(WING_STEPS - 1)
		for i: int in WING_STEPS:
			var u: float = float(i) / float(WING_STEPS - 1)
			# El ala sube arqueada y la punta llega tarde: así parece que pesa.
			var lift: float = 0.35 + 0.75 * sin(_age * WING_BEAT - u * 1.9) - 0.5 * u
			var sweep: float = lerpf(0.55, -1.1, u) - (1.0 - _spread) * 1.4
			var ray: Vector3 = (
				(right * out * cos(lift) + up * sin(lift) + fwd * sweep * 0.6).normalized()
			)
			lead.append(at)
			var chord: float = _size * 3.2 * _spread * (1.0 - 0.55 * u)
			back.append(
				at - fwd * chord - up * chord * 0.22 * sin(_age * WING_BEAT - u * 1.9 - 0.9)
			)
			at += ray * step
		SpellArt.draw_cloth(_wings[w], lead, back)
		var m: ShaderMaterial = SpellArt.mat(_wings[w])
		m.set_shader_parameter(&"clock", _age)
		m.set_shader_parameter(&"fade", 1.0)
		m.set_shader_parameter(&"energy", 0.95)
		_tips[w].append(lead[WING_STEPS - 1])
		if _tips[w].size() > TRAIL:
			_tips[w].remove_at(0)
		SpellArt.draw_ribbon(_trails[w], _tips[w], _size * 0.16, eye)
		m = SpellArt.mat(_trails[w])
		m.set_shader_parameter(&"clock", _age)
		m.set_shader_parameter(&"fade", 1.0)


## Cada anillo va a su distancia por el camino que ha hecho la cabeza.
func _place(delta: float) -> void:
	var gap: float = _size * GAP
	var idx: int = 0
	var gone: float = 0.0
	var want: float = 0.0
	var count: int = _rings + 2
	var ahead: Vector3 = _pos + _dir
	for k: int in count:
		var at: Vector3 = _path[_path.size() - 1]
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
	_flap(delta)
	_mist.global_position = _pos
	(_mist.process_material as ParticleProcessMaterial).emission_sphere_radius = _size
	_loop.global_position = _pos
	_loop.volume_db = -4.0
	ScreenDistortion.pinch(_pos, _size * 2.0, 0.2)


func warm_up(at: Vector3) -> void:
	for i: int in [0, 1, MAX_BODY + 1]:
		_parts[i].visible = true
		_parts[i].global_position = at
	SpellArt.draw_cloth(
		_wings[0],
		PackedVector3Array([at, at + Vector3.RIGHT]),
		PackedVector3Array([at + Vector3.UP, at + Vector3.UP + Vector3.RIGHT])
	)
	_wings[0].visible = true
	_mist.global_position = at
	_mist.restart()
	get_tree().create_timer(0.4).timeout.connect(
		func() -> void:
			if not flying:
				_end()
	)
