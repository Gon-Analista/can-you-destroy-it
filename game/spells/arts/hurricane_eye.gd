class_name HurricaneEye
extends SpellArt
## Ojo del Huracán (Viento): el cielo entero se enrosca sobre el cristal y de su ojo baja un embudo
## de cientos de metros. Se hace girando el ratón en círculos, para el lado que se quiera: cada
## vuelta lo acelera, y mientras tanto muerde el cristal y le arranca trozos que se quedan dando
## vueltas. Al soltarlo (tecla, tiempo o ya con todas las vueltas) llega la calma: el viento se
## para, los trozos se afilan y quedan colgados en corona, apuntando; entonces salen todos como
## lanzas y el ojo entero se desploma detrás en una columna de aire.
##
## Mientras gira, los clics le lanzan el hechizo de esa mano y toda la tormenta se vuelve de su
## elemento (`charm`): tornado de fuego, ventisca, tormenta eléctrica, de arena o arcana. Cambia lo
## que se ve, lo que suena y con qué remata, no el daño. El último hechizo manda.

enum Phase { NONE, STORM, CALM, VOLLEY, SLAM, FADE }

# i18n
const CHARM_HOW: String = "CLIC: LÁNZALE UN HECHIZO Y SERÁ DE SU ELEMENTO"
const FUNNEL_SHADER: Shader = preload("res://spells/arts/art_funnel.gdshader")
const GLOW_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
const PILLAR_SHADER: Shader = preload("res://fx/hd/hd_pillar.gdshader")
const STORM_LOOP: AudioStream = preload("res://audio/sfx/amb_hurricane_loop.ogg")
## Lo que tarda el hechizo en llegar al embudo y en tomarlo entero, y lo que hay que esperar para
## lanzarle otro.
const CHARM_FLY: float = 0.42
const CHARM_SEC: float = 1.15
const CHARM_WAIT: float = 0.35
const LAP_SFX: AudioStream = preload("res://audio/sfx/sfx_hurricane_lap_01.ogg")
const CALM_SFX: AudioStream = preload("res://audio/sfx/sfx_hurricane_calm_01.ogg")
const LANCE_SFX: AudioStream = preload("res://audio/sfx/sfx_hurricane_lance_01.ogg")
const BOOM_SFX: AudioStream = preload("res://audio/sfx/sfx_hurricane_burst_01.ogg")
## Vueltas de ratón para llevarlo al máximo, y píxeles por debajo de los que no cuentan.
const LAPS: int = 8
const MOVE_MIN: float = 1.5
## Segundos que se admira, ya al máximo, antes de soltarse solo.
const ADMIRE_SEC: float = 0.6
## Embudo: alto (m) mínimo y máximo y según lo lejos que esté (que se vea dónde se abre el ojo),
## radio abajo a nivel 1 y a 15, y arriba.
const HEIGHT := Vector2(34.0, 240.0)
const HEIGHT_BY_FAR: float = 0.95
const FOOT := Vector2(6.0, 13.0)
const TOP := Vector2(62.0, 96.0)
const PILLAR: float = 240.0
const DROP_SEC: float = 0.9
const LAYERS: int = 2
const SIDES: int = 40
const STEPS: int = 48
## Un mordisco cada tantos segundos (de media al máximo de giro) y golpes de lanza que hay.
const BITE_SEC: float = 0.34
const LANCE_HITS: int = 8
const MAX_LANCES: int = 28
## Reparto del daño: mordiendo, las lanzas y el desplome del ojo.
const STORM_SHARE: float = 0.25
const LANCE_SHARE: float = 0.4
const SLAM_SHARE: float = 0.35
## Mordiscos que caben en una canalización normal (reparten `STORM_SHARE`).
const BITES: int = 14
## Daño sin una sola vuelta; el resto lo ponen las vueltas.
const RAW: float = 0.3
const CALM_SEC: float = 1.0
const LANCE_EVERY: float = 0.045
const LANCE_FLY: float = 0.2
const SLAM_AT: float = 0.32
const FADE_SEC: float = 1.0
const WINDS: int = 9
const WIND_POINTS: int = 20


class Lance:
	var mesh: MeshInstance3D
	## La lanza de aire y hielo en la que se afila durante la calma.
	var spear: MeshInstance3D
	## Las dos que hay, y `spear` es la que toca: de hielo (o luz) y peña.
	var ice: MeshInstance3D
	var rock: MeshInstance3D
	var trail: MeshInstance3D
	## En el embudo: altura (0..1), ángulo, vueltas por segundo y tamaño.
	var high: float
	var angle: float
	var speed: float
	var size: float
	var spin: Vector3
	var at: Vector3
	## Al salir disparada.
	var from: Vector3
	var to: Vector3
	var normal: Vector3 = Vector3.UP
	var collider: Object
	## Turno en la salva (-1: no sale).
	var order: int = -1
	var landed: bool = true


