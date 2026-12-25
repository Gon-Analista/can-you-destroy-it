@tool
extends EditorPlugin
## Sella cada exportación con la fecha de su último commit (`build.json`). Con ella `Updates`
## sabe si lo publicado en Cloudflare es más nuevo que el juego instalado. No vale la de la
## exportación: una copia vieja exportada tarde parecería la más nueva. Si no hay git se usa ésa con
## `NO_GIT_MARGIN` de menos; como mucho, el juego baja al entrar unos pocos archivos que ya tenía.
## Sin sello (editor) no se actualiza.

## Segundos entre un commit y su exportación, de sobra.
const NO_GIT_MARGIN: int = 1800

var _stamper: Stamper


func _enter_tree() -> void:
	_stamper = Stamper.new()
	add_export_plugin(_stamper)


func _exit_tree() -> void:
	remove_export_plugin(_stamper)


class Stamper:
	extends EditorExportPlugin

	func _get_name() -> String:
		return "build_stamp"

	func _export_begin(
		_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int
	) -> void:
		var stamp: Dictionary = {"built": _commit_time()}
		add_file("res://" + "build.json", JSON.stringify(stamp).to_utf8_buffer(), false)

	func _commit_time() -> int:
		var output: Array = []
		var args: PackedStringArray = [
			"-C", ProjectSettings.globalize_path("res://"), "log", "-1", "--format=%ct"
		]
		if OS.execute("git", args, output) == 0 and str(output[0]).strip_edges().is_valid_int():
			return int(str(output[0]))
		return int(Time.get_unix_time_from_system()) - NO_GIT_MARGIN
