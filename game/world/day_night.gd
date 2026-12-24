class_name DayNight
extends Node
## Ciclo de día y noche del valle y su paisaje sonoro.
## `time_of_day`: 0 = medianoche, 0,25 = amanecer, 0,5 = mediodía, 0,75 = atardecer.
## Mueve el sol y la luna, y reparte en el tiempo los colores del cielo, la luz, la niebla y el
## tinte de lo que no usa la luz del motor (el cristal y los fragmentos, por un parámetro global
## de shader). De noche avisa a los nodos del grupo `night_listeners` (`set_night(0..1)`):
## faroles, Pilón y Santuario se encienden.
## Sonido: de día el viento con pájaros y cantos sueltos en 3D (más al amanecer); de noche
## grillos, brisa y algún búho lejano. Todo espaciado y al azar para que nunca se repita.

const DAY_LOOP: AudioStream = preload("res://audio/sfx/amb_valley_loop.ogg")
const NIGHT_LOOP: AudioStream = preload("res://audio/sfx/amb_night_loop.ogg")
const BIRDS: Array[AudioStream] = [
	preload("res://audio/sfx/amb_bird_whistle_01.ogg"),
	preload("res://audio/sfx/amb_bird_whistle_02.ogg"),
	preload("res://audio/sfx/amb_bird_whistle_03.ogg"),
	preload("res://audio/sfx/amb_bird_trill_01.ogg"),
	preload("res://audio/sfx/amb_bird_trill_02.ogg"),
	preload("res://audio/sfx/amb_bird_trill_03.ogg"),
	preload("res://audio/sfx/amb_bird_warble_01.ogg"),
	preload("res://audio/sfx/amb_bird_warble_02.ogg"),
	preload("res://audio/sfx/amb_bird_warble_03.ogg"),
	preload("res://audio/sfx/amb_dove_01.ogg"),
]
const OWLS: Array[AudioStream] = [
	preload("res://audio/sfx/amb_owl_01.ogg"),
	preload("res://audio/sfx/amb_owl_02.ogg"),
]
## Mediodía: hacia dónde está el sol (arriba a la izquierda, como en la referencia).
const NOON_SUN := Vector3(-0.55, 0.65, 0.52)
## Altura del sol a la que la luna lo releva en las nubes, y fuerza de cada uno.
const CLOUD_SWAP_Y: float = -0.12
const CLOUD_SUN: float = 1.25
const CLOUD_MOON: float = 1.4
## Colores del final: [cielo arriba, medio, horizonte, nubes, luz ambiente, niebla, tinte] con el
## Núcleo expuesto (tensión) y en la fiesta (crepúsculo de auroras).
const TENSION_COLORS: PackedColorArray = [
	Color("#1d1450"),
	Color("#3b2b78"),
	Color("#7a5a9e"),
	Color("#9a8ab8"),
	Color("#8a70c8"),
	Color("#4a3a72"),
	Color("#c4b2ec")
]
## Qué columnas de KEYS cambian (en el orden de TENSION_COLORS).
const MOOD_KEYS: PackedInt32Array = [1, 2, 3, 4, 7, 9, 10]
const FINALE_COLORS: PackedColorArray = [
	Color("#0a0a30"),
	Color("#22186a"),
	Color("#8a4f9e"),
	Color("#6a5aa0"),
	Color("#9a80e0"),
	Color("#3a2a66"),
	Color("#d2c0ff")
]
## Fotogramas clave del día: [hora, cielo arriba, cielo medio, horizonte, nubes, color del sol,
## energía del sol, luz ambiente, energía ambiente, niebla, tinte del cristal, estrellas, noche].
const KEYS: Array[Array] = [
	[
		0.0,
		"#0b1033",
		"#16205a",
		"#2b3b7a",
		"#5a6290",
		"#000000",
		0.0,
		"#5a6bcc",
		0.32,
		"#141a3a",
		"#6b7abf",
		1.0,
		1.0
	],
	[
		0.2,
		"#141a4a",
		"#3a2f6a",
		"#7a4f7a",
		"#8a7095",
		"#000000",
		0.0,
		"#6a6ab0",
		0.32,
		"#3a2f55",
		"#8a85b8",
		0.7,
		0.9
	],
	[
		0.26,
		"#3a4fa8",
		"#b86a9a",
		"#ffb37a",
		"#ffb7a5",
		"#ff9a66",
		0.7,
		"#b39ac9",
		0.36,
		"#d99a90",
		"#f2c2bf",
		0.15,
		0.45
	],
	[
		0.33,
		"#2a54c6",
		"#3978da",
		"#a7cbd3",
		"#ffffff",
		"#fff2d9",
		1.5,
		"#8c9ee6",
		0.36,
		"#a8c7e6",
		"#ffffff",
		0.0,
		0.0
	],
	[
		0.5,
		"#1f47b8",
		"#3374d6",
		"#a0c8d6",
		"#ffffff",
		"#fff7e6",
		1.75,
		"#8c9ee6",
		0.34,
		"#a8c7e6",
		"#ffffff",
		0.0,
		0.0
	],
	[
		0.68,
		"#2a54c6",
		"#3a78d8",
		"#b4cdd0",
		"#fff6ea",
		"#ffe6c2",
		1.5,
		"#9a9ee0",
		0.35,
		"#b4c4dc",
		"#fff8f0",
		0.0,
		0.0
	],
	[
		0.75,
		"#3a3f8f",
		"#c76a7a",
		"#ff9a4d",
		"#ffad85",
		"#ff8a40",
		0.85,
		"#c39ab8",
		0.36,
		"#e0957a",
		"#ffcfb0",
		0.1,
		0.5
	],
	[
		0.8,
		"#141a4f",
		"#4a2f6a",
		"#8a4f7a",
		"#806a95",
		"#7a3a50",
		0.1,
		"#6a6ab8",
		0.33,
		"#3a2f55",
		"#9a8fc4",
		0.6,
		0.9
	],
	[
		1.0,
		"#0b1033",
		"#16205a",
		"#2b3b7a",
		"#5a6290",
		"#000000",
		0.0,
		"#5a6bcc",
		0.32,
		"#141a3a",
		"#6b7abf",
		1.0,
		1.0
	],
]

