extends SceneTree
## Capturas fijas de todo el mapa (casas, muebles, estaciones, bosque...) para comparar modelos.
## xvfb-run godot --path game --script res://tests/tools/map_shots.gd -- --autoplay --no-cast
##   --backdrop --no-ambient-critters --out=/tmp/mapa [--only=casucha,cama,...]
##   [--time=0.42] [--style=pixel]
## Cada vista: dónde está el ojo, a dónde mira y desde qué estación se miden los dos puntos
## (en local de la estación, para que valga aunque se muevan en `WorldLayout`).

const VIEWS: Dictionary[String, Array] = {
	"casucha": [&"hut", Vector3(-6.0, 1.9, -8.5), Vector3(0.0, 2.6, 0.0)],
	"casucha_lado": [&"hut", Vector3(8.0, 1.7, -3.0), Vector3(0.0, 2.4, 0.0)],
	"dentro_fondo": [&"hut", Vector3(0.3, 1.75, -1.7), Vector3(0.1, 0.9, 2.0)],
	"dentro_mesa": [&"hut", Vector3(-1.2, 1.7, 1.0), Vector3(1.6, 0.95, -0.9)],
	"dentro_cama": [&"hut", Vector3(1.3, 1.7, -0.9), Vector3(-1.6, 0.6, 0.9)],
	"santuario": [&"sanctum", Vector3(-7.5, 1.9, -4.5), Vector3(0.0, 2.6, 0.0)],
	"santuario_dentro": [&"sanctum", Vector3(0.9, 2.1, -2.3), Vector3(-0.2, 1.3, 1.5)],
	"santuario_muebles": [&"sanctum", Vector3(1.2, 2.1, -1.2), Vector3(-1.4, 1.2, 2.0)],
	"trofeos": [&"sanctum", Vector3(-6.0, 1.9, -5.5), Vector3(-4.0, 1.4, -0.5)],
	"espejo": [&"mirror", Vector3(1.2, 1.8, 4.6), Vector3(0.0, 1.9, 0.0)],
	"runas": [&"runes", Vector3(0.9, 1.9, 3.0), Vector3(0.0, 1.2, 0.0)],
	"pilon": [&"pylon", Vector3(5.6, 1.9, -9.5), Vector3(4.2, 2.6, 0.0)],
	"tragon": [&"pylon", Vector3(14.3, 1.9, -5.2), Vector3(7.9, 2.0, 0.2)],
	"estaciones": [&"hut", Vector3(0.5, 1.75, -4.5), Vector3(-10.5, 2.0, -15.0)],
	"estaciones_lado": [&"world", Vector3(-3.0, 1.75, 85.5), Vector3(-13.5, 1.8, 93.0)],
	"tubo": [&"pylon", Vector3(4.6, 2.2, 9.5), Vector3(4.4, 1.6, 0.0)],
	"nido": [&"nest", Vector3(4.0, 1.8, -4.2), Vector3(0.0, 2.0, 0.0)],
	"farol": [&"hut", Vector3(-1.0, 1.5, -8.0), Vector3(3.0, 0.7, -14.0)],
	"hierba": [&"world", Vector3(31.0, 1.5, 98.0), Vector3(36.0, 0.0, 104.0)],
	"rocas": [&"world", Vector3(-37.0, 1.7, 88.0), Vector3(-45.0, 0.0, 78.0)],
	"bosque": [&"world", Vector3(66.0, 2.2, 62.0), Vector3(100.0, 5.0, 85.0)],
	"aldea": [&"world", Vector3(-104.0, 7.0, -78.0), Vector3(-85.0, 5.0, -105.0)],
	"aldea_lejos": [&"world", Vector3(-88.0, 2.0, 20.0), Vector3(-130.0, 6.0, -30.0)],
	"castillo": [&"world", Vector3(62.0, 45.0, -140.0), Vector3(85.0, 68.0, -215.0)],
	"sierra": [&"world", Vector3(-30.0, 12.0, 125.0), Vector3(-200.0, 55.0, 300.0)],
	"brotes": [&"world", Vector3(-30.0, 1.7, 84.0), Vector3(-34.0, 1.0, 66.0)],
	"flores": [&"world", Vector3(-31.0, 1.5, 86.0), Vector3(-26.0, 0.0, 92.0)],
	"claro": [&"hut", Vector3(-6.0, 1.9, -1.0), Vector3(8.0, 6.0, -30.0)],
	"aire": [&"world", Vector3(-10.0, 30.0, 150.0), Vector3(10.0, 0.0, 70.0)],
}


func _initialize() -> void:
	_run()


