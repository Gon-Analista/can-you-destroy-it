class_name FortTrap
extends Node3D
## La runa de un camino: un círculo grabado en el suelo que espera. Cuando la horda la pisa, estalla
## y vuelve a cargarse. Se compra de noche (y se ve cargarse: el sello se va dibujando).

const CIRCLE: Shader = preload("res://fx/hd/hd_magic_circle.gdshader")
const BLAST_SFX: AudioStream = preload("res://audio/sfx/sfx_earthquake_impact_02.ogg")
const COLORS: PackedColorArray = [Color("#ffb347"), Color("#ff7a5a"), Color("#e05aff")]
const HOTS: PackedColorArray = [Color("#fff0c0"), Color("#ffe0c0"), Color("#ffd8ff")]

var fort: Fortress
var road: int = 0
var level: int = 0
var charge: float = 1.0
var blasts: int = 0

var _circle: MeshInstance3D
var _mat: ShaderMaterial
var _plot: MeshInstance3D
var _light: OmniLight3D
var _spin: float = 0.0
var _flash: float = 0.0
## Por dónde va su obra (0..1): el sello se va grabando.
var _work: float = 2.0


func setup(p_fort: Fortress, p_road: int) -> void:
	fort = p_fort
	road = p_road
	var at: Vector3 = FortLayout.trap_at(road)
	at.y = Valley.ground_height(at.x, at.z) + 0.12
	position = at
	_circle = HdFx.quad(CIRCLE, fort.cfg.trap_radius * 2.0, 1)
	_circle.layers = 1
	_circle.rotation.x = -PI * 0.5
	_circle.position.y = 0.06
	_mat = _circle.material_override as ShaderMaterial
	_mat.set_shader_parameter("rune_seed", 3.0 + float(road) * 5.0)
	_mat.set_shader_parameter("ink_alpha", 0.35)
	add_child(_circle)
	_plot = ModelKit.add(self, Fortress.ENGINES, &"Plot", fort.toon, Vector3.DOWN * 0.1)
	_light = OmniLight3D.new()
	_light.omni_range = 7.0
	_light.position.y = 1.2
	_light.shadow_enabled = false
	add_child(_light)


func color() -> Color:
	return COLORS[mini(level, COLORS.size()) - 1]


func refresh(p_level: int) -> void:
	level = p_level
	charge = 1.0
	_circle.visible = level > 0
	_light.visible = level > 0
	_plot.visible = level == 0
	if level > 0:
		var k: int = mini(level, COLORS.size()) - 1
		_mat.set_shader_parameter("color", COLORS[k])
		_mat.set_shader_parameter("color_hot", HOTS[k])
		_light.light_color = COLORS[k]


## Se acaba de grabar (o de mejorar): el sello se dibuja entero otra vez y prende al cerrarse.
func raise_up() -> void:
	_work = 0.0
	_plot.visible = level == 1


func _tick_work(delta: float) -> void:
	_work += delta / FortWorks.SEC
	var land: float = FortWorks.LAND
	var k: float = clampf(_work / land, 0.0, 1.0)
	_spin += delta * lerpf(4.0, 0.4, k)
	_mat.set_shader_parameter("spin", _spin)
	_mat.set_shader_parameter("appear", k * k * (3.0 - 2.0 * k))
	_mat.set_shader_parameter("intensity", lerpf(0.5, 1.0, k))
	_flash = exp(-(_work - land) * 9.0) if _work >= land else 0.0
	_mat.set_shader_parameter("flash", _flash)
	_light.light_energy = 0.7 * k + _flash * 5.0
	# El aro de piedra del solar se hunde y deja sólo la luz.
	_plot.position.y = -0.1 - 0.5 * k
	_circle.scale = Vector3.ONE * lerpf(1.35, 1.0, FortWorks.snap(_work, 0.0, land))
	if _work >= 1.0:
		_plot.visible = false
		_plot.position.y = -0.1
		_circle.scale = Vector3.ONE


func _process(delta: float) -> void:
	if level <= 0:
		return
	if _work < 1.0:
		_tick_work(delta)
		return
	charge = minf(1.0, charge + delta / fort.cfg.trap_sec)
	_flash = maxf(0.0, _flash - delta * 2.5)
	_spin += delta * (0.25 + _flash * 3.0)
	_mat.set_shader_parameter("spin", _spin)
	_mat.set_shader_parameter("appear", charge)
	_mat.set_shader_parameter("flash", _flash)
	_mat.set_shader_parameter("intensity", 0.7 if charge >= 1.0 else 0.35)
	_light.light_energy = 0.7 * charge + _flash * 5.0
	if charge >= 1.0 and _stepped_on():
		_blast()


func _stepped_on() -> bool:
	for f: Foe in fort.horde._alive:
		if f.is_alive() and not f.flying() and f.road == road:
			if f.global_position.distance_to(global_position) < fort.cfg.trap_radius * 0.55:
				return true
	return false


func _blast() -> void:
	charge = 0.0
	_flash = 1.0
	blasts += 1
	var power: float = fort.cfg.trap_power[level - 1] * fort.hand_damage * fort.run.dream(&"traps")
	for f: Foe in fort.horde.foes_near(global_position + Vector3.UP * 0.6, fort.cfg.trap_radius):
		if f.flying():
			continue
		f.stun(0.8)
		fort.smite(f, power, Critter.Flavor.EARTH, &"earth", f.global_position - global_position)
	fort.horde.puff(global_position + Vector3.UP * 0.5, TurretDef.Kind.ROCK, fort.cfg.trap_radius)
	AudioDirector.play_sfx(
		BLAST_SFX,
		lerpf(-8.0, -20.0, clampf(fort.horde.player_position().distance_to(position) / 60.0, 0, 1)),
		randf_range(1.05, 1.2)
	)
