class_name WizardHands
extends CanvasLayer
## Manos del mago en primera persona. Cada mano lleva su elemento (GDD 5.2): una llamita flota
## sobre cada palma. Al pulsar las dos a la vez, las manos se juntan, las dos llamas viajan al
## centro y se funden en el hechizo combinado (la Bola de Fuego), que crece mientras se mantiene.
## Sprites pixel art 2D de Sprite AI (ver docs/sprite_ai.md): una tira de 4 poses de la mano
## IZQUIERDA (`Pose`); la derecha es su reflejo. Los hechizos son `SpellOrb` 3D anclados a la
## cámara.
##
## Todo lo gobiernan las cargas, siempre a píxel entero (sin rotar ni escalar los sprites):
##   recién lanzada -> la mano baja, relajada (REST), sin llama
##   recargando     -> sube a su lado, se gira con la palma arriba (HOLD) y la llama se enciende
##   combinando     -> las manos se juntan y acunan el hechizo (CRADLE); las llamas se funden
##   lanzar         -> la mano empuja con los dedos abiertos (CAST), los relaja (CAST_FOLLOW) y la
##                     llama (u orbe) estalla
##   cambiar/subir  -> los dedos se juntan en punta reuniendo poder (CAST_WIND)
##   recoger        -> una mano se cierra en puño atrapando el fragmento (GRAB)
## Con `Settings.HANDS_BLENDER` no son sprites sino un modelo 3D hecho en Blender (`HandsView3D`),
## con los mismos estados y gestos y una animación para cada uno (`HandAnimator`).
## Cada pose tiene su normal map (`STRIP_NORMAL`): las llamas y el orbe iluminan las manos desde
## donde están (`_update_lights`, la luz la calcula `hand_rank.gdshader`).

## Poses de la tira, en orden: relajada, palma vuelta hacia la llama, dedos en C rodeando el
## hechizo combinado (las palmas se miran), empujando al lanzar, dedos en punta antes de soltar,
## dedos relajándose tras el empujón y puño al recoger.
enum Pose { REST, HOLD, CRADLE, CAST, CAST_WIND, CAST_FOLLOW, GRAB }
## Gestos breves que se superponen a la pose de estado (ver `_act`).
enum Act { NONE, CAST, WIND, GRAB }