## Duración de un día completo (s).
@export var day_length_sec: float = 600.0
## Hora al empezar (media mañana).
@export_range(0.0, 1.0) var time_of_day: float = 0.33

var night: float = 0.0
var palette: StringName = &"azulada"
## El final (GDD 9). `tension` (0..1): con el Núcleo expuesto el valle se oscurece hacia el
## violeta. `finale` (0..1): tras romperlo, un crepúsculo violeta con el cielo lleno de auroras.
var tension: float = 0.0
var finale: float = 0.0

var _keys: Array[Array] = KEYS
var _env_base: Dictionary = {}
var _sun: DirectionalLight3D
var _moon: DirectionalLight3D
var _env: Environment
var _sky: ShaderMaterial
## Los materiales que reciben la luz de las nubes: el cielo y las nubes sueltas (`light_clouds`).
var _cloud_mats: Array[ShaderMaterial] = []
var _day_amb: AudioStreamPlayer
var _night_amb: AudioStreamPlayer
var _oneshots: Array[AudioStreamPlayer3D] = []
var _next_call: float = 4.0
var _rng := RandomNumberGenerator.new()


## `sun`: la luz principal del valle; `env`: su entorno (cielo, ambiente y niebla).
func setup(sun: DirectionalLight3D, env: Environment) -> void:
	add_to_group(&"day_night")
	_rng.randomize()
	_sun = sun
	_env = env
	_sky = env.sky.sky_material as ShaderMaterial
	_cloud_mats.append(_sky)
	_env_base = {
		"sat": env.adjustment_saturation,
		"contrast": env.adjustment_contrast,
		"bright": env.adjustment_brightness,
		"lut": env.adjustment_color_correction,
		"fog_begin": env.fog_depth_begin,
		"fog_end": env.fog_depth_end,
		"fog_curve": env.fog_depth_curve,
		"fog_density": env.fog_density,
	}
	_setup_sun_shadows(sun)
	_moon = DirectionalLight3D.new()
	_moon.name = "Moon"
	_moon.light_color = Color("#9fb4ff")
	_moon.shadow_enabled = false
	sun.get_parent().add_child(_moon)
	_day_amb = _loop_player(DAY_LOOP)
	_night_amb = _loop_player(NIGHT_LOOP)
	for i: int in 3:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"Ambience"
		p.unit_size = 18.0
		p.max_distance = 120.0
		p.attenuation_filter_cutoff_hz = 6000.0
		add_child(p)
		_oneshots.append(p)
	set_palette(palette)


