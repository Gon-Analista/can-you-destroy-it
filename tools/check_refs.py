#!/usr/bin/env python3
"""Comprueba que todo `res://archivo.ext` que se nombra en game/ está en el commit.

El servicio que compila el .exe para itch.io (Parzel) rechaza el commit si falta alguno, aunque el
juego lo cree al exportar o esté en un comentario. Esos archivos se nombran sin escribir la ruta
entera: "res://" + "build.json".

Uso:
    python3 tools/check_refs.py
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
    if missing:
        sys.exit(1)
    print("check_refs: OK")


if __name__ == "__main__":
    main()