var phase: Phase = Phase.NONE
## Giro acumulado del ratón (rad), siempre hacia el lado que va ganando.
var spun: float = 0.0
var _signed: float = 0.0
var _heading: Vector2 = Vector2.ZERO
var _last: Vector2 = Vector2.ZERO
var _rate: float = 0.0
var _turn: float = 0.0
var _way: float = 1.0
var _laps: int = 0
var _perfect: float = 0.0
var _age: float = 0.0
var _clock: float = 0.0
var _bite: float = 0.0
var _bites: int = 0
var _strength: float = 0.0
var _target: Vector3
var _normal: Vector3 = Vector3.UP
var _collider: Object
var _foot: Vector3
var _height: float = 100.0
var _radii: Vector2 = Vector2(8.0, 80.0)
var _count: int = 10
## Lanzas de la salva en curso.
var _salvo: int = 0
## Escala de las lanzas: según lo lejos que queden, para que se vean de punta a punta.
var _spear: float = 3.0
var _funnels: Array[MeshInstance3D] = []
var _winds: Array[MeshInstance3D] = []
var _lances: Array[Lance] = []
var _pillar: MeshInstance3D
var _dust: GPUParticles3D
var _loop: AudioStreamPlayer
var _gust: float = 0.0
## Elemento que ha tomado la tormenta (null: viento) y lo que lleva tomado (0..1).
var _charm: ElementDef
var _spread: float = 1.0
## De qué color venía el cielo, y lo teñido que estaba.
var _was_color: Color
var _was_tint: float = 0.0
## El hechizo en vuelo: el elemento, sus segundos (-1: ninguno) y de dónde salió.
var _thrown: ElementDef
var _throw_age: float = -1.0
var _throw_from: Vector3
var _throw_path: PackedVector3Array = PackedVector3Array()
var _wait: float = 0.0
var _orb: MeshInstance3D
var _orb_trail: MeshInstance3D
var _arcs: Array[MeshInstance3D] = []
var _arc_next: float = 0.0
var _motes: GPUParticles3D
var _voice: AudioStreamPlayer
## El aspecto de los golpes con cada elemento: el `SpellTier` del Arte con sus colores.
var _tiers: Dictionary[StringName, SpellTier] = {}


func _ready() -> void:
	top_level = true
	var cloth: ArrayMesh = StormLooks.tube(SIDES, STEPS)
	for i: int in LAYERS:
		var mi := MeshInstance3D.new()
		mi.mesh = cloth
		var m := ShaderMaterial.new()
		m.shader = FUNNEL_SHADER
		m.render_priority = 2 + i
		m.set_shader_parameter(&"color", def.color)
		m.set_shader_parameter(&"hot", def.hot)
		m.set_shader_parameter(&"seed", float(i) * 7.3)
		mi.material_override = m
		mi.layers = MagicLayer.MAGIC_LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 300, 400))
		mi.top_level = true
		mi.visible = false
		add_child(mi)
		_funnels.append(mi)
	for i: int in WINDS:
		_winds.append(_band(5, float(i) * 1.7))
	for i: int in MAX_LANCES:
		var l := Lance.new()
		l.mesh = MeshInstance3D.new()
		l.mesh.top_level = true
		l.mesh.visible = false
		add_child(l.mesh)
		l.ice = SpellModel.ice(&"ice_lance")
		SpellArt.mat(l.ice).set_shader_parameter(&"intensity", 0.95)
		l.rock = SpellModel.boulder(1.0)
		for spear: MeshInstance3D in [l.ice, l.rock]:
			spear.top_level = true
			spear.visible = false
			SpellArt.mat(spear).set_shader_parameter(&"seed", float(i) * 1.3)
			SpellArt.mat(spear).set_shader_parameter(&"behind_hands", 1.0)
			add_child(spear)
		l.spear = l.ice
		l.trail = _band(6, float(i))
		_lances.append(l)
	_pillar = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_pillar.mesh = q
	var pm := ShaderMaterial.new()
	pm.shader = PILLAR_SHADER
	pm.render_priority = 6
	pm.set_shader_parameter(&"color", def.color)
	pm.set_shader_parameter(&"color_hot", def.hot)
	pm.set_shader_parameter(&"fade_bottom", 0.01)
	pm.set_shader_parameter(&"fade_top", 0.3)
	_pillar.material_override = pm
	_pillar.layers = MagicLayer.MAGIC_LAYER
	_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pillar.extra_cull_margin = 200.0
	_pillar.top_level = true
	_pillar.visible = false
	add_child(_pillar)
	_dust = HdFx.smoke(40, 9.0, Color(0.7, 0.86, 0.86))
	_dust.one_shot = false
	_dust.explosiveness = 0.0
	_dust.lifetime = 1.6
	_dust.top_level = true
	add_child(_dust)
	_orb = HdFx.quad(GLOW_SHADER, 2.0, 9)
	SpellArt.mat(_orb).set_shader_parameter(&"rays", 0.6)
	_orb.top_level = true
	_orb.visible = false
	add_child(_orb)
	_orb_trail = _band(8, 3.0)
	for i: int in 6:
		_arcs.append(_band(7, 20.0 + float(i)))
	_motes = HdFx.embers(110, 1.0, PackedColorArray([def.hot, def.color]))
	_motes.one_shot = false
	_motes.explosiveness = 0.0
	_motes.lifetime = 2.0
	_motes.top_level = true
	_motes.visibility_aabb = AABB(Vector3(-200, -60, -200), Vector3(400, 300, 400))
	add_child(_motes)
	_loop = AudioStreamPlayer.new()
	_loop.bus = &"SFX"
	_loop.stream = STORM_LOOP
	add_child(_loop)
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"SFX"
	add_child(_voice)
	set_process(false)


func _band(priority: int, seed_f: float) -> MeshInstance3D:
	var mi: MeshInstance3D = SpellArt.ribbon(2, priority)
	SpellArt.mat(mi).set_shader_parameter(&"color", def.color)
	SpellArt.mat(mi).set_shader_parameter(&"hot", def.hot)
	SpellArt.mat(mi).set_shader_parameter(&"seed", seed_f)
	add_child(mi)
	return mi


