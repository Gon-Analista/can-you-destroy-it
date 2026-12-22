extends SceneTree
## Capturas de cerca de los bichos y los familiares, siempre iguales, para comparar modelos.
## xvfb-run godot --path game --script res://tests/tools/creature_shots.gd -- --autoplay --no-cast
##   --backdrop --no-ambient-critters --out=/tmp/bichos [--only=grupo,gelatin,...,buhos,valle]
##   [--style=pixel]
## "grupo": los cinco en fila; cada especie: de frente, de lado y por detrás; "buhos": los dos
## familiares posados y volando; "anim" (sólo si se pide): 60 fotogramas a 15 fps con gestos, un
## susto y el reventón de los cinco; "valle": las estaciones, para ver qué desentona.

const SPOT := Vector3(-24.0, 0.0, 88.0)
const SPECIES: PackedStringArray = ["gelatin", "dienton", "pelusin", "babosin", "ciclope"]
const TURNS: Dictionary[String, float] = {"frente": 25.0, "lado": 90.0, "detras": 205.0}
## Estaciones: dónde ponerse y hacia dónde mirar (giro e inclinación en grados).
const VALLEY: Dictionary[String, PackedFloat32Array] = {
	"nido": [-5.5, 78.5, 135.0, 5.0],
	"trituradora": [-7.5, 69.5, 170.0, 2.0],
	"santuario": [14.0, 69.0, -115.0, 4.0],
	"casucha": [-5.0, 82.0, -155.0, 4.0],
	"aldea": [60.0, 60.0, -120.0, 3.0],
	"runas": [10.5, 77.0, -102.0, -4.0],
}

var _out: String
var _player: Node3D
var _head: Node3D


func _initialize() -> void:
	_run()


func _arg(name: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _run() -> void:
	_out = _arg("out", "/tmp/bichos")
	DirAccess.make_dir_recursive_absolute(_out)
	var only: PackedStringArray = _arg("only", "").split(",", false)
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i: int in 160:
		await process_frame
	get_first_node_in_group(&"day_night").set(&"day_length_sec", 1.0e9)
	get_first_node_in_group(&"day_night").set(&"time_of_day", float(_arg("time", "0.42")))
	if _arg("style", "pintado") == "pixel":
		RenderingServer.global_shader_parameter_set(&"art_style", 0.0)
	_player = main.get_node(^"WorldView/WorldViewport/Player")
	_player.set_physics_process(false)
	_head = _player.get_node(^"Head")
	var herd: Node = get_first_node_in_group(&"critter_herd")
	herd.set_process(false)
	var all: Array[Node3D] = []
	for c: Node3D in herd.call(&"critters"):
		all.append(c)
	if only.is_empty() or only.has("grupo"):
		_look(SPOT + Vector3(0.0, 0.0, 4.2), 0.0, -9.0)
		for i: int in SPECIES.size():
			_place(
				herd, all[i], SPECIES[i], SPOT + Vector3((float(i) - 2.0) * 1.35, 0.0, 0.0), 12.0
			)
		await _shot("grupo")
	if only.has("anim"):
		await _anim(herd, all)
	for id: String in SPECIES:
		if not only.is_empty() and not only.has(id):
			continue
		for c: Node3D in all:
			c.call(&"hide_now")
		_look(SPOT + Vector3(0.0, 0.0, 2.9), 0.0, -14.0)
		var k: int = 0
		for turn: String in TURNS:
			_place(herd, all[k], id, SPOT + Vector3((float(k) - 1.0) * 1.5, 0.0, 0.0), TURNS[turn])
			k += 1
		await _shot(id)
	for c: Node3D in all:
		c.call(&"hide_now")
	if only.is_empty() or only.has("buhos"):
		await _owls()
	if only.is_empty() or only.has("valle"):
		for v: String in VALLEY:
			var d: PackedFloat32Array = VALLEY[v]
			_look(Vector3(d[0], 0.0, d[1]), d[2], d[3])
			await _shot("valle_" + v)
	quit(0)


## Coloca un bicho quieto, girado `turn` grados desde la cara al mago.
func _place(herd: Node, c: Node3D, id: String, at: Vector3, turn: float) -> void:
	c.call(&"spawn", herd.call(&"_species_by_id", StringName(id)), at, false, _player.position)
	var eye: Vector3 = _head.global_position
	for i: int in 30:
		c.call(&"tick", 0.02, eye, _player.position)
	c.set(&"_blink", 0.0)
	c.set(&"_blink_force", 0.0)
	c.rotation.y = PI + deg_to_rad(turn)
	for i: int in 30:
		c.call(&"_tick_blink", 0.02)
		c.set(&"_blink_t", 9.0)
		c.call(&"_tick_eyes", 0.02, eye)


func _anim(herd: Node, all: Array[Node3D]) -> void:
	_look(SPOT + Vector3(0.0, 0.0, 4.2), 0.0, -9.0)
	for i: int in SPECIES.size():
		var at: Vector3 = SPOT + Vector3((float(i) - 2.0) * 1.35, 0.0, 0.0)
		_place(herd, all[i], SPECIES[i], at, 12.0)
		all[i].call(&"force_emote", [2, 0, 3, 2, 2][i])
	DirAccess.make_dir_recursive_absolute(_out + "/anim")
	for k: int in 60:
		for i: int in SPECIES.size():
			var c: Node3D = all[i]
			if k == 26:
				c.call(&"startle", c.global_position + Vector3(0.0, 0.0, 3.0))
			elif k == 36:
				# Baba, fuego, hielo, rayo y tierra.
				c.call(&"doom", i, 0.0, false, false, Vector3.UP)
			for step: int in 4:
				if VariantCast.to_int(c.get(&"state")) != 0:
					c.call(&"tick", 1.0 / 60.0, _head.global_position, _player.position)
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("%s/anim/%03d.png" % [_out, k])


func _owls() -> void:
	var flock: Node = get_first_node_in_group(&"familiar_flock")
	flock.set_process(false)
	_look(SPOT + Vector3(0.0, 0.0, 2.9), 0.0, 0.0)
	var k: int = 0
	var eye: float = _head.global_position.y
	for f: Node3D in flock.call(&"familiars"):
		var slot: int = f.get(&"slot")
		if slot > 1:
			continue
		f.visible = true
		f.set_process(false)
		f.global_position = Vector3(SPOT.x + (float(k) - 1.5) * 1.25, eye, SPOT.z)
		f.rotation = Vector3.ZERO
		# Posado de frente (slot 0) y con las alas abiertas de lado (slot 1).
		f.set(&"state", 1 if slot == 0 else 2)
		f.call(&"_update_pose", 0.05)
		f.rotation.y = PI + deg_to_rad(20.0 if slot == 0 else 130.0)
		k += 1
	await _shot("buhos")
	for f: Node3D in flock.call(&"familiars"):
		f.visible = false


func _look(p: Vector3, yaw: float, pitch: float) -> void:
	_player.global_position = Vector3(p.x, Valley.ground_height(p.x, p.z) + 0.05, p.z)
	_player.rotation.y = deg_to_rad(yaw)
	_head.rotation.x = deg_to_rad(pitch)


func _shot(tag: String) -> void:
	for i: int in 8:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, tag])
	print("shot ", tag)
