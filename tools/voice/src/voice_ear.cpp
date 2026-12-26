// Puente entre el juego y Vosk (reconocimiento de voz sin internet). Ver docs/voz.md.
//
// Una sola clase, `VoiceEar`: se le da un modelo, la lista de frases que valen y el sonido del
// micrófono, y devuelve lo que va entendiendo. No sabe nada del juego.
#include <gdextension_interface.h>
#include <vosk_api.h>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/string.hpp>

#include <string>
#include <vector>

#ifdef _WIN32
#include <windows.h>
#endif

using namespace godot;

// Vosk abre los archivos con la página de códigos de Windows: una carpeta con tildes en UTF-8 no la
// encontraría.
static std::string native_path(const String &p_path) {
#ifdef _WIN32
	const Char16String wide = p_path.utf16();
	const wchar_t *src = reinterpret_cast<const wchar_t *>(wide.get_data());
	const int size = WideCharToMultiByte(CP_ACP, 0, src, -1, nullptr, 0, nullptr, nullptr);
	std::string out(size > 0 ? size : 1, '\0');
	WideCharToMultiByte(CP_ACP, 0, src, -1, &out[0], size, nullptr, nullptr);
	out.resize(out.size() - 1);
	return out;
#else
	return std::string(p_path.utf8().get_data());
#endif
}

class VoiceEar : public RefCounted {
	GDCLASS(VoiceEar, RefCounted)

	VoskModel *model = nullptr;
	VoskRecognizer *recognizer = nullptr;
	std::vector<float> mono;

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("open", "model_dir"), &VoiceEar::open);
		ClassDB::bind_method(D_METHOD("set_phrases", "json", "rate"), &VoiceEar::set_phrases);
		ClassDB::bind_method(D_METHOD("feed", "frames"), &VoiceEar::feed);
		ClassDB::bind_method(D_METHOD("finish"), &VoiceEar::finish);
		ClassDB::bind_method(D_METHOD("reset"), &VoiceEar::reset);
	}

public:
	~VoiceEar() {
		if (recognizer) {
			vosk_recognizer_free(recognizer);
		}
		if (model) {
			vosk_model_free(model);
		}
	}

	// Carga el modelo (medio segundo largo: llamarlo desde otro hilo).
	bool open(const String &p_dir) {
		vosk_set_log_level(-1);
		model = vosk_model_new(native_path(p_dir).c_str());
		return model != nullptr;
	}

	// Frases que valen (lista JSON) y frecuencia del micrófono; Vosk la convierte a la suya.
	bool set_phrases(const String &p_json, double p_rate) {
		if (!model) {
			return false;
		}
		if (recognizer) {
			vosk_recognizer_free(recognizer);
		}
		recognizer = vosk_recognizer_new_grm(model, float(p_rate), p_json.utf8().get_data());
		if (recognizer) {
			vosk_recognizer_set_words(recognizer, 1);
		}
		return recognizer != nullptr;
	}

	// Un trozo de sonido tal como lo da AudioServer. Devuelve el JSON de Vosk: {"partial": ...}, o
	// {"text": ..., "result": [...]} si la frase ya ha acabado con un silencio.
	String feed(const PackedVector2Array &p_frames) {
		if (!recognizer || p_frames.is_empty()) {
			return String();
		}
		mono.resize(p_frames.size());
		const Vector2 *src = p_frames.ptr();
		for (size_t i = 0; i < mono.size(); i++) {
			mono[i] = (src[i].x + src[i].y) * 0.5f * 32767.0f;
		}
		const bool ended = vosk_recognizer_accept_waveform_f(recognizer, mono.data(), int(mono.size())) == 1;
		return String::utf8(ended ? vosk_recognizer_result(recognizer) : vosk_recognizer_partial_result(recognizer));
	}

	// Se acabó de hablar: lo entendido, con la confianza de cada palabra.
	String finish() {
		return recognizer ? String::utf8(vosk_recognizer_final_result(recognizer)) : String();
	}

	void reset() {
		if (recognizer) {
			vosk_recognizer_reset(recognizer);
		}
	}
};

static void initialize(ModuleInitializationLevel p_level) {
	if (p_level == MODULE_INITIALIZATION_LEVEL_SCENE) {
		GDREGISTER_CLASS(VoiceEar);
	}
}

static void terminate(ModuleInitializationLevel p_level) {}

extern "C" GDExtensionBool GDE_EXPORT voice_ear_init(GDExtensionInterfaceGetProcAddress p_get_proc_address,
		GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	GDExtensionBinding::InitObject init(p_get_proc_address, p_library, r_initialization);
	init.register_initializer(initialize);
	init.register_terminator(terminate);
	init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init.init();
}