## 0..1: lo acelerado que va.
func power() -> float:
	return clampf(spun / (TAU * float(LAPS)), 0.0, 1.0)


## Lo bien hecho que está (0..1): el daño que hará.
func quality() -> float:
	return lerpf(RAW, 1.0, power())


func pips() -> Vector2i:
	return Vector2i(_laps, LAPS)


func cursor_uv() -> Vector2:
	return _cursor


func needs_view() -> bool:
	return true


func begin() -> bool:
	if phase != Phase.NONE:
		return false  # el anterior aún está cayendo
	var a: Dictionary = arts.aim()
	if a["collider"] == null:
		var sky: Vector3 = a["position"]
		a = arts.landing(sky)
	_target = a["position"]
	_normal = a["normal"]
	_collider = a["collider"]
	var grow: float = float(level - 1) / 14.0
	var eye: Vector3 = arts.camera.global_position
	var far: float = maxf((_target - eye).length(), 12.0)
	# De cerca se estrecha: que el mago lo vea, no que se lo trague.
	_radii = Vector2(
		minf(lerpf(FOOT.x, FOOT.y, grow), far * 0.13), minf(lerpf(TOP.x, TOP.y, grow), far * 0.62)
	)
	_foot = _target + _normal * _radii.x * 0.5
	_foot.y = Valley.ground_height(_foot.x, _foot.z) - 1.0
	_height = clampf(far * HEIGHT_BY_FAR, HEIGHT.x, HEIGHT.y)
	phase = Phase.STORM
	_age = 0.0
	spun = 0.0
	_signed = 0.0
	_heading = Vector2.ZERO
	_last = Vector2.ZERO
	_rate = 0.0
	_laps = 0
	_way = 1.0
	_perfect = 0.0
	_bite = 0.0
	_bites = 0
	_strength = 0.0
	_cursor = Vector2(0.5, 0.42)
	_count = mini(roundi(def.amount(level)), MAX_LANCES)
	_wait = 0.0
	_throw_age = -1.0
	_wear(null)
	_spread = 1.0
	_arm_lances()
	for mi: MeshInstance3D in _funnels + _winds:
		mi.visible = true
	_dust.global_position = _foot + Vector3.UP * 3.0
	HdFx.set_smoke_size(_dust, clampf(_radii.x * 1.3, 4.0, 15.0))
	(_dust.process_material as ParticleProcessMaterial).emission_sphere_radius = _radii.x * 1.6
	_dust.emitting = true
	arts.stage.enter(self, ArtStage.Backdrop.CYCLONE, _foot + Vector3.UP * _height * 0.9, 0.65)
	_loop.volume_db = -14.0
	_loop.play()
	if arts.circles():
		arts.circles().stamp(
			_foot + Vector3.UP * 1.6, Vector3.UP, _radii.x * 3.4, tone(), tone_hot(), 2.2, 5.0
		)
	if arts.hands:
		arts.hands.play_cast(0)
		arts.hands.play_cast(1)
	arts.shake(0.4)
	set_process(true)
	return true


## Los trozos que arrancará, ya repartidos por el embudo.
func _arm_lances() -> void:
	var shards := get_tree().get_first_node_in_group(&"shard_pool") as ShardPool
	var crystal: MotherCrystal = arts.crystal()
	for i: int in MAX_LANCES:
		var l: Lance = _lances[i]
		l.mesh.visible = false
		l.spear.visible = false
		l.trail.visible = false
		l.landed = true
		l.order = -1
		if i >= _count or shards == null or crystal == null:
			continue
		l.mesh.mesh = shards.debris_mesh(i)
		l.mesh.material_override = shards.debris_material(crystal.hit_layer())
		l.high = lerpf(0.08, 0.55, fmod(float(i) * 0.618, 1.0))
		l.angle = randf() * TAU
		l.speed = randf_range(0.8, 1.25)
		l.size = randf_range(0.75, 1.3) * lerpf(1.3, 2.3, float(level) / 15.0)
		l.spin = Vector3(randf(), randf(), randf()).normalized()
		l.at = _target


func input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		var move: Vector2 = (event as InputEventMouseMotion).relative
		_slide_cursor(move)
		swirl(move)
		return true
	for side: int in 2:
		if event.is_action(&"cast_left" if side == 0 else &"cast_right"):
			if event.is_pressed() and not event.is_echo():
				feed(side)
			return true
	return false


func tone() -> Color:
	return _look("color", def.color)


func tone_hot() -> Color:
	return _look("hot", def.hot)


func _look(key: String, wind: Color) -> Color:
	if _charm == null:
		return wind
	var look: Dictionary = StormLooks.ALL[_charm.id]
	return look.get(key, wind)


func guide() -> String:
	return def.how if _charm or _laps < 1 else CHARM_HOW


# --- El hechizo que la transforma ----------------------------------------------------------------


## La mano `side` le lanza su hechizo.
func feed(side: int) -> void:
	if phase != Phase.STORM or _wait > 0.0:
		return
	charm(arts.caster.element_of(side), arts.caster.palm_point(side))
	if arts.hands:
		arts.hands.play_cast(side)


