#!/usr/bin/env python3
"""Dibuja la hoja del pergamino de DOOM (pixel art) -> game/ending/doom/doom_sheet.png.

El rojo puro del dibujo lo hace brillar `doom_sheet.gdshader`. Las letras ("DOOM", "NO USAR") las
pone el juego encima, para que se traduzcan.

Uso:
    python3 tools/make_doom_scroll.py
"""
import math
import random
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "game" / "ending" / "doom" / "doom_sheet.png"
W, H = 72, 112
PAPER = [(58, 36, 40), (92, 60, 52), (138, 98, 72), (176, 134, 94), (204, 166, 118)]
INK = (34, 14, 24)
RED = (214, 22, 34)
SKULL = [
    "...#######...",
    "..#########..",
    ".###########.",
    ".###########.",
    ".##...#...##.",
    ".#....#....#.",
    ".#....#....#.",
    ".##..###..##.",
    "..####.####..",
    "...###.###...",
    "...#######...",
    "...#.#.#.#...",
    "...#.#.#.#...",
]


def main() -> None:
    r = random.Random(13)
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    left = right = 3.0
    spots = [(r.uniform(0, W), r.uniform(0, H), r.uniform(4, 13), r.uniform(-0.9, 0.5)) for _ in range(26)]
    for y in range(H):
        # Bordes comidos.
        left = min(max(left + r.choice((-1, 0, 0, 1)), 1), 5)
        right = min(max(right + r.choice((-1, 0, 0, 1)), 1), 5)
        for x in range(W):
            edge = min(x - left, W - 1 - right - x)
            if edge < 0:
                continue
            t = 3.1 + 0.35 * math.sin(y * 0.9 + 0.6 * math.sin(x * 0.2))
            t += sum(k * max(0.0, 1 - math.hypot(x - a, y - b) / s) for a, b, s, k in spots)
            t -= max(0.0, 3.2 - edge * 0.8)
            t += ((x + y) % 2) * 0.4 - 0.2
            px[x, y] = (*PAPER[min(max(round(t), 0), 4)], 255)

    def dot(x, y, c):
        x, y = round(x), round(y)
        if 0 <= x < W and 0 <= y < H and px[x, y][3]:
            px[x, y] = (*c, 255)

    # El sello: un sol negro con su anillo, rayos torcidos y la calavera dentro.
    cx, cy = W / 2 - 0.5, 56
    for i in range(720):
        a = math.tau * i / 720
        for rad, c in ((24, INK), (22, RED), (21, RED)):
            dot(cx + math.cos(a) * rad, cy + math.sin(a) * rad, c)
    for i in range(16):
        a = math.tau * i / 16
        for d in range(25, 31 if i % 2 else 28):
            dot(cx + math.cos(a + (d - 25) * 0.03) * d, cy + math.sin(a + (d - 25) * 0.03) * d, INK)
    for y in range(H):
        for x in range(W):
            if math.hypot(x - cx, y - cy) < 19:
                dot(x, y, INK)
    for y, row in enumerate(SKULL):
        for x, ch in enumerate(row):
            if ch == "#":
                for ox in range(2):
                    for oy in range(2):
                        dot(cx - 12.5 + x * 2 + ox, cy - 13 + y * 2 + oy, PAPER[4] if oy + y % 3 else PAPER[3])
    for ex in (-6.5, 6.5):
        for ox in range(-1, 2):
            for oy in range(-1, 2):
                dot(cx + ex + ox, cy - 2 + oy, RED)
    # Renglones de una letra que nadie lee, arriba y abajo del hueco de las palabras.
    for y in (26, 107):
        x = 9
        while x < W - 9:
            n = r.randint(2, 5)
            for k in range(n):
                dot(x + k, y + (k * 7 + x) % 3 - 1, INK)
            x += n + 2
    im.save(OUT)


if __name__ == "__main__":
    main()
