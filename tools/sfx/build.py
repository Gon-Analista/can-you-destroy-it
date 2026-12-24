#!/usr/bin/env python3
"""Fabrica todos los efectos de sonido del juego a partir de grabaciones reales (CC0).

    pip install numpy scipy soundfile        # y ffmpeg en el sistema
    python3 tools/sfx/sources.py             # baja las grabaciones (una vez)
    python3 tools/sfx/build.py               # todo -> game/audio/sfx
    python3 tools/sfx/build.py --only 'charge_meteor|quake' --out /tmp/prueba
    python3 tools/sfx/build.py --list

Los archivos `<nombre>_b.ogg`, `_c`... son otras tomas del mismo sonido: `AudioDirector` las
descubre solo y nunca repite la misma dos veces seguidas. Cada toma tiene su semilla (su nombre),
así que volver a ejecutar da lo mismo. La sonoridad sale de `levels.json` (la mezcla del juego).
"""
import argparse
import json
import re
import subprocess
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfiltfilt

import kit
import spells
import world

HERE = Path(__file__).resolve().parent
OUT = HERE.parent.parent / "game" / "audio" / "sfx"
LEVELS = json.loads((HERE / "levels.json").read_text())


def all_jobs():
    jobs = {}
    for name, fn, opt in spells.jobs() + world.jobs():
        assert name not in jobs, name
        jobs[name] = (fn, opt)
    return jobs


def target(name, opt):
    """Sonoridad que debe tener: la suya, la de su primera toma o la de su grupo."""
    base = re.sub(r"_[b-h]$", "", name)
    key = opt.get("lvl", base)
    if key not in LEVELS:
        key = key.split("_")[0] + "_default" if key.startswith(("cast_", "impact_")) else key
    return LEVELS[key] + opt.get("up", 0.0)


def trim(x):
    """Quita el silencio del final (deja un fundido corto)."""
    e = np.abs(x).max(1)
    loud = np.nonzero(e > 10 ** (-62 / 20) * e.max())[0]
    n = min(len(x), loud[-1] + 1) if len(loud) else len(x)
    return kit.fade(x[:n], 0, min(0.05, n / kit.SR / 4))


def tame(x, most=1.0):
    """Los graves (<110 Hz) no pasan de `most` dB sobre el resto: así el golpe también se oye en
    unos altavoces de portátil y no se come el volumen de todo lo demás."""
    low = sosfiltfilt(butter(2, 110, fs=kit.SR, output="sos"), x, axis=0)  # fase cero: se restan limpios
    rest = x - low
    n = min(len(x), int(0.4 * kit.SR))
    a, b = (np.sqrt((y[:n] ** 2).mean()) + 1e-9 for y in (low, rest))
    a, b = max(a, np.sqrt((low**2).mean())), max(b, np.sqrt((rest**2).mean()))
    return rest + low * min(1.0, b * kit.db(most) / a)


def render(name):
    fn, opt = JOBS[name]
    x = kit.st(fn(kit.rng_for(name)))
    looped = name.endswith("_loop")
    if not np.isfinite(x).all() or np.abs(x).max() < 1e-6:
        raise SystemExit(f"{name}: sonido vacío o roto")
    if not looped:
        x = trim(x)
    if opt.get("mono"):
        x = np.repeat(x.mean(1, keepdims=True), 2, 1)
    if not opt.get("sub"):
        x = tame(x)
    x = x * kit.db(target(name, opt) - kit.loudness(x))
    x = kit.limit(x, -1.0)
    ch = 1 if opt.get("mono") else 2
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(kit.SR), "-ac", str(ch), "-i", "-",
         "-c:a", "libvorbis", "-q:a", str(opt.get("q", 4)), "-fflags", "+bitexact", "-flags:a", "+bitexact",
         "-map_metadata", "-1", str(DEST / f"{name}.ogg")],
        input=x[:, :ch].astype("<f4").tobytes(), check=True)
    return name


def _start(dest):
    global DEST
    DEST = dest


JOBS = all_jobs()

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--out", type=Path, default=OUT)
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--jobs", type=int, default=4)
    a = ap.parse_args()
    names = [n for n in JOBS if re.search(a.only, n)]
    if a.list:
        print("\n".join(names))
        raise SystemExit
    a.out.mkdir(parents=True, exist_ok=True)
    kit.tuning()
    names.sort()  # los del mismo hechizo juntos: comparten grabaciones en memoria
    with Pool(a.jobs, _start, (a.out,)) as pool:
        for i, n in enumerate(pool.imap_unordered(render, names, chunksize=6), 1):
            if i % 50 == 0 or i == len(names):
                print(f"{i}/{len(names)}")