## Un hechizo de `el` sale de `from`, da la vuelta al embudo y lo toma. Con uno en vuelo, espera.
func charm(el: ElementDef, from: Vector3) -> void:
	if _throw_age >= 0.0:
		return
	_wait = CHARM_FLY + CHARM_WAIT
	_thrown = el
	_throw_age = 0.0
	_throw_from = from
	_throw_path.clear()
	var look: Dictionary = StormLooks.ALL.get(el.id, {})
	var c: Color = look.get("color", def.color)
	var h: Color = look.get("hot", def.hot)
	SpellArt.mat(_orb).set_shader_parameter(&"color", c)
	SpellArt.mat(_orb_trail).set_shader_parameter(&"color", c)
	SpellArt.mat(_orb_trail).set_shader_parameter(&"hot", h)
	if not el.cast_sfx.is_empty():
		var take: AudioStream = el.cast_sfx.pick_random()
		AudioDirector.play_sfx(take, -3.0, el.cast_pitch * 0.9)


## El hechizo, por el aire: recto al principio y luego enroscándose en el embudo.
func _fly_orb(delta: float) -> void:
	_wait = maxf(_wait - delta, 0.0)
	if _throw_age < 0.0:
		_orb.visible = false
		_orb_trail.visible = false
		return
	_throw_age += delta
	var k: float = clampf(_throw_age / CHARM_FLY, 0.0, 1.0)
	var eye: Vector3 = arts.camera.global_position
	var away: Vector3 = eye - _foot
	var a: float = atan2(away.z, away.x) + _way * k * 2.4
	var wall: Vector3 = _on_funnel(lerpf(0.04, 0.16, k), a, 1.2)
	var at: Vector3 = _throw_from.lerp(wall, 1.0 - pow(1.0 - k, 2.0))
	_throw_path.append(at)
	if _throw_path.size() > 10:
		_throw_path.remove_at(0)
	var far: float = eye.distance_to(at)
	_orb.visible = true
	_orb.global_position = at
	_orb.scale = Vector3.ONE * (0.25 + far * 0.055)
	_orb_trail.visible = _throw_path.size() > 1
	SpellArt.draw_ribbon(_orb_trail, _throw_path, 0.04 + far * 0.012, eye)
	SpellArt.mat(_orb_trail).set_shader_parameter(&"clock", _clock)
	SpellArt.mat(_orb_trail).set_shader_parameter(&"fade", 1.0)
	SpellArt.mat(_orb_trail).set_shader_parameter(&"energy", 1.5)
	if k >= 1.0:
		_throw_age = -1.0
		_catch(at)


## El embudo lo traga: la tormenta pasa a ser de su elemento, desde el suelo hacia arriba.
func _catch(at: Vector3) -> void:
	_wear(_thrown)
	_spread = 0.0
	ScreenDistortion.shock(at, _radii.x * 6.0, 0.7, 0.7)
	arts.shake(0.55)
	if not _thrown.impact_sfx.is_empty():
		var take: AudioStream = _thrown.impact_sfx.pick_random()
		AudioDirector.play_sfx(take, 0.0, 0.75, AudioDirector.VALLEY_BUS)
	AudioDirector.play_sfx(BOOM_SFX, -9.0, 1.35, AudioDirector.VALLEY_BUS)
	if arts.circles():
		arts.circles().stamp(
			_foot + Vector3.UP * 1.6, Vector3.UP, _radii.x * 4.5, tone(), tone_hot(), 1.6, 5.0
		)
	WorldReactions.gust(_foot, 160.0, 1.0)
	if _charm:
		var title: String = StormLooks.NAMES[_style() - 1]
		Events.hint.emit(tr(title), tone())


## Se viste del elemento (`null` o viento: el de siempre).
func _wear(el: ElementDef) -> void:
	for mi: MeshInstance3D in _funnels:
		var m: ShaderMaterial = SpellArt.mat(mi)
		m.set_shader_parameter(&"was_style", _style())
		m.set_shader_parameter(&"was_color", tone())
		m.set_shader_parameter(&"was_hot", tone_hot())
		m.set_shader_parameter(&"was_shade", _look("shade", StormLooks.WIND_SHADE))
	_was_color = _look("sky", tone())
	_was_tint = float(_charm != null)
	_charm = el if el and StormLooks.ALL.has(el.id) else null
	for mi: MeshInstance3D in _funnels:
		var m: ShaderMaterial = SpellArt.mat(mi)
		m.set_shader_parameter(&"style", _style())
		m.set_shader_parameter(&"color", tone())
		m.set_shader_parameter(&"hot", tone_hot())
		m.set_shader_parameter(&"shade", _look("shade", StormLooks.WIND_SHADE))
	for mi: MeshInstance3D in _winds + _arcs:
		SpellArt.mat(mi).set_shader_parameter(&"color", tone())
		SpellArt.mat(mi).set_shader_parameter(&"hot", tone_hot())
	SpellArt.mat(_pillar).set_shader_parameter(&"color", tone())
	SpellArt.mat(_pillar).set_shader_parameter(&"color_hot", tone_hot())
	var rock: int = StormLooks.ALL[_charm.id]["rock"] if _charm else 0
	var ramp: GradientTexture1D = HdFx.smooth_ramp(_tier().trail_ramp)
	for l: Lance in _lances:
		l.spear.visible = false
		l.spear = l.rock if rock > 0 else l.ice
		SpellArt.mat(l.ice).set_shader_parameter(&"ramp", ramp)
		SpellArt.mat(l.rock).set_shader_parameter(&"burn", 1.0 if rock == 2 else 0.0)
		SpellArt.mat(l.rock).set_shader_parameter(&"heat", 1.0 if rock == 2 else 0.35)
		SpellArt.mat(l.rock).set_shader_parameter(
			&"rock_light", Color(0.75, 0.2, 0.05) if rock == 2 else Color(0.74, 0.59, 0.42)
		)
		SpellArt.mat(l.trail).set_shader_parameter(&"color", tone())
		SpellArt.mat(l.trail).set_shader_parameter(&"hot", tone_hot())
	var pm: ParticleProcessMaterial = _motes.process_material
	pm.color_ramp = HdFx.color_ramp(
		PackedColorArray([tone_hot() * 1.6, tone() * 1.3, tone() * 0.5])
	)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_height = _height * 0.25
	pm.emission_ring_radius = _radii.x * 3.0
	pm.emission_ring_inner_radius = _radii.x * 1.2
	pm.direction = Vector3.UP
	pm.spread = 35.0
	pm.gravity = Vector3(0.0, _height * 0.06, 0.0)
	pm.initial_velocity_min = _height * 0.05
	pm.initial_velocity_max = _height * 0.2
	pm.scale_min = _radii.x * 0.06
	pm.scale_max = _radii.x * 0.2
	(_dust.process_material as ParticleProcessMaterial).color = (
		tone().lerp(Color.WHITE, 0.25) if _charm else Color.WHITE
	)
	_motes.global_position = _foot + Vector3.UP * _height * 0.12
	_motes.emitting = _charm != null
	if _charm:
		_voice.stream = StormLooks.ALL[_charm.id]["loop"]
		_voice.play()
	else:
		_voice.stop()


