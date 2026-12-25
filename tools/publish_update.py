#!/usr/bin/env python3
"""Prepara la carpeta que se sube a Cloudflare Pages para las actualizaciones automáticas.

Uso:
    godot --headless --path game --export-pack Linux /tmp/juego.zip
    python3 tools/publish_update.py /tmp/juego.zip build/updates

El .zip trae los mismos archivos que el .pck (iguales en Windows y Linux). Cada uno se guarda en
`f/<huella sha256>` y `manifest.json` dice qué huella tiene cada ruta: así el juego baja sólo lo
que ha cambiado. Lo lee `game/autoload/updates.gd`. Ver docs/actualizaciones.md.
"""
import hashlib
import json
import re
import shutil
import sys
import zipfile
from pathlib import Path

PROJECT = Path(__file__).resolve().parent.parent / "game" / "project.godot"
# Lo que no viaja: el sello es de cada exportación y project.binary se lee antes que el paquete
# (sus ajustes van en project_settings.cfg).
SKIP = {"build.json", "project.binary"}
# Límites de Cloudflare Pages en el plan gratuito.
MAX_FILE = 25 * 1024 * 1024
MAX_FILES = 20_000
HEADERS = """/f/*
  Cache-Control: public, max-age=31536000, immutable
/manifest.json
  Cache-Control: no-cache
"""


def engine_version() -> str:
    """Versión de Godot del proyecto ("4.7"), como la compara `Updates`."""
    match = re.search(r'config/features=PackedStringArray\("(\d+\.\d+)"', PROJECT.read_text("utf-8"))
    if not match:
        sys.exit("project.godot no dice la versión de Godot")
    return match.group(1)


def autoloads() -> list[str]:
    section = PROJECT.read_text("utf-8").split("[autoload]", 1)[1].split("\n[", 1)[0]
    return sorted(re.findall(r"^(\w+)=", section, re.M))


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    source, out = Path(sys.argv[1]), Path(sys.argv[2])
    if out.exists():
        shutil.rmtree(out)
    (out / "f").mkdir(parents=True)
    files: dict[str, str] = {}

    def add(path: str, data: bytes) -> None:
        if len(data) > MAX_FILE:
            sys.exit(f"{path} pasa de 25 MiB: Cloudflare Pages no lo admite")
        sha = hashlib.sha256(data).hexdigest()
        files[path] = sha
        (out / "f" / sha).write_bytes(data)

    with zipfile.ZipFile(source) as z:
        built = json.loads(z.read("build.json"))["built"]
        for name in z.namelist():
            if name not in SKIP and not name.endswith("/"):
                add(name, z.read(name))
    add("project_settings.cfg", PROJECT.read_bytes())
    blobs = len(set(files.values()))
    if blobs > MAX_FILES - 10:
        sys.exit(f"{blobs} archivos: Cloudflare Pages admite {MAX_FILES}")
    manifest = {"built": built, "engine": engine_version(), "autoloads": autoloads(), "files": files}
    (out / "manifest.json").write_text(json.dumps(manifest, separators=(",", ":")), "utf-8")
    (out / "_headers").write_text(HEADERS, "utf-8")
    # Sin 404.html, Pages contesta a lo que no existe con la portada.
    (out / "404.html").write_text("404\n", "utf-8")
    size = sum(f.stat().st_size for f in (out / "f").iterdir())
    print(f"{len(files)} rutas, {blobs} archivos, {size / 1e6:.0f} MB en {out}")


if __name__ == "__main__":
    main()
