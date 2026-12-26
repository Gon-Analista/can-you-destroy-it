class_name NumberText
## Los números tal como se escriben en cada idioma: "2.500" y "0,08" en español, "2,500" y "0.08"
## en inglés (un "2.500" en inglés se lee "dos y medio").


## Coma decimal, salvo en inglés. `text`: un número con punto decimal, como los da Godot.
static func decimal(text: String) -> String:
	return text if _english() else text.replace(".", ",")


## Separador de millares.
static func thousands() -> String:
	return "," if _english() else "."


static func _english() -> bool:
	return TranslationServer.get_locale().begins_with("en")