func _style() -> int:
	return StormLooks.ALL[_charm.id]["style"] if _charm else 0


## El `SpellTier` del Arte con los colores del elemento: el golpe es el mismo, pintado de otro.
func _tier() -> SpellTier:
	if _charm == null:
		return def.recipe.tier
	if not _tiers.has(_charm.id):
		_tiers[_charm.id] = StormLooks.tier(def.recipe.tier, _charm)
	return _tiers[_charm.id]


## Relámpagos del embudo al cristal (rayo), quebrados y nuevos varias veces por segundo.
func _show_arcs(delta: float) -> void:
	var on: bool = _charm and _charm.id == &"bolt" and phase == Phase.STORM and _spread > 0.3
	_arc_next -= delta
	var fresh: bool = on and _arc_next <= 0.0
	if fresh:
		_arc_next = 0.08
	var eye: Vector3 = arts.camera.global_position
	for i: int in _arcs.size():
		var arc: MeshInstance3D = _arcs[i]
		if not on:
			arc.visible = false
			continue
		SpellArt.mat(arc).set_shader_parameter(&"clock", _clock)
		if not fresh:
			continue
		arc.visible = randf() < 0.6
		var h: float = randf_range(0.15, 0.6)
		var a: float = randf() * TAU
		var from: Vector3 = _on_funnel(h, a, 1.0)
		var to: Vector3 = (
			_on_funnel(h * randf_range(0.1, 0.7), a + randf_range(-1.6, 1.6), 1.9)
			if i % 2 == 0
			else _target + Vector3(randf_range(-1, 1), randf_range(0, 1), 0.0) * _radii.x * 2.5
		)
		SpellArt.draw_ribbon(arc, StormLooks.bolt(from, to), _radii.x * 0.12, eye)
		SpellArt.mat(arc).set_shader_parameter(&"energy", 2.2)
		SpellArt.mat(arc).set_shader_parameter(&"fade", 1.0)


# --- Las vueltas ---------------------------------------------------------------------------------


## El ratón se ha movido `move` píxeles: cuenta lo que ha girado su rumbo desde la última vez.
func swirl(move: Vector2) -> void:
	_heading += move
	if _heading.length() < MOVE_MIN * 4.0:
		return
	var now: Vector2 = _heading.normalized()
	_heading = Vector2.ZERO
	if _last != Vector2.ZERO:
		var a: float = _last.angle_to(now)
		# Un giro casi en redondo es ir y venir, no dar vueltas.
		if absf(a) < 2.2:
			_signed += a
			_rate += absf(a)
	_last = now
	if absf(_signed) > spun:
		spun = absf(_signed)
		_way = signf(_signed)


func channel(dt: float) -> bool:
	# Lo que gira de verdad se nota al momento; parado, afloja sin caerse.
	var fast: float = clampf(_rate / maxf(dt, 0.001) / (TAU * 1.6), 0.0, 1.0)
	_rate = 0.0
	_strength = lerpf(_strength, maxf(power() * 0.75, fast), 1.0 - exp(-dt * 3.0))
	var laps: int = mini(floori(spun / TAU + 0.001), LAPS)
	if laps > _laps:
		_laps = laps
		var k: float = float(laps) / float(LAPS)
		AudioDirector.play_sfx(LAP_SFX, lerpf(-9.0, -3.0, k), lerpf(0.85, 1.25, k))
		ScreenDistortion.shock(_target, _radii.x * lerpf(2.0, 5.0, k), 0.35, 0.5)
		arts.shake(0.12 + 0.2 * k)
	if power() >= 1.0:
		_perfect += dt
	return _perfect < ADMIRE_SEC


func release() -> void:
	phase = Phase.CALM
	_age = 0.0
	_dust.emitting = false
	_motes.emitting = false
	_throw_age = -1.0
	AudioDirector.play_sfx(CALM_SFX, -1.0)
	AudioDirector.hush_before(CALM_SEC, 1.0)
	_set_halo()


func cancel() -> void:
	arts.stage.leave(self)
	_stop()


func _stop() -> void:
	phase = Phase.NONE
	for mi: MeshInstance3D in _funnels + _winds:
		mi.visible = false
	for l: Lance in _lances:
		l.mesh.visible = false
		l.spear.visible = false
		l.trail.visible = false
	for mi: MeshInstance3D in _arcs + [_orb, _orb_trail]:
		mi.visible = false
	_pillar.visible = false
	_dust.emitting = false
	_motes.emitting = false
	_loop.stop()
	_voice.stop()
	set_process(false)


