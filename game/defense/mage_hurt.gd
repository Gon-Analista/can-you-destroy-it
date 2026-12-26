class_name MageHurt
extends CanvasLayer
## Lo que le pasa al mago cuando lo alcanza la horda (`Horde`): sale despedido, la pantalla se
## enrojece y se le escapa Reserva. Si ya no le quedaba, se queda aturdido: un par de segundos sin
## poder lanzar, con la vista dando vueltas. No muere nunca: el castigo es perder el ritmo.

const SHADER: Shader = preload("res://defense/mage_hurt.gdshader")
const HIT_SFX: AudioStream = preload("res://audio/sfx/sfx_mage_hurt_01.ogg")
const DAZE_SFX: AudioStream = preload("res://audio/sfx/sfx_mage_daze_01.ogg")
const C_DAZE := Color("#ffd76b")
## Tras un golpe, un respiro: que un corro de carcomas no sea una licuadora (s).
const SAFE_SEC: float = 0.9
const DAZE_SEC: float = 2.0
## Con esta Reserva o menos, el golpe aturde.
const DRY: float = 3.0
const RED_FADE: float = 1.5
## Lo que tarda en irse el mareo de la vista (s).
const DIZZY_FADE: float = 0.4
const SP_RED: StringName = &"red"
const SP_DIZZY: StringName = &"dizzy"
const SP_SIDE: StringName = &"side"

var player: Player
## Golpes que le han dado (para los tests).
var hits: int = 0

var _mat: ShaderMaterial
var _rect: ColorRect
var _safe_t: float = 0.0
var _red: float = 0.0


func _ready() -> void:
	layer = 2
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false
	add_child(_rect)


## Le pegan desde `from`: `push` m/s hacia atrás y `damage` de Reserva. Devuelve si le dolió.
func hit(from: Vector3, push: float, damage: float) -> bool:
	if player == null or _safe_t > 0.0:
		return false
	_safe_t = SAFE_SEC
	hits += 1
	var away: Vector3 = player.global_position - from
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.001 else player.global_basis.z
	player.knockback(away * push + Vector3.UP * push * 0.35)
	_red = 1.0
	# Por qué lado vino: ese borde se enrojece más.
	_mat.set_shader_parameter(SP_SIDE, -away.dot(player.global_basis.x))
	AudioDirector.play_sfx(HIT_SFX, -3.0, randf_range(0.94, 1.06))
	var cam: CameraRig = player.get_camera() as CameraRig
	if cam:
		cam.add_trauma(clampf(push * 0.035, 0.3, 0.75))
	if GameState.reserve.drain(damage, DRY) and GameState.reserve.dazed <= 0.0:
		GameState.reserve.daze(DAZE_SEC)
		AudioDirector.play_sfx(DAZE_SFX, -5.0)
		Events.hint.emit(tr("¡ATURDIDO! SIN RESERVA, SUS GOLPES TE DEJAN SIN LANZAR"), C_DAZE)
	return true


func _process(delta: float) -> void:
	_safe_t -= delta
	_red = maxf(0.0, _red - delta * RED_FADE)
	var dizzy: float = clampf(GameState.reserve.dazed / DIZZY_FADE, 0.0, 1.0)
	_rect.visible = _red > 0.0 or dizzy > 0.0
	if _rect.visible:
		_mat.set_shader_parameter(SP_RED, _red)
		_mat.set_shader_parameter(SP_DIZZY, dizzy)