## Destello del orbe entre las manos al soltar un combinado. Pegado a la cámara, entero, lavaba
## toda la pantalla a blanco y no se veía salir el hechizo (el golpe de poder lo pone `CastBurst`).
const COMBO_RELEASE_FLASH: float = 0.3
const STRIP: Texture2D = preload("res://player/hands/hand_l_poses.png")
## Normal maps de Sprite AI (OpenGL, +Y arriba), mismo orden que `STRIP`.
const STRIP_NORMAL: Texture2D = preload("res://player/hands/hand_l_poses_n.png")
const FRAMES: int = 7
## Carga a partir de la cual la mano se gira para sujetar la llama (cuando la llama reaparece).
const HOLD_AT: float = 0.2
## A partir de esta mezcla de juntar las manos, éstas acunan el hechizo.
const CRADLE_AT: float = 0.35
## Segundos que dura el gesto de lanzar (empuja y luego relaja los dedos) y parte que empuja.
const CAST_POSE_TIME: float = 0.24
const CAST_PUSH_PART: float = 0.5
## Segundos de los dedos en punta (cambiar de elemento, subir de nivel) y del puño al recoger.
const WIND_POSE_TIME: float = 0.16
const GRAB_POSE_TIME: float = 0.28
## Luz de las llamas sobre las manos (energía con la carga completa) y la del orbe combinado.
const FLAME_LIGHT_ENERGY: float = 1.3
const COMBO_LIGHT_ENERGY: float = 1.0
## Alcance de esas luces en píxeles de 640x360.
const FLAME_LIGHT_RANGE: float = 130.0
const COMBO_LIGHT_RANGE: float = 190.0
## Animación de cada `Act` en las manos 3D.
const ACT_CLIPS: Dictionary[int, StringName] = {
	Act.CAST: &"cast", Act.WIND: &"snap", Act.GRAB: &"grab"
}
## Muñeca de las manos 3D dentro del cuadro de los sprites, separadas y al juntarse.
const WRIST_3D := Vector2(36, 104)
const WRIST_3D_JOINED := Vector2(56, 116)
## Hasta dónde llegan los efectos de carga (0..1) en una mano que recarga su hechizo suelto.
const RECHARGE_FX: float = 0.11
## Energía y alcance (m) de la luz de las llamas y del combinado sobre las manos 3D.
const LAMP_FLAME := Vector2(0.13, 0.3)
const LAMP_COMBO := Vector2(0.19, 0.42)
const FRAME_SIZE := Vector2(192, 192)
## Esquina superior izquierda de la mano izquierda (pantalla de 640x360): abajo tras lanzar,
## en alto con la llama lista y juntas sosteniendo el hechizo combinado.
const REST_POS := Vector2(70, 228)
const READY_POS := Vector2(84, 194)
const JOINED_POS := Vector2(160, 186)
## La llama flota sobre la palma (las manos 2D tapan el 3D que quede detrás): posición dentro del
## sprite de la mano izquierda para cada `Pose`.
const FLAME_IN_POSE: Array[Vector2] = [
	Vector2(110, 40),
	Vector2(126, 66),
	Vector2(122, 70),
	Vector2(94, 64),
	Vector2(100, 44),
	Vector2(96, 66),
	Vector2(112, 52),
]
## Cuánto más grande es la llama al nivel máximo (además de lo que crece su aspecto).
const FLAME_GROWTH: float = 1.25
## Rapidez con la que la llama sigue a la palma al cambiar de pose (1/s).
const FLAME_FOLLOW: float = 18.0
## El hechizo combinado flota entre las manos, que lo rodean de lado: altura respecto al borde
## superior del sprite.
const ORB_ABOVE_SPRITE_TOP: float = 62.0
## Distancia a la cámara de las llamas con el FOV de serie (ver `orb_depth`).
const ORB_DEPTH: float = 0.85
const ORB_DEPTH_FOV: float = 70.0
## Entre las palmas, el fuego es una bola que gira con lenguas cortas: largas, subirían hasta
## la mira y taparían el blanco.
const COMBO_FLOW: float = 0.4
## Empujón al lanzar: las manos suben y se cierran hacia el centro.
const CAST_PUSH := Vector2(10, -22)
## Inercia al mirar: las manos se quedan atrás al girar la cámara y vuelven con un muelle
## (píxeles por radián/segundo de giro y tope en píxeles).
const SWAY_PER_RAD := Vector2(-7.0, 5.0)
const SWAY_MAX := Vector2(18.0, 12.0)
## En el aire las manos flotan un poco hacia arriba (píxeles).
const AIR_LIFT: float = -7.0
## Velocidad a la que las manos se juntan y se separan (1/s).
const JOIN_SPEED: float = 9.0
## A partir de esta mezcla las llamas ya se han fundido en el orbe central.
const MERGED_AT: float = 0.8
## Tinte de las manos cuando el hechizo las ilumina (HDR suave).
const HAND_GLOW := Color(1.35, 1.08, 0.82)
## Destello de las manos cuando encaja una etapa de la carga (y más fuerte con la última).
const STAGE_GLOW := Color(1.9, 1.55, 1.15)
const NIGHT_TINT := Color(0.5, 0.55, 0.85)
const LEVEL_UP_SFX: AudioStream = preload("res://audio/sfx/sfx_spell_combine_01.ogg")

## Carga de cada mano (0 = recién lanzada, 1 = lista). [izquierda, derecha]
var charges: PackedFloat32Array = PackedFloat32Array([1.0, 1.0])
## Carga del hechizo combinado mientras las manos están juntas (0..1).
var combine_charge: float = 0.0
## Lanzamiento continuo (AutoCast): 0..1 por mano mientras lanza en ráfaga; tiembla y crepita.
var tremble: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var move_speed: float = 0.0
## True mientras el mago está en el aire (saltando, cayendo o levitando).
var airborne: bool = false
## Si es false no se muestran los hechizos propios (la galería de VFX pone el suyo).
var orb_enabled: bool = true:
	set(value):
		orb_enabled = value
		_apply_orb_visibility()
## El báculo (aparece al comprarlo; ver WizardStaff), detrás de las manos.
var staff: WizardStaff

## 0..1: cuánto se apagan las llamas de las manos mientras manda un Arte (`ArtStage`).
var hush: float = 0.0
var _sprites: Array[Sprite2D] = []
var _mask: HandsMask
var _pending_flare: bool = false
var _flare_side: Array[bool] = [false, false]
var _night: float = 0.0
var _toss_side: int = 0
var _grimoire_open: bool = false
var _flames: Array[SpellOrb] = []
var _flame_spent: Array[bool] = [false, false]
var _combo_orb: SpellOrb
var _camera: Camera3D
var _combining: bool = false
var _join: float = 0.0
var _kick: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _kick_vel: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _grab: float = 0.0
var _grab_vel: float = 0.0
var _ready_pop: float = 0.0
## Destello de las manos al completar una etapa de la carga (decae).
var _stage_glow: float = 0.0
var _t: float = 0.0
var _walk_phase: float = 0.0
## Inercia al mirar (ver `SWAY_PER_RAD`): desplazamiento actual, su velocidad y la última
## orientación de la cámara.
var _sway := Vector2.ZERO
var _sway_vel := Vector2.ZERO
var _last_look := Vector2.INF
var _air: float = 0.0
## Gesto breve de cada mano (`Act`), lo que le queda y lo que dura.
var _act_kind: Array[int] = [Act.NONE, Act.NONE]
var _act_left: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _act_len: PackedFloat32Array = PackedFloat32Array([1.0, 1.0])
var _grab_side: int = 1
## Aspecto de rango de las manos; también lleva sus materiales, donde va la luz de los hechizos.
var _style: HandRankStyle
## Pose actual de cada mano y punto de su sprite donde flota la llama (sigue a la palma).
var _pose: Array[int] = [Pose.HOLD, Pose.HOLD]
## Las manos 3D; null con las clásicas.
var _view: HandsView3D
## Las mueve otro (ver `take_over`).
var _puppet: bool = false
var _flame_anchor: Array[Vector2] = [FLAME_IN_POSE[Pose.HOLD], FLAME_IN_POSE[Pose.HOLD]]