## Sombras del sol estables a cualquier hora (el sol va de rasante a alto):
## - Caras traseras en el mapa de sombras (`shadow_reverse_cull_face`). Con el sol alto, la
##   normal_bias de Godot se queda en casi nada (escala con 1 - N·L) y el suelo se sombreaba
##   a sí mismo ("acné"): rayas y moiré en la hierba, puntos en las losas, y como el reparto
##   de cascadas sigue a la cámara, se movían con cada sacudida o golpe de FOV al lanzar
##   hechizos. Así ninguna malla cerrada se sombrea a sí misma y las sombras de verdad
##   (postes, casucha, cristal, fragmentos) siguen igual.
## - Sin "pancaking" (`directional_shadow_pancake_size = 0`): con el sol bajo, aplastar en el
##   plano cercano las mallas enormes (suelo de 480 m, montañas) tapaba todo el valle y al
##   amanecer el suelo se quedaba negro de golpe.
## - Cascadas más juntas cerca (10, 29 y 96 m de 240, antes 24, 48 y 120): con el sol bajo de
##   la mañana y la tarde las sombras se estiran por el suelo, y a 24 m la primera cascada
##   dejaba el borde en dientes de sierra a los pies del mago. Mismo coste.
func _setup_sun_shadows(sun: DirectionalLight3D) -> void:
	sun.shadow_reverse_cull_face = true
	sun.directional_shadow_pancake_size = 0.0
	sun.directional_shadow_split_1 = 0.04
	sun.directional_shadow_split_2 = 0.12
	sun.directional_shadow_split_3 = 0.4


