#!/usr/bin/env python3
"""Dibuja el retrato del mago del HUD: game/ui/rank/wizard_portrait.png (40 x 40).

Uso: python3 tools/make_wizard_portrait.py [--preview RUTA]

El PNG no lleva colores finales sino claves: el rojo dice el material y el verde el tono (0 oscuro a
4 claro). El juego (`WizardPortrait`) lo pinta con los colores de cada rango. La cara queda en
sombra bajo el sombrero: los ojos los dibuja el juego, porque parpadean y cambian de color.
Determinista y sin suavizado: cada píxel sale entero.
"""
import argparse
import math
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "game" / "ui" / "rank" / "wizard_portrait.png"
N = 40
STEP = 40  # separación entre claves en cada canal
OUTLINE, CLOTH, LINING, GOLD, GEM, FACE, HAIR = range(1, 8)


def mask(draw_fn):
    im = Image.new("1", (N, N))
    draw_fn(ImageDraw.Draw(im))
    return {(x, y) for y in range(N) for x in range(N) if im.getpixel((x, y))}


def clamp(v):
    return max(0, min(4, v))


def build():
    px = {}

    def put(points, mat, shade):
        for p in points:
            px[p] = (mat, clamp(shade(*p)))

    # Hombros y capa: caen desde el cuello, con pliegues.
    cape = mask(lambda d: d.polygon([(12, 27), (28, 27), (35, 32), (38, 40), (1, 40), (4, 32)], fill=1))

    def cape_shade(x, y):
        s = 3 if x < 12 else (2 if x < 24 else 1)
        if (x * 2 - y) % 11 in (0, 1) and y > 31:
            s -= 1
        if y <= 30 and x < 20:
            s += 1
        return s

    put(cape, CLOTH, cape_shade)
    # Forro del cuello alto, por detrás de la cara.
    put(mask(lambda d: d.polygon([(8, 20), (32, 20), (30, 32), (20, 37), (10, 32)], fill=1)), LINING,
        lambda x, y: 2 if x < 20 else 1)
    # Cara en sombra: sólo se adivina la barbilla.
    put(mask(lambda d: d.polygon([(12, 17), (28, 17), (28, 26), (24, 31), (16, 31), (12, 26)], fill=1)),
        FACE, lambda x, y: 0 if y < 26 or x > 22 else 1)
    # Mechones a los lados.
    left = mask(lambda d: d.polygon([(9, 18), (13, 18), (13, 24), (12, 29), (9, 32), (8, 25)], fill=1))
    right = mask(lambda d: d.polygon([(27, 18), (31, 18), (32, 25), (31, 32), (28, 29), (27, 24)], fill=1))
    put(left, HAIR, lambda x, y: 3 if x < 11 else 2)
    put(right, HAIR, lambda x, y: 2 if x < 29 else 1)
    # Bordes dorados de la capa y broche.
    for i in range(9):
        put({(11 + i, 30 + i), (12 + i, 30 + i)}, GOLD, lambda x, y: 3)
        put({(28 - i, 30 + i), (27 - i, 30 + i)}, GOLD, lambda x, y: 2)
    put(mask(lambda d: d.ellipse([16, 32, 23, 39], fill=1)), GOLD, lambda x, y: 4 if x + y < 53 else 2)
    put(mask(lambda d: d.ellipse([18, 34, 21, 37], fill=1)), GEM, lambda x, y: 4 if (x, y) == (18, 35) else 2)

    # Sombrero: copa que se tuerce hacia la derecha.
    crown = mask(lambda d: d.polygon(
        [(9, 15), (12, 9), (16, 4), (21, 1), (27, 1), (33, 4), (35, 8), (31, 7), (27, 7), (28, 11), (31, 15)],
        fill=1))

    def crown_shade(x, y):
        mid = 20 + (15 - y) * 0.35
        s = 4 if x < mid - 6 else 3 if x < mid - 2 else 2 if x < mid + 4 else 1
        if abs((x - 13) - (13 - y) * 1.4) < 1.0 or (x > 25 and y == 6):
            s -= 1  # arrugas
        return s

    put(crown, CLOTH, crown_shade)
    # Cinta con su gema.
    band = {(x, y) for (x, y) in crown if 11.5 <= y - 0.035 * (x - 20) ** 2 * -1 < 15 and y >= 11}
    put(band, GOLD, lambda x, y: (3 if x < 19 else 2) + (1 if y == 12 else 0) - (1 if y >= 14 else 0))
    put(mask(lambda d: d.polygon([(20, 9), (23, 12), (20, 16), (17, 12)], fill=1)), GOLD,
        lambda x, y: 4 if x < 20 else 2)
    put(mask(lambda d: d.polygon([(20, 11), (22, 12), (20, 14), (18, 12)], fill=1)), GEM,
        lambda x, y: 4 if (x, y) in ((19, 12), (20, 11)) else 2 if y < 14 else 1)
    # Ala ancha, combada: sube en las puntas.
    brim = set()
    for x in range(1, 39):
        k = (x - 19.5) / 19.0
        top = 15.5 - 1.5 * k * k + 1.2 * math.cos(k * math.pi) * 0.4
        thick = 4.6 * math.sqrt(max(0.0, 1 - k * k)) + 0.8
        for y in range(round(top), round(top + thick) + 1):
            brim.add((x, y))
    put(brim, CLOTH, lambda x, y: 0)
    for x in range(1, 39):
        ys = sorted(y for (bx, y) in brim if bx == x)
        for i, y in enumerate(ys):
            last = i == len(ys) - 1
            s = 4 if i == 0 and x < 24 else 3 if i <= 1 else 2 if not last else 0
            if x > 26:
                s -= 1
            px[(x, y)] = (GOLD, 3 if x < 22 else 2) if last and 3 < x < 36 else (CLOTH, clamp(s))
    # Sombra del ala sobre la cara.
    for x in range(12, 29):
        for y in range(18, 24):
            if px.get((x, y), (0,))[0] in (FACE, HAIR):
                px[(x, y)] = (px[(x, y)][0], 0)
    # Contorno oscuro de un píxel alrededor de todo.
    solid = set(px)
    for (x, y) in solid:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + dx, y + dy)
            if q not in solid and 0 <= q[0] < N and 0 <= q[1] < N:
                px[q] = (OUTLINE, 0)
    return px