func _ready() -> void:
	add_to_group(&"night_listeners")
	add_to_group(&"wizard_hands")
	Events.grimoire_opened.connect(func() -> void: _grimoire_open = true)
	Events.grimoire_closed.connect(
		func() -> void:
			_grimoire_open = false
			_play_level_up()
	)
	# El FOV de Opciones cambia en pausa: las llamas se recolocan a su nueva distancia (diferido,
	# cuando la cámara ya tiene el FOV nuevo).
	Settings.changed.connect(
		func() -> void:
			if _camera:
				_place_orbs.call_deferred()
	)
	layer = 0
	for side: int in 2:
		var s := Sprite2D.new()
		s.name = "HandL" if side == 0 else "HandR"
		s.texture = STRIP
		s.hframes = FRAMES
		s.centered = false
		s.flip_h = side == 1
		add_child(s)
		_sprites.append(s)
	# Las manos cambian con el rango del mago (gema, ribete, runas, tela).
	var style := HandRankStyle.new()
	style.name = "RankStyle"
	add_child(style)
	style.bind(_sprites)
	style.set_param(&"normal_map", STRIP_NORMAL)
	_style = style
	# Silueta de las manos para que los círculos mágicos queden por detrás (ver HandsMask).
	_mask = HandsMask.new()
	_mask.name = "HandsMask"
	add_child(_mask)
	_mask.bind(_sprites, get_viewport())
	_apply_hand_style()
	Settings.changed.connect(_apply_hand_style)


## Pone las manos clásicas o las 3D, según Opciones.
func _apply_hand_style() -> void:
	var animated: bool = Settings.hand_style == Settings.HANDS_BLENDER
	if animated == (_view != null):
		return
	if animated:
		_view = HandsView3D.new()
		add_child(_view)
		_view.set_night(_night)
	else:
		_view.queue_free()
		_view = null
	for s: Sprite2D in _sprites:
		s.visible = not animated
	_style.view = _view
	_mask.set_source(_view.view_texture() if animated else null)


## Ancla los hechizos a la cámara: `hand_visual` es la llama de cada palma y `combo_visual`
## el orbe que se forma al juntar las manos (lo llama el jugador).
func attach_camera(
	camera: Camera3D, hand_visual: SpellVisualDef, combo_visual: SpellVisualDef
) -> void:
	_camera = camera
	for side: int in 2:
		var flame := SpellOrb.new()
		flame.name = "HandFlameL" if side == 0 else "HandFlameR"
		flame.def = hand_visual
		flame.charge = charges[side]
		camera.add_child(flame)
		_flames.append(flame)
	_combo_orb = SpellOrb.new()
	_combo_orb.name = "HandsComboOrb"
	_combo_orb.def = combo_visual
	_combo_orb.charge = 0.0
	_combo_orb.release_flash_mul = COMBO_RELEASE_FLASH
	camera.add_child(_combo_orb)
	_combo_orb.visible = false
	_apply_orb_visibility()
	_place_orbs()
	staff = WizardStaff.new()
	staff.name = "Staff"
	add_child(staff)
	move_child(staff, 0)
	staff.setup(self, camera)


## Lanzar con una mano (0 izquierda, 1 derecha): su llama estalla y la mano da un empujón.
func play_cast(side: int) -> void:
	_kick_vel[side] = 15.0
	_act(side, Act.CAST, CAST_POSE_TIME)
	if side < _flames.size() and not _flames[side].is_releasing():
		_flames[side].release()
		_flame_spent[side] = true


