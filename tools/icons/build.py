#!/usr/bin/env python3
"""Dibuja los iconos del juego: cada uno es una escultura 3D pequeña (`art.py`, con el taller `kit.py`).

    pip install numpy scipy pillow
    python3 tools/icons/build.py                       # todos -> game/ui/icons/art/*.png
    python3 tools/icons/build.py bag tower             # sólo esos
    python3 tools/icons/build.py --sheet /tmp/hoja.png # además, una hoja para mirarlos (grandes y a tamaño de juego)
"""
import argparse
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art import ICONS  # noqa: E402
from kit import Scene  # noqa: E402

OUT = Path(__file__).resolve().parents[2] / "game/ui/icons/art"
PX = 192


def draw(name):
    f, kw = ICONS[name]
    s = Scene()
    f(s)
    return name, (s.render(PX, **kw) * 255 + 0.5).astype(np.uint8)


def sheet(images, path, cols=8):
    cell, back = PX + 62, (29, 21, 69, 255)
    rows = -(-len(images) // cols)
    out = Image.new("RGBA", (cols * cell, rows * (PX + 22)), back)
    pen = ImageDraw.Draw(out)
    for i, (name, a) in enumerate(images.items()):
        x, y = i % cols * cell, i // cols * (PX + 22)
        im = Image.fromarray(a)
        out.alpha_composite(im, (x + 2, y + 2))
        for px, dy in ((48, 2), (24, 56), (16, 88)):
            out.alpha_composite(im.convert("RGBa").resize((px, px), Image.LANCZOS).convert("RGBA"), (x + PX + 6, y + dy))
        pen.text((x + 4, y + PX + 5), name, fill=(200, 200, 230))
    out.convert("RGB").save(path)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="*")
    ap.add_argument("--sheet", type=Path)
    ap.add_argument("--dry", action="store_true", help="sin guardar en el juego")
    args = ap.parse_args()
    with ProcessPoolExecutor() as pool:
        done = dict(pool.map(draw, args.names or list(ICONS)))
    if not args.dry:
        OUT.mkdir(parents=True, exist_ok=True)
        for n, a in done.items():
            # Se importan como `Image`: el juego los reduce al tamaño justo de pantalla (`GameIcons`).
            conf = OUT / f"{n}.png.import"
            if not conf.exists():
                conf.write_text('[remap]\n\nimporter="image"\ntype="Image"\n')
            Image.fromarray(a).save(OUT / f"{n}.png")
    if args.sheet:
        sheet(done, args.sheet)