func _arg(name: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _station(id: StringName) -> Transform3D:
	var at := Vector3.ZERO
	var yaw: float = 0.0
	match id:
		&"hut":
			at = WorldLayout.HUT
		&"sanctum":
			at = WorldLayout.SANCTUM
			yaw = deg_to_rad(WorldLayout.SANCTUM_YAW_DEG)
		&"mirror":
			at = WorldLayout.ARCHMAGE_MIRROR
			yaw = deg_to_rad(WorldLayout.ARCHMAGE_MIRROR_YAW_DEG)
		&"runes":
			at = WorldLayout.RUNE_TABLE
			yaw = deg_to_rad(WorldLayout.RUNE_TABLE_YAW_DEG)
		&"pylon":
			at = WorldLayout.PYLON
			yaw = WorldLayout.pylon_yaw()
		&"nest":
			at = WorldLayout.FAMILIAR_NEST
	at.y = 0.0
	return Transform3D(Basis(Vector3.UP, yaw), at)


func _run() -> void:
	var out: String = _arg("out", "/tmp/mapa")
	DirAccess.make_dir_recursive_absolute(out)
	var only: PackedStringArray = _arg("only", "").split(",", false)
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i: int in 100:
		await process_frame
	var dn: Node = get_first_node_in_group(&"day_night")
	dn.set(&"day_length_sec", 1.0e9)
	dn.set(&"time_of_day", float(_arg("time", "0.42")))
	if _arg("style", "pintado") == "pixel":
		RenderingServer.global_shader_parameter_set(&"art_style", 0.0)
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	player.set_physics_process(false)
	var head: Node3D = player.get_node(^"Head")
	var nest: Node3D = main.find_child("FamiliarNest", true, false) as Node3D
	if nest:
		nest.call(&"show_now")
	# Todo a la vista sin comprar nada (con niveles saldrían hechizos y familiares por medio).
	var props: Dictionary = get_first_node_in_group(&"sanctum").get(&"_props")
	for prop: Node3D in props.values():
		prop.visible = true
	for id: String in ["Autocast", "Vortex", "FacetBreak"]:
		(main.find_child(id, true, false) as Node3D).visible = true
	for vn: String in VIEWS:
		if not only.is_empty() and not only.has(vn):
			continue
		var v: Array = VIEWS[vn]
		var id: StringName = v[0]
		var xf: Transform3D = _station(id)
		var eye_local: Vector3 = v[1]
		var aim_local: Vector3 = v[2]
		var eye: Vector3 = xf * eye_local
		var aim: Vector3 = xf * aim_local
		eye.y += Valley.ground_height(eye.x, eye.z)
		var d: Vector3 = aim - eye
		player.rotation = Vector3(0.0, atan2(-d.x, -d.z), 0.0)
		head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
		player.global_position += eye - head.global_position
		for i: int in 8:
			await process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [out, vn])
		print("captura ", vn)
	if only.is_empty() or only.has("esquirlas"):
		await _shards(player, "%s/esquirlas.png" % out)
	if only.is_empty() or only.has("geoda"):
		main.call(&"debug_geode")
		await _still("%s/geoda.png" % out, 40)
	# Al final: deja el cristal casi sin nada.
	if only.is_empty() or only.has("nucleo"):
		get_first_node_in_group(&"ending_director").call(&"debug_core")
		await _still("%s/nucleo.png" % out, 160)
	quit()


## Espera `frames` fotogramas y guarda la pantalla.
func _still(path: String, frames: int) -> void:
	for i: int in frames:
		await process_frame
	root.get_texture().get_image().save_png(path)
	print("captura ", path.get_file().get_basename())


## Una fila con todos los fragmentos sueltos, delante del jugador y a la altura de los ojos.
func _shards(player: Node3D, path: String) -> void:
	var row := Node3D.new()
	player.get_parent().add_child(row)
	var cam: Camera3D = player.get_viewport().get_camera_3d()
	row.global_transform = cam.global_transform.translated_local(Vector3(0.0, 0.0, -4.5))
	var m := ShaderMaterial.new()
	m.shader = load("res://crystal/shard.gdshader") as Shader
	var types: Array[ShardType] = (load("res://crystal/shard_pool.gd") as GDScript).get(
		&"ALL_TYPES"
	)
	for t: int in types.size():
		for k: int in CrystalClusterBuilder.VARIANTS:
			var mi := MeshInstance3D.new()
			mi.mesh = CrystalClusterBuilder.build_shard_mesh(types[t], k)
			mi.material_override = m
			row.add_child(mi)
			mi.position = Vector3((float(t) - 2.5) * 1.15, (1.0 - float(k)) * 1.2, 0.0)
	await _still(path, 8)