PREVIEW = {OUTLINE: ["#14183a"] * 5, CLOTH: ["#1c1546", "#2c2168", "#43318f", "#6249b8", "#8f73e0"],
           LINING: ["#2a0f3c", "#3f1650", "#5a2168", "#7a3080", "#a04a9c"],
           GOLD: ["#6b4310", "#9c6a1c", "#d8a23a", "#ffd27a", "#fff1b8"],
           GEM: ["#123a7a", "#1f63b4", "#2f97e3", "#7fe7ff", "#ffffff"],
           FACE: ["#120f2e", "#2a1c3e", "#6d4350", "#b0705c", "#e8a886"],
           HAIR: ["#1a1430", "#5a5f8c", "#8f97c4", "#c9d3f0", "#ffffff"]}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", help="además, guarda aquí una vista en color x10")
    args = ap.parse_args()
    px = build()
    im = Image.new("RGBA", (N, N))
    for p, (mat, tone) in px.items():
        im.putpixel(p, (mat * STEP - STEP // 2, tone * STEP + STEP // 2, 0, 255))
    im.save(OUT)
    if args.preview:
        pv = Image.new("RGB", (N, N), "#2a4b86")
        for p, (mat, tone) in px.items():
            pv.putpixel(p, tuple(int(PREVIEW[mat][tone][i:i + 2], 16) for i in (1, 3, 5)))
        for x, y in ((15, 23), (16, 23), (23, 23), (24, 23), (15, 22), (24, 22), (16, 22), (23, 22)):
            pv.putpixel((x, y), (201, 246, 255))
        pv.resize((N * 14, N * 14), 0).save(args.preview)


if __name__ == "__main__":
    main()