## Las manos empiezan a juntarse: el orbe central aparece pequeño entre ellas.
## Las manos se juntan; `visual` es el aspecto del hechizo combinado de esta pareja de elementos.
## `level`: su nivel (0 = sin el aura de los niveles).
func begin_combine(visual: SpellVisualDef = null, level: int = 0) -> void:
	if visual and _combo_orb and (_combo_orb.def != visual or _combo_orb.level != level):
		var old: SpellOrb = _combo_orb
		_combo_orb = SpellOrb.new()
		_combo_orb.name = "HandsComboOrb"
		_combo_orb.def = visual
		_combo_orb.level = level
		_combo_orb.release_flash_mul = COMBO_RELEASE_FLASH
		old.name = "OldComboOrb"
		old.queue_free()
		_camera.add_child(_combo_orb)
	_combining = true
	combine_charge = 0.0
	if _combo_orb:
		_combo_orb.appear()
		# Lenguas cortas (también en el Meteoro, cuyo fuego va centrado en la roca: más largas
		# llegaban a la mira con la carga completa).
		_combo_orb.set_flow(Vector2(0.0, -1.0), COMBO_FLOW)
		_combo_orb.charge = 0.0
		_combo_orb.visible = orb_enabled


## Se lanza el hechizo combinado: el orbe sale volando (lo sustituye el proyectil), las dos
## manos empujan y se separan. `strength` (0..2, ver `CastBurst`): cuanto más cargado, más
## fuerte el empujón y el fogonazo en las manos.
func release_combine(strength: float = 0.0) -> void:
	_combining = false
	_stage_glow = maxf(_stage_glow, clampf(0.4 + strength * 0.5, 0.0, 1.0))
	for side: int in 2:
		_kick_vel[side] = 18.0 + 16.0 * clampf(strength, 0.0, 2.0)
		_act(side, Act.CAST, CAST_POSE_TIME * 1.5)
		_flame_spent[side] = true
		if side < _flames.size():
			_flames[side].visible = false
	# El proyectil sale exactamente de donde estaba el orbe: éste se apaga sin estallar.
	if _combo_orb:
		_combo_orb.visible = false


## Se completa una etapa de la carga (`stage` de `total`): las manos dan un tirón hacia abajo
## (el círculo empuja), se iluminan y el orbe destella. La última, más fuerte.
func play_charge_stage(stage: int, total: int) -> void:
	var full: bool = stage >= total
	var f: float = float(stage) / float(maxi(total, 1))
	for side: int in 2:
		_kick_vel[side] = -(6.0 + 6.0 * f) * (1.6 if full else 1.0)
	_stage_glow = 1.0 if full else 0.55 + 0.3 * f
	if full:
		_ready_pop = 1.0
	if _view:
		_view.burst(1.0 if full else f * 0.6)
	if _combo_orb and _combining:
		_combo_orb.flare(0.55 if full else 0.2 + 0.15 * f)


## Se deshace la combinación sin lanzar (se abre un menú a media carga): el orbe se apaga y
## las llamas vuelven a cada mano, sin gastarse.
func cancel_combine() -> void:
	_combining = false
	combine_charge = 0.0
	_stage_glow = 0.0
	if _combo_orb:
		_combo_orb.visible = false
	for side: int in 2:
		_kick_vel[side] = -6.0


## Cambia la llama de las dos manos: su aspecto y su nivel (1..15), que la hace crecer y le suma
## capas sin cambiarle el color (`HandAura`).
## Recrea los orbes sólo si algo es distinto: ocurre al comprar una mejora, no en caliente.
func set_flame_visual(
	def: SpellVisualDef, level: int, celebrate: bool = false, only_side: int = -1
) -> void:
	if def == null or _camera == null:
		return
	var changed: bool = false
	for side: int in _flames.size():
		if only_side >= 0 and side != only_side:
			continue
		if _flames[side].def == def and _flames[side].level == level:
			continue
		var old: SpellOrb = _flames[side]
		var flame := SpellOrb.new()
		flame.name = "HandFlame%s" % ("L" if side == 0 else "R")
		old.name = "OldFlame"
		flame.def = def
		flame.level = level
		flame.scale = Vector3.ONE * lerpf(1.0, FLAME_GROWTH, HandAura.power_of(level))
		flame.charge = charges[side]
		old.queue_free()
		_camera.add_child(flame)
		_flames[side] = flame
		_flame_spent[side] = false
		_flare_side[side] = true
		changed = true
	_place_orbs()
	# Al subir de nivel (no al empezar), la transformación se ve en cuanto se cierra el
	# Grimorio: con el libro abierto quedaría tapada.
	if celebrate and changed:
		_pending_flare = true
		if not _grimoire_open:
			_play_level_up.call_deferred()


## Al cambiar de elemento con Q / E: la mano da un tirón y su llama nueva se enciende con un
## destello pequeño.
func play_switch(side: int) -> void:
	_kick_vel[side] = -10.0
	_act(side, Act.WIND, WIND_POSE_TIME)
	if side < _flames.size():
		_flames[side].flare()


