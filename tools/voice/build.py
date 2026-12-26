#!/usr/bin/env python3
"""Compila la carpeta de voz (reconocedor VoiceEar + Vosk + modelos de español e inglés) y, con --game, un juego de
prueba para Windows que ya la trae. Ver docs/voz.md.

Uso (Linux; necesita scons y, para Windows, g++-mingw-w64-x86-64-posix):
    python3 tools/voice/build.py windows build/voz          # sólo la carpeta
    python3 tools/voice/build.py windows build/voz --zip     # y voz-windows.zip al lado, lo que baja el juego
    python3 tools/voice/build.py windows build/prueba --game
"""
import hashlib
import re
import shutil
import subprocess
import sys
import tarfile
import urllib.request
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
CACHE = Path("/tmp/voice_build")
PYPI = "https://files.pythonhosted.org/packages/py3/v/vosk/"
URLS = {
    "godot-cpp.tgz": "https://codeload.github.com/godotengine/godot-cpp/tar.gz/10.0.0-rc1",
    "vosk_api.h": "https://raw.githubusercontent.com/alphacep/vosk-api/v0.3.45/src/vosk_api.h",
    "modelo-es.zip": "https://alphacephei.com/vosk/models/vosk-model-small-es-0.42.zip",
    "modelo-en.zip": "https://alphacephei.com/vosk/models/vosk-model-small-en-us-0.15.zip",
    "windows.whl": PYPI + "vosk-0.3.45-py3-none-win_amd64.whl",
    "linux.whl": PYPI + "vosk-0.3.45-py3-none-manylinux_2_12_x86_64.manylinux2010_x86_64.whl",
}
SCONS = {"windows": ["platform=windows", "use_mingw=yes"], "linux": ["platform=linux"]}
# La copia de prueba no toca la partida del jugador (empieza con una copia de ella), no se actualiza y
# tiene las seis Artes, sin recarga ni coste, y todos los elementos.
TEST_SETTINGS = """config/use_custom_user_dir=true
config/custom_user_dir_name="CanYouDestroyIt-PruebaVoz"
"""
TEST_SAVE = """

func _enter_tree() -> void:
	var old: String = OS.get_data_dir().path_join("Godot/app_userdata/Can you destroy it-")
	for file: String in ["save.json", "settings.cfg", "crystal_volume.bin"]:
		var mine: String = OS.get_user_data_dir().path_join(file)
		if not FileAccess.file_exists(mine) and FileAccess.file_exists(old.path_join(file)):
			DirAccess.copy_absolute(old.path_join(file), mine)
"""


def fetch(name: str) -> Path:
    path = CACHE / name
    if not path.exists():
        print("bajando", name)
        CACHE.mkdir(parents=True, exist_ok=True)
        part = path.with_suffix(".part")
        with urllib.request.urlopen(URLS[name], timeout=60) as src, part.open("wb") as dst:
            shutil.copyfileobj(src, dst)
        part.rename(path)
    return path


def build_pack(platform: str, out: Path) -> None:
    vosk = CACHE / platform
    cpp = CACHE / f"godot-cpp-{platform}"
    out.mkdir(parents=True, exist_ok=True)
    if not vosk.exists():
        with zipfile.ZipFile(fetch(platform + ".whl")) as z:
            z.extractall(vosk)
    libs = vosk / "vosk"
    shutil.copy(fetch("vosk_api.h"), libs)
    if not cpp.exists():
        with tarfile.open(fetch("godot-cpp.tgz")) as t:
            t.extractall(CACHE / "tmp", filter="data")
        next((CACHE / "tmp").iterdir()).rename(cpp)
    # Fuera del repo: scons deja sus archivos donde se ejecuta.
    work = CACHE / f"src-{platform}"
    shutil.rmtree(work, ignore_errors=True)
    shutil.copytree(HERE, work)
    subprocess.run(
        ["scons", "-j4", *SCONS[platform], "arch=x86_64", "target=template_release"]
        + [f"build_profile={work}/build_profile.json", f"godot_cpp={cpp}", f"vosk={libs}", f"out={out}"],
        cwd=work, check=True,
    )
    for lib in [*libs.glob("*.dll"), *libs.glob("*.so")]:
        shutil.copy(lib, out)
    shutil.copy(HERE / "voice_ear.gdextension", out)
    shutil.copy(HERE / "LICENCIAS.txt", out)
    for name in ("modelo-es", "modelo-en"):
        if not (out / name).exists():
            with zipfile.ZipFile(fetch(name + ".zip")) as z:
                z.extractall(out)
            (out / Path(URLS[name + ".zip"]).stem).rename(out / name)


def write_zip(platform: str, out: Path) -> None:
    path = out.parent / f"voz-{platform}.zip"
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        for file in sorted(p for p in out.rglob("*") if p.is_file()):
            z.write(file, file.relative_to(out).as_posix())
    print(path.name, path.stat().st_size, hashlib.sha256(path.read_bytes()).hexdigest())


def replace(path: Path, old: str, new: str) -> None:
    text = path.read_text("utf-8")
    assert old in text, f"{path}: falta {old}"
    path.write_text(text.replace(old, new, 1), "utf-8")


def build_game(platform: str, out: Path) -> None:
    game = CACHE / "game"
    shutil.rmtree(game, ignore_errors=True)
    shutil.copytree(ROOT / "game", game)
    project = game / "project.godot"
    text = re.sub(r'updates/url=".*"', 'updates/url=""', project.read_text("utf-8"))
    project.write_text(text.replace("[application]\n", "[application]\n\n" + TEST_SETTINGS, 1), "utf-8")
    with (game / "autoload/updates.gd").open("a", encoding="utf-8") as f:
        f.write(TEST_SAVE)
    replace(game / "spells/arts/spell_arts.gd", "free_cast: bool = false", "free_cast: bool = true")
    replace(game / "player/spell_caster.gd", 'return el.unlock_upgrade == &"" or', "return true or")
    replace(game / "autoload/settings.gd", "voice_cast: bool = false", "voice_cast: bool = true")
    preset, name = {
        "windows": ("Windows Desktop", "PruebaVoz.exe"),
        "linux": ("Linux", "PruebaVoz.x86_64"),
    }[platform]
    subprocess.run(["godot", "--headless", "--path", game, "--import"], check=True)
    subprocess.run(
        ["godot", "--headless", "--path", game, "--export-release", preset, out / name], check=True
    )


def main() -> None:
    platform, out = sys.argv[1], Path(sys.argv[2]).resolve()
    if "--game" in sys.argv:
        build_pack(platform, out / "voz")
        build_game(platform, out)
    else:
        build_pack(platform, out)
        if "--zip" in sys.argv:
            write_zip(platform, out)


if __name__ == "__main__":
    main()
