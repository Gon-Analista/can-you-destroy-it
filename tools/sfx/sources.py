"""Grabaciones de partida (todas CC0): se bajan una vez de npm, con versión y huella fijas.

    python3 tools/sfx/sources.py        # las deja en ~/.cache/cydi_sfx (o en $CYDI_SFX_SOURCES)

No se guardan en el repo (pesan 480 MB). `find("oga/thunder-1")` da la ruta de cada una.
"""
import base64
import hashlib
import io
import json
import os
import tarfile
import urllib.request
from functools import lru_cache
from pathlib import Path

ROOT = Path(os.environ.get("CYDI_SFX_SOURCES", Path.home() / ".cache" / "cydi_sfx"))
LOCK = Path(__file__).with_name("sources.lock.json")

# prefijo: (paquete, carpeta dentro del paquete)
PACKS = {
    "oga": ("game-sound-effects", "public/sounds/opengameart"),
    "fsd": ("game-sound-effects", "public/sounds/freesound"),
    "hit": ("game-sound-effects", "public/sounds/impact-sounds"),
    "sci": ("game-sound-effects", "public/sounds/sci-fi-sounds"),
    "rpg": ("game-sound-effects", "public/sounds/rpg-audio"),
    "itf": ("game-sound-effects", "public/sounds/interface-sounds"),
    "dig": ("game-sound-effects", "public/sounds/digital-audio"),
    "csn": ("game-sound-effects", "public/sounds/casino-audio"),
    "uia": ("game-sound-effects", "public/sounds/ui-audio"),
    "sp": ("supersonic-scsynth-samples", "samples"),
    "kit": ("@fastmotion/sfx", "sounds"),
    "bb": ("media-cut-workbench-sounds-sfx", "audio"),
    "vs1": ("@minicut/music-samples-1", ""),
    "vs2": ("@minicut/music-samples-2", ""),
}
AUDIO = {".mp3", ".flac", ".wav", ".ogg"}


def _dir(package: str) -> Path:
    return ROOT / package.replace("/", "_").replace("@", "_")


def fetch() -> None:
    lock = json.loads(LOCK.read_text())
    for package, info in lock.items():
        dest = _dir(package)
        if (dest / ".ok").exists():
            continue
        print("bajando", package, info["version"])
        data = urllib.request.urlopen(info["tarball"]).read()
        algo, want = info["integrity"].split("-", 1)
        got = base64.b64encode(hashlib.new(algo, data).digest()).decode()
        if got != want:
            raise SystemExit(f"{package}: la huella no coincide")
        dest.mkdir(parents=True, exist_ok=True)
        with tarfile.open(fileobj=io.BytesIO(data)) as tar:
            tar.extractall(dest, filter="data")
        (dest / ".ok").touch()


@lru_cache(None)
def index() -> dict[str, Path]:
    out: dict[str, Path] = {}
    for prefix, (package, sub) in PACKS.items():
        base = _dir(package) / "package" / sub
        for p in sorted(base.rglob("*")):
            if p.suffix.lower() in AUDIO:
                out[f"{prefix}/{p.stem}"] = p
    return out


def find(name: str) -> Path:
    try:
        return index()[name]
    except KeyError:
        raise KeyError(f"no hay grabación '{name}' (¿falta ejecutar tools/sfx/sources.py?)") from None


if __name__ == "__main__":
    fetch()
    print(len(index()), "grabaciones en", ROOT)