## Las llamas nuevas se encienden de golpe: las manos dan un tirón, destello, onda, chispas y
## un acorde que sube. Que subir de nivel se note.
func _play_level_up() -> void:
	if not _pending_flare:
		return
	_pending_flare = false
	for side: int in _flames.size():
		if not _flare_side[side]:
			continue
		_flare_side[side] = false
		_flames[side].flare()
		_kick_vel[side] = -14.0
		_act(side, Act.WIND, WIND_POSE_TIME * 1.5)
		if _view:
			_view.animators[side].gesture(&"power")
	_ready_pop = 1.0
	AudioDirector.play_sfx(LEVEL_UP_SFX, -2.0)


func set_night(k: float) -> void:
	_night = k
	if _view:
		_view.set_night(k)


## Pantalla de carga: enciende un momento cada aspecto posible de las llamas (con su destello
## y su estallido) delante de la cámara, para compilarlos antes de jugar.
func warm_up(defs: Array[SpellVisualDef]) -> void:
	var temp: Array[SpellOrb] = []
	for i: int in defs.size():
		var o := SpellOrb.new()
		o.def = defs[i]
		o.level = ElementDef.MAX_LEVEL
		_camera.add_child(o)
		o.position = Vector3((float(i) - defs.size() * 0.5) * 0.12, 0.0, -1.2)
		o.flare()
		temp.append(o)
	await get_tree().create_timer(0.25).timeout
	for o: SpellOrb in temp:
		o.release()
	await get_tree().create_timer(0.8).timeout
	for o: SpellOrb in temp:
		o.queue_free()


func is_combining() -> bool:
	return _combining


## Al lanzarle un cristal al Tragón: las manos se alternan dando un pequeño lanzamiento.
func play_toss() -> void:
	_toss_side = 1 - _toss_side
	_kick_vel[_toss_side] = 9.0
	_act(_toss_side, Act.CAST, CAST_POSE_TIME)


## Al recoger un fragmento: tirón hacia abajo y una mano (se alternan) se cierra en puño.
func play_grab() -> void:
	_grab_vel = 10.0
	if not _combining:
		_grab_side = 1 - _grab_side
		if _act_kind[_grab_side] != Act.CAST:
			_act(_grab_side, Act.GRAB, GRAB_POSE_TIME)


func play_ready() -> void:
	_ready_pop = 1.0


## Punto de la pantalla del que sale el hechizo: la llama de esa mano, o el centro entre las
## palmas si `side` es 2 (hechizo combinado).
## Distancia a la que van las llamas para que se vean siempre del mismo tamaño en pantalla que
## las manos 2D, sea cual sea el campo de visión (Opciones): más cerca cuanto más abierto.
static func orb_depth(cam: Camera3D) -> float:
	var ref: float = tan(deg_to_rad(ORB_DEPTH_FOV) * 0.5)
	return ORB_DEPTH * ref / tan(deg_to_rad(clampf(cam.fov, 20.0, 150.0)) * 0.5)


func palm_screen_position(side: int) -> Vector2:
	if side >= 2:
		return _combo_screen_position()
	return _flame_screen_position(side)


## Un final de película las mueve a mano (DOOM): se apagan las llamas y sus animaciones, y quien la
## pide coloca y dobla las manos 3D. Pone las 3D aunque en Opciones estén las clásicas.
func take_over() -> HandsView3D:
	_puppet = true
	if _view == null:
		_view = HandsView3D.new()
		add_child(_view)
		_view.set_night(_night)
		for s: Sprite2D in _sprites:
			s.visible = false
		_style.view = _view
		_mask.set_source(_view.view_texture())
	for orb: SpellOrb in _flames + [_combo_orb]:
		orb.visible = false
	for side: int in 2:
		_view.set_charge(side, 0.0, Color.BLACK, Vector2(320.0, 180.0), 0.0, 0.0)
		_view.set_lamp(side, Vector2.ZERO, Color.BLACK, 0.0, 0.0)
	return _view


