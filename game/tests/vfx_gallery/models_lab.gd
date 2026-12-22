extends Node3D
## Laboratorio de los hechizos con cuerpo (`SpellModel`): el mismo código que en el juego, sobre
## fondo claro (cielo) u oscuro.
##
## xvfb-run godot --path game res://tests/vfx_gallery/models_lab.tscn --fixed-fps 30 --
##   --out=/tmp/lab [--mode=hand|flight|impact] [--dark] [--every=6] [--count=8]
## hand: cargados a tope, como en la mano. flight: cruzando la pantalla. impact: el golpe del
## hielo, de la roca y el Meteoro. Guarda `count` fotogramas, uno de cada `every`.

const HAND: Array[String] = [
	"fireball", "meteor", "quake", "earth", "frost_3", "ice_lance", "stalactite", "echo_fire"
]
const FLIGHT: Array[String] = [
	"fireball", "meteor", "echo_fire", "ice_lance", "stalactites", "echo_ice", "charged_lance"
]

var _shots: Array[Dictionary] = []


func _arg(key: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
	return def


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = (
		Color(0.05, 0.07, 0.13)
		if OS.get_cmdline_user_args().has("--dark")
		else Color(0.45, 0.68, 0.92)
	)
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var cam := Camera3D.new()
	cam.fov = 60.0
	add_child(cam)
	match _arg("mode", "hand"):
		"flight":
			for i: int in FLIGHT.size():
				_fly(FLIGHT[i], i)
		"impact":
			_impacts.call_deferred()
		_:
			for i: int in HAND.size():
				_hand(HAND[i], i)
	_record()


func _record() -> void:
	var out: String = _arg("out", "/tmp/lab")
	DirAccess.make_dir_recursive_absolute(out)
	var every: int = int(_arg("every", "6"))
	for k: int in int(_arg("count", "8")):
		for i: int in every:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/%03d.png" % [out, k])
	get_tree().quit()


func _hand(id: String, i: int) -> void:
	var o := SpellOrb.new()
	o.def = load("res://data/spells/vfx_%s.tres" % id) as SpellVisualDef
	o.charge = 1.0
	o.position = Vector3(((i % 4) - 1.5) * 1.1, 0.55 - floorf(i / 4.0) * 1.1, -2.2)
	o.scale = Vector3.ONE * (1.6 if o.def.core_radius > 0.15 else 3.2)
	add_child(o)


func _fly(id: String, i: int) -> void:
	var p := SparkProjectile.new()
	add_child(p)
	p.prepare_combo()
	var recipe: SpellRecipe = load("res://data/spells/recipe_%s.tres" % id)
	var tier: SpellTier = recipe.tier.duplicate()
	tier.speed = 16.0
	tier.flight_sfx = null
	var big: bool = id == "meteor"
	var y: float = 9.0 - float(i) * 3.0
	var shot: Dictionary = {"p": p, "tier": tier, "recipe": recipe}
	shot["from"] = Vector3(-10.0, 40.0, -70.0) if big else Vector3(-16.0, y - 1.0, -17.0)
	shot["to"] = Vector3(18.0, -30.0, -70.0) if big else Vector3(16.0, y + 1.0, -22.0)
	_shots.append(shot)
	p.arrived.connect(func(_x: SparkProjectile) -> void: _launch.call_deferred(shot))
	_launch(shot)


func _launch(shot: Dictionary) -> void:
	var hit := SpellHit.new()
	hit.tier = shot["tier"]
	hit.recipe = shot["recipe"]
	hit.level = 6
	hit.warmup = true
	hit.normal = Vector3.BACK
	hit.position = shot["to"]
	var from: Vector3 = shot["from"]
	var projectile: SparkProjectile = shot["p"]
	projectile.launch(from, hit.position, hit, null)


func _impacts() -> void:
	var fx := HdImpact.new()
	add_child(fx)
	var ice: SpellTier = (load("res://data/spells/recipe_ice_lance.tres") as SpellRecipe).tier
	var rock: SpellTier = (load("res://data/spells/recipe_earthquake.tres") as SpellRecipe).tier
	var fire: SpellTier = (load("res://data/spells/recipe_fireball.tres") as SpellRecipe).tier
	var normal := Vector3(0.1, 0.35, 1.0).normalized()
	fx.play(Vector3(-8.0, 0.0, -16.0), normal, ice, false, true, 1.2, ImpactStyle.ICE)
	fx.play(Vector3(8.0, 0.0, -16.0), normal, rock, false, true, 1.2, ImpactStyle.ROCK)
	fx.play(Vector3(0.0, 5.0, -16.0), normal, fire, false, true, 1.0, ImpactStyle.FIRE)
	var m := MeteorRock.new()
	add_child(m)
	m.launch(Vector3(0, 40, -60), Vector3(0, -14, -60), 1.6, true)
	m.impact(Vector3(0, -18, -60), Vector3.UP, true)