func _process(delta: float) -> void:
	_clock += delta
	_age += delta
	match phase:
		Phase.STORM:
			_turn += delta * _way * lerpf(2.5, 15.0, _strength)
			_storm(delta)
		Phase.CALM:
			# El viento se frena en seco.
			_turn += delta * _way * 15.0 * pow(1.0 - clampf(_age / (CALM_SEC * 0.6), 0.0, 1.0), 3.0)
			_calm(delta)
		Phase.VOLLEY:
			_volley()
		Phase.SLAM:
			_turn += delta * _way * 30.0
			if _age >= SLAM_AT:
				_slam()
		Phase.FADE:
			_turn += delta * _way * 12.0 * (1.0 - clampf(_age / FADE_SEC, 0.0, 1.0))
			if _age >= FADE_SEC:
				_stop()
				return
	arts.stage.turn_sky(_turn * 0.35)
	_fly_orb(delta)
	_show_arcs(delta)
	if _spread < 1.0:
		_spread = minf(_spread + delta / CHARM_SEC, 1.0)
		arts.stage.tint(
			self,
			_was_color.lerp(_look("sky", tone()), _spread),
			tone_hot(),
			lerpf(_was_tint, float(_charm != null), _spread)
		)
	_show_funnel()
	_show_winds()


func _storm(delta: float) -> void:
	_loop.pitch_scale = lerpf(0.75, 1.25, _strength)
	_loop.volume_db = lerpf(-12.0, -2.0, _strength)
	_voice.pitch_scale = _loop.pitch_scale
	_voice.volume_db = lerpf(-14.0, -2.0, _strength)
	arts.shake(delta * (0.3 + 1.0 * _strength))
	_gust -= delta
	if _gust <= 0.0:
		_gust = 0.5
		WorldReactions.gust(_foot, 60.0 + 90.0 * _strength, 0.4 + 0.6 * _strength)
	if _age > DROP_SEC:
		_bite -= delta * lerpf(0.35, 1.0, _strength)
		if _bite <= 0.0 and _bites < BITES:
			_bite += BITE_SEC
			_bites += 1
			_do_bite()
	for i: int in _count:
		var l: Lance = _lances[i]
		# Se van soltando del cristal con las vueltas; las primeras, solas.
		var born: bool = float(i) < 3.0 + power() * float(_count)
		if not born or _age < DROP_SEC:
			continue
		if not l.mesh.visible:
			l.mesh.visible = true
			l.at = _target + _normal * 2.0
		l.angle += delta * _way * l.speed * lerpf(1.6, 5.5, _strength)
		var want: Vector3 = _on_funnel(l.high, l.angle, 1.35)
		l.at = l.at.lerp(want, 1.0 - exp(-delta * 5.0))
		l.mesh.global_transform = Transform3D(
			Basis(l.spin, _clock * 4.0 * l.speed).scaled(Vector3.ONE * l.size), l.at
		)
		# Por donde ya ha subido el elemento, los trozos se vuelven suyos.
		l.spear.visible = _charm != null and _spread > l.high
		if l.spear.visible:
			l.spear.global_transform = Transform3D(
				Basis(l.spin, _clock * 4.0 * l.speed).scaled(Vector3.ONE * l.size * 1.5), l.at
			)


## Punto de la pared del embudo a la altura `h` (0..1), `wide` veces su radio (como el shader).
func _on_funnel(h: float, angle: float, wide: float) -> Vector3:
	var r: float = lerpf(_radii.x, _radii.y, pow(h, 1.7)) * wide
	var bend: float = sin(h * PI) * _radii.y * 0.13
	return (
		_foot
		+ Vector3(cos(angle) * r, h * _height, sin(angle) * r)
		+ Vector3(sin(_clock * 0.9 + h * 4.6), 0.0, cos(_clock * 0.75 + h * 3.9)) * bend
	)


## Un punto del cristal cerca de donde se llamó, a `wide` m como mucho, visto desde el ojo.
func _spot(wide: float) -> Dictionary:
	var eye: Vector3 = arts.camera.global_position
	var see: Basis = Basis.looking_at(_target - eye)
	var off: Vector2 = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * wide
	for k: float in [1.0, 0.5, 0.2]:
		var over: Vector3 = _target + (see.x * off.x + see.y * absf(off.y)) * k
		var ray: Dictionary = arts.cast_ray(eye, eye + (over - eye).normalized() * 400.0)
		if SpellArts.on_crystal(ray):
			return ray
	return {"position": _target, "normal": _normal, "collider": _collider}


func _hit_at(spot: Dictionary, share: float) -> void:
	var at: Vector3 = spot["position"]
	var normal: Vector3 = spot["normal"]
	var collider: Object = spot["collider"]
	var hit: SpellHit = arts.make_hit(self, at, normal, share, true)
	hit.tier = _tier()
	# Muchos golpes seguidos: con el destello entero taparían el embudo.
	hit.fx_scale *= 0.5
	arts.strike(hit, collider if is_instance_valid(collider) else arts.crystal())


func _do_bite() -> void:
	_hit_at(_spot(_radii.x * 1.8), STORM_SHARE / float(BITES))
	arts.shake(0.12)


# --- La calma y las lanzas -----------------------------------------------------------------------