func _process(delta: float) -> void:
	if _puppet:
		_mask.sync(get_viewport())
		return
	_t += delta
	_walk_phase += delta * move_speed * 1.7
	_ready_pop = maxf(0.0, _ready_pop - delta * 3.0)
	_stage_glow = maxf(0.0, _stage_glow - delta * 3.5)
	# Muelles en pasos de 1/60 s como mucho: con fotogramas largos (un tirón, < 12 fps) el paso
	# entero se volvía inestable y las manos salían a NaN.
	var steps: int = clampi(ceili(delta * 60.0), 1, 8)
	var dt: float = delta / float(steps)
	for i: int in steps:
		for side: int in 2:
			_spring_kick(side, dt)
		_grab = _spring_grab(_grab, dt)
	_update_sway(delta, steps, dt)
	_air = move_toward(_air, 1.0 if airborne else 0.0, delta * 5.0)
	var join_target: float = 1.0 if _combining else 0.0
	_join = move_toward(_join, join_target, delta * JOIN_SPEED * (1.0 if _combining else 0.6))
	var join_eased: float = smoothstep(0.0, 1.0, _join)
	var screen_w: float = get_viewport().get_visible_rect().size.x
	for side: int in 2:
		var sprite: Sprite2D = _sprites[side]
		_act_left[side] = maxf(0.0, _act_left[side] - delta)
		if _view:
			_update_view(side, delta, join_eased)
			continue
		_pose[side] = _pick_pose(side, join_eased)
		sprite.frame = _pose[side]
		var anchor_k: float = 1.0 - exp(-FLAME_FOLLOW * delta)
		_flame_anchor[side] = _flame_anchor[side].lerp(FLAME_IN_POSE[_pose[side]], anchor_k)
		var pos: Vector2 = _hand_pos(side)
		if side == 1:
			pos.x = screen_w - FRAME_SIZE.x - pos.x
		# Al cargar el hechizo combinado las manos tiemblan, más cuanto más carga (a píxel entero).
		if _combining:
			var amp: float = combine_charge * 2.0
			pos += Vector2(randf_range(-amp, amp), randf_range(-amp, amp) * 0.5)
		if tremble[side] > 0.0:
			# En ráfaga la mano tiembla sin parar, a sacudidas (a píxel entero, como al cargar).
			var amp_t: float = tremble[side] * 1.6
			pos += Vector2(randf_range(-amp_t, amp_t), randf_range(-amp_t, amp_t))
		sprite.position = pos.round()
		# La luz del hechizo baña las manos: cálidas al cargar la Bola de Fuego y un poco al
		# sostener su llama (las manos son 2D y no reciben la luz 3D del orbe).
		# Ahora la luz que da forma la ponen las luces del normal map (`_update_lights`): aquí sólo
		# queda un tinte cálido suave, o se quemaba en blanco.
		var warm: float = 0.1 * _ease(charges[side]) + combine_charge * join_eased * 0.35
		# De noche las manos se oscurecen (son 2D: no reciben luz), salvo lo que ilumina el hechizo.
		var base: Color = Color.WHITE.lerp(NIGHT_TINT, _night)
		sprite.modulate = base.lerp(HAND_GLOW, clampf(warm + _night * 0.25, 0.0, 1.0))
		if _stage_glow > 0.0:
			sprite.modulate = sprite.modulate.lerp(STAGE_GLOW, minf(_stage_glow, 1.0))
		if tremble[side] > 0.0:
			# El crepitar ilumina la mano a destellos.
			var flick: float = 0.35 + 0.35 * float(randi() % 3 == 0)
			sprite.modulate = sprite.modulate.lerp(STAGE_GLOW, tremble[side] * flick)
	_update_orbs()
	_update_lights()
	if _mask:
		_mask.sync(get_viewport())


## Mano 3D: su animación, dónde va y cuánto brilla su sello.
func _update_view(side: int, delta: float, join_eased: float) -> void:
	_view.animators[side].advance(delta, charges[side] >= HOLD_AT, _combining)
	var corner: Vector2 = _hand_pos(side)
	var wrist: Vector2 = corner + WRIST_3D.lerp(WRIST_3D_JOINED, join_eased)
	if _combining:
		wrist += Vector2(randf_range(-1.0, 1.0), randf_range(-0.6, 0.6)) * combine_charge * 1.4
	wrist += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * tremble[side] * 1.4
	var screen_w: float = get_viewport().get_visible_rect().size.x
	if side == 1:
		wrist.x = screen_w - wrist.x
	_view.place(side, wrist, delta)
	var flame: Vector2 = _view.flame_position(side)
	if side == 1:
		flame.x = screen_w - flame.x
	_flame_anchor[side] = flame - corner
	if _flames.is_empty():
		return
	# El sello se enciende de la muñeca a las yemas con la carga y brilla de más al lanzar.
	var color: Color = _flames[side].def.light_color
	var level: float = _ease(charges[side]) * 0.9
	if _combining:
		color = color.lerp(_combo_orb.def.light_color, join_eased)
		level = lerpf(level, 0.55 + 0.75 * combine_charge, join_eased)
	var fired: float = 0.0
	if _act_kind[side] == Act.CAST and _act_left[side] > 0.0:
		fired = _act_left[side] / _act_len[side]
	var power: float = maxf(level, fired * 1.6) + tremble[side] * 0.4
	var reach: float = maxf(lerpf(0.15, 1.05, charges[side]), 1.1 * ceilf(fired))
	_view.set_glow(side, color, power, reach, minf(_stage_glow, 1.0) * 0.35 + fired * 0.12)
	# Con el combinado los efectos crecen con su carga; una mano sola suelta chispas al recargar.
	var fx: float = tremble[side] * 0.3
	if _combining:
		fx = maxf(combine_charge, 0.02) * join_eased
	elif charges[side] < 1.0:
		fx = maxf(fx, charges[side] * RECHARGE_FX)
	_view.set_charge(side, fx, color, _combo_screen_position(), join_eased, delta)


