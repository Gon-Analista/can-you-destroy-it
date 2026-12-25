#!/usr/bin/env python3
"""Comprueba lo que se sabe que rechaza Parzel, el servicio que compila el .exe para itch.io:

- nombrar en game/ un `res://archivo.ext` que no está en el commit, aunque el juego lo cree después o
  sea un comentario (se nombra sin escribir la ruta entera: "res://" + "archivo.cfg");
- tener plugins del editor activados.

Uso:
    python3 tools/check_parzel.py
"""
import re
import subprocess
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parent.parent / "game"
TEXT = {".gd", ".tscn", ".tres", ".godot", ".cfg", ".gdshader", ".gdshaderinc"}
REF = re.compile(r"res://([\w\-./ ]+?\.\w+)\b")


def main() -> None:
    listed = subprocess.run(
        ["git", "ls-files", "-z"], cwd=GAME, capture_output=True, check=True, text=True
    )
    tracked = set(listed.stdout.split("\0")) - {""}
    missing: dict[str, set[str]] = {}
    for name in sorted(tracked):
        path = GAME / name
        if path.suffix not in TEXT or not path.exists():
            continue
        for ref in REF.findall(path.read_text("utf-8")):
            if ref not in tracked and not ref.startswith(".godot/"):
                missing.setdefault(ref, set()).add(name)
    for ref, users in missing.items():
        print(f"res://{ref} no está en el commit (lo nombra {', '.join(sorted(users))})")
    plugins = "[editor_plugins]" in (GAME / "project.godot").read_text("utf-8")
    if plugins:
        print("project.godot activa plugins del editor")
    if missing or plugins:
        sys.exit(1)
    print("check_parzel: OK")


if __name__ == "__main__":
    main()
