@tool
extends EditorPlugin
## Sella cada exportación con su fecha (`res://build.json`). Con ella `Updates` sabe si lo
## publicado en Cloudflare es más nuevo que el juego instalado. Sin sello (editor) no se actualiza.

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
		var stamp: Dictionary = {"built": int(Time.get_unix_time_from_system())}
		add_file("res://build.json", JSON.stringify(stamp).to_utf8_buffer(), false)