## Empieza el gesto `kind` en la mano `side` durante `length` segundos.
func _act(side: int, kind: int, length: float) -> void:
	_act_kind[side] = kind
	_act_left[side] = length
	_act_len[side] = length
	if _view:
		_view.animators[side].gesture(ACT_CLIPS[kind])


## Pose de la mano según su estado: un gesto breve (lanzar, reunir poder, recoger) manda; si no,
## juntando, sujetando la llama o recargando.
func _pick_pose(side: int, join_eased: float) -> int:
	if _act_left[side] > 0.0:
		match _act_kind[side]:
			Act.CAST:
				var done: float = 1.0 - _act_left[side] / _act_len[side]
				return Pose.CAST if done < CAST_PUSH_PART else Pose.CAST_FOLLOW
			Act.WIND:
				return Pose.CAST_WIND if join_eased <= CRADLE_AT else Pose.CRADLE
			Act.GRAB:
				return Pose.GRAB
	if join_eased > CRADLE_AT:
		return Pose.CRADLE
	if charges[side] >= HOLD_AT:
		return Pose.HOLD
	return Pose.REST


## Posición de la esquina de la mano `side` en coordenadas de la mano izquierda (la derecha es
## su reflejo), antes de redondear.
func _hand_pos(side: int) -> Vector2:
	var pos: Vector2 = REST_POS.lerp(READY_POS, _ease(charges[side]))
	pos = pos.lerp(JOINED_POS, smoothstep(0.0, 1.0, _join))
	pos += CAST_PUSH * _kick[side] + Vector2(0, 6.0 * _grab) + _bob(side)
	# Inercia al mirar: en pantalla las dos manos se quedan atrás igual (la derecha va reflejada,
	# así que su x se invierte aquí para que al reflejarla se mueva hacia el mismo lado).
	pos += Vector2(_sway.x * (1.0 if side == 0 else -1.0), _sway.y)
	pos.y += AIR_LIFT * smoothstep(0.0, 1.0, _air)
	# Latido al completar la carga: las manos se aprietan un poco hacia el centro.
	pos.x += _ready_pop * 3.0
	return pos


func _flame_screen_position(side: int) -> Vector2:
	var screen_w: float = (
		640.0 if not is_inside_tree() else get_viewport().get_visible_rect().size.x
	)
	var pos: Vector2 = _hand_pos(side) + _flame_anchor[side]
	if side == 1:
		pos.x = screen_w - pos.x
	# Al juntar las manos, las llamas viajan hacia el centro donde se funden.
	return pos.lerp(_combo_screen_position(), smoothstep(0.0, MERGED_AT, _join))


func _combo_screen_position() -> Vector2:
	var screen_w: float = (
		640.0 if not is_inside_tree() else get_viewport().get_visible_rect().size.x
	)
	var y: float = (_hand_pos(0).y + _hand_pos(1).y) * 0.5 + ORB_ABOVE_SPRITE_TOP
	return Vector2(screen_w * 0.5, y)


## Respiración y paso. Cada mano respira con su propio desfase (dos reflejos que se mueven
## idénticos delatan el espejo) y al andar se balancean a contratiempo, como los brazos.
## Coordenadas de la mano izquierda: la x de la derecha se refleja después.
func _bob(side: int = 0) -> Vector2:
	var phase: float = 0.0 if side == 0 else 1.9
	var breathe := Vector2(sin(_t * 0.8 + phase) * 1.0, sin(_t * 1.6 + phase) * 1.5)
	var step: float = _walk_phase + (0.0 if side == 0 else PI)
	var walk := Vector2(cos(step) * 2.5, absf(sin(step)) * 5.0) * minf(move_speed / 4.0, 1.0)
	return breathe + walk


## Las manos se quedan atrás cuando la cámara gira y vuelven con un muelle.
func _update_sway(delta: float, steps: int, dt: float) -> void:
	if _camera == null or not _camera.is_inside_tree() or delta <= 0.0:
		return
	var fwd: Vector3 = -_camera.global_basis.z
	var look := Vector2(atan2(fwd.x, -fwd.z), asin(clampf(fwd.y, -1.0, 1.0)))
	if _last_look == Vector2.INF:
		_last_look = look
	var turn := Vector2(wrapf(look.x - _last_look.x, -PI, PI), look.y - _last_look.y)
	_last_look = look
	# Un giro brusco (teletransporte, cámara de cine) no debe lanzar las manos fuera de pantalla.
	if turn.length() > 0.5:
		turn = Vector2.ZERO
	var target := (turn / delta * SWAY_PER_RAD).clamp(-SWAY_MAX, SWAY_MAX)
	for i: int in steps:
		_sway_vel += ((target - _sway) * 160.0 - _sway_vel * 17.0) * dt
		_sway += _sway_vel * dt
	_sway = _sway.clamp(-SWAY_MAX, SWAY_MAX)