## Decide la corona: cada lanza, su sitio alrededor del blanco y dónde se clavará.
func _set_halo() -> void:
	var eye: Vector3 = arts.camera.global_position
	var away: float = eye.distance_to(_target)
	var see: Basis = Basis.looking_at(_target - eye)
	_spear = clampf(away * 0.06, 2.0, 8.0)
	_salvo = _flying()
	var ring: float = clampf(away * 0.36, 7.0, 42.0)
	var k: int = 0
	for i: int in _count:
		var l: Lance = _lances[i]
		if not l.mesh.visible:
			continue
		var a: float = TAU * float(k) / float(maxi(_salvo, 1)) + PI * 0.5
		var out: float = ring * (1.0 if k % 2 == 0 else 0.78)
		# Nunca bajo el suelo: la corona se tumba hacia el mago por abajo.
		l.from = (
			_target
			+ (see.x * cos(a) + see.y * sin(a)) * out
			- (_target - eye).normalized() * away * 0.3
		)
		l.from.y = maxf(l.from.y, Valley.ground_height(l.from.x, l.from.z) + 2.5)
		var spot: Dictionary = _spot(_radii.x * 1.7)
		l.to = spot["position"]
		l.normal = spot["normal"]
		l.collider = spot["collider"]
		l.landed = false
		l.order = k
		k += 1


func _flying() -> int:
	var n: int = 0
	for l: Lance in _lances:
		n += int(l.mesh.visible)
	return n


func _calm(delta: float) -> void:
	_loop.volume_db = lerpf(_loop.volume_db, -50.0, 1.0 - exp(-delta * 5.0))
	_voice.volume_db = _loop.volume_db
	var k: float = smoothstep(0.1, 0.8, _age / CALM_SEC)
	for l: Lance in _lances:
		if l.mesh.visible:
			l.at = l.at.lerp(l.from, 1.0 - exp(-delta * lerpf(2.0, 14.0, k)))
			_aim_lance(l, k)
	if _age >= CALM_SEC:
		phase = Phase.VOLLEY
		_age = 0.0


## Se afila y apunta (`k` 0..1) hacia donde va a clavarse.
func _aim_lance(l: Lance, k: float) -> void:
	var spin := Basis(l.spin, _clock * 4.0 * l.speed)
	var dir: Vector3 = l.to - l.at
	if dir.length_squared() < 0.01:
		dir = -l.normal
	var turned: Basis = Basis(Quaternion(spin).slerp(Quaternion(SpellModel.aim(dir)), k))
	# El trozo mengua dentro de la lanza que crece a su alrededor.
	l.mesh.global_transform = Transform3D(
		turned * Basis.from_scale(Vector3.ONE * l.size * (1.0 - 0.7 * k)), l.at
	)
	l.spear.visible = k > 0.01
	# La peña es maciza: más corta que la lanza.
	var shape: Vector3 = Vector3.ONE * 0.8 if l.spear == l.rock else Vector3(1.0, 1.0, 1.35)
	l.spear.global_transform = Transform3D(
		turned * Basis.from_scale(shape * _spear * maxf(k, 0.01)), l.at
	)
	if l.spear == l.rock:
		SpellArt.mat(l.rock).set_shader_parameter(&"travel_dir", dir)


func _volley() -> void:
	var eye: Vector3 = arts.camera.global_position
	for l: Lance in _lances:
		if l.order < 0:
			continue
		var t: float = (_age - LANCE_EVERY * float(l.order)) / LANCE_FLY
		if not l.landed:
			l.at = l.from.lerp(l.to, clampf(t, 0.0, 1.0) ** 2.0)
			_aim_lance(l, 1.0)
			if t >= 1.0:
				_stab(l)
		_draw_trail(l, eye, t)
	if _age >= LANCE_EVERY * float(_salvo) + LANCE_FLY * 1.5:
		phase = Phase.SLAM
		_age = 0.0
		arts.shake(0.4)


## La estela de la lanza: una raya de aire que se deshace cuando ya se ha clavado.
func _draw_trail(l: Lance, eye: Vector3, t: float) -> void:
	var fade: float = 1.0 - clampf((t - 1.0) / 1.6, 0.0, 1.0)
	l.trail.visible = t > 0.05 and fade > 0.0
	if not l.trail.visible:
		return
	var tail: Vector3 = l.from.lerp(l.to, clampf(t - 1.0, 0.0, 1.0) * 0.6)
	SpellArt.draw_ribbon(
		l.trail,
		PackedVector3Array([tail, tail.lerp(l.at, 0.5), tail.lerp(l.at, 0.85), l.at]),
		_spear * 0.22,
		eye
	)
	SpellArt.mat(l.trail).set_shader_parameter(&"clock", _clock)
	SpellArt.mat(l.trail).set_shader_parameter(&"fade", fade)
	SpellArt.mat(l.trail).set_shader_parameter(&"energy", 1.3)


## Se clava. El daño se junta en unos pocos golpes: excavar uno por lanza daría tirones.
func _stab(l: Lance) -> void:
	l.landed = true
	l.mesh.visible = false
	l.spear.visible = false
	var each: int = ceili(float(_salvo) / float(LANCE_HITS))
	var groups: int = ceili(float(_salvo) / float(each))
	if l.order % each == 0:
		_hit_at(
			{"position": l.to, "normal": l.normal, "collider": l.collider},
			quality() * LANCE_SHARE / float(groups)
		)
	else:
		arts.crystal().add_crack(l.to, 1.5 + _spear)
	arts.shake(0.1)
	AudioDirector.play_sfx(
		LANCE_SFX,
		-7.0,
		0.85 + 0.4 * float(l.order) / float(maxi(_salvo, 1)),
		AudioDirector.VALLEY_BUS
	)