func _loop_player(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = &"Ambience"
	p.stream = stream  # bucle activado en la importación
	p.volume_db = -60.0
	add_child(p)
	p.play()
	return p


func _process(delta: float) -> void:
	if _sun == null:
		return
	time_of_day = fposmod(time_of_day + delta / day_length_sec, 1.0)
	_apply()
	_update_sounds(delta)


func _unhandled_input(event: InputEvent) -> void:
	if (
		OS.is_debug_build()
		and event is InputEventKey
		and (event as InputEventKey).pressed
		and not (event as InputEventKey).echo
		and (event as InputEventKey).physical_keycode == KEY_N
	):
		# Debug: N adelanta la hora.
		time_of_day = fposmod(time_of_day + 0.05, 1.0)


## Paleta del valle (ver ValleyPalette). `actual` es la original.
func set_palette(id: StringName) -> void:
	if not ValleyPalette.has(id):
		id = &"actual"
	palette = id
	_keys = ValleyPalette.day_keys(id, KEYS)
	if _env != null:
		ValleyPalette.apply_env(id, _env, _env_base)
		_apply()


func _apply() -> void:
	var k: Array = _sample(time_of_day)
	if tension > 0.001:
		_blend_mood(k, TENSION_COLORS, tension * 0.75, 0.5)
	if finale > 0.001:
		_blend_mood(k, FINALE_COLORS, finale, 0.75)
	var sun_to: Vector3 = _sun_dir(time_of_day)
	var moon_to: Vector3 = -sun_to
	# Luces: el sol se apaga bajo el horizonte; la luna toma el relevo.
	_sun.light_color = k[5]
	_sun.light_energy = VariantCast.to_float(k[6]) * smoothstep(-0.05, 0.12, sun_to.y)
	_sun.visible = _sun.light_energy > 0.01
	if _sun.visible:
		_sun.look_at_from_position(Vector3.ZERO, -sun_to, Vector3.UP)
	_moon.light_energy = 0.32 * smoothstep(-0.05, 0.2, moon_to.y)
	_moon.visible = _moon.light_energy > 0.01
	if _moon.visible:
		_moon.look_at_from_position(Vector3.ZERO, -moon_to, Vector3.UP)
	_env.ambient_light_color = k[7]
	_env.ambient_light_energy = k[8]
	_env.fog_light_color = k[9]
	_sky.set_shader_parameter("top_color", k[1])
	_sky.set_shader_parameter("mid_color", k[2])
	_sky.set_shader_parameter("horizon_color", k[3])
	_sky.set_shader_parameter("sun_dir", sun_to)
	var sun_color: Color = k[5]
	_sky.set_shader_parameter("sun_color", sun_color.lightened(0.3))
	# Más vivo que el sol: el etalonaje del valle apaga los naranjas.
	_sky.set_shader_parameter(
		"glow_color", Color.from_hsv(sun_color.h, minf(sun_color.s * 1.5, 1.0), sun_color.v)
	)
	_sky.set_shader_parameter("glow", _sun_glow(sun_to.y))
	_apply_clouds(k, sun_to)
	_sky.set_shader_parameter("moon_dir", moon_to)
	_sky.set_shader_parameter("stars", k[11])
	# Auroras de maná: sólo de noche y más fuertes cuanto más lleno el Pilón (GDD 3).
	var stars: float = k[11]
	var aurora: float = (
		stars * ValleyMilestones.aurora_strength(GameState.progression.pylon_ratio())
	)
	_sky.set_shader_parameter("aurora", maxf(aurora, finale))
	_sky.set_shader_parameter("aurora_fill", finale)
	RenderingServer.global_shader_parameter_set(&"world_tint", k[10])
	var n: float = k[12]
	if absf(n - night) > 0.005:
		night = n
		get_tree().call_group(&"night_listeners", &"set_night", night)


## Una nube suelta (`CrystalClouds`) se ilumina igual que las del cielo.
func light_clouds(mat: ShaderMaterial) -> void:
	_cloud_mats.append(mat)


## 0..1: resplandor cálido del cielo con el sol a la altura `y` (pico justo en el horizonte).
static func _sun_glow(y: float) -> float:
	return smoothstep(-0.28, 0.0, y) * (1.0 - smoothstep(0.06, 0.5, y))


## Luz de las nubes: el sol de día y la luna de noche. En el relevo (sol a CLOUD_SWAP_Y) la luz
## casi se apaga, para que el cambio de lado no se note.
func _apply_clouds(k: Array, sun_to: Vector3) -> void:
	var by_sun: bool = sun_to.y > CLOUD_SWAP_Y
	var power: float = smoothstep(0.0, 0.16, absf(sun_to.y - CLOUD_SWAP_Y))
	var tint: Color = k[4]
	var mid: Color = k[2]
	# Con el sol bajo, la sombra tira al violeta de arriba para que lo dorado resalte.
	var low: Color = k[3]
	var high: Color = k[1]
	var shade: Color = mid.lerp(low, 0.4).lerp(high, 0.6 * _sun_glow(sun_to.y))
	var lit: Color = shade.lerp(tint * (CLOUD_SUN if by_sun else CLOUD_MOON), 0.2 + 0.8 * power)
	var sun_color: Color = k[5]
	var rim: Color = sun_color if by_sun else _moon.light_color * 0.35
	for m: ShaderMaterial in _cloud_mats:
		m.set_shader_parameter(&"light_dir", sun_to if by_sun else -sun_to)
		m.set_shader_parameter(&"cloud_lit", lit)
		m.set_shader_parameter(&"cloud_shade", shade)
		m.set_shader_parameter(&"cloud_rim", rim * power)


## Lleva los colores del momento `k` hacia los del final (`cols`, ver TENSION_COLORS) en `w`
## (0..1) y apaga el sol en `dim`; con el final salen las estrellas.
func _blend_mood(k: Array, cols: PackedColorArray, w: float, dim: float) -> void:
	for j: int in MOOD_KEYS.size():
		var col: Color = k[MOOD_KEYS[j]]
		k[MOOD_KEYS[j]] = col.lerp(cols[j], w)
	k[6] = VariantCast.to_float(k[6]) * (1.0 - dim * w)
	k[8] = lerpf(VariantCast.to_float(k[8]), 0.55, w)
	k[11] = maxf(VariantCast.to_float(k[11]), finale * 0.9)
	k[12] = maxf(VariantCast.to_float(k[12]), w * 0.6)


## Dirección hacia el sol: recorre un círculo máximo inclinado que sale por el horizonte a las
## 0,25 (amanecer), pasa a mediodía por NOON_SUN y se pone a las 0,75, a la vez que los colores
## del cielo de KEYS. (Girarlo en el plano vertical de NOON_SUN lo sacaba a las 0,39: la partida
## empezaba a la luz de la luna con el cielo de día, y el sol pasaba casi por el cénit.)
func _sun_dir(t: float) -> Vector3:
	var noon: Vector3 = NOON_SUN.normalized()
	# Punto del horizonte por donde sale: horizontal y a 90° del sol de mediodía.
	var rise := Vector3(noon.z, 0.0, -noon.x).normalized()
	var axis: Vector3 = rise.cross(noon).normalized()
	return noon.rotated(axis, (t - 0.5) * TAU)


## Interpola los fotogramas clave en `t`. Devuelve los valores ya convertidos.
func _sample(t: float) -> Array:
	var a: Array = _keys[0]
	var b: Array = _keys[_keys.size() - 1]
	for i: int in _keys.size() - 1:
		if t >= VariantCast.to_float(_keys[i][0]) and t <= VariantCast.to_float(_keys[i + 1][0]):
			a = _keys[i]
			b = _keys[i + 1]
			break
	var f: float = inverse_lerp(VariantCast.to_float(a[0]), VariantCast.to_float(b[0]), t)
	f = f * f * (3.0 - 2.0 * f)
	var out: Array = [t]
	for j: int in range(1, a.size()):
		if a[j] is String:
			out.append(Color(str(a[j])).lerp(Color(str(b[j])), f))
		else:
			out.append(lerpf(VariantCast.to_float(a[j]), VariantCast.to_float(b[j]), f))
	return out


func _update_sounds(delta: float) -> void:
	# Bucles: el viento con pájaros de día y los grillos de noche, con fundido cruzado.
	_day_amb.volume_db = lerpf(-10.0, -40.0, night)
	_night_amb.volume_db = lerpf(-40.0, -9.0, night)
	_next_call -= delta
	if _next_call > 0.0:
		return
	var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		_next_call = 2.0
		return
	var dawn: float = 1.0 - clampf(absf(time_of_day - 0.28) / 0.08, 0.0, 1.0)
	var stream: AudioStream
	var volume: float
	if night > 0.6:
		# Noche: algún búho, muy de vez en cuando.
		stream = OWLS[_rng.randi() % OWLS.size()]
		volume = _rng.randf_range(-12.0, -6.0)
		_next_call = _rng.randf_range(14.0, 32.0)
	else:
		stream = BIRDS[_rng.randi() % BIRDS.size()]
		volume = _rng.randf_range(-16.0, -7.0)
		# Al amanecer, el coro: más cantos y más seguidos.
		_next_call = _rng.randf_range(2.5, 8.0) * lerpf(1.0, 0.4, dawn) * lerpf(1.0, 2.5, night)
	var p: AudioStreamPlayer3D = _oneshots[_rng.randi() % _oneshots.size()]
	if p.playing:
		return
	var a: float = _rng.randf() * TAU
	var dist: float = _rng.randf_range(22.0, 45.0)
	p.global_position = (
		player.global_position + Vector3(cos(a) * dist, _rng.randf_range(6.0, 12.0), sin(a) * dist)
	)
	p.stream = SoundTakes.of(stream)
	p.volume_db = volume
	p.pitch_scale = _rng.randf_range(0.93, 1.07)
	p.play()