## La mano se cierra deprisa al principio y se asienta al final.
static func _ease(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 2.0)


## Muelle amortiguado del empujón de cada mano.
func _spring_kick(side: int, delta: float) -> void:
	var vel: float = _kick_vel[side]
	vel += (-_kick[side] * 240.0 - vel * 20.0) * delta
	_kick[side] += vel * delta
	_kick_vel[side] = vel


func _spring_grab(value: float, delta: float) -> float:
	_grab_vel += (-value * 240.0 - _grab_vel * 20.0) * delta
	return value + _grab_vel * delta


func _update_orbs() -> void:
	if _combo_orb == null:
		return
	_place_orbs()
	var merged: bool = _join >= MERGED_AT
	for side: int in 2:
		var flame: SpellOrb = _flames[side]
		# El estallido puede durar más que la recarga: la llama nueva se enciende en cuanto la
		# recarga pasa del 20 %, haya acabado o no.
		if _flame_spent[side] and charges[side] > 0.2 and not _combining:
			_flame_spent[side] = false
			flame.appear()
			if tremble[side] > 0.5:
				flame.flare(0.45)  # en ráfaga, el orbe late con cada lanzamiento
		if flame.is_releasing() or _flame_spent[side]:
			continue
		flame.visible = orb_enabled and not merged
		# Mientras viajan al centro, las llamas se encogen: su fuego pasa al orbe central.
		var shrink: float = 1.0 - smoothstep(0.0, MERGED_AT, _join)
		var quiet: float = 1.0 - 0.9 * hush
		flame.charge = maxf(charges[side] * lerpf(0.4, 1.0, shrink) * quiet, 0.05)
	if _combining and not _combo_orb.is_releasing():
		# El orbe central nace de las dos llamas: crece al fundirse y luego con la carga.
		var merge: float = smoothstep(0.3, MERGED_AT, _join)
		_combo_orb.visible = orb_enabled and merge > 0.0
		_combo_orb.charge = maxf(merge * lerpf(0.15, 1.0, combine_charge), 0.02)


func _place_orbs() -> void:
	for side: int in 2:
		_place(_flames[side], _flame_screen_position(side))
	_place(_combo_orb, _combo_screen_position())


func _place(orb: SpellOrb, screen: Vector2) -> void:
	var world: Vector3 = _camera.project_position(screen, orb_depth(_camera))
	orb.position = _camera.to_local(world)


func _apply_orb_visibility() -> void:
	for flame: SpellOrb in _flames:
		flame.visible = orb_enabled and flame.visible
	if _combo_orb:
		_combo_orb.visible = orb_enabled and _combining


## Las llamas iluminan las manos a través de su normal map: una luz por llama en su sitio de la
## pantalla y otra, más fuerte, en el orbe combinado. Parpadean un poco. Cada mano recibe las
## luces en sus coordenadas de pantalla (la derecha va reflejada, pero su posición es la real).
func _update_lights() -> void:
	if _style == null or _combo_orb == null:
		return
	var flick: float = 0.92 + 0.08 * sin(_t * 23.0) * sin(_t * 7.3)
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	for side: int in 2:
		var flame: SpellOrb = _flames[side]
		var on: bool = flame.visible and orb_enabled and not _flame_spent[side]
		var c: Color = flame.def.light_color
		c.a = FLAME_LIGHT_ENERGY * clampf(flame.charge, 0.0, 1.0) * flick if on else 0.0
		var p: Vector2 = _flame_screen_position(side)
		pos.append(Vector3(p.x, p.y, FLAME_LIGHT_RANGE))
		col.append(c)
	var combo_c: Color = _combo_orb.def.light_color
	var combo_on: bool = _combo_orb.visible and orb_enabled
	combo_c.a = COMBO_LIGHT_ENERGY * lerpf(0.4, 1.0, _combo_orb.charge) * flick if combo_on else 0.0
	var cp: Vector2 = _combo_screen_position()
	pos.append(Vector3(cp.x, cp.y, COMBO_LIGHT_RANGE))
	col.append(combo_c)
	if _view:
		for i: int in 3:
			var lamp: Vector2 = LAMP_COMBO if i == 2 else LAMP_FLAME
			_view.set_lamp(i, Vector2(pos[i].x, pos[i].y), col[i], col[i].a * lamp.x, lamp.y)
		return
	_style.set_param(&"light_pos", pos)
	_style.set_param(&"light_color", col)