## El ojo entero cae detrás de las lanzas.
func _slam() -> void:
	phase = Phase.FADE
	_age = 0.0
	var hit: SpellHit = arts.make_hit(self, _target, _normal, quality() * SLAM_SHARE, false)
	hit.tier = _tier()
	hit.size = lerpf(1.0, 1.6, power())
	hit.fx_scale *= lerpf(0.7, 1.1, power())
	arts.strike(hit, _collider if is_instance_valid(_collider) else arts.crystal())
	AudioDirector.play_sfx(BOOM_SFX, 1.0, lerpf(1.15, 0.95, power()), AudioDirector.VALLEY_BUS)
	arts.stage.finale(self, _target, _normal, quality())
	arts.stage.leave(self, 2.2)
	if _charm:
		# Lo que llevaba dentro cae sobre el cristal.
		arts.stage.rain(self, _target, _radii.x * 5.0, 1.8)
	WorldReactions.gust(_foot, 220.0, 1.0)


# --- Cómo se ve ----------------------------------------------------------------------------------


## Lo abierto que está el embudo y lo que se ve: baja del cielo, se deshace en la calma y vuelve,
## prieto y en picado, para el desplome.
func _show_funnel() -> void:
	var drawn: float = 1.0
	var fade: float = 1.0
	var tight: float = lerpf(1.0, 0.85, _strength)
	match phase:
		Phase.STORM:
			drawn = smoothstep(0.0, DROP_SEC, _age)
		Phase.CALM:
			var k: float = clampf(_age / (CALM_SEC * 0.6), 0.0, 1.0)
			fade = 1.0 - k
			tight = lerpf(0.85, 2.6, k * k)
		Phase.VOLLEY:
			fade = 0.0
		Phase.SLAM:
			drawn = pow(clampf(_age / SLAM_AT, 0.0, 1.0), 2.0)
			tight = 0.6
		Phase.FADE:
			var k: float = clampf(_age / FADE_SEC, 0.0, 1.0)
			fade = 1.0 - k
			tight = lerpf(0.6, 3.2, 1.0 - pow(1.0 - k, 3.0))
	for i: int in LAYERS:
		var mi: MeshInstance3D = _funnels[i]
		mi.visible = fade > 0.0
		mi.global_position = _foot
		var m: ShaderMaterial = SpellArt.mat(mi)
		m.set_shader_parameter(&"spread", _spread if _spread < 1.0 else 2.0)
		var wide: float = tight * (1.0 + 0.32 * float(i))
		m.set_shader_parameter(&"radii", _radii * wide)
		m.set_shader_parameter(&"height", _height)
		m.set_shader_parameter(&"drawn", drawn)
		m.set_shader_parameter(&"fade", fade * (0.95 if i == 0 else 0.5))
		m.set_shader_parameter(&"turn", _turn * (1.0 if i == 0 else 0.7))
		m.set_shader_parameter(&"clock", _clock)
		m.set_shader_parameter(&"power", _strength)
	var falling: bool = phase == Phase.SLAM or phase == Phase.FADE
	_pillar.visible = falling
	if falling:
		var k: float = _age / SLAM_AT if phase == Phase.SLAM else 1.0 - clampf(_age / 0.6, 0.0, 1.0)
		_pillar.global_position = _target + Vector3.UP * PILLAR * 0.48
		_pillar.scale = Vector3(maxf(_radii.x * 5.0 * k, 0.01), PILLAR, 1.0)
		SpellArt.mat(_pillar).set_shader_parameter(&"intensity", 1.5 * k * HdFx.flash_scale)
		SpellArt.mat(_pillar).set_shader_parameter(&"flash", 0.4)


## Rachas que dan la vuelta al embudo a distintas alturas.
func _show_winds() -> void:
	var eye: Vector3 = arts.camera.global_position
	var on: bool = phase == Phase.STORM and _age > DROP_SEC * 0.6
	for i: int in WINDS:
		var band: MeshInstance3D = _winds[i]
		band.visible = on
		if not on:
			continue
		var life: float = fposmod(_clock * (0.35 + 0.05 * float(i % 4)) + float(i) * 0.29, 1.0)
		var base: float = 0.02 + 0.6 * fposmod(float(i) * 0.618, 1.0)
		var pts := PackedVector3Array()
		for k: int in WIND_POINTS:
			var u: float = float(k) / float(WIND_POINTS - 1)
			var a: float = _turn * 0.8 + float(i) * 2.1 + _way * u * 2.6
			pts.append(_on_funnel(base + 0.12 * life + 0.035 * u, a, 1.5 + 0.25 * float(i % 3)))
		SpellArt.draw_ribbon(band, pts, _radii.x * 0.17, eye)
		var m: ShaderMaterial = SpellArt.mat(band)
		m.set_shader_parameter(&"clock", _clock)
		m.set_shader_parameter(&"fade", sin(life * PI) * lerpf(0.35, 1.0, _strength))
		m.set_shader_parameter(&"energy", 1.0)


func warm_up(at: Vector3) -> void:
	_foot = at
	_radii = Vector2(1.0, 1.0)
	_show_funnel()
	for mi: MeshInstance3D in _funnels:
		mi.visible = true
	_dust.global_position = at
	_dust.emitting = true
	get_tree().create_timer(0.4).timeout.connect(
		func() -> void:
			if phase == Phase.NONE:
				_stop()
	)
